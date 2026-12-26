import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../services/scoped_prefs.dart';
import '../utils/finished_elsewhere.dart';
import '../services/audio_player_service.dart';
import 'auth_provider.dart';
import '../services/api_service.dart';
import '../services/bookorbit_notification_socket.dart';
import '../services/progress_sync_service.dart';
import '../services/local_session_service.dart';
import '../services/download_service.dart';
import '../services/episode_notification_service.dart';
import '../services/absorbing_repair.dart';
import '../services/ebook_stream_cache.dart';
import '../services/playback_manifest.dart';
import '../services/library_cache.dart';
import '../services/chapter_cache.dart';
import '../services/json_file_cache.dart';
import '../services/android_auto_service.dart';
import '../services/carplay_service.dart';
import '../services/chromecast_service.dart';
import '../services/bookmark_service.dart';
import '../services/metadata_override_service.dart';
import '../services/session_cache.dart';
import '../services/socket_service.dart';
import '../services/book_search_index.dart';
import '../services/home_widget_service.dart';
import '../services/queue_download_policy.dart';
import '../services/queue_source_cache.dart';
import '../services/siri_service.dart';
import '../services/user_account_service.dart';
import '../utils/absorbing_inclusion.dart';
import '../utils/app_platform.dart';
import '../l10n/app_localizations.dart';
import '../main.dart' show rootNavigatorKey;
import '../widgets/overlay_toast.dart';
import '../services/ebook_cache.dart';
import '../services/ebook_progress_store.dart';
import '../services/ebook_annotation_service.dart';
import '../services/screen_wake.dart';
import '../services/up_next_narration.dart';
import '../services/narrated_books.dart';
import '../services/serial_tracking_service.dart';

part '_lp_state.dart';
part '_lp_core.dart';
part '_lp_absorbing.dart';

