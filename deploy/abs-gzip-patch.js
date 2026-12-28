// gzip JSON API responses without rebuilding the ABS image.
// Enable with: NODE_OPTIONS=--require /config/abs-gzip-patch.js
//
// Only /api/* responses whose Content-Type is application/json and whose body
// is >= 1024 bytes are compressed. Audio streams, covers and HTML are untouched.
//
// Small JSON (< STREAM_THRESHOLD) is compressed in one shot so Content-Length
// is preserved. Large JSON (item / play responses, several MB) is streamed via
// zlib.createGzip() so the main thread is not blocked while zipping and the
// first compressed bytes reach the client (e.g. a presence head read) sooner.
const zlib = require('zlib');

(function patchExpress() {
  const Module = require('module');
  const origLoad = Module._load;
  const proxyCache = new WeakMap();
  const patchedApps = new WeakSet();

  const MIN_BYTES = 1024;
  const STREAM_THRESHOLD = 64 * 1024;
  const GZIP_LEVEL = 6;
  // Feed gzip in slices so zlib emits the first compressed bytes (and the HTTP
  // response) after the first slice instead of waiting for the whole buffer.
  const WRITE_SLICE = 64 * 1024;

  // Absorb marks its own POST /items/:id/play[/:episodeId] requests with
  // ?absorbPlayLite=1. The playback session's libraryItem field is a full
  // expanded copy of the item (about 60% of the multi-MB /play JSON) that the
  // client ignores. Drop it before res.json serializes the object, so it
  // costs no stringify, gzip, or transfer time. Servers without this patch
  // ignore the query parameter and keep returning the full payload.
  function isPlayLiteRequest(req) {
    if (req.method !== 'POST') return false;
    const rawUrl = String(req.url || '');
    if (!/[?&]absorbPlayLite=1(?:&|$)/.test(rawUrl)) return false;
    const path = rawUrl.split('?')[0];
    return /(?:^|\/)items\/[^/]+\/play(?:\/[^/]+)?\/?$/.test(path);
  }

  function installPlayLite(req, res) {
    if (!isPlayLiteRequest(req)) return;
    if (typeof res.json !== 'function') return;
    const origJson = res.json.bind(res);
    res.json = function (body) {
      const extra = Array.prototype.slice.call(arguments, 1);
      if (
        res.statusCode === 200 &&
        body &&
        typeof body === 'object' &&
        !Array.isArray(body) &&
        Object.prototype.hasOwnProperty.call(body, 'libraryItem') &&
        Object.prototype.hasOwnProperty.call(body, 'audioTracks')
      ) {
        const copy = { ...body };
        delete copy.libraryItem;
        res.setHeader('x-absorb-play-lite', '1');
        return origJson.apply(res, [copy].concat(extra));
      }
      return origJson.apply(res, arguments);
    };
  }

  function addVary(res) {
    const prev = res.getHeader('vary');
    if (!prev) {
      res.setHeader('vary', 'Accept-Encoding');
    } else if (!String(prev).toLowerCase().includes('accept-encoding')) {
      res.setHeader('vary', `${prev}, Accept-Encoding`);
    }
  }

  function acceptsGzip(header) {
    const value = String(header || '');
    const match = /(?:^|,)\s*gzip\s*(?:;\s*q\s*=\s*([0-9.]+))?(?=,|$)/i.exec(value);
    if (!match) return false;
    if (match[1] === undefined) return true;
    const q = Number(match[1]);
    return Number.isFinite(q) && q > 0;
  }

  function install(app) {
    if (!app || patchedApps.has(app)) return;
    patchedApps.add(app);

    app.use(function absJsonGzip(req, res, next) {
      installPlayLite(req, res);
      if (req.method === 'HEAD') return next();
      if (!acceptsGzip(req.headers['accept-encoding'])) return next();
      if (!req.path.includes('/api/')) return next();

      const origWrite = res.write.bind(res);
      const origEnd = res.end.bind(res);

      let decided = false;
      let mode = 'none'; // 'none' | 'buffer' | 'stream'
      let buffered = [];
      let bufferedBytes = 0;
      let gz = null;
      let finished = false;
      let endCb = null;
      let pending = [];
      let pumping = false;
      let ending = false;
      let ended = false;

      function eligible() {
        if (res.headersSent) return false;
        if (res.getHeader('content-encoding')) return false;
        const cc = String(res.getHeader('cache-control') || '').toLowerCase();
        if (cc.includes('no-transform')) return false;
        const ct = String(res.getHeader('content-type') || '').toLowerCase();
        if (!ct.includes('application/json')) return false;
        const status = res.statusCode || 200;
        if (status === 204 || status === 205 || status === 206 || status === 304) {
          return false;
        }
        return true;
      }

      function decide() {
        if (decided) return mode;
        decided = true;
        mode = 'none';
        if (!eligible()) return mode;

        const rawCl = res.getHeader('content-length');
        if (rawCl == null) {
          // No Content-Length: stream anything above the minimum, JSON is
          // expected to be sizeable in that case.
          mode = 'stream';
        } else {
          const cl = Number(rawCl);
          if (!Number.isFinite(cl) || cl < MIN_BYTES) return mode;
          mode = cl >= STREAM_THRESHOLD ? 'stream' : 'buffer';
        }
        return mode;
      }

      function startStream() {
        addVary(res);
        res.setHeader('content-encoding', 'gzip');
        res.removeHeader('content-length');

        gz = zlib.createGzip({ level: GZIP_LEVEL });
        gz.on('data', (chunk) => {
          try {
            if (!origWrite(chunk)) gz.pause();
          } catch (_) {}
        });
        res.on('drain', () => {
          if (gz) gz.resume();
        });
        res.on('close', () => {
          if (gz && !finished) {
            finished = true;
            pending = [];
            try {
              gz.destroy();
            } catch (_) {}
          }
        });
        gz.on('error', (e) => {
          console.error('[abs-gzip] stream error:', e);
          if (!finished) {
            finished = true;
            pending = [];
            try {
              origEnd(endCb || undefined);
            } catch (_) {}
          }
        });
        gz.on('end', () => {
          if (finished) return;
          finished = true;
          try {
            origEnd(endCb || undefined);
          } catch (_) {}
        });
      }

      function pump() {
        if (pumping || !gz || finished) return;
        pumping = true;
        while (pending.length && gz && !finished) {
          const slice = pending.shift();
          let ok = true;
          try {
            ok = gz.write(slice);
          } catch (_) {
            // zlib failed synchronously: no 'end' will follow, so release the
            // pump lock and finish the response instead of hanging the socket.
            pending = [];
            pumping = false;
            finished = true;
            try {
              gz.destroy();
            } catch (_) {}
            try {
              origEnd(endCb || undefined);
            } catch (_) {}
            return;
          }
          if (!ok) {
            // Wait for zlib to consume the slice, then continue. This keeps
            // memory flat and lets earlier slices reach the socket first.
            gz.once('drain', () => {
              pumping = false;
              pump();
            });
            return;
          }
        }
        pumping = false;
        if (ending && gz && !finished) {
          try {
            gz.end();
          } catch (_) {}
        }
      }

      function enqueueStream(chunk, encoding) {
        if (chunk == null) return;
        const buf =
          typeof chunk === 'string'
            ? Buffer.from(chunk, typeof encoding === 'string' ? encoding : 'utf8')
            : chunk;
        for (let off = 0; off < buf.length; off += WRITE_SLICE) {
          pending.push(buf.subarray(off, Math.min(off + WRITE_SLICE, buf.length)));
        }
      }

      function appendBuffer(chunk, encoding) {
        if (chunk == null) return;
        const buf =
          typeof chunk === 'string'
            ? Buffer.from(chunk, typeof encoding === 'string' ? encoding : 'utf8')
            : chunk;
        buffered.push(buf);
        bufferedBytes += buf.length;
        if (bufferedBytes > STREAM_THRESHOLD) {
          // Advertised Content-Length was wrong or missing; switch to streaming
          // so a large body cannot pile up in memory before compression.
          const queued = buffered;
          buffered = [];
          bufferedBytes = 0;
          mode = 'stream';
          startStream();
          for (const item of queued) enqueueStream(item);
        }
      }

      function writeChunk(chunk, encoding) {
        if (chunk == null) return;
        if (mode === 'stream') {
          enqueueStream(chunk, encoding);
        } else {
          appendBuffer(chunk, encoding);
        }
      }

      res.write = function (chunk, encoding, cb) {
        if (!decided) decide();
        if (mode === 'none') return origWrite(chunk, encoding, cb);
        if (ending || ended || finished) return false;
        if (mode === 'stream' && !gz) startStream();
        writeChunk(chunk, encoding);
        if (mode === 'stream') pump();
        return true;
      };

      res.end = function (chunk, encoding, cb) {
        if (typeof chunk === 'function') {
          cb = chunk;
          chunk = undefined;
          encoding = undefined;
        } else if (typeof encoding === 'function') {
          cb = encoding;
          encoding = undefined;
        }
        if (!decided) decide();
        if (ended) return res;
        ended = true;

        if (mode === 'stream') {
          if (cb) endCb = cb;
          if (!gz) startStream();
          writeChunk(chunk, encoding);
          ending = true;
          pump();
          return res;
        }

        if (mode === 'buffer') {
          writeChunk(chunk, encoding);
          if (mode === 'stream') {
            if (cb) endCb = cb;
            ending = true;
            pump();
            return res;
          }
          const raw = Buffer.concat(buffered);
          buffered = [];
          bufferedBytes = 0;
          let gzBuf;
          try {
            gzBuf = zlib.gzipSync(raw, { level: GZIP_LEVEL });
          } catch (e) {
            console.error('[abs-gzip] sync compress failed, retrying async gzip:', e);
            zlib.gzip(raw, { level: GZIP_LEVEL }, (err, buf) => {
              if (err || !buf) {
                console.error('[abs-gzip] async compress failed, sending identity:', err);
                try {
                  origEnd(raw, undefined, cb);
                } catch (_) {}
                return;
              }
              addVary(res);
              res.setHeader('content-encoding', 'gzip');
              res.setHeader('content-length', buf.length);
              try {
                origEnd(buf, undefined, cb);
              } catch (_) {}
            });
            return res;
          }
          addVary(res);
          res.setHeader('content-encoding', 'gzip');
          res.setHeader('content-length', gzBuf.length);
          return origEnd(gzBuf, undefined, cb);
        }

        return origEnd(chunk, encoding, cb);
      };

      next();
    });
  }

  Module._load = function (request, parent, isMain) {
    const result = origLoad.apply(this, arguments);
    if (request === 'express' && typeof result === 'function') {
      let proxy = proxyCache.get(result);
      if (!proxy) {
        proxy = new Proxy(result, {
          apply(target, thisArg, args) {
            const app = Reflect.apply(target, thisArg, args);
            try {
              install(app);
            } catch (e) {
              console.error('[abs-gzip] install failed:', e);
            }
            return app;
          },
        });
        proxyCache.set(result, proxy);
      }
      return proxy;
    }
    return result;
  };
})();
