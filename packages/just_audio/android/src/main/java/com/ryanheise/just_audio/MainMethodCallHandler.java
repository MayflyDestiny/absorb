package com.ryanheise.just_audio;

import android.content.Context;
import androidx.annotation.NonNull;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import java.util.HashMap;
import java.util.List;
import java.util.ArrayList;
import java.util.Map;

public class MainMethodCallHandler implements MethodCallHandler {

    private final Context applicationContext;
    private final BinaryMessenger messenger;

    private final Map<String, AudioPlayer> players = new HashMap<>();

    public MainMethodCallHandler(Context applicationContext,
            BinaryMessenger messenger) {
        this.applicationContext = applicationContext;
        this.messenger = messenger;
    }

    @Override
    public void onMethodCall(MethodCall call, @NonNull Result result) {
        switch (call.method) {
        case "init": {
            String id = call.argument("id");
            if (players.containsKey(id)) {
                result.error("Platform player " + id + " already exists", null, null);
                break;
            }
            List<Object> rawAudioEffects = call.argument("androidAudioEffects");
            players.put(
                id,
                new AudioPlayer(
                    applicationContext,
                    messenger,
                    id,
                    call.argument("audioLoadConfiguration"),
                    rawAudioEffects,
                    call.argument("androidOffloadSchedulingEnabled")
                )
            );
            result.success(null);
            break;
        }
        case "configureStreamingCache": {
            Integer sizeMb = call.argument("sizeMb");
            long bytes = (sizeMb == null || sizeMb <= 0)
                ? 0L : (long) sizeMb * 1024 * 1024;
            // 0 disables caching by shrinking the budget to zero; it never
            // releases the live cache under an active source.
            AudioPlayer.configureCache(applicationContext, bytes);
            result.success(null);
            break;
        }
        case "disposePlayer": {
            String id = call.argument("id");
            AudioPlayer player = players.get(id);
            if (player != null) {
                player.dispose();
                players.remove(id);
            }
            result.success(new HashMap<String, Object>());
            break;
        }
        case "disposeAllPlayers": {
            dispose();
            result.success(new HashMap<String, Object>());
            break;
        }
        case "clearStreamingCache": {
            AudioPlayer.clearCache();
            result.success(null);
            break;
        }
        case "prefetchToCache": {
            String url = call.argument("url");
            Map<String, String> headers = call.argument("headers");
            String cacheKey = call.argument("cacheKey");
            Number bytes = call.argument("bytes");
            Number startPosition = call.argument("startPosition");
            AudioPlayer.prefetchToCache(
                applicationContext,
                url,
                headers,
                cacheKey,
                startPosition == null ? 0L : startPosition.longValue(),
                bytes == null ? 0L : bytes.longValue());
            result.success(null);
            break;
        }
        case "cancelPrefetch": {
            AudioPlayer.cancelPrefetch();
            result.success(null);
            break;
        }

        default:
            result.notImplemented();
            break;
        }
    }

    void dispose() {
        for (AudioPlayer player : new ArrayList<AudioPlayer>(players.values())) {
            player.dispose();
        }
        players.clear();
    }
}
