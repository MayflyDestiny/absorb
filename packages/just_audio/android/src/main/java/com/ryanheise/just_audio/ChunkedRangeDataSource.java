package com.ryanheise.just_audio;

import android.net.Uri;
import androidx.media3.common.C;
import androidx.media3.datasource.DataSource;
import androidx.media3.datasource.DataSpec;
import androidx.media3.datasource.TransferListener;
import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Fetches HTTP audio in bounded Range chunks and stitches them into one
 * continuous stream for the caller.
 *
 * ExoPlayer's first probe is an unbounded GET that is closed after the MP3
 * header (~10KB) to seek to the resume point. The server/tunnel then keeps
 * pushing the rest of the file, delaying the follow-up Range request for
 * seconds. Bounding the probe and later requests keeps any abandoned response
 * small while the logical length is still reported accurately from
 * Content-Range so cache metadata and duration stay correct.
 */
final class ChunkedRangeDataSource implements DataSource {
    private static final long PROBE_CHUNK_BYTES = 64 * 1024;
    // 128 KB: a seek/close abandons at most one chunk. On a slow tunnel the
    // server keeps pushing an abandoned chunk before serving the new range,
    // so oversized chunks made rapid seeks wait seconds for buffering.
    private static final long STREAM_CHUNK_BYTES = 128 * 1024;

    private final DataSource delegate;

    private DataSpec originalSpec;
    private boolean passthrough;
    private long logicalStart;
    private long requestedLength = C.LENGTH_UNSET;
    private long deliverLimit = C.LENGTH_UNSET;
    private long totalLength = C.LENGTH_UNSET;
    private long delivered;
    private boolean delegateOpen;

    ChunkedRangeDataSource(DataSource delegate) {
        this.delegate = delegate;
    }

    @Override
    public void addTransferListener(TransferListener transferListener) {
        delegate.addTransferListener(transferListener);
    }

    @Override
    public long open(DataSpec dataSpec) throws IOException {
        // A previous handle must never be forgotten without closing: the
        // delegate only accepts one open at a time.
        closeDelegateQuietly();
        resetState();
        originalSpec = dataSpec;
        logicalStart = dataSpec.position;
        requestedLength = dataSpec.length;
        if (requestedLength != C.LENGTH_UNSET) {
            deliverLimit = logicalStart + requestedLength;
        }

        if (!shouldChunk(dataSpec.uri)) {
            passthrough = true;
            return openDelegate(dataSpec);
        }

        try {
            if (!openChunkAt(logicalStart)) {
                return fallbackToDirect();
            }
        } catch (IOException e) {
            return fallbackToDirect();
        }

        if (requestedLength != C.LENGTH_UNSET) {
            return deliverLimit > logicalStart ? deliverLimit - logicalStart : 0;
        }
        if (totalLength == C.LENGTH_UNSET || totalLength < logicalStart) {
            return fallbackToDirect();
        }
        deliverLimit = totalLength;
        return totalLength - logicalStart;
    }

    @Override
    public int read(byte[] buffer, int offset, int length) throws IOException {
        if (length == 0) return 0;
        if (passthrough) return delegate.read(buffer, offset, length);

        int emptyChunks = 0;
        while (true) {
            if (deliverLimit != C.LENGTH_UNSET &&
                    logicalStart + delivered >= deliverLimit) {
                return C.RESULT_END_OF_INPUT;
            }
            int read = delegate.read(buffer, offset, length);
            if (read > 0) {
                delivered += read;
                return read;
            }
            if (read == C.RESULT_END_OF_INPUT) {
                long nextPosition = logicalStart + delivered;
                if (deliverLimit != C.LENGTH_UNSET &&
                        nextPosition >= deliverLimit) {
                    return C.RESULT_END_OF_INPUT;
                }
                if (emptyChunks >= 2) {
                    return C.RESULT_END_OF_INPUT;
                }
                emptyChunks++;
                if (!openChunkAt(nextPosition)) {
                    return C.RESULT_END_OF_INPUT;
                }
                continue;
            }
            return read;
        }
    }

    @Override
    public Uri getUri() {
        return delegate.getUri();
    }

    @Override
    public Map<String, List<String>> getResponseHeaders() {
        return delegate.getResponseHeaders();
    }

    @Override
    public void close() throws IOException {
        if (!delegateOpen) return;
        delegateOpen = false;
        delegate.close();
    }