class LibraryProvider extends ChangeNotifier
    with _StateMixin, _CoreMixin, _AbsorbingMixin {
  int _accountLoadGeneration = 0;
  final DateTime _createdAt = DateTime.now();
  Completer<void>? _accountReadyCompleter;

  Future<void> waitForActiveAccountReady() =>
      _accountReadyCompleter?.future ?? Future.value();

  void _handleSerialBookCaughtUp(
      String itemId, double position, double duration) {
    SerialTrackingService.instance.markCaughtUp(itemId);
    final existing = Map<String, dynamic>.from(_progressMap[itemId] ?? {});
    final dur = duration > 0
        ? duration
        : ((existing['duration'] as num?)?.toDouble() ?? 0);
    final pos = dur > 0 ? position.clamp(0.0, dur).toDouble() : position;
    existing['currentTime'] = pos;
    existing['duration'] = dur;
    existing['progress'] = dur > 0 ? (pos / dur).clamp(0.0, 1.0) : 0.0;
    existing['isFinished'] = false;
    existing.remove('finishedAt');
    _progressMap[itemId] = existing;
    _locallyFinishedItems.remove(itemId);
    _localProgressOverrides.remove(itemId);
    _resetItems.remove(itemId);
    if (dur > 0) {
      unawaited(ProgressSyncService()
          .deleteLocal(itemId)
          .then((_) => ProgressSyncService().cacheServerProgress(
                itemId: itemId,
                currentTime: pos,
                duration: dur,
                isFinished: false,
                overridePending: true,
              )));
    }
    final navigator = rootNavigatorKey.currentState;
    if (navigator != null) {
      final l = AppLocalizations.of(navigator.context);
      if (l != null) {
        showNavigatorOverlayToast(navigator, l.serialCaughtUpToast,
            icon: Icons.notifications_active_rounded);
      }
    }
    notifyListeners();
  }

  /// Enabling follow on an already-finished book clears the finished state
  /// (locally and on the server) while keeping the saved spot at the end, and
  /// brings the book back into Absorbing.
  void clearFinishedForSerialFollow(
      String itemId, Map<String, dynamic>? item, double duration) {
    final info = SerialTrackingService.instance.infoFor(itemId);
    final end = (info?.contentEnd ?? 0) > 0 ? info!.contentEnd : duration;
    final pos = end > 1 ? end - 1.0 : end;
    // Clear the visible finished state and put the card back in Absorbing
    // right away; the server unfinish runs behind it.
    final existing = Map<String, dynamic>.from(_progressMap[itemId] ?? {});
    existing['currentTime'] = pos;
    existing['duration'] = end;
    existing['progress'] = end > 0 ? (pos / end).clamp(0.0, 1.0) : 0.0;
    existing['isFinished'] = false;
    existing.remove('finishedAt');
    _progressMap[itemId] = existing;
    _locallyFinishedItems.remove(itemId);
    _localProgressOverrides.remove(itemId);
    _resetItems.remove(itemId);
    unawaited(retainSerialInAbsorbing(itemId, item));
    notifyListeners();
    unawaited(_clearFinishedForSerialGrowth(
      itemId,
      item,
      resumeAt: pos,
      contentEnd: end,
    ));
  }

  void observeSerialItem(String itemId, Map<String, dynamic> item,
      {String source = 'detail'}) {
    unawaited(SerialTrackingService.instance.ensureLoaded());
    _applySerialObservedItem(itemId, item, source: source);
  }

  bool isSerialInitialized(String itemId) =>
      SerialTrackingService.instance.infoFor(itemId) != null;

  void _completeAccountLoad(int generation) {
    if (generation != _accountLoadGeneration) return;
    final completer = _accountReadyCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  Iterable<Map<String, dynamic>> _itemsForSiri() sync* {
    yield* _absorbingItemCache.values;
    for (final sections in _sectionsByLibrary.values) {
      for (final section in sections) {
        if (section is! Map) continue;
        for (final e in (section['entities'] as List<dynamic>? ?? const [])) {
          if (e is Map<String, dynamic>) yield e;
        }
      }
    }
    yield* BookSearchIndex().indexedItems;
  }

  LibraryProvider() {
    SiriService.libraryItems = _itemsForSiri;
    // Registered once at provider construction so the audio service can
    // notify this provider on completion/playback events even when the
    // Flutter UI wasn't foregrounded yet (e.g. Android Auto cold-start,
    // where updateAuth may not run until much later).
    AudioPlayerService.setOnBookFinishedCallback(markFinishedLocally);
    AudioPlayerService.setOnSerialCaughtUpCallback(_handleSerialBookCaughtUp);
    AudioPlayerService.onAppPlay = (itemId) => unawaited(UpNextNarration.instance.checkOnPlay(this, itemId));
    AudioPlayerService.setOnAutoQueueAdvancedCallback((oldItemId) {
      // A followed book that ran out of chapters stays caught-up, not finished.
      if (oldItemId.length <= 36 &&
          SerialTrackingService.instance.isFollowed(oldItemId)) {
        final pd = _progressMap[oldItemId];
        final dur = (pd?['duration'] as num?)?.toDouble() ?? 0;
        final pos = dur > 1 ? dur - 1.0 : dur;
        _handleSerialBookCaughtUp(oldItemId, pos, dur);
        return;
      }
      // Pre-buffer auto-advance already loaded and started the next item.
      // Mark the old one finished WITHOUT triggering normal auto-advance
      // (which would call playItem again and rebuild the source).
      markFinishedLocally(oldItemId, skipAutoAdvance: true);
    });
    AudioPlayerService.setOnPeekNextItemCallback(peekNextQueueItemForPreBuffer);
    AudioPlayerService.setOnWillAutoAdvanceCallback(willAutoAdvanceAfterFinish);
    AudioPlayerService.itemUpdatedAtLookup = itemUpdatedAt;
    AudioPlayerService.setOnPlayStartedCallback((key, duration) async {
      await _prepareAbsorbingForPlayback(key, duration);
      if (AppPlatform.lacksDownloads) return;
      // Auto-download the book/episode you're listening to kicks off quickly so
      // it doesn't feel broken; the short wait still skips it if you stop or
      // switch right away. Rolling/queue look-ahead stays deferred to keep the
      // moment playback starts light.
      Future.delayed(const Duration(seconds: 5), () async {
        final player = AudioPlayerService();
        String? currentKey() => player.currentEpisodeId == null
            ? player.currentItemId
            : '${player.currentItemId}-${player.currentEpisodeId}';
        if (!player.isPlaying || currentKey() != key) return;
        // Auto-download may be off; don't sit in the settle wait for a feature
        // that will not run.
        if (!await PlayerSettings.getAutoDownloadOnStream()) return;
        // Starting a whole-book download while the stream is still
        // loading/buffering splits the pipe with the first audio bytes - on a
        // weak link that is what made a start take half a minute while the
        // download ran at full speed. Wait for a settled playback (capped) and
        // re-check that this item is still the one playing.
        final wait = Stopwatch()..start();
        while (wait.elapsedMilliseconds < 30000 && player.isLoadingOrBuffering) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          if (!player.isPlaying || currentKey() != key) return;
        }
        if (!player.isPlaying ||
            currentKey() != key ||
            player.isLoadingOrBuffering) {
          return;
        }
        _checkAutoDownloadOnStream(key);
        unawaited(_seriesDownloadsOnFirstPlay(key));
      });
      Future.delayed(const Duration(seconds: 30), () {
        final player = AudioPlayerService();
        final currentKey = player.currentEpisodeId == null
            ? player.currentItemId
            : '${player.currentItemId}-${player.currentEpisodeId}';
        if (!player.isPlaying || currentKey != key) return;
        _checkRollingDownloads(key);
        unawaited(_checkQueueAutoDownloads(key));
      });
    });
    AudioPlayerService.setOnPlaybackStateChangedCallback((playing) {
      if (playing) {
        onPlaybackStarted();
        unawaited(_reconcileSourceQueueModeForCurrentPlayback());
      } else {
        onPlaybackStopped();
      }
    });
    ChromecastService.setOnBookFinishedCallback(markFinishedLocally);
    ChromecastService.setOnPlaybackStateChangedCallback((playing) {
      if (playing) {
        onPlaybackStarted();
      } else {
        onPlaybackStopped();
      }
    });
  }

  void updateAuth(AuthProvider auth) {
    if (!AppPlatform.lacksDownloads && !_listeningToDownloads) {
      _listeningToDownloads = true;
      DownloadService().addListener(_onDownloadsChanged);
    }
    final wasAuthenticated = _auth?.isAuthenticated ?? false;
    _auth = auth;

    if (auth.isAuthenticated) {
      final isFreshLogin = !wasAuthenticated;

      // The account's pinned data scope, not its URL: editing the server
      // address of the same account must not look like a different user and
      // wipe the loaded shelves.
      final authKey =
          '${auth.userId}@${UserAccountService().activeScopeKey}';
      final isNewUser = _lastAuthKey != null && authKey != _lastAuthKey;
      final isDuplicate = !isNewUser && !isFreshLogin;
      debugPrint(
          '[Library] updateAuth: key=$authKey lastKey=$_lastAuthKey isNewUser=$isNewUser isFreshLogin=$isFreshLogin isDuplicate=$isDuplicate');
      _lastAuthKey = authKey;

      if (isDuplicate) {
        // The remote auth key didn't change, but the active server URL might
        // have flipped (local <-> remote). When it does, library data was
        // fetched from the OLD server and the home page can render with stale
        // or empty sections. Refresh once on each transition.
        if (_lastUseLocalServer != null && _lastUseLocalServer != auth.useLocalServer) {
          _lastUseLocalServer = auth.useLocalServer;
          // The player follows the address even while the library thinks it
          // is offline - that is exactly when the switch tends to happen.
          final switchedApi = auth.apiService;
          if (switchedApi != null) AudioPlayerService().useApi(switchedApi);
          if (!_networkOffline && !_manualOffline) {
            debugPrint('[Library] Active server switched - refreshing library data');
            AudioPlayerService().resetServerSyncBackoff();
            refresh();
          }
        } else {
          _lastUseLocalServer = auth.useLocalServer;
        }
        return;
      }
      _lastUseLocalServer = auth.useLocalServer;

      final accountLoadGeneration = ++_accountLoadGeneration;
      final previousCompleter = _accountReadyCompleter;
      if (previousCompleter != null && !previousCompleter.isCompleted) {
        previousCompleter.complete();
      }
      _accountReadyCompleter = Completer<void>();

      if (isNewUser || isFreshLogin) {
        unawaited(SerialTrackingService.instance.reloadForAccount());
        _libraries = [];
        _librariesFromCache = false;
        _selectedLibraryId = null;
        _personalizedSections = [];
        _series = [];
        _forgetEbookSpotsInMemory();
        _progressMap = {};
        _localProgressOverrides.clear();
        _resetItems.clear();
        _manualAbsorbAdds.clear();
        _finishedManualAbsorbAdds.clear();
        _manualAbsorbRemoves.clear();
        _absorbingBookIds.clear();
        _absorbingItemCache.clear();
        _rollingDownloadSeries.clear();
        _itemUpdatedAt.clear();
        _itemListSummaries.clear();
        _seriesBooksCache.clear();
        _seriesTabCache.clear();
        _personalizedInFlight = null;
        _personalizedReloadQueued = false;
        _librariesInFlight = null;
        _progressShelvesInFlight = null;
        _refreshProgressInFlight = null;
        _progressRefreshDebounce?.cancel();
        _remoteProgressShelfForce = false;
        _rssHydrationInFlight = false;
        _lastRssHydrationAt = null;
        _lastRssHydrationLibraryId = null;
        // Another account's shelves and fetch cooldowns must not survive the
        // switch: otherwise a fresh login within the cooldown window can skip
        // personalized and leave Home empty (or show the previous account's
        // shelf cache).
        _sectionsByLibrary.clear();
        _sectionsFetchedAt.clear();
        ApiService.invalidatePersonalizedCache();
        _lastProgressShelvesFetchAt = null;
        _lastProgressShelvesLibraryId = null;
        _networkOffline = false;
        _connectivitySub?.cancel();
        _connectivityDebounce?.cancel();
        _stopServerPingTimer();
        _stopHealthCheckTimer();
        _isLoading = true;
        // Signing back in after a lapsed session hands the still-playing
        // book its new connection.
        final freshApi = auth.apiService;
        if (freshApi != null) AudioPlayerService().useApi(freshApi);
        notifyListeners();
      }

      // Refresh the local metadata cover overrides for this account so the
      // grid/card covers reflect them, then repaint once loaded.
      MetadataOverrideService().loadAll().then((_) async {
        if (accountLoadGeneration == _accountLoadGeneration) notifyListeners();
        if (await MetadataOverrideService().saveMissingCovers()) {
          AndroidAutoService.coverOverridesChanged();
        }
      });

      restoreOfflineMode().then((_) async {
        if (accountLoadGeneration != _accountLoadGeneration) return;
        debugPrint(
            '[Library] restoreOfflineMode done, serverReachable=${auth.serverReachable} api=${_api != null} offline=$isOffline');
        if (!_payloadCachePrunedThisSession) {
          _payloadCachePrunedThisSession = true;
          unawaited(JsonFileCache.clearOlderThan(const Duration(days: 7)));
        }
        _startConnectivityMonitoring();
        await _loadManualAbsorbing();
        await _loadRollingDownloadSeries();
        await _loadSubscribedPodcasts();
        await _loadYearHidden();
        await _loadKnownEpisodeIds();
        await _restoreCachedLibraries();
        Future.microtask(() => checkSubscribedPodcasts());

        // Replay any book-finished event that fired before the absorbing
        // cache was loaded (Android Auto cold-start case).
        AudioPlayerService.drainPendingBookFinished();

        _buildProgressMap(auth);

        if (!AppPlatform.lacksDownloads && !auth.serverReachable) {
          debugPrint(
              '[Library] Server not reachable — going offline with ${_libraries.length} libraries '
              '(fromCache=$_librariesFromCache selected=$_selectedLibraryId)');
          unawaited(PlayerSettings.getPodcastTabEnabled().then((on) async {
            final tabLib = await PlayerSettings.getPodcastTabLibraryId();
            debugPrint('[Library] Offline start: podcast tab=$on library=$tabLib');
          }));
          _networkOffline = true;
          // Mirror into the player, exactly as setNetworkOffline does. This
          // launch path flips the flag directly, so without this the service
          // still believes it is online: a play of a streamed book would head
          // for the network, and the foreground session prewarm would keep
          // attempting a /play the offline state exists to avoid.
          AudioPlayerService().setKnownOffline(true);
          _buildOfflineSections();
          _isLoading = false;
          notifyListeners();
          refreshLocalProgress();
          // Recover on our own instead of waiting for a tap on the cloud:
          // the boot ping that marked us offline often just raced the radio
          // still coming up, and a second attempt seconds later answers. The
          // connectivity flag can lag this flip at boot too, so don't gate
          // on it - probe immediately. pingServerAuthenticated never throws,
          // and every failure path in _runServerPing reschedules into the
          // ping timer's backoff cadence, so a genuinely down server still
          // settles into 20s→60s polling on its own.
          if (!_manualOffline) {
            _offlinePingInterval = _CoreMixin._offlinePingBase;
            unawaited(_runServerPing());
          }
          _completeAccountLoad(accountLoadGeneration);
          return;
        }
        if (_api != null && !isOffline) {
          ProgressSyncService().flushPendingSync(api: _api!);
          ProgressSyncService().flushOfflineListeningTime(api: _api!);
          LocalSessionService().flushPending(api: _api!);
          if (!AppPlatform.lacksDownloads) DownloadService().enrichMetadata(_api!);
          // Start proactive reachability verification so the cloud icon
          // reflects actual server state, not just the initial login result.
          _startHealthCheckTimer();
        }
        if (auth.serverUrl != null && auth.token != null) {
          final socket = SocketService();
          _wireSocketCallbacks();
          socket.addItemUpdatedListener(_onServerItemChangedForUpNext);
          socket.addItemRemovedListener(_onServerItemChangedForUpNext);
          socket.connect(auth.serverUrl!, auth.token!, customHeaders: auth.customHeaders);
          _startBookOrbitPoll();
        }
        debugPrint('[Library] Calling loadLibraries()');
        await loadLibraries();
        _completeAccountLoad(accountLoadGeneration);
      }).catchError((e) {
        if (accountLoadGeneration != _accountLoadGeneration) return;
        debugPrint('[Library] restoreOfflineMode error: $e');
        _isLoading = false;
        notifyListeners();
        _completeAccountLoad(accountLoadGeneration);
      });
    } else if (auth.isSignedOut) {
      // The session ended but the account stays: show what is on the phone
      // until the user signs back in, which then loads like a fresh login.
      final key = 'signed-out:${auth.username}@${auth.serverUrl}';
      if (_lastAuthKey == key) return;
      _lastAuthKey = key;
      _lastUseLocalServer = null;
      final generation = ++_accountLoadGeneration;
      final completer = _accountReadyCompleter;
      if (completer != null && !completer.isCompleted) completer.complete();
      _accountReadyCompleter = null;
      _connectivitySub?.cancel();
      _connectivityDebounce?.cancel();
      _stopServerPingTimer();
      _stopHealthCheckTimer();
      _stopBookOrbitPoll();
      SocketService().disconnect();
      _personalizedInFlight = null;
      _personalizedReloadQueued = false;
      _librariesInFlight = null;
      _progressShelvesInFlight = null;
      _refreshProgressInFlight = null;
      _remoteProgressShelfForce = false;
      _networkOffline = false;
      debugPrint('[Library] Signed out - showing what is on the phone');
      () async {
        await _loadManualAbsorbing();
        await _loadRollingDownloadSeries();
        await _loadSubscribedPodcasts();
        await _loadYearHidden();
        await _loadKnownEpisodeIds();
        await _restoreCachedLibraries();
        if (generation != _accountLoadGeneration) return;
        _buildOfflineSections();
        _isLoading = false;
        notifyListeners();
        refreshLocalProgress();
      }();
      notifyListeners();
    } else {
      _accountLoadGeneration++;
      final completer = _accountReadyCompleter;
      if (completer != null && !completer.isCompleted) completer.complete();
      _accountReadyCompleter = null;
      _lastAuthKey = null;
      _lastUseLocalServer = null;
      _libraries = [];
      _librariesFromCache = false;
      _personalizedSections = [];
      _series = [];
      _forgetEbookSpotsInMemory();
      _progressMap = {};
      _localProgressOverrides.clear();
      _itemUpdatedAt.clear();
      _itemListSummaries.clear();
      _selectedLibraryId = null;
      _errorMessage = null;
      _connectivitySub?.cancel();
      _connectivityDebounce?.cancel();
      _progressRefreshDebounce?.cancel();
      _stopServerPingTimer();
      _stopHealthCheckTimer();
      SocketService().disconnect();
      _personalizedInFlight = null;
      _personalizedReloadQueued = false;
      _librariesInFlight = null;
      _progressShelvesInFlight = null;
      _refreshProgressInFlight = null;
      _remoteProgressShelfForce = false;
      _rssHydrationInFlight = false;
      _lastRssHydrationAt = null;
      _lastRssHydrationLibraryId = null;
      notifyListeners();
    }
  }

  /// Repaint listeners after [itemId]'s local metadata cover override is saved
  /// or cleared, so the grid/absorbing card re-resolve [getCoverUrl] (the cache
  /// is already updated synchronously by MetadataOverrideService), and pass
  /// the change on to what is already playing and to the car.
  Future<void> notifyCoverOverridesChanged(String itemId) async {
    notifyListeners();
    final player = AudioPlayerService();
    player.useCover(itemId, getCoverUrl(itemId));
    final overrides = MetadataOverrideService();
    final api = _api;
    if (overrides.coverUrlFor(itemId) != null) {
      await overrides.saveCover(itemId);
    } else if (api != null && !isOffline && !AppPlatform.lacksDownloads) {
      // Downloads used to save the override as the book's own cover.
      if (await DownloadService()
          .refreshCoverIfStale(api, itemId, DateTime.now().millisecondsSinceEpoch)) {
        player.refreshArtwork(itemId);
      }
    }
    AndroidAutoService.coverOverridesChanged();
  }

  Future<void> loadLibraries() async {
    if (_api == null) return;

    if (isOffline) {
      _buildOfflineSections();
      return;
    }

    // Cold start races three callers: updateAuth's restore path, app_shell's
    // post-frame preheat, and home_screen's `libraries.isEmpty` retry. Without
    // this guard they each fire their own GET /api/libraries (the log showed
    // two overlapping calls at the same millisecond, plus a third 300ms later).
    final existing = _librariesInFlight;
    if (existing != null) {
      await existing;
      return;
    }

    final inFlight = _doLoadLibraries();
    _librariesInFlight = inFlight;
    try {
      await inFlight;
    } finally {
      if (identical(_librariesInFlight, inFlight)) {
        _librariesInFlight = null;
      }
    }
  }

  Future<void> _doLoadLibraries() async {
    final accountGen = _accountLoadGeneration;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await _api!.getLibraries();
      if (accountGen != _accountLoadGeneration) return;
      debugPrint('[Library] loadLibraries: got ${fetched.length} libraries');

      if (fetched.isNotEmpty) {
        _libraries = fetched;
        _librariesFromCache = false;
        await LibraryCache.save(fetched);
        if (accountGen != _accountLoadGeneration) return;
        debugPrint('[Library] Saved ${fetched.length} libraries for offline starts');
        await _restoreSelectedLibrary();
        if (accountGen != _accountLoadGeneration) return;

        await _loadSectionPrefs();
        // Not forced: on cold start refresh() may already have loaded the
        // shelves moments ago, and a forced call would hit the 139 KB
        // personalized endpoint a second time for identical data.
        await loadPersonalizedView();
      } else {
        // getLibraries swallows network/auth failures and returns an empty
        // list, so empty is indistinguishable from a failed fetch. Keep the
        // current list, cache, and selection instead of wiping them.
        await _restoreCachedLibraries();
      }
    } catch (e) {
      if (accountGen != _accountLoadGeneration) return;
      if (_isLikelyNetworkError(e)) {
        // A weak-but-alive link can make the retried libraries fetch still fail
        // without the server being down. Keep the cached library list and stay
        // online; genuine unreachability is decided by the ping/health-check
        // path (which requires repeated misses) instead of one slow response.
        debugPrint(
            '[Library] loadLibraries failed ($e) — keeping cached libraries online');
        await _restoreCachedLibraries();
        await _restoreSelectedLibrary();
      } else {
        debugPrint('[Library] Non-network error (staying online): $e');
      }
    }

    if (accountGen != _accountLoadGeneration) return;
    _isLoading = false;
    notifyListeners();

    _catchUpRollingDownloads();
    unawaited(_catchUpQueueAutoDownloads());
    catchUpSubscribedPodcasts();
    final ebookApi = _api;
    if (ebookApi != null && !isOffline) {
      unawaited(DownloadService().catchUpEbookCaches(ebookApi));
    }
  }

  Future<void> _restoreCachedLibraries() async {
    if (_libraries.isNotEmpty) {
      debugPrint(
          '[Library] Cached libraries not needed, already have ${_libraries.length}');
      return;
    }
    final cached = await LibraryCache.load();
    if (cached.isEmpty) {
      // Nothing saved while online, so offline there is one library at most
      // and the switcher stays hidden (#313).
      debugPrint('[Library] No saved libraries to restore for offline use');
      return;
    }
    // Widened copy: handing the cache's List<Map> to the List<dynamic> field
    // directly would tighten the runtime type and blow up firstWhere calls
    // whose orElse returns null.
    _libraries = List<dynamic>.from(cached);
    _librariesFromCache = true;
    await _restoreSelectedLibrary();
    debugPrint(
        '[Library] Restored ${_libraries.length} cached libraries for offline use');
  }

  Future<void> _restoreSelectedLibrary() async {
    if (_libraries.isEmpty) {
      _selectedLibraryId = null;
      return;
    }
    final savedId = await ScopedPrefs.getString('last_selected_library');
    final defaultId = _auth?.defaultLibraryId;
    if (savedId != null && _libraries.any((l) => l['id'] == savedId)) {
      _selectedLibraryId = savedId;
      debugPrint('[Library] Selected library $savedId (last used)');
      return;
    }
    if (defaultId != null && _libraries.any((l) => l['id'] == defaultId)) {
      _selectedLibraryId = defaultId;
      debugPrint(
          '[Library] Selected library $defaultId (server default, last used was $savedId)');
      return;
    }
    final bookLibraries = _libraries
        .where((l) =>
            (l['mediaType'] as String? ?? 'book') != 'podcast')
        .toList();
    _selectedLibraryId = bookLibraries.isNotEmpty
        ? bookLibraries.first['id'] as String?
        : _libraries.first['id'] as String?;
    debugPrint(
        '[Library] Selected library $_selectedLibraryId (first book library, last used was $savedId)');
  }

  Future<void> selectLibrary(String libraryId) async {
    debugPrint(
        '[Library] selectLibrary $libraryId (podcast=${isPodcastLibraryId(libraryId)} '
        'offline=$isOffline libraries=${_libraries.length})');
    // When Merge Libraries is on, the absorbing card stays visible across
    // libraries so the user can still control playback. Only stop on switch
    // when merge is off, otherwise the player would be unreachable from the
    // new library.
    final merged = await PlayerSettings.getMergeAbsorbingLibraries();
    // The Book Dock is somewhere to sort new files, not a place to listen.
    if (!merged && libraryId != ApiService.bookDockLibraryId) {
      final wasPlaying = AudioPlayerService().isPlaying;
      final wasCasting = ChromecastService().isPlaying;
      if (wasPlaying) {
        debugPrint('[Library] Stopping playback on library switch');
        await AudioPlayerService().stop();
      }
      if (wasCasting) {
        debugPrint('[Library] Stopping cast on library switch');
        ChromecastService().stopCasting();
      }
    }

    _selectedLibraryId = libraryId;
    _series = [];
    _playlists = [];
    _collections = [];
    await ScopedPrefs.setString('last_selected_library', libraryId);
    await _rememberBookLibrary(libraryId);
    await _loadSectionPrefs();
    notifyListeners();
    await loadPersonalizedView(force: true);
    if (!AppPlatform.lacksPhonePlugins) {
      AndroidAutoService().refresh(force: true);
      CarPlayService().refreshTemplates();
    }
  }

  /// Library switch for the dedicated Podcasts tab flips. Never stops
  /// playback, restores cached sections instantly and only refetches once
  /// the per-library cooldown expires - picker-driven switches keep using
  /// [selectLibrary] (full refresh).
  Future<void> selectLibraryLight(String libraryId) async {
    if (libraryId == _selectedLibraryId) return;
    _selectedLibraryId = libraryId;
    _series = [];
    _playlists = [];
    _collections = [];
    _personalizedSections = _sectionsByLibrary[libraryId] ?? [];
    await ScopedPrefs.setString('last_selected_library', libraryId);
    await _rememberBookLibrary(libraryId);
    await _loadSectionPrefs();
    notifyListeners();
    // The shelves can come from the cache without a fetch, and playlists
    // and collections were just cleared, so they load either way.
    unawaited(loadPlaylists());
    unawaited(loadCollections());
    await loadPersonalizedView();
    if (!AppPlatform.lacksPhonePlugins) {
      AndroidAutoService().refresh(force: true);
      CarPlayService().refreshTemplates();
    }
  }

  bool isPodcastLibraryId(String libraryId) {
    for (final l in _libraries) {
      if (l is Map && l['id'] == libraryId) {
        return (l['mediaType'] as String? ?? 'book') == 'podcast';
      }
    }
    return false;
  }

  /// Track the last non-podcast library so the Home/Library tabs know where
  /// to return when leaving the dedicated Podcasts tab.
  Future<void> _rememberBookLibrary(String libraryId) async {
    if (!isPodcastLibraryId(libraryId) &&
        libraryId != ApiService.bookDockLibraryId) {
      await ScopedPrefs.setString('last_book_library', libraryId);
    }
  }

  /// The library the Home/Library tabs should show: the last-used book
  /// library, or the first non-podcast library as a fallback.
  Future<String?> lastBookLibraryId() async {
    final saved = await ScopedPrefs.getString('last_book_library');
    if (saved != null && _libraries.any((l) => l['id'] == saved)) return saved;
    for (final l in _libraries) {
      if ((l['mediaType'] as String? ?? 'book') != 'podcast') {
        return l['id'] as String?;
      }
    }
    return null;
  }


  Future<void> refresh() async {
    if (isOffline) {
      _buildOfflineSections();
      notifyListeners();
      return;
    }
    if (_api != null) {
      await ProgressSyncService().flushPendingSync(api: _api!);
    }
    final pendingSyncs =
        (await ScopedPrefs.getStringList('pending_syncs')).toSet();
    _lastFinishedItemId = null;
    // Forced: this entry point follows user actions (metadata edits, deletes,
    // a server switch). A 5s startup cooldown must not swallow a refresh the
    // user just asked for; the startup duplicate is absorbed by
    // loadLibraries() using the non-forced path instead.
    // Personalized shelves and the whole-progress pull are independent
    // requests: run them together (as upstream does) so unlocking doesn't
    // wait for one round trip before starting the other.
    await Future.wait([
      loadPersonalizedView(force: true),
      // The whole-progress pull (/api/me/progress — the full mediaProgress
      // list) is the heaviest cold-start request. It yields to a playback
      // start inside _refreshProgress, so the audio's requests get the
      // bandwidth first; the UI paints from the disk-cached progress meanwhile.
      _refreshProgress(),
    ]);
    _localProgressOverrides
        .removeWhere((itemId, _) => !pendingSyncs.contains(itemId));
    _locallyFinishedItems
        .removeWhere((itemId) => !pendingSyncs.contains(itemId));
    // Cache the server rows in one batched pass instead of awaiting one
    // read/write per book on the UI isolate.
    final sync = ProgressSyncService();
    final cacheEntries = <({
      String itemId,
      double currentTime,
      double duration,
      int? serverUpdate,
    })>[];
    for (final entry in _progressMap.entries) {
      final mp = entry.value;
      final currentTime = (mp['currentTime'] as num?)?.toDouble() ?? 0;
      final duration = (mp['duration'] as num?)?.toDouble() ?? 0;
      if (duration > 0 && currentTime > 0) {
        cacheEntries.add((
          itemId: entry.key,
          currentTime: currentTime,
          duration: duration,
          serverUpdate: (mp['lastUpdate'] as num?)?.toInt() ?? 0,
        ));
      }
    }
    await sync.cacheServerProgressBatch(cacheEntries);
    notifyListeners();
  }

  Future<void> refreshProgressOnly() async {
    if (isOffline || _api == null) return;
    final now = DateTime.now();
    if (_lastProgressOnlyRefreshAt != null &&
        now.difference(_lastProgressOnlyRefreshAt!) <
            _StateMixin._progressShelvesFetchCooldown) {
      return;
    }
    _lastProgressOnlyRefreshAt = now;
    await ProgressSyncService().flushPendingSync(api: _api!);
    final changed = await _refreshProgress();
    if (changed) {
      notifyListeners();
    } else {
    }
  }

  Future<void> loadSeries({String sort = 'addedAt', int desc = 1}) async {
    if (_api == null || _selectedLibraryId == null) return;

    _isLoadingSeries = true;
    notifyListeners();

    try {
      final result = await _api!.getLibrarySeries(
        _selectedLibraryId!,
        sort: sort,
        desc: desc,
      );
      if (result != null) {
        _series = (result['results'] as List<dynamic>?) ?? [];
        // Register updatedAt for books in series for cover cache busting
        for (final s in _series) {
          if (s is! Map<String, dynamic>) continue;
          final books = s['books'] as List<dynamic>? ?? [];
          for (final b in books) {
            if (b is Map<String, dynamic>) {
              final id = b['id'] as String?;
              final ts = b['updatedAt'] as num?;
              if (id != null && ts != null) {
                registerUpdatedAt(id, ts.toInt(), item: b, notify: false);
              }
            }
          }
        }
      }
    } catch (e) {
      // ignore
    }

    _isLoadingSeries = false;
    notifyListeners();
  }

  bool isOnAbsorbingList(String key) {
    if (_manualAbsorbRemoves.contains(key)) return false;
    return _absorbingBookIds.contains(key);
  }

  bool isItemFinishedByKey(String key) {
    if (_locallyFinishedItems.contains(key)) return true;
    if (key.length > 36) {
      final showId = key.substring(0, 36);
      final epId = key.substring(37);
      return getEpisodeProgressData(showId, epId)?['isFinished'] == true;
    }
    return getProgressData(key)?['isFinished'] == true;
  }

  /// Re-read every prefs-backed list this provider holds in memory.
  ///
  /// Settings sync and the manual restore both rewrite SharedPreferences under
  /// a running app. Without this the provider keeps serving what it loaded at
  /// account load - and worse, the next `_saveManualAbsorbing()` writes that
  /// stale copy straight back over what just arrived, which is how a card
  /// removed on another phone came back and stayed back through a reboot.
  Future<void> reloadPrefsBackedState() async {
    await _loadManualAbsorbing();
    await _loadRollingDownloadSeries();
    await _loadSubscribedPodcasts();
    await _loadYearHidden();
    await _loadSectionPrefs();
    prefsReloaded.value++;
    notifyListeners();
  }

  /// Goes up each time [reloadPrefsBackedState] has run, for pages that keep
  /// their own copy of something a sync or a restore can change.
  final ValueNotifier<int> prefsReloaded = ValueNotifier(0);
}
