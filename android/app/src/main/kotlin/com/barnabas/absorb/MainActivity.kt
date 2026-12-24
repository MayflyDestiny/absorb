package com.barnabas.absorb

import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.util.Rational
import android.hardware.display.DisplayManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.documentfile.provider.DocumentFile
import java.io.File
import java.io.FileInputStream
import android.media.audiofx.Virtualizer
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.StatFs

import android.util.Log
import android.view.KeyEvent
import android.view.RoundedCorner
import android.view.Surface
import android.view.WindowManager
import com.ryanheise.audioservice.AudioService
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import com.ryanheise.just_audio.EqController
import com.ryanheise.just_audio.GainController
import com.ryanheise.just_audio.MonoController
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val TAG = "AbsorbEQ"
    private val CHANNEL = "com.absorb.equalizer"

    // Marker file name stored inside each SAF book folder at download/migrate
    // time. A scan reads it to identify previously downloaded books without
    // opening any audio bytes.
    companion object {
        private const val ABSORB_MARKER = ".absorb"
        private const val AUDIOBOOKS_SUBDIR = "audiobooks"
        private const val EBOOKS_SUBDIR = "ebooks"
        // Every marker lives in a hidden `.absorb` folder per storage area:
        // `audiobooks/.absorb/<Author>/<Title>` mirrors the real audio tree and
        // `ebooks/.absorb/<name>.absorb` accompanies each exported copy. The
        // legacy ebook locations below are still scanned after an upgrade.
        private const val ABSORB_META_DIR = ".absorb"
        private const val EBOOK_META_SUFFIX = ".absorb"
        private const val OLD_EBOOK_META_SUBDIR = ".absorb-ebook"
        private const val OLD_EBOOK_META_SUFFIX = ".absorb-ebook"
    }

    // Ebook reader: volume keys turn pages while watching is on. The keys are
    // consumed here so system volume doesn't change.
    private var volumeKeysChannel: MethodChannel? = null
    private var watchVolumeKeys = false

    // The band EQ, bass boost and loudness run inside the player's audio sink
    // (EqAudioProcessor, GainAudioProcessor), not as session effects, so they
    // survive the activity and work on phones whose effect stack is broken.
    // Only the virtualizer is still a session effect.
    private var virtualizer: Virtualizer? = null
    private var currentSessionId: Int = 0
    private var eqEnabled: Boolean = false
    private var eqLoudnessGainMb: Int = 0

    // Android brings a task back from a dead process by recreating its root
    // activity with the intent that first created it. When that was the
    // widget's play button, every later plain open (the widget cover, the
    // installer's Open button, Recents) replayed the play deep link and the
    // app started playing on its own. A real tap always creates the activity
    // fresh, so only a recreated one can be carrying a replay.
    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState != null &&
            intent?.action == HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION) {
            Log.d(TAG, "Dropping replayed widget launch ${intent.data}")
            intent.action = Intent.ACTION_MAIN
            intent.data = null
        }
        super.onCreate(savedInstanceState)
        // API 30+ exposes the IME insets independently of softInputMode, so
        // the keyboard can overlay the app instead of resizing the window.
        // This keeps full-height page backgrounds/gradients and the listening
        // card stable while a keyboard is open (sheets still use
        // MediaQuery.viewInsets for their own padding). Older releases keep
        // manifest adjustResize because their IME insets rely on the resize.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setSoftInputMode(
                WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING
            )
        }
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        // Headless service starts (Android Auto binds, media buttons on a
        // dead process) boot the engine with no activity so the browse tree
        // works. Never attach the UI to such an engine unless it's actually
        // mid-playback - it has never rendered a frame and the launch sticks
        // on the splash screen. Tear it down and boot fresh instead.
        val cache = FlutterEngineCache.getInstance()
        val cached = cache.get(AudioServicePlugin.getFlutterEngineId())
        if (cached != null && AudioServicePlugin.wasEngineBornHeadless() &&
            !AudioService.isInstancePlaying()) {
            try {
                cache.remove(AudioServicePlugin.getFlutterEngineId())
                cached.destroy()
                Log.d(TAG, "Replaced idle headless-born engine with a fresh launch")
            } catch (e: Exception) {
                Log.e(TAG, "Headless engine teardown failed", e)
            }
        }
        return super.provideFlutterEngine(context)
    }

    // Which side of the screen the charger end of the phone is on, so the tabs
    // can stay at that end. Turning a phone from one side straight onto the
    // other changes nothing in its configuration, so the display is watched.
    private var turnChannel: MethodChannel? = null
    private var turnWatch: DisplayManager.DisplayListener? = null

    @Suppress("DEPRECATION")
    private fun chargerSide(): String? = when (windowManager.defaultDisplay.rotation) {
        Surface.ROTATION_90 -> "right"
        Surface.ROTATION_270 -> "left"
        else -> null
    }

    // The screen's corner radius in pixels, or 0 when the window doesn't
    // reach all four corners.
    private fun screenCorner(): Double {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return 0.0
        val insets = window?.decorView?.rootWindowInsets ?: windowManager.currentWindowMetrics.windowInsets
        val corners = listOf(
            RoundedCorner.POSITION_TOP_LEFT,
            RoundedCorner.POSITION_TOP_RIGHT,
            RoundedCorner.POSITION_BOTTOM_LEFT,
            RoundedCorner.POSITION_BOTTOM_RIGHT,
        ).map { insets.getRoundedCorner(it)?.radius ?: return 0.0 }
        return corners.minOrNull()?.toDouble() ?: 0.0
    }

    private fun watchTurns(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/turn")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "chargerSide" -> result.success(chargerSide())
                "screenCorner" -> result.success(screenCorner())
                else -> result.notImplemented()
            }
        }
        turnChannel = channel
        val displays = getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        turnWatch?.let { displays.unregisterDisplayListener(it) }
        var last = chargerSide()
        val watch = object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(displayId: Int) {}
            override fun onDisplayRemoved(displayId: Int) {}
            override fun onDisplayChanged(displayId: Int) {
                val side = chargerSide()
                if (side == last) return
                last = side
                turnChannel?.invokeMethod("turned", side)
            }
        }
        turnWatch = watch
        displays.registerDisplayListener(watch, Handler(Looper.getMainLooper()))
        // The engine can outlive the activity, with the last one's answer.
        channel.invokeMethod("turned", last)
    }

    // TV picture-in-picture: Home while a book plays shrinks the app into
    // the corner window showing the cover. Never on phones.
    private var autoPip = false
    private var pipChannel: MethodChannel? = null

    private fun canPip(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK) &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun enterPip(): Boolean {
        if (!canPip() || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(Rational(1, 1)).build())
        } catch (e: Exception) {
            Log.w("Absorb", "picture-in-picture refused: ${e.message}")
            false
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (autoPip) enterPip()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("pipChanged", isInPictureInPictureMode)
    }

    // Some TVs only start their keyboard service for a view that says it is a
    // text editor, which the Flutter view never does. Without the service a
    // phone used as the remote is never told there is a text box. This view
    // takes the focus while our own keyboard is up, says it is one, and hands
    // everything else through to the Flutter view.
    private class TextBoxStandIn(context: Context, private val flutter: android.view.View) :
        android.view.View(context) {
        init {
            isFocusable = true
            isFocusableInTouchMode = true
        }

        override fun onCheckIsTextEditor() = true

        override fun onCreateInputConnection(outAttrs: android.view.inputmethod.EditorInfo) =
            flutter.onCreateInputConnection(outAttrs)

        override fun checkInputConnectionProxy(view: android.view.View?) = view === flutter

        override fun dispatchKeyEvent(event: android.view.KeyEvent) =
            flutter.dispatchKeyEvent(event) || event.keyCode in arrows

        override fun focusSearch(direction: Int): android.view.View = this

        private companion object {
            val arrows = setOf(
                android.view.KeyEvent.KEYCODE_DPAD_UP, android.view.KeyEvent.KEYCODE_DPAD_DOWN,
                android.view.KeyEvent.KEYCODE_DPAD_LEFT, android.view.KeyEvent.KEYCODE_DPAD_RIGHT)
        }
    }

    private var textBoxStandIn: TextBoxStandIn? = null

    private fun holdTextBox(hold: Boolean) {
        val flutter = findViewById<android.view.View>(FLUTTER_VIEW_ID) ?: return
        val had = textBoxStandIn
        if (hold) {
            if (had != null) {
                had.requestFocus()
                return
            }
            val view = TextBoxStandIn(this, flutter)
            textBoxStandIn = view
            addContentView(view, android.view.ViewGroup.LayoutParams(1, 1))
            view.requestFocus()
        } else if (had != null) {
            textBoxStandIn = null
            flutter.requestFocus()
            (had.parent as? android.view.ViewGroup)?.removeView(had)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HcppEndFrameGuard.install(flutterEngine)

        watchTurns(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/tv_keyboard")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "holdTextBox" -> {
                        holdTextBox(call.arguments == true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/tv_pip").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAutoPip" -> {
                        autoPip = call.arguments == true && canPip()
                        result.success(autoPip)
                    }
                    "enter" -> result.success(enterPip())
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/app_icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> result.success(AppIcons.current(this))
                    "enableShortcuts" -> {
                        AppIcons.enableShortcuts(this, call.argument<List<String>>("ids") ?: emptyList())
                        result.success(true)
                    }
                    "set" -> {
                        val id = call.argument<String>("icon") ?: "classic"
                        if (AppIcons.set(this, id)) result.success(id)
                        else result.error("ICON", "Could not switch to $id", null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/session")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "storedSession" -> {
                        // Read only the few session keys so a foreground resume
                        // can tell whether another isolate/native writer rotated
                        // the token pair without reloading (and decoding) the
                        // whole SharedPreferences map on the UI isolate.
                        val prefs = getSharedPreferences(
                            "FlutterSharedPreferences",
                            Context.MODE_PRIVATE,
                        )
                        result.success(
                            arrayListOf<Any?>(
                                prefs.getString("flutter.server_url", null),
                                prefs.getString("flutter.username", null),
                                prefs.getString("flutter.token", null),
                                prefs.getString("flutter.refresh_token", null),
                                prefs.getBoolean("flutter.wear_token_pair_pending", false),
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "moveToBackground" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }

                    "isBluetoothAudioConnected" -> {
                        result.success(isBluetoothAudioConnected())
                    }
                    // 0 normal, 1 ringing, 2 in a call, 3 in a VoIP call.
                    "audioMode" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        result.success(am.mode)
                    }
                    "init" -> handleInit(result)
                    "attachSession" -> {
                        val sessionId = call.argument<Int>("sessionId") ?: 0
                        handleAttachSession(sessionId, result)
                    }
                    "setEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        handleSetEnabled(enabled, result)
                    }
                    "setBand" -> {
                        val band = call.argument<Int>("band") ?: 0
                        val level = call.argument<Int>("level") ?: 0
                        handleSetBand(band, level, result)
                    }
                    "setBassBoost" -> {
                        val strength = call.argument<Int>("strength") ?: 0
                        handleSetBassBoost(strength, result)
                    }
                    "setVirtualizer" -> {
                        val strength = call.argument<Int>("strength") ?: 0
                        handleSetVirtualizer(strength, result)
                    }
                    "setLoudness" -> {
                        val gain = call.argument<Int>("gain") ?: 0
                        handleSetLoudness(gain, result)
                    }
                    "setMono" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        MonoController.setMonoEnabled(enabled)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        Log.d(TAG, "EQ method channel registered")

        // Auto scroll in the ebook reader keeps the screen on for as long as it
        // runs; the reader releases it when the scroll stops or it closes.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.screen_wake")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        if (on) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // [AbsorbDiag] Phantom-resume diagnostics (GH #243): Dart's click()
        // reads the keycode snapshot through this channel for intent
        // disambiguation, so it must stay registered even though upstream
        // dropped its own logging use of the channel.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.audio_diag")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "snapshot" -> result.success(AudioService.getDiagnosticSnapshot())
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getBaseBuildNumber" ->
                        result.success(BuildConfig.ABSORB_BASE_VERSION_CODE)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceStorage" -> {
                        try {
                            val stat = StatFs(Environment.getDataDirectory().path)
                            result.success(mapOf(
                                "totalBytes" to stat.totalBytes,
                                "availableBytes" to stat.availableBytes
                            ))
                        } catch (e: Exception) {
                            result.error("STORAGE_ERROR", e.message, null)
                        }
                    }
                    "getStorageStats" -> {
                        // Android 8+ counts what the system shows under
                        // Settings → Apps → {app} → Storage. dataBytes is the
                        // "App data / 数据" figure, cacheBytes the "Cache /
                        // 缓存" figure. queryStatsForPackage needs no extra
                        // permission when the queried package is ourselves.
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            try {
                                val storageManager = getSystemService(
                                    Context.STORAGE_STATS_SERVICE) as android.app.usage.StorageStatsManager
                                val stats = storageManager.queryStatsForPackage(
                                    android.os.storage.StorageManager.UUID_DEFAULT,
                                    packageName,
                                    android.os.Process.myUserHandle())
                                result.success(mapOf(
                                    "cacheBytes" to stats.cacheBytes,
                                    "dataBytes" to stats.dataBytes,
                                    "codeCacheBytes" to codeCacheDirSize()
                                ))
                            } catch (e: Exception) {
                                result.error("STORAGE_ERROR", e.message, null)
                            }
                        } else {
                            result.error("UNSUPPORTED", "StorageStats requires API 26+", null)
                        }
                    }
                    "moveBookToSaf" -> handleMoveBookToSaf(call, result)
                    "migrateBook" -> handleMigrateBook(call, result)
                    "migrateMarkers" -> handleMigrateMarkers(call, result)
                    "scanSafDirectory" -> handleScanSafDirectory(call, result)
                    "checkSafFiles" -> handleCheckSafFiles(call, result)
                    "getSafFileSizes" -> handleGetSafFileSizes(call, result)
                    "pruneSafBookDirs" -> handlePruneSafBookDirs(call, result)
                    "saveEbookToSaf" -> handleSaveEbookToSaf(call, result)
                    "openSafFileDescriptor" -> handleOpenSafFileDescriptor(call, result)
                    "closeSafFileDescriptor" -> handleCloseSafFileDescriptor(call, result)
                    "readSafFileDescriptor" -> handleReadSafFileDescriptor(call, result)
                    "materializeSafFile" -> handleMaterializeSafFile(call, result)
                    "contentLength" -> handleContentLength(call, result)
                    "readContent" -> handleReadContent(call, result)
                    else -> result.notImplemented()
                }
            }

        // The phone's time zone, and how far another one (the zone BookOrbit
        // counts days in) is from UTC right now, so the Stats screen can say
        // when the two split days differently.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.time_zone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "compare" -> {
                        val now = System.currentTimeMillis()
                        val here = java.util.TimeZone.getDefault()
                        val otherId = call.argument<String>("other")
                        // getTimeZone falls back to GMT for a name it doesn't know.
                        val other = otherId
                            ?.takeIf { java.util.TimeZone.getAvailableIDs().contains(it) }
                            ?.let { java.util.TimeZone.getTimeZone(it) }
                        result.success(mapOf(
                            "id" to here.id,
                            "offsetSeconds" to here.getOffset(now) / 1000,
                            "otherOffsetSeconds" to other?.getOffset(now)?.div(1000),
                        ))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.absorb.clip")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "exportClip" -> handleExportClip(call, result)
                    else -> result.notImplemented()
                }
            }

        // On-device bookmark transcription: decode a window of a downloaded
        // audio file into 16kHz mono WAV for Whisper. Heavy work runs on a
        // worker thread; the result is posted back on the main thread.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.barnabas.absorb/transcription")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "extractWav" -> {
                        val sourcePath = call.argument<String>("sourcePath")
                        val outPath = call.argument<String>("outPath")
                        val startSeconds = call.argument<Double>("startSeconds") ?: 0.0
                        val durationSeconds = call.argument<Double>("durationSeconds") ?: 0.0
                        val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                        if (sourcePath == null || outPath == null) {
                            result.error("ARGS", "sourcePath and outPath are required", null)
                        } else {
                            Thread {
                                val problem = try {
                                    AudioWindowExtractor.extractWav(applicationContext, sourcePath, startSeconds, durationSeconds, outPath, headers)
                                } catch (e: Exception) {
                                    Log.e(TAG, "extractWav crashed: ${e.message}")
                                    e.javaClass.simpleName
                                }
                                Handler(Looper.getMainLooper()).post {
                                    if (problem == null) result.success(true) else result.error("EXTRACT", problem, null)
                                }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        volumeKeysChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "com.absorb.volume_keys")
        volumeKeysChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "watch" -> { watchVolumeKeys = true; result.success(true) }
                "clearWatch" -> { watchVolumeKeys = false; result.success(true) }
                else -> result.notImplemented()
            }
        }

        // GMS-backed channels (cast foreground service, wear bridges).
        // Resolves to the real impl in github/playstore, no-op in fdroid.
        PlatformIntegration.registerChannels(this, flutterEngine)
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (watchVolumeKeys) {
            when (keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP -> {
                    volumeKeysChannel?.invokeMethod("volumePressed", "up")
                    return true
                }
                KeyEvent.KEYCODE_VOLUME_DOWN -> {
                    volumeKeysChannel?.invokeMethod("volumePressed", "down")
                    return true
                }
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    // Consume the matching key-up too so the system doesn't act on it.
    override fun onKeyUp(keyCode: Int, event: KeyEvent?): Boolean {
        if (watchVolumeKeys &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            return true
        }
        return super.onKeyUp(keyCode, event)
    }

    // Physical page-turn keys - e-ink devices like the Boox Palma map their
    // side button to these. They must be grabbed BEFORE the view tree: a
    // focused WebView treats PAGE_UP/DOWN as scroll keys and shifts the
    // paginated book vertically instead of letting the app turn the page.
    // The Dart side decides what they do (page turn in the reader, play/pause
    // toggle otherwise).
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_PAGE_UP ||
            event.keyCode == KeyEvent.KEYCODE_PAGE_DOWN) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                volumeKeysChannel?.invokeMethod(
                    "pagePressed",
                    if (event.keyCode == KeyEvent.KEYCODE_PAGE_UP) "up" else "down")
            }
            return true
        }
        // On a TV a game controller's A is OK and B is Back, so it works on
        // every screen the remote does (a Shield is often run by its controller).
        val asRemote = when (event.keyCode) {
            KeyEvent.KEYCODE_BUTTON_A -> KeyEvent.KEYCODE_DPAD_CENTER
            KeyEvent.KEYCODE_BUTTON_B -> KeyEvent.KEYCODE_BACK
            else -> null
        }
        if (asRemote != null && packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)) {
            return super.dispatchKeyEvent(KeyEvent(
                event.downTime, event.eventTime, event.action, asRemote, event.repeatCount,
                event.metaState, event.deviceId, event.scanCode, event.flags, event.source))
        }
        return super.dispatchKeyEvent(event)
    }

    /**
     * Size of the app's code_cache directory (ART/JIT compiled output). The
     * OS counts it inside StorageStats.cacheBytes, but Dart can't reach it via
     * path_provider (it exposes the plain cache dir only), so the settings
     * cache panel would otherwise under-report against the system figure.
     * Reported separately so the panel can reconcile the ~sub-MB gap.
     */
    private fun codeCacheDirSize(): Long {
        return try {
            val dir = File(codeCacheDir, ".")
            if (!dir.exists()) return 0L
            dir.walkTopDown().filter { it.isFile }.sumOf { it.length() }
        } catch (e: Exception) {
            0L
        }
    }

    // Move downloaded temp files into the user's SAF folder, creating the nested
    // [subfolder] (e.g. "Author/Title") under the granted tree via the DocumentFile
    // chain so files nest correctly and stay readable through the original grant.
    // The byte copy runs off the main thread. A tiny marker file ([marker], a
    // JSON string) is written into the book folder so a later scan can identify
    // who downloaded these files without opening any audio.
    //
    // A book in a download folder the user picked is reached by a content
    // address, not a file path. Casting it from this phone means handing its
    // bytes out a piece at a time, which these two read.
    private fun handleContentLength(call: MethodCall, result: MethodChannel.Result) {
        val uri = call.argument<String>("uri")
        if (uri == null) {
            result.error("CONTENT_ARGS", "Missing uri", null)
            return
        }
        Thread {
            try {
                val length = contentResolver.openFileDescriptor(Uri.parse(uri), "r")?.use { it.statSize } ?: -1L
                Handler(Looper.getMainLooper()).post { result.success(length) }
            } catch (e: Exception) {
                Handler(Looper.getMainLooper()).post { result.error("CONTENT_READ", e.message, null) }
            }
        }.start()
    }

    private fun handleReadContent(call: MethodCall, result: MethodChannel.Result) {
        val uri = call.argument<String>("uri")
        val offset = (call.argument<Number>("offset") ?: 0).toLong()
        val length = (call.argument<Number>("length") ?: 0).toInt()
        if (uri == null || offset < 0 || length <= 0 || length > 4 * 1024 * 1024) {
            result.error("CONTENT_ARGS", "Invalid arguments", null)
            return
        }
        Thread {
            try {
                val bytes = contentResolver.openFileDescriptor(Uri.parse(uri), "r")?.use { pfd ->
                    FileInputStream(pfd.fileDescriptor).use { input ->
                        input.channel.position(offset)
                        val buffer = ByteArray(length)
                        var filled = 0
                        while (filled < length) {
                            val n = input.read(buffer, filled, length - filled)
                            if (n < 0) break
                            filled += n
                        }
                        if (filled == length) buffer else buffer.copyOf(filled)
                    }
                } ?: ByteArray(0)
                Handler(Looper.getMainLooper()).post { result.success(bytes) }
            } catch (e: Exception) {
                Handler(Looper.getMainLooper()).post { result.error("CONTENT_READ", e.message, null) }
            }
        }.start()
    }


    private fun handleMoveBookToSaf(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        val subfolder = call.argument<String>("subfolder") ?: ""
        val markerSubfolder = call.argument<String>("markerSubfolder")
        val filenames = call.argument<List<String>>("filenames")
        val tempPaths = call.argument<List<String>>("tempPaths")
        val marker = call.argument<String>("marker")
        if (treeUri == null || filenames == null || tempPaths == null || filenames.size != tempPaths.size) {
            result.error("SAF_ARGS", "Invalid arguments", null)
            return
        }
        Thread {
            try {
                val tree = DocumentFile.fromTreeUri(applicationContext, Uri.parse(treeUri))
                    ?: throw IllegalStateException("Download folder not accessible")
                var dir: DocumentFile = tree
                for (segment in subfolder.split('/').filter { it.isNotBlank() }) {
                    val existing = dir.findFile(segment)
                    dir = if (existing != null && existing.isDirectory) existing
                        else (dir.createDirectory(segment)
                            ?: throw IllegalStateException("Could not create folder: $segment"))
                }
                val fileUris = ArrayList<String>(filenames.size)
                val temps = ArrayList<File>(filenames.size)
                for (i in filenames.indices) {
                    val name = filenames[i]
                    val temp = File(tempPaths[i])
                    if (!temp.exists()) throw IllegalStateException("Missing downloaded file: ${tempPaths[i]}")
                    // Replace any existing file of the same name (e.g. re-download).
                    dir.findFile(name)?.delete()
                    // octet-stream so SAF keeps the exact filename + extension (a
                    // real audio MIME makes the provider rewrite e.g. .m4b to .m4a).
                    // ExoPlayer detects the format from the file content anyway.
                    val doc = dir.createFile("application/octet-stream", name)
                        ?: throw IllegalStateException("Could not create file: $name")
                    contentResolver.openOutputStream(doc.uri)?.use { output ->
                        FileInputStream(temp).use { input -> input.copyTo(output, 64 * 1024) }
                    } ?: throw IllegalStateException("Could not write: $name")
                    temps.add(temp)
                    fileUris.add(doc.uri.toString())
                }
                // Only remove the internal copies once every file moved, so a
                // mid-way failure leaves the internal download intact to fall back on.
                temps.forEach { it.delete() }
                // Identification marker so a folder scan can tell who owns these
                // files. Best-effort: a read-only / stale marker never blocks a
                // move. Markers live in the hidden `audiobooks/.absorb/...`
                // mirror folder (sibling of the book tree), not inside the book
                // directory, so every marker shares one layout with ebooks.
                if (!marker.isNullOrBlank()) {
                    // Create the destination chain in the granted tree.
                    var mdir = tree
                    for (segment in (markerSubfolder ?: subfolder).split('/').filter { it.isNotBlank() }) {
                        val existing = mdir.findFile(segment)
                        mdir = if (existing != null && existing.isDirectory) existing
                            else (mdir.createDirectory(segment)
                                ?: throw IllegalStateException("Could not create folder: $segment"))
                    }
                    mdir.findFile(ABSORB_MARKER)?.delete()
                    val m = mdir.createFile("application/octet-stream", ABSORB_MARKER)
                    m?.let { doc ->
                        contentResolver.openOutputStream(doc.uri)?.use { it.write(marker!!.toByteArray()) }
                    }
                }
                val dirUri = dir.uri.toString()
                runOnUiThread { result.success(mapOf("dirUri" to dirUri, "fileUris" to fileUris)) }
            } catch (e: Exception) {
                Log.e(TAG, "moveBookToSaf failed: ${e.message}", e)
                runOnUiThread { result.error("SAF_MOVE_ERROR", e.message, null) }
            }
        }.start()
    }

    // Move an already-completed download to a new location. Sources may be
    // internal file paths or content:// URIs (a download already stored in a
    // SAF folder); the destinations are either a SAF tree (with [subfolder]
    // nesting under the granted folder) or an internal directory. Bytes are
    // copied cross-thread and the sources are only deleted after every file
    // landed successfully, so a mid-way failure leaves the original intact.
    private fun handleMigrateBook(call: MethodCall, result: MethodChannel.Result) {
        val sources = call.argument<List<String>>("sources")
        val filenames = call.argument<List<String>>("filenames")
        val subfolder = call.argument<String>("subfolder") ?: ""
        val treeUri = call.argument<String>("treeUri") // SAF destination
        val targetDir = call.argument<String>("targetDir") // internal destination
        val marker = call.argument<String>("marker")
        val markerSubfolder = call.argument<String>("markerSubfolder")
        if (sources == null || filenames == null || sources.isEmpty() || sources.size != filenames.size) {
            result.error("MIGRATE_ARGS", "Invalid arguments", null)
            return
        }
        if (treeUri == null && targetDir == null) {
            result.error("MIGRATE_ARGS", "No destination given", null)
            return
        }
        Thread {
            try {
                val fileUris = ArrayList<String>()
                val filePaths = ArrayList<String>()
                var dirUri: String? = null
                var dirPath: String? = null
                // Open the destination: a SAF folder chain, or a plain
                // internal directory.
                var safDir: DocumentFile? = null
                var intDir: File? = null
                var markerRoot: DocumentFile? = null
                if (treeUri != null) {
                    val tree = DocumentFile.fromTreeUri(applicationContext, Uri.parse(treeUri))
                        ?: throw IllegalStateException("Download folder not accessible")
                    markerRoot = tree
                    var dir = tree
                    for (segment in subfolder.split('/').filter { it.isNotBlank() }) {
                        val existing = dir.findFile(segment)
                        dir = if (existing != null && existing.isDirectory) existing
                            else (dir.createDirectory(segment)
                                ?: throw IllegalStateException("Could not create folder: $segment"))
                    }
                    safDir = dir
                } else if (targetDir != null) {
                    val dir = File(targetDir)
                    if (!dir.exists() && !dir.mkdirs()) {
                        throw IllegalStateException("Could not create folder: $targetDir")
                    }
                    intDir = dir
                }
                for (i in sources.indices) {
                    // Prefer the real display name from the source (content URIs
                    // hide the filename), falling back to the caller's list.
                    var name: String? = null
                    val src = sources[i]
                    if (src.startsWith("content://")) {
                        try {
                            contentResolver.query(Uri.parse(src), arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                                if (c.moveToFirst()) {
                                    name = c.getString(c.getColumnIndexOrThrow(OpenableColumns.DISPLAY_NAME))
                                }
                            }
                        } catch (_: Exception) {}
                    } else {
                        name = File(src).name
                    }
                    if (name.isNullOrEmpty() || name == "null") name = filenames[i]
                    val fileName = name ?: filenames[i]
                    val input = if (src.startsWith("content://")) {
                        contentResolver.openInputStream(Uri.parse(src))
                            ?: throw IllegalStateException("Could not open source: $fileName")
                    } else {
                        val f = File(src)
                        if (!f.exists()) throw IllegalStateException("Missing source file: $src")
                        FileInputStream(f)
                    }
                    if (safDir != null) {
                        safDir.findFile(fileName)?.delete()
                        val doc = safDir.createFile("application/octet-stream", fileName)
                            ?: throw IllegalStateException("Could not create file: $fileName")
                        contentResolver.openOutputStream(doc.uri)?.use { output ->
                            input.use { it.copyTo(output, 64 * 1024) }
                        } ?: throw IllegalStateException("Could not write: $fileName")
                        fileUris.add(doc.uri.toString())
                    } else {
                        val dst = File(intDir!!, fileName)
                        dst.outputStream().use { output ->
                            input.use { it.copyTo(output, 64 * 1024) }
                        }
                        filePaths.add(dst.absolutePath)
                    }
                }
                dirUri = safDir?.uri?.toString()
                dirPath = intDir?.absolutePath
                // Write the identification marker into the hidden `audiobooks/.absorb/...`
                // mirror of a SAF destination so a later scan still recognizes
                // the book after migration. Falls back to the book folder when
                // no mirror path was given.
                if (markerRoot != null && safDir != null && !marker.isNullOrBlank()) {
                    var mdir: DocumentFile = markerRoot
                    for (segment in (markerSubfolder ?: subfolder).split('/').filter { it.isNotBlank() }) {
                        val existing = mdir.findFile(segment)
                        mdir = if (existing != null && existing.isDirectory) existing
                            else (mdir.createDirectory(segment)
                                ?: throw IllegalStateException("Could not create folder: $segment"))
                    }
                    mdir.findFile(ABSORB_MARKER)?.delete()
                    val m = mdir.createFile("application/octet-stream", ABSORB_MARKER)
                    m?.let { doc ->
                        contentResolver.openOutputStream(doc.uri)?.use { it.write(marker!!.toByteArray()) }
                    }
                }
                // Only remove the old files once every copy succeeded.
                for (src in sources) {
                    if (src.startsWith("content://")) {
                        try { contentResolver.delete(Uri.parse(src), null, null) } catch (_: Exception) {}
                    } else {
                        try { File(src).delete() } catch (_: Exception) {}
                    }
                }
                runOnUiThread { result.success(mapOf(
                    "dirUri" to dirUri, "fileUris" to fileUris,
                    "dirPath" to dirPath, "filePaths" to filePaths)) }
            } catch (e: Exception) {
                Log.e(TAG, "migrateBook failed: ${e.message}", e)
                runOnUiThread { result.error("MIGRATE_ERROR", e.message, null) }
            }
        }.start()
    }

    // Light-weight scan of a SAF download folder: walks at most three levels
    // (root -> Author -> Title), reads only the tiny .absorb marker files, never
    // the audio bytes, and returns each book folder whose marker exists plus a
    // count of audio-bearing folders without a marker (likely foreign files).
    // Runs off the main thread and is only triggered once when the user picks a
    // folder, so per-build cost stays negligible.
    private fun handleScanSafDirectory(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        if (treeUri == null) {
            result.error("SCAN_ARGS", "treeUri is required", null)
            return
        }
        Thread {
            try {
                val tree = DocumentFile.fromTreeUri(applicationContext, Uri.parse(treeUri))
                    ?: throw IllegalStateException("Download folder not accessible")
val audioExts = setOf(
                    "mp3", "m4a", "m4b", "m4p", "m4v", "flac", "aac",
                    "ogg", "oga", "opus", "wav", "amr", "mka")
                val known = ArrayList<Map<String, Any?>>()
                var unknownCount = 0
                // Known book locations relative to the audiobooks root, learned
                // from the hidden `.absorb` mirror so the real tree can skip
                // them instead of counting their audio as unidentified.
                val knownByRel = HashMap<String, Boolean>()

                val audioRoot = tree.findFile(AUDIOBOOKS_SUBDIR)
                val hasAudioRoot = audioRoot != null && audioRoot.isDirectory

                fun readMarker(dir: DocumentFile): String? = try {
                    val m = dir.findFile(ABSORB_MARKER)
                    if (m != null && m.isFile)
                        contentResolver.openInputStream(m.uri)
                            ?.use { it.readBytes().toString(Charsets.UTF_8) }
                    else null
                } catch (e: Exception) { null }

                fun collectBookFiles(bookDir: DocumentFile): Pair<ArrayList<String>, ArrayList<String>> {
                    val uris = ArrayList<String>()
                    val names = ArrayList<String>()
                    for (f in bookDir.listFiles()) {
                        if (!f.isFile) continue
                        val ext = (f.name ?: "").substringAfterLast('.', "").lowercase()
                        if (audioExts.contains(ext)) {
                            uris.add(f.uri.toString())
                            names.add(f.name ?: "")
                        }
                    }
                    return uris to names
                }

                fun hasAudioIn(dir: DocumentFile): Boolean {
                    for (f in dir.listFiles()) {
                        if (f.isFile) {
                            val ext = (f.name ?: "").substringAfterLast('.', "").lowercase()
                            if (audioExts.contains(ext)) return true
                        }
                    }
                    return false
                }

                fun addKnown(dirUri: String, content: String,
                             fileUris: ArrayList<String>, fileNames: ArrayList<String>) {
                    known.add(mapOf(
                        "dirUri" to dirUri,
                        "marker" to content,
                        "fileUris" to fileUris,
                        "fileNames" to fileNames,
                    ))
                }

                // Pass 1: read the marker mirror `audiobooks/.absorb/<Author>/<Title>/`.
                // Each marker there identifies the real book folder at the same
                // relative path under the audiobooks root; stale entries whose
                // book folder (or its audio) is gone are cleaned up best-effort.
                if (hasAudioRoot) {
                    val mirror = audioRoot!!.findFile(ABSORB_META_DIR)
                    if (mirror != null && mirror.isDirectory) {
                        fun readMirror(dir: DocumentFile, segs: List<String>) {
                            for (child in dir.listFiles()) {
                                if (!child.isDirectory) continue
                                val marker = child.findFile(ABSORB_MARKER)
                                if (marker != null && marker.isFile) {
                                    val content = readMarker(child)
                                    val relSegs = segs + (child.name ?: "")
                                    var real: DocumentFile? = audioRoot
                                    for (s in relSegs) {
                                        real = real!!.findFile(s)
                                        if (real == null) break
                                    }
                                    val bookDir = real
                                    if (content.isNullOrBlank() || bookDir == null || !bookDir.isDirectory) {
                                        try { marker.delete() } catch (_: Exception) {}
                                        continue
                                    }
                                    val (fileUris, fileNames) = collectBookFiles(bookDir)
                                    if (fileUris.isEmpty()) {
                                        try { marker.delete() } catch (_: Exception) {}
                                        continue
                                    }
                                    addKnown(bookDir.uri.toString(), content, fileUris, fileNames)
                                    knownByRel[relSegs.joinToString("/")] = true
                                } else if (segs.size < 1) {
                                    readMirror(child, segs + (child.name ?: ""))
                                }
                            }
                        }
                        readMirror(mirror, emptyList())
                    }
                }

                // Pass 2: walk the real tree.
                //  - `rel != null` while inside the audiobooks tree: books are
                //    matched against the mirror, unmatched audio is unidentified.
                //  - `rel == null` elsewhere keeps the legacy layout (marker
                //    inside the book folder) recognized, with stale markers
                //    (audio moved/deleted away) cleaned up.
                fun walk(dir: DocumentFile, depth: Int, rel: String?) {
                    if (depth > 2) return
                    for (child in dir.listFiles()) {
                        if (!child.isDirectory) continue
                        val name = child.name ?: continue
                        if (name == ABSORB_META_DIR || name == EBOOKS_SUBDIR) continue
                        if (rel == null && name == AUDIOBOOKS_SUBDIR && hasAudioRoot) {
                            walk(child, 1, "")
                            continue
                        }
                        val childRel: String? = if (rel == null) null
                            else if (rel.isEmpty()) name else "$rel/$name"
                        if (childRel != null && knownByRel.containsKey(childRel)) continue
                        // Legacy in-place marker inside the book folder.
                        val marker = child.findFile(ABSORB_MARKER)
                        if (marker != null && marker.isFile) {
                            val content = readMarker(child)
                            val (fileUris, fileNames) = collectBookFiles(child)
                            if (!content.isNullOrBlank() && fileUris.isNotEmpty()) {
                                addKnown(child.uri.toString(), content, fileUris, fileNames)
                                if (childRel != null) knownByRel[childRel] = true
                                continue
                            }
                            // Stale marker: audio moved away or marker unreadable.
                            try { marker.delete() } catch (_: Exception) {}
                            if (fileUris.isNotEmpty()) unknownCount++
                            continue
                        }
                        walk(child, depth + 1, childRel)
                        if (hasAudioIn(child)) unknownCount++
                    }
                }

                walk(tree, 0, null)
                runOnUiThread {
                    val ebookExports = ArrayList<Map<String, Any?>>()
                    // Recognize exported ebook copies in the `ebooks/` sibling
                    // folder: each one carries a `<name>.absorb` metadata file
                    // (itemId + title) in the hidden `.absorb` subfolder, so a
                    // scan after reinstall can restore the "exported" state.
                    // The legacy `.absorb-ebook` folder/suffix is still scanned
                    // so copies made before the layout unification survive.
                    try {
                        val ebooksDir = tree.findFile(EBOOKS_SUBDIR)
                        if (ebooksDir != null && ebooksDir.isDirectory) {
                            fun scanEbookMetaDir(metaDir: DocumentFile?, suffix: String,
                                                 host: DocumentFile) {
                                if (metaDir == null || !metaDir.isDirectory) return
                                for (metaDoc in metaDir.listFiles()) {
                                    if (!metaDoc.isFile) continue
                                    val metaName = metaDoc.name ?: continue
                                    if (!metaName.endsWith(suffix)) continue
                                    val baseName = metaName.removeSuffix(suffix)
                                    val fileDoc = host.findFile(baseName)
                                    if (fileDoc == null || !fileDoc.isFile) continue
                                    val content = try {
                                        contentResolver.openInputStream(metaDoc.uri)
                                            ?.use { it.readBytes().toString(Charsets.UTF_8) }
                                    } catch (e: Exception) { null }
                                    if (content != null && content.isNotBlank()) {
                                        ebookExports.add(mapOf(
                                            "fileUri" to fileDoc.uri.toString(),
                                            "metaUri" to metaDoc.uri.toString(),
                                            "meta" to content,
                                        ))
                                    }
                                }
                            }
                            scanEbookMetaDir(ebooksDir.findFile(ABSORB_META_DIR),
                                EBOOK_META_SUFFIX, ebooksDir)
                            scanEbookMetaDir(ebooksDir.findFile(OLD_EBOOK_META_SUBDIR),
                                OLD_EBOOK_META_SUFFIX, ebooksDir)
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "ebook scan failed: ${e.message}", e)
                    }
                    result.success(mapOf("known" to known, "unknownCount" to unknownCount,
                        "ebooks" to ebookExports))
                }
            } catch (e: Exception) {
                Log.e(TAG, "scanSafDirectory failed: ${e.message}", e)
                runOnUiThread { result.error("SCAN_ERROR", e.message, null) }
            }
        }.start()
    }

    // Write an exported ebook copy (plus a tiny `<name>.absorb-ebook` metadata
    // file) into the `ebooks` subfolder of the granted SAF tree. The metadata
    // lets a later folder scan restore the "exported" state after a reinstall.
    // Runs off the main thread, like the other SAF helpers.
    private fun handleSaveEbookToSaf(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        val fileName = call.argument<String>("fileName")
        val tempPath = call.argument<String>("tempPath")
        val meta = call.argument<String>("meta")
        if (treeUri == null || fileName == null || tempPath == null) {
            result.error("SAF_ARGS", "Invalid arguments", null)
            return
        }
        Thread {
            try {
                val tree = DocumentFile.fromTreeUri(applicationContext, Uri.parse(treeUri))
                    ?: throw IllegalStateException("Download folder not accessible")
                val temp = File(tempPath)
                if (!temp.exists()) throw IllegalStateException("Missing ebook file: $tempPath")
                var dir = tree.findFile(EBOOKS_SUBDIR)
                if (dir == null || !dir.isDirectory) {
                    dir = tree.createDirectory(EBOOKS_SUBDIR)
                        ?: throw IllegalStateException("Could not create folder: $EBOOKS_SUBDIR")
                }
                dir.findFile(fileName)?.delete()
                val doc = dir.createFile("application/octet-stream", fileName)
                    ?: throw IllegalStateException("Could not create file: $fileName")
                contentResolver.openOutputStream(doc.uri)?.use { output ->
                    FileInputStream(temp).use { input -> input.copyTo(output, 64 * 1024) }
                } ?: throw IllegalStateException("Could not write: $fileName")
                temp.delete()
                var metaUri: String? = null
                if (!meta.isNullOrBlank()) {
                    // Metadata lives in the hidden `.absorb` subfolder (one `<name>.absorb`
                    // file per copy) so the public `ebooks/` folder only shows
                    // the user's copies.
                    var metaDir = dir.findFile(ABSORB_META_DIR)
                    if (metaDir == null || !metaDir.isDirectory) {
                        metaDir = dir.createDirectory(ABSORB_META_DIR)
                    }
                    metaDir?.let { md ->
                        val metaName = "$fileName$EBOOK_META_SUFFIX"
                        md.findFile(metaName)?.delete()
                        val m = md.createFile("application/octet-stream", metaName)
                        m?.let { metaDoc ->
                            contentResolver.openOutputStream(metaDoc.uri)?.use {
                                it.write(meta!!.toByteArray())
                            }
                            metaUri = metaDoc.uri.toString()
                        }
                    }
                }
                runOnUiThread {
                    result.success(mapOf("fileUri" to doc.uri.toString(), "metaUri" to metaUri))
                }
            } catch (e: Exception) {
                Log.e(TAG, "saveEbookToSaf failed: ${e.message}", e)
                runOnUiThread { result.error("SAF_SAVE_ERROR", e.message, null) }
            }
        }.start()
    }

    // Open an exported ebook straight from its SAF copy without copying it into
    // app storage: hand Dart a `/proc/self/fd/<n>` path, which re-opens to a
    // real, seekable file. Fails (returns null) for providers that only expose a
    // non-seekable pipe (e.g. cloud drives), so the caller falls back to a copy.
    private val openSafEbookFds =
        java.util.concurrent.ConcurrentHashMap<Int, ParcelFileDescriptor>()

    private fun handleOpenSafFileDescriptor(call: MethodCall, result: MethodChannel.Result) {
        val uri = call.argument<String>("uri")
        if (uri == null) {
            result.error("SAF_ARGS", "uri required", null)
            return
        }
        Thread {
            try {
                val pfd = contentResolver.openFileDescriptor(Uri.parse(uri), "r")
                    ?: throw IllegalStateException("Could not open $uri")
                val length = pfd.statSize
                if (length <= 0) {
                    // Non-seekable (pipe) or empty - not readable as a local file.
                    try { pfd.close() } catch (_: Exception) {}
                    runOnUiThread { result.success(null) }
                    return@Thread
                }
                val fd = pfd.fd
                openSafEbookFds[fd] = pfd
                runOnUiThread {
                    result.success(mapOf(
                        "fd" to fd,
                        "length" to length,
                        "path" to "/proc/self/fd/$fd"
                    ))
                }
            } catch (e: Exception) {
                Log.e(TAG, "openSafFileDescriptor failed: ${e.message}", e)
                runOnUiThread { result.success(null) }
            }
        }.start()
    }

    private fun handleCloseSafFileDescriptor(call: MethodCall, result: MethodChannel.Result) {
        val fd = call.argument<Int>("fd")
        if (fd != null) {
            openSafEbookFds.remove(fd)?.let { try { it.close() } catch (_: Exception) {} }
        }
        result.success(null)
    }

    // Positional read of a held SAF descriptor. This lets a reader seek around an
    // exported book and read just the bytes it needs, without the app copying the
    // whole file into its own storage: the descriptor opened through SAF stays
    // readable and seekable, unlike a re-opened /proc/self/fd path. Fills the
    // whole request unless EOF is reached. Returns the bytes read (empty at/after
    // EOF), or null on failure.
    private fun handleReadSafFileDescriptor(call: MethodCall, result: MethodChannel.Result) {
        val fd = (call.argument<Number>("fd"))?.toInt()
        val offset = (call.argument<Number>("offset"))?.toLong()
        val count = (call.argument<Number>("count"))?.toInt()
        if (fd == null || offset == null || count == null || count < 0 || offset < 0) {
            result.error("SAF_ARGS", "fd, offset and count required", null)
            return
        }
        Thread {
            try {
                val pfd = openSafEbookFds[fd] ?: throw IllegalStateException("Unknown fd $fd")
                if (count == 0) {
                    runOnUiThread { result.success(ByteArray(0)) }
                    return@Thread
                }
                val buffer = ByteArray(count)
                var read = 0
                while (read < count) {
                    val n = android.system.Os.pread(
                        pfd.fileDescriptor, buffer, read, count - read, offset + read)
                    if (n <= 0) break
                    read += n
                }
                val out = if (read == count) buffer else buffer.copyOf(read)
                runOnUiThread { result.success(out) }
            } catch (e: Exception) {
                Log.e(TAG, "readSafFileDescriptor failed: ${e.message}", e)
                runOnUiThread { result.success(null) }
            }
        }.start()
    }

    // Copy an exported ebook out of the SAF tree into a real app-private file the
    // readers can open as a normal (seekable) File. Used when the exported
    // document can't be re-opened in place through `/proc/self/fd` (providers
    // whose descriptor isn't a plain re-openable file). The caller deletes the
    // copy once the reader closes, so only one permanent copy of the book exists.
    // Returns the byte count, or null on failure.
    private fun handleMaterializeSafFile(call: MethodCall, result: MethodChannel.Result) {
        val uri = call.argument<String>("uri")
        val destPath = call.argument<String>("destPath")
        if (uri == null || destPath == null) {
            result.error("SAF_ARGS", "uri and destPath required", null)
            return
        }
        Thread {
            try {
                val dest = File(destPath)
                dest.parentFile?.mkdirs()
                contentResolver.openInputStream(Uri.parse(uri))?.use { input ->
                    dest.outputStream().use { output ->
                        input.copyTo(output, 64 * 1024)
                    }
                } ?: throw IllegalStateException("Could not read $uri")
                runOnUiThread { result.success(dest.length()) }
            } catch (e: Exception) {
                Log.e(TAG, "materializeSafFile failed: ${e.message}", e)
                try { File(destPath).delete() } catch (_: Exception) {}
                runOnUiThread { result.success(null) }
            }
        }.start()
    }

    // One-time cleanup for downloads written before markers moved into the
    // hidden mirror: `audiobooks/<Author>/<Title>/.absorb` is relocated to
    // `audiobooks/.absorb/<Author>/<Title>/.absorb` (stale unreadable ones are
    // dropped). Runs after the folder-scan flag flips on first launch.
    private fun handleMigrateMarkers(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        if (treeUri == null) {
            result.error("SAF_ARGS", "treeUri required", null)
            return
        }
        Thread {
            try {
                val tree = DocumentFile.fromTreeUri(applicationContext, Uri.parse(treeUri))
                    ?: throw IllegalStateException("Download folder not accessible")
                val audioRoot = tree.findFile(AUDIOBOOKS_SUBDIR)
                if (audioRoot == null || !audioRoot.isDirectory) {
                    runOnUiThread { result.success(0) }
                    return@Thread
                }
                var mirror = audioRoot.findFile(ABSORB_META_DIR)
                var moved = 0
                for (author in audioRoot.listFiles()) {
                    if (!author.isDirectory) continue
                    val authorName = author.name ?: continue
                    if (authorName == ABSORB_META_DIR) continue
                    for (title in author.listFiles()) {
                        if (!title.isDirectory) continue
                        val titleName = title.name ?: continue
                        if (titleName == ABSORB_META_DIR) continue
                        val marker = title.findFile(ABSORB_MARKER)
                        if (marker == null || !marker.isFile) continue
                        val content = try {
                            contentResolver.openInputStream(marker.uri)
                                ?.use { it.readBytes().toString(Charsets.UTF_8) }
                        } catch (e: Exception) { null }
                        if (content.isNullOrBlank()) {
                            try { marker.delete() } catch (_: Exception) {}
                            continue
                        }
                        if (mirror == null) {
                            mirror = audioRoot.createDirectory(ABSORB_META_DIR)
                            if (mirror == null) continue
                        }
                        val mAuthor = ensureChildDir(mirror, authorName)
                        val mTitle = ensureChildDir(mAuthor, titleName)
                        mTitle.findFile(ABSORB_MARKER)?.delete()
                        val m = mTitle.createFile("application/octet-stream", ABSORB_MARKER)
                        m?.let { doc ->
                            contentResolver.openOutputStream(doc.uri)?.use {
                                it.write(content!!.toByteArray())
                            }
                        }
                        try { marker.delete() } catch (_: Exception) {}
                        moved++
                    }
                }
                runOnUiThread { result.success(moved) }
            } catch (e: Exception) {
                Log.e(TAG, "migrateMarkers failed: ${e.message}", e)
                runOnUiThread { result.error("SAF_MIGRATE_ERROR", e.message, null) }
            }
        }.start()
    }

    private fun ensureChildDir(parent: DocumentFile, name: String): DocumentFile {
        val existing = parent.findFile(name)
        return if (existing != null && existing.isDirectory) existing
            else (parent.createDirectory(name) ?: parent)
    }

    // Remove a book's SAF folder plus any ancestor left empty by the delete.
    // Deleting only the per-file audio leaves `audiobooks/<Author>/<Title>`
    // behind, and unlinking that folder leaves `<Author>` - so storage slowly
    // fills with empty nesting. Dart cannot list content:// children, so it
    // cannot prove an author folder is empty, and deleteDocument() on a
    // non-empty folder takes the whole subtree with it, i.e. every other book
    // by the same author. So the emptiness check and the removal are kept
    // together here, per level, and the walk stops at the first folder that
    // still holds something. Author/title arrive already sanitized from Dart so
    // both sides agree on the folder names by construction.
    private fun handlePruneSafBookDirs(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        val titleName = call.argument<String>("titleName")
        if (treeUri == null || titleName.isNullOrEmpty()) {
            result.error("SAF_ARGS", "treeUri/titleName required", null)
            return
        }
        val authorName = call.argument<String>("authorName")
        Thread {
            var removed = 0
            try {
                val treeRoot = Uri.parse(treeUri)
                val tree = DocumentFile.fromTreeUri(applicationContext, treeRoot)
                    ?: throw IllegalStateException("Download folder not accessible")
                val audioRoot = tree.findFile(AUDIOBOOKS_SUBDIR)
                if (audioRoot != null && audioRoot.isDirectory) {
                    // The live tree and the hidden marker mirror share the same
                    // <Author>/<Title> shape, so they are pruned independently.
                    // Only the mirror holds a marker file.
                    val roots = listOf(
                        audioRoot to false,
                        audioRoot.findFile(ABSORB_META_DIR) to true,
                    )
                    for ((root, isMirror) in roots) {
                        if (root == null || !root.isDirectory) continue
                        val authorDir = if (authorName.isNullOrEmpty()) root
                                         else root.findFile(authorName) ?: continue
                        if (!authorDir.isDirectory) continue
                        // The book folder is usually already gone by the time we
                        // get here - Dart unlinks it (which takes the subtree
                        // with it) before calling in - so its absence is the
                        // normal case and must not stop us from collapsing the
                        // parent, which is the whole point of this handler.
                        val titleDir = authorDir.findFile(titleName)
                        if (titleDir != null && titleDir.isDirectory) {
                            // The mirror's only content is the marker, and it
                            // describes a download that no longer exists - left
                            // behind it would keep the folder alive forever and
                            // let the next folder scan resurrect the book.
                            if (isMirror) {
                                try { titleDir.findFile(ABSORB_MARKER)?.delete() }
                                catch (e: Exception) {
                                    Log.e(TAG, "pruneSafBookDirs marker: ${e.message}", e)
                                }
                            }
                            if (deleteIfEmpty(titleDir, treeRoot)) removed++
                        }
                        if (deleteIfEmpty(authorDir, treeRoot)) removed++
                    }
                }
                runOnUiThread { result.success(removed) }
            } catch (e: Exception) {
                Log.e(TAG, "pruneSafBookDirs failed: ${e.message}", e)
                // Best-effort: a leftover empty folder must never fail a delete.
                runOnUiThread { result.success(0) }
            }
        }.start()
    }

    // Removes [dir] only when it is provably empty at this moment.
    //
    // DocumentFile.listFiles() is deliberately not trusted for that verdict: on a
    // provider hiccup it hands back an empty array instead of failing, which is
    // indistinguishable from "really empty" - and deleteDocument() on a folder
    // that still holds another book by the same author takes their files with
    // it. So emptiness is confirmed through a ContentResolver query that either
    // answers truthfully or throws, and anything short of proof keeps the folder.
    private fun deleteIfEmpty(dir: DocumentFile, treeUri: Uri): Boolean {
        return try {
            if (!dir.isDirectory || !dir.canWrite()) return false
            if (!isEmptySafDir(treeUri, dir.uri)) return false
            dir.delete()
        } catch (e: Exception) {
            Log.e(TAG, "deleteIfEmpty failed: ${e.message}", e)
            false
        }
    }

    // True only when [documentUri] demonstrably has no children.
    private fun isEmptySafDir(treeUri: Uri, documentUri: Uri): Boolean {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri, DocumentsContract.getDocumentId(documentUri)
        )
        contentResolver.query(
            children,
            arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
            null, null, null
        )?.use { return !it.moveToFirst() }
        // No cursor at all: emptiness was not proven, so the folder stays.
        return false
    }

    // Batch existence check for SAF content URIs. The download registry cannot
    // stat content:// URIs from Dart, so native probes each one cheaply via
    // DocumentsContract without opening audio bytes. Runs off the main thread.
    private fun handleCheckSafFiles(call: MethodCall, result: MethodChannel.Result) {
        val uris = call.argument<List<String>>("uris") ?: emptyList()
        Thread {
            try {
                val out = HashMap<String, Map<String, Any>>()
                for (u in uris) {
                    var exists = false
                    var size = 0L
                    val uri = Uri.parse(u)
                    try {
                        contentResolver.openFileDescriptor(uri, "r")?.use { exists = true }
                    } catch (e: Exception) {
                        exists = false
                    }
                    try {
                        contentResolver.query(
                            uri, arrayOf(OpenableColumns.SIZE), null, null, null
                        )?.use { c ->
                            if (c.moveToFirst()) {
                                val idx = c.getColumnIndex(OpenableColumns.SIZE)
                                if (idx >= 0 && !c.isNull(idx)) size = c.getLong(idx)
                            }
                        }
                    } catch (e: Exception) {
                        size = 0L
                    }
                    out[u] = mapOf("exists" to exists, "size" to size)
                }
                runOnUiThread { result.success(out) }
            } catch (e: Exception) {
                Log.e(TAG, "checkSafFiles failed: ${e.message}", e)
                runOnUiThread { result.error("CHECK_ERROR", e.message, null) }
            }
        }.start()
    }

    // Byte sizes of SAF (content://) files, which Dart side can't stat. Queries
    // OpenableColumns.SIZE through the DocumentsProvider the same way the rest
    // of the SAF flow does. Runs off the main thread. Unknown/failed files
    // report 0 so the download-space tally stays conservative, never fake-large.
    private fun handleGetSafFileSizes(call: MethodCall, result: MethodChannel.Result) {
        val uris = call.argument<List<String>>("uris") ?: emptyList()
        Thread {
            try {
                val sizes = HashMap<String, Long>()
                for (u in uris) {
                    var size = 0L
                    try {
                        val uri = Uri.parse(u)
                        contentResolver.query(
                            uri, arrayOf(OpenableColumns.SIZE), null, null, null
                        )?.use { c ->
                            if (c.moveToFirst()) {
                                val idx = c.getColumnIndex(OpenableColumns.SIZE)
                                if (idx >= 0 && !c.isNull(idx)) size = c.getLong(idx)
                            }
                        }
                    } catch (e: Exception) {
                        size = 0L
                    }
                    sizes[u] = size
                }
                runOnUiThread { result.success(sizes) }
            } catch (e: Exception) {
                Log.e(TAG, "getSafFileSizes failed: ${e.message}", e)
                runOnUiThread { result.error("SIZE_ERROR", e.message, null) }
            }
        }.start()
    }

    // Extract a short audio window starting at a bookmark and write it as an
    // AAC .m4a clip (bookmark clip export). Runs off the main thread.
    private fun handleExportClip(call: MethodCall, result: MethodChannel.Result) {
        val source = call.argument<String>("source")
        val isLocal = call.argument<Boolean>("isLocal") ?: true
        val headers = call.argument<Map<String, String>>("headers")
        val startSeconds = call.argument<Double>("startSeconds") ?: 0.0
        val durationSeconds = call.argument<Double>("durationSeconds") ?: 60.0
        val outPath = call.argument<String>("outPath")
        if (source == null || outPath == null) {
            result.error("CLIP_ARGS", "Missing source or outPath", null)
            return
        }
        Thread {
            val ok = AudioClipExporter.exportM4a(
                applicationContext, source, isLocal, headers, startSeconds, durationSeconds, outPath)
            runOnUiThread {
                if (ok) result.success(true)
                else result.error("CLIP_FAILED", "Could not export clip", null)
            }
        }.start()
    }

    private fun handleInit(result: MethodChannel.Result) {
        // The bands live in the player's audio sink and are the same on every
        // phone, so there is nothing to probe.
        result.success(mapOf(
            "bands" to EqController.BANDS,
            "frequencies" to EqController.BAND_HZ.toList(),
            "minLevel" to -15.0,
            "maxLevel" to 15.0
        ))
    }

    private fun handleAttachSession(sessionId: Int, result: MethodChannel.Result) {
        try {
            Log.d(TAG, "attachSession: $sessionId (previous: $currentSessionId, haveVirtualizer=${virtualizer != null})")
            // ExoPlayer reuses one audio session id across books. Re-attaching to
            // the SAME live session must reuse the effect already bound to it:
            // building a second Virtualizer on that session without releasing
            // the old one leaks native effects every book switch. Only tear down
            // and rebuild when the session actually changed. Dart re-pushes the
            // effect values right after this call in either case.
            if (sessionId != 0 && sessionId == currentSessionId && virtualizer != null) {
                result.success(true)
                return
            }
            releaseEffects()
            currentSessionId = sessionId

            if (sessionId == 0) {
                result.success(true)
                return
            }

            virtualizer = try {
                Virtualizer(0, sessionId).apply { enabled = false }
            } catch (e: Exception) {
                Log.w(TAG, "Virtualizer not supported: ${e.message}"); null
            }
            Log.d(TAG, "Effects attached to session $sessionId: eqEnabled=$eqEnabled loudnessGainMb=$eqLoudnessGainMb")
            result.success(true)
        } catch (e: Exception) {
            Log.e(TAG, "attachSession failed: ${e.message}")
            result.error("EQ_ATTACH_ERROR", e.message, null)
        }
    }

    private fun handleSetEnabled(enabled: Boolean, result: MethodChannel.Result) {
        try {
            // Master switch gates only the band EQ. Bass / virtualizer /
            // loudness are independent and track their own values, so they
            // keep working with the equalizer off.
            eqEnabled = enabled
            EqController.setEnabled(enabled)
            result.success(true)
        } catch (e: Exception) {
            result.error("EQ_ERROR", e.message, null)
        }
    }

    private fun handleSetBand(band: Int, level: Int, result: MethodChannel.Result) {
        try {
            EqController.setBandMb(band, level)
            result.success(true)
        } catch (e: Exception) {
            result.error("EQ_ERROR", e.message, null)
        }
    }

    private fun handleSetBassBoost(strength: Int, result: MethodChannel.Result) {
        try {
            EqController.setBassStrength(strength)
            result.success(true)
        } catch (e: Exception) {
            result.error("EQ_ERROR", e.message, null)
        }
    }

    private fun handleSetVirtualizer(strength: Int, result: MethodChannel.Result) {
        try {
            val s = strength.toShort().coerceIn(0, 1000)
            virtualizer?.setStrength(s)
            virtualizer?.enabled = s > 0
            result.success(true)
        } catch (e: Exception) {
            result.error("EQ_ERROR", e.message, null)
        }
    }

    private fun handleSetLoudness(gain: Int, result: MethodChannel.Result) {
        try {
            eqLoudnessGainMb = gain
            GainController.setGainMb(gain)
            result.success(true)
        } catch (e: Exception) {
            result.error("EQ_ERROR", e.message, null)
        }
    }

    private fun releaseEffects() {
        try { virtualizer?.release() } catch (_: Exception) {}
        virtualizer = null
    }

    private fun isBluetoothAudioConnected(): Boolean {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val devices = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            return devices.any {
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
            }
        }
        @Suppress("DEPRECATION")
        return am.isBluetoothA2dpOn || am.isBluetoothScoOn
    }

    // Discard media search intents from Google Assistant / Android Auto so the
    // voice query text doesn't leak into the app's search field.
    override fun onNewIntent(intent: Intent) {
        val action = intent.action
        if (action == MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH ||
            action == Intent.ACTION_SEARCH ||
            action == "android.media.action.MEDIA_PLAY_FROM_SEARCH") {
            Log.d(TAG, "Discarding search intent: $action")
            return
        }
        // FlutterActivity never adopts a new intent, so the widget's "launched
        // from" query kept answering with whatever intent created the activity.
        // On a task restored from a dead process that lost a fresh play-button
        // tap and replayed an old one. Keep the latest so the query sees the
        // tap that actually opened the app this time.
        setIntent(intent)
        super.onNewIntent(intent)
    }

    override fun onDestroy() {
        turnWatch?.let { (getSystemService(Context.DISPLAY_SERVICE) as DisplayManager).unregisterDisplayListener(it) }
        turnWatch = null
        turnChannel = null
        releaseEffects()
        super.onDestroy()
    }

}
