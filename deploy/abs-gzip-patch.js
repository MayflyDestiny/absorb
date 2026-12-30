// Absorb server patch (preload via NODE_OPTIONS=--require /config/abs-gzip-patch.js).
// Gzips /api/* JSON responses >= 1 KB; audio/covers/HTML untouched.
// Play options (query flags; exact `name=1` only, combinable):
//   absorbPlayLite=1      drop the duplicated `libraryItem` copy
//   absorbPlaySlim=1      whitelist audioTracks fields (adds no unknown-key bloat)
//   absorbSessionHead=1   reply {id, currentTime} only + x-abs-play-session-id
// Responses carry `x-abs-patch: slim-head-1`.
// JSON < 64 KB is buffered and compressed async (keeps Content-Length, does not
// block the event loop); larger/unknown-length JSON streams via zlib.createGzip()
// with native Writable backpressure.
const zlib = require('zlib');

(function patchExpress() {
  // Duplicate preloads must not wrap Module._load / res.json twice.
  const INSTALLED_FLAG = Symbol.for('absorb.absGzipPatch.installed');
  if (global[INSTALLED_FLAG]) return;
  global[INSTALLED_FLAG] = true;

  const Module = require('module');
  const origLoad = Module._load;
  const proxyCache = new WeakMap();
  const patchedApps = new WeakSet();

  const MIN_BYTES = 1024;
  const STREAM_THRESHOLD = 64 * 1024;
  const GZIP_OPTS = { level: 6 };
  const NO_BODY_STATUS = new Set([204, 205, 206, 304]);
  const PLAY_PATH_RE = /(?:^|\/)items\/[^/]+\/play(?:\/[^/]+)?\/?$/;
  // Session ids are echoed into a response header and a client URL path.
  const SESSION_ID_RE = /^[A-Za-z0-9._-]{8,128}$/;
  // `codec` drives the client's Dolby/EAC3/AC3 transcode detection.
  const SLIM_OPTIONAL_FIELDS = [
    'title',
    'mimeType',
    'codec',
    'ino',
    'bitRate',
    'startOffset',
  ];
  const FLAG_LITE = 1;
  const FLAG_SLIM = 2;
  const FLAG_HEAD = 4;

  // Returns a bitmask of exact `name=1` query flags (0 when none match).
  function parsePlayFlags(rawUrl) {
    const q = rawUrl.indexOf('?');
    if (q < 0) return 0;
    let flags = 0;
    const query = rawUrl.slice(q + 1).split('#')[0];
    for (const pair of query.split('&')) {
      if (pair === 'absorbPlayLite=1') flags |= FLAG_LITE;
      else if (pair === 'absorbPlaySlim=1') flags |= FLAG_SLIM;
      else if (pair === 'absorbSessionHead=1') flags |= FLAG_HEAD;
    }
    return flags;
  }

  function matchPlayRequest(req) {
    if (req.method !== 'POST') return 0;
    const rawUrl = String(req.url || '');
    const flags = parsePlayFlags(rawUrl);
    if (!flags) return 0; // non-zero flags imply rawUrl contains '?'
    return PLAY_PATH_RE.test(rawUrl.slice(0, rawUrl.indexOf('?'))) ? flags : 0;
  }

  // Whitelist what the player actually reads; stock tracks embed metadata,
  // chapters, metaTags, format... Keep shapes defensive: pass non-objects through.
  function slimTrack(t) {
    if (!t || typeof t !== 'object') return t;
    const out = {
      index: t.index,
      contentUrl: t.contentUrl,
      duration: t.duration,
    };
    for (const key of SLIM_OPTIONAL_FIELDS) {
      if (t[key] != null) out[key] = t[key];
    }
    return out;
  }

  function installPlayLite(req, res) {
    const flags = matchPlayRequest(req);
    if (!flags || typeof res.json !== 'function') return;
    const origJson = res.json; // unbound prototype ref; Express json takes (body)
    try {
      res.setHeader('x-abs-patch', 'slim-head-1');
    } catch (_) {}

    res.json = function (body) {
      res.json = origJson;
      if (
        res.statusCode !== 200 ||
        !body ||
        typeof body !== 'object' ||
        Array.isArray(body) ||
        !Array.isArray(body.audioTracks) ||
        typeof body.id !== 'string' ||
        !body.id
      ) {
        return origJson.call(res, body);
      }

      const headId = SESSION_ID_RE.test(body.id) ? body.id : null;
      if (flags & FLAG_HEAD && headId !== null) {
        let headReady = false;
        try {
          res.setHeader('x-abs-play-session-id', headId);
          res.setHeader('x-abs-head-only', '1');
          res.setHeader('cache-control', 'no-store');
          headReady = true;
        } catch (_) {}
        if (headReady) {
          return origJson.call(
            res,
            body.currentTime !== undefined
              ? { id: headId, currentTime: body.currentTime }
              : { id: headId },
          );
        }
        // Never leak half-applied head headers onto the normal fallback body.
        for (const name of ['x-abs-play-session-id', 'x-abs-head-only']) {
          try {
            res.removeHeader(name);
          } catch (_) {}
        }
      }

      const dropLite =
        Boolean(flags & FLAG_LITE) &&
        Object.prototype.hasOwnProperty.call(body, 'libraryItem');
      if (!dropLite && !(flags & FLAG_SLIM)) {
        return origJson.call(res, body);
      }
      const copy = { ...body };
      if (dropLite) {
        delete copy.libraryItem;
        try {
          res.setHeader('x-absorb-play-lite', '1');
        } catch (_) {}
      }
      if (flags & FLAG_SLIM) {
        copy.audioTracks = body.audioTracks.map(slimTrack);
        try {
          res.setHeader('x-absorb-play-slim', '1');
        } catch (_) {}
      }
      return origJson.call(res, copy);
    };
  }

  function acceptsGzip(header) {
    const match = /(?:^|,)\s*gzip\s*(?:;\s*q\s*=\s*([0-9.]+))?(?=,|$)/i.exec(
      String(header || ''),
    );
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
      const headers = req.headers;
      if (!headers || !acceptsGzip(headers['accept-encoding'])) return next();
      if (typeof req.path !== 'string' || !req.path.includes('/api/')) return next();

      const origWrite = res.write.bind(res);
      const origEnd = res.end.bind(res);

      let decided = false;
      let mode = 'none'; // 'none' | 'buffer' | 'stream'
      let buffered = []; // { buf, cb } until end or stream upgrade
      let bufferedBytes = 0;
      let gz = null;
      let ended = false; // caller called res.end()
      let done = false; // stream ended, aborted or failed
      let endCb = null;
      let failedErr = null;

      function toBuffer(chunk, encoding) {
        return typeof chunk === 'string'
          ? Buffer.from(chunk, typeof encoding === 'string' ? encoding : 'utf8')
          : chunk;
      }

      function callCb(cb, err) {
        if (typeof cb !== 'function') return;
        try {
          err ? cb(err) : cb();
        } catch (_) {}
      }

      function releaseZlib(err) {
        if (!gz) return;
        try {
          if (err && !gz.destroyed) gz.destroy(err);
          else gz.destroy();
        } catch (_) {}
      }

      function setVary() {
        const prev = res.getHeader('vary');
        if (!prev) {
          res.setHeader('vary', 'Accept-Encoding');
        } else if (!String(prev).toLowerCase().includes('accept-encoding')) {
          res.setHeader('vary', `${prev}, Accept-Encoding`);
        }
      }

      function setGzipHeaders(length) {
        setVary();
        res.setHeader('content-encoding', 'gzip');
        if (length === undefined) res.removeHeader('content-length');
        else res.setHeader('content-length', length);
      }

      function eligible() {
        const status = res.statusCode || 200;
        if (res.headersSent || res.getHeader('content-encoding')) return false;
        const cc = String(res.getHeader('cache-control') || '').toLowerCase();
        const ct = String(res.getHeader('content-type') || '').toLowerCase();
        return (
          status >= 200 &&
          !NO_BODY_STATUS.has(status) &&
          !cc.includes('no-transform') &&
          ct.includes('application/json')
        );
      }

      function decide() {
        if (decided) return;
        decided = true;
        if (!eligible()) return;
        const rawCl = res.getHeader('content-length');
        if (rawCl == null) {
          mode = 'stream';
        } else {
          const cl = Number(rawCl);
          if (!Number.isFinite(cl) || cl < MIN_BYTES) return;
          mode = cl >= STREAM_THRESHOLD ? 'stream' : 'buffer';
        }
      }

      function startStream() {
        setGzipHeaders();
        gz = zlib.createGzip(GZIP_OPTS);
        gz.on('data', (chunk) => {
          try {
            if (!origWrite(chunk)) gz.pause();
          } catch (e) {
            failStream(e);
          }
        });
        // Socket drain resumes zlib output; zlib's own writable drain is the
        // single source of `drain` emitted on res for upstream writers.
        res.on('drain', () => {
          if (!done && gz && gz.isPaused()) gz.resume();
        });
        gz.on('drain', () => {
          if (done) return;
          try {
            res.emit('drain');
          } catch (_) {}
        });
        gz.on('end', () => {
          if (done) return;
          done = true;
          const cb = endCb;
          endCb = null;
          try {
            origEnd(cb || undefined);
          } catch (_) {}
          releaseZlib();
        });
        gz.on('error', (err) => {
          console.error('[abs-gzip] stream error:', (err && err.message) || err);
          failStream(err);
        });
        res.on('close', () => {
          ended = true;
          done = true;
          releaseZlib();
        });
      }

      // Never close a gzip response cleanly after an error: a truncated gzip body
      // must surface as a transport failure (socket reset) so clients retry.
      function failStream(err) {
        if (done) return;
        failedErr = err || new Error('gzip stream failed');
        done = true;
        ended = true;
        const cb = endCb;
        endCb = null;
        releaseZlib(failedErr);
        try {
          res.destroy(failedErr);
        } catch (_) {}
        callCb(cb, failedErr);
      }

      function writeStream(chunk, encoding, cb) {
        if (chunk == null) {
          callCb(cb);
          return true;
        }
        const buf = toBuffer(chunk, encoding);
        if (!buf || !buf.length) {
          callCb(cb);
          return true;
        }
        // Native gz.write applies HWM backpressure and owns cb lifecycle.
        return cb ? gz.write(buf, cb) : gz.write(buf);
      }

      function writeChunk(chunk, encoding, cb) {
        if (mode === 'stream') return writeStream(chunk, encoding, cb);
        if (chunk == null) {
          callCb(cb);
          return true;
        }
        const buf = toBuffer(chunk, encoding);
        if (!buf || !buf.length) {
          callCb(cb);
          return true;
        }
        buffered.push({ buf, cb: typeof cb === 'function' ? cb : null });
        bufferedBytes += buf.length;
        if (bufferedBytes > STREAM_THRESHOLD) {
          // Declared Content-Length was wrong or absent: switch to streaming.
          const queued = buffered;
          buffered = [];
          bufferedBytes = 0;
          mode = 'stream';
          startStream();
          for (const item of queued) gz.write(item.buf, item.cb || undefined);
        }
        return mode === 'stream' ? !(gz && gz.writableNeedDrain) : true;
      }

      res.write = function (chunk, encoding, cb) {
        if (typeof encoding === 'function') {
          cb = encoding;
          encoding = undefined;
        }
        if (!decided) decide();
        if (mode === 'none') return origWrite(chunk, encoding, cb);
        if (ended || done) {
          callCb(cb, failedErr || undefined);
          return false;
        }
        try {
          if (mode === 'stream' && !gz) startStream();
          writeChunk(chunk, encoding, cb);
          return mode === 'stream' ? !(gz && gz.writableNeedDrain) : true;
        } catch (e) {
          failStream(e);
          return false;
        }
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
        if (ended || done) {
          callCb(cb, failedErr || undefined);
          return res;
        }
        if (!decided) decide();
        ended = true;
        endCb = typeof cb === 'function' ? cb : null;
        if (mode === 'none') return origEnd(chunk, encoding, cb);

        if (mode === 'buffer') {
          let raw = null;
          try {
            writeChunk(chunk, encoding); // may switch to stream on overflow
            if (mode === 'buffer') {
              raw = Buffer.concat(
                buffered.map((b) => b.buf),
                bufferedBytes,
              );
            }
          } catch (e) {
            failStream(e);
            return res;
          }
          if (done) {
            callCb(cb, new Error('stream failed before end'));
            return res;
          }
          if (mode === 'stream') {
            // Final chunk overflowed the buffer and was already written to gz.
            try {
              gz.end();
            } catch (e) {
              failStream(e);
            }
            return res;
          }

          const writeCbs = buffered.map((b) => b.cb).filter(Boolean);
          buffered = [];
          bufferedBytes = 0;
          let callbacksSent = false;
          const doneCb = (err) => {
            if (callbacksSent) return;
            callbacksSent = true;
            for (const c of writeCbs) callCb(c, err);
            callCb(cb, err);
          };
          const sendIdentity = (err) => {
            console.error('[abs-gzip] gzip failed, sending identity:', (err && err.message) || err);
            try {
              setVary();
              origEnd(raw, undefined, doneCb);
            } catch (e) {
              doneCb(e);
              try {
                res.destroy(e);
              } catch (_) {}
            }
          };

          // Async gzip keeps large bursts off the main event loop.
          zlib.gzip(raw, GZIP_OPTS, (err, gzBuf) => {
            if (done) return;
            if (err || !gzBuf) return sendIdentity(err);
            try {
              setGzipHeaders(gzBuf.length);
              origEnd(gzBuf, undefined, doneCb);
            } catch (e) {
              doneCb(e);
              try {
                res.destroy(e);
              } catch (_) {}
            }
          });
          return res;
        }

        // mode === 'stream'
        try {
          if (!gz) startStream();
          if (chunk != null) writeStream(chunk, encoding);
          if (done) return res; // write/end raced with a stream failure
          gz.end();
        } catch (e) {
          failStream(e);
        }
        return res;
      };

      next();
    });
  }

  Module._load = function (request, parent, isMain) {
    const result = origLoad.apply(this, arguments);
    if (request !== 'express' || typeof result !== 'function') return result;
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
  };
})();
