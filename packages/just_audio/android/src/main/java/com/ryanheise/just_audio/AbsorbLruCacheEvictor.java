package com.ryanheise.just_audio;

import androidx.annotation.OptIn;
import androidx.media3.common.C;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.datasource.cache.Cache;
import androidx.media3.datasource.cache.CacheEvictor;
import androidx.media3.datasource.cache.CacheSpan;
import java.util.TreeSet;

/**
 * LRU evictor whose byte budget can change while the cache is live.
 *
 * Media3's LeastRecentlyUsedCacheEvictor freezes maxBytes at construction, so
 * changing the cache size used to require releasing and recreating the whole
 * SimpleCache - which pulled the cache out from under every active data source
 * and made their next read throw a bare IllegalStateException. This evictor
 * keeps one SimpleCache instance for the lifetime of the process and applies a
 * new budget by evicting down to it.
 */
@OptIn(markerClass = UnstableApi.class)
final class AbsorbLruCacheEvictor implements CacheEvictor {

    private final TreeSet<CacheSpan> leastRecentlyUsed =
        new TreeSet<>(AbsorbLruCacheEvictor::compare);
    private volatile long maxBytes;
    private long currentSize;

    AbsorbLruCacheEvictor(long maxBytes) {
        this.maxBytes = Math.max(0L, maxBytes);
    }

    /** Applies a new byte budget immediately, evicting oldest spans as needed. */
    void setMaxBytes(long maxBytes, Cache cache) {
        this.maxBytes = Math.max(0L, maxBytes);
        if (cache == null) return;
        while (true) {
            CacheSpan oldest;
            synchronized (this) {
                if (currentSize <= this.maxBytes || leastRecentlyUsed.isEmpty()) {
                    return;
                }
                oldest = leastRecentlyUsed.first();
            }
            // removeSpan -> onSpanRemoved takes the evictor lock again, so it
            // must be called outside the synchronized block above.
            cache.removeSpan(oldest);
        }
    }

    @Override
    public boolean requiresCacheSpanTouches() {
        return true;
    }

    @Override
    public void onCacheInitialized() {
        // Nothing to do.
    }

    @Override
    public void onStartFile(Cache cache, String key, long position, long length) {
        if (length != C.LENGTH_UNSET) {
            evictCache(cache, length);
        }
    }

    @Override
    public synchronized void onSpanAdded(Cache cache, CacheSpan span) {
        leastRecentlyUsed.add(span);
        currentSize += span.length;
        evictCache(cache, 0);
    }

    @Override
    public synchronized void onSpanRemoved(Cache cache, CacheSpan span) {
        leastRecentlyUsed.remove(span);
        currentSize -= span.length;
        if (currentSize < 0) currentSize = 0;
    }

    @Override
    public synchronized void onSpanTouched(Cache cache, CacheSpan oldSpan, CacheSpan newSpan) {
        onSpanRemoved(cache, oldSpan);
        onSpanAdded(cache, newSpan);
    }

    private void evictCache(Cache cache, long requiredSpace) {
        while (true) {
            CacheSpan oldest;
            synchronized (this) {
                if (currentSize + requiredSpace <= maxBytes || leastRecentlyUsed.isEmpty()) {
                    return;
                }
                oldest = leastRecentlyUsed.first();
            }
            cache.removeSpan(oldest);
        }
    }

    private static int compare(CacheSpan lhs, CacheSpan rhs) {
        long lastTouchTimestampDelta = lhs.lastTouchTimestamp - rhs.lastTouchTimestamp;
        if (lastTouchTimestampDelta == 0) {
            return lhs.compareTo(rhs);
        }
        return lhs.lastTouchTimestamp < rhs.lastTouchTimestamp ? -1 : 1;
    }
}