    /**
     * The single place that calls {@code delegate.open}. DataSource.open is
     * not re-entrant: a failed open still leaves the delegate "assigned"
     * (DefaultDataSource keeps its inner source until close()), and opening it
     * again without closing throws a bare IllegalStateException. So the open
     * is owned here: any previous handle is closed first, and a failed open is
     * closed before the exception leaves this class.
     */
    private long openDelegate(DataSpec spec) throws IOException {
        if (delegateOpen) {
            delegateOpen = false;
            try {
                delegate.close();
            } catch (IOException | RuntimeException ignored) {
            }
        }
        delegateOpen = true;
        try {
            return delegate.open(spec);
        } catch (IOException | RuntimeException e) {
            closeDelegateQuietly();
            throw e;
        }
    }

    private void closeDelegateQuietly() {
        if (!delegateOpen) return;
        delegateOpen = false;
        try {
            delegate.close();
        } catch (Exception ignored) {
        }
    }

    private boolean openChunkAt(long position) throws IOException {
        long chunk = streamChunkSize(position);
        if (deliverLimit != C.LENGTH_UNSET) {
            long remaining = deliverLimit - position;
            if (remaining <= 0) return false;
            if (chunk > remaining) chunk = remaining;
        }
        DataSpec chunkSpec = originalSpec.buildUpon()
            .setPosition(position)
            .setLength(chunk)
            .build();
        openDelegate(chunkSpec);
        RangeInfo range = parseContentRange(delegate.getResponseHeaders());
        if (range == null) return false;
        if (range.total != C.LENGTH_UNSET) {
            totalLength = range.total;
            if (deliverLimit != C.LENGTH_UNSET && deliverLimit > totalLength) {
                deliverLimit = totalLength;
            }
        }
        return true;
    }

    private long streamChunkSize(long position) {
        if (position == logicalStart && logicalStart == 0 &&
                requestedLength == C.LENGTH_UNSET) {
            return PROBE_CHUNK_BYTES;
        }
        return STREAM_CHUNK_BYTES;
    }

    private long fallbackToDirect() throws IOException {
        closeDelegateQuietly();
        passthrough = true;
        totalLength = C.LENGTH_UNSET;
        deliverLimit = C.LENGTH_UNSET;
        return openDelegate(originalSpec);
    }

    private void resetState() {
        originalSpec = null;
        passthrough = false;
        logicalStart = 0;
        requestedLength = C.LENGTH_UNSET;
        deliverLimit = C.LENGTH_UNSET;
        totalLength = C.LENGTH_UNSET;
        delivered = 0;
        delegateOpen = false;
    }

    private static boolean shouldChunk(Uri uri) {
        if (uri == null) return false;
        String scheme = uri.getScheme() == null
            ? "" : uri.getScheme().toLowerCase(Locale.US);
        if (!"http".equals(scheme) && !"https".equals(scheme)) return false;
        String path = uri.getPath() == null
            ? "" : uri.getPath().toLowerCase(Locale.US);
        return !path.endsWith(".m3u8") && !path.endsWith(".mpd") &&
            !path.endsWith(".ism");
    }

    private static RangeInfo parseContentRange(Map<String, List<String>> headers) {
        if (headers == null || headers.isEmpty()) return null;
        String value = null;
        for (Map.Entry<String, List<String>> entry : headers.entrySet()) {
            if (entry.getKey() != null &&
                    entry.getKey().equalsIgnoreCase("content-range") &&
                    entry.getValue() != null && !entry.getValue().isEmpty()) {
                value = entry.getValue().get(0);
                break;
            }
        }
        if (value == null) return null;
        value = value.trim();
        if (!value.regionMatches(true, 0, "bytes ", 0, 6)) return null;
        String rest = value.substring(6).trim();
        int slash = rest.indexOf('/');
        if (slash <= 0) return null;
        String rangePart = rest.substring(0, slash).trim();
        String totalPart = rest.substring(slash + 1).trim();
        int dash = rangePart.indexOf('-');
        if (dash <= 0) return null;
        try {
            Long.parseLong(rangePart.substring(0, dash).trim());
            Long.parseLong(rangePart.substring(dash + 1).trim());
            long total = "*".equals(totalPart)
                ? C.LENGTH_UNSET : Long.parseLong(totalPart);
            return new RangeInfo(total);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static final class RangeInfo {
        final long total;

        RangeInfo(long total) {
            this.total = total;
        }
    }
}
