part of 'library_provider.dart';

mixin _StateMixin on ChangeNotifier {
  AuthProvider? _auth;
  // Signed out, the library makes no server calls and shows what is on the
  // phone, like offline.
  ApiService? get _api => _signedOut ? null : _auth?.apiService;
  bool get _signedOut => _auth?.isSignedOut ?? false;

  List<dynamic> _libraries = [];
  bool _librariesFromCache = false;
  String? _selectedLibraryId;
  List<dynamic> _personalizedSections = [];
  // Books and series just taken off the Continue shelves, kept off them
  // until the server's own lists catch up.
  final Map<String, DateTime> _hiddenShelfItems = {};
  final Map<String, DateTime> _hiddenShelfSeries = {};
  List<dynamic> _series = [];
  bool _isLoading = false;
  bool _isLoadingSeries = false;
  String? _errorMessage;

  final Map<String, int> _itemUpdatedAt = {};
  final Map<String, Map<String, dynamic>> _itemListSummaries = {};
  final Set<String> _itemsWithoutCover = {};
  final Map<String, Timer> _serialCheckTimers = {};
  final Set<String> _serialCheckInFlight = {};
  final Map<String, DateTime> _serialCheckDoneAt = {};
  final Set<String> _serialRecoveryInFlight = {};
  final Set<String> _revisionReconcileInFlight = {};
  final List<String> _serialCheckQueue = [];
  Timer? _serialCheckQueueTimer;

  /// Local nudges to podcast unfinished-episode badges after an episode is
  /// finished/reset in-app, keyed by show id. Pending deltas get folded into
  /// _unfinishedCountAdjustments against the server count on the next badge
  /// read; an adjustment is dropped once the server reports a different base
  /// count (fresh data caught up). Needed because show tiles can render from
  /// caches the provider doesn't own (library screen pages).
  final Map<String, int> _pendingUnfinishedDeltas = {};
  final Map<String, (int, int)> _unfinishedCountAdjustments = {};

  /// Personalized sections cached per library, so tab-driven flips between
  /// the book library and the dedicated Podcasts tab restore instantly
  /// instead of blanking and refetching. Refreshed through the normal
  /// loadPersonalizedView path. LRU-capped to a few libraries (see
  /// `_CoreMixin._storeSections`) so visited shelf sets don't accumulate.
  final Map<String, List<dynamic>> _sectionsByLibrary = {};
  final Map<String, DateTime> _sectionsFetchedAt = {};

  /// One-shot retry for a personalized-sections fetch that returned no data
  /// without going offline (e.g. a transient 5xx). Otherwise nothing would
  /// ever re-fetch and the cache-painted shelves would stand as final.
  Timer? _sectionsRetryTimer;
  int _sectionsFetchMisses = 0;

  Future<void>? _personalizedInFlight;
  bool _personalizedReloadQueued = false;
  Future<void>? _librariesInFlight;
  Future<void>? _progressShelvesInFlight;
  Future<bool>? _refreshProgressInFlight;
  DateTime? _lastProgressShelvesFetchAt;
  String? _lastProgressShelvesLibraryId;
  bool _rssHydrationInFlight = false;
  DateTime? _lastRssHydrationAt;
  String? _lastRssHydrationLibraryId;
  static const _personalizedFetchCooldown = Duration(seconds: 5);
  static const _progressShelvesFetchCooldown = Duration(seconds: 20);
  static const _rssHydrationCooldown = Duration(minutes: 10);
  Timer? _progressRefreshDebounce;
  bool _remoteProgressShelfForce = false;
  Timer? _ebookSpotsSaveTimer;
  // Saved ebook places are only written once they have been read back, so
  // an early save can't replace them with a half-built list.
  bool _ebookSpotsLoaded = false;
  static const _progressDrivenShelfIds = <String>[
    'continue-listening',
    'continue-reading',
    'continue-series',
    'listen-again',
  ];

  /// Whether the on-disk progress snapshot has been restored this session, so
  /// a cold start paints progress (bars, shelf membership) immediately and only
  /// reads the file once.
  bool _progressCacheRestored = false;

  /// Throttles progress cache writes — the map covers every book in the
  /// account and _refreshProgress runs on each tab switch, so rewriting the
  /// file every call would undo the point of caching.
  DateTime? _lastProgressCacheWriteAt;
  static const _progressCacheWriteCooldown = Duration(seconds: 60);

  /// Cooldown for the tab-switch path (refreshProgressOnly) so flipping between
  /// Library/Absorbing/Stats doesn't fire getAllProgress on every tap — the
  /// socket already pushes live progress deltas, and cold-start/foreground
  /// paths refresh independently.
  DateTime? _lastProgressOnlyRefreshAt;

  List<dynamic> _playlists = [];
  bool _isLoadingPlaylists = false;
  Future<void>? _playlistsInFlight;
  String? _playlistsInFlightFor;

  List<dynamic> _collections = [];
  bool _isLoadingCollections = false;
  Future<void>? _collectionsInFlight;
  String? _collectionsInFlightFor;

  List<String> _sectionOrder = [];
  Set<String> _hiddenSectionIds = {};
  bool _applyDefaultPlaylistCollectionHiding = false;

  /// Genre sections added by the user (genre name -> cached items).
  Map<String, List<dynamic>> _genreSections = {};

  /// Persisted set of genre names the user has added as home sections.
  Set<String> _addedGenres = {};

  final Map<String, Map<String, dynamic>> _seriesBooksCache = {};
  final Map<String, Map<String, dynamic>> _seriesTabCache = {};
  final Map<String, Map<String, dynamic>> _subSeriesCache = {};

  Set<String> _rollingDownloadSeries = {};
  // id -> {name, kind} for the settings list; the set above is bare ids.
  Map<String, Map<String, String>> _rollingDownloadSourceNames = {};
  Set<String> _subscribedPodcasts = {};
  // Book ids the user hid from the local "finished this year" stats list.
  // Purely local; the server's finished date is left untouched.
  Set<String> _yearHiddenIds = {};

  bool _manualOffline = false;
  bool _networkOffline = false;
  bool _deviceHasConnectivity = true;
  bool _isReconnecting = false;
  Timer? _serverPingTimer;
  Duration _offlinePingInterval = const Duration(seconds: 20);
  Timer? _healthCheckTimer;
  int _healthCheckMisses = 0;
  int _connectivityPingMisses = 0;
  Timer? _bookOrbitPollTimer;
  String? _bookOrbitPollSeen;
  Timer? _localProbeTimer;
  int _localProbeFailures = 0;
  DateTime? _localLastReachableAt;

  bool _isBackgrounded = false;
  // The ebook reader holds the app in the foreground for long stretches with
  // nothing on screen that needs live data, so it asks for the same quiet the
  // app keeps while backgrounded.
  bool _readerQuiet = false;
  DateTime? _readerQuietAt;
  bool _socketSoftDisconnected = false;
  DateTime? _backgroundedAt;
  // One-shot per session: drop JSON payload files older than the TTL so an
  // untouched cache can't grow unbounded (cold start + dead socket means the
  // library screen may never rewrite them).
  bool _payloadCachePrunedThisSession = false;

  Map<String, Map<String, dynamic>> _progressMap = {};
  final Map<String, double> _localProgressOverrides = {};
  final Set<String> _resetItems = {};

  /// Marked finished on this device since the app started, by reaching the
  /// end or by hand.
  final Set<String> _finishedHere = {};

  Set<String> _manualAbsorbAdds = {};
  Set<String> _finishedManualAbsorbAdds = {};
  Set<String> _manualAbsorbRemoves = {};
  List<String> _absorbingBookIds = [];
  Map<String, Map<String, dynamic>> _absorbingItemCache = {};
  int _queueDownloadPlanGeneration = 0;
  String? _lastFinishedItemId;
  // A just-arrived subscribed-podcast episode the user asked to land at the top
  // of the queue. The absorbing screen's "keep last-finished/playing on top"
  // pins yield to this so a "beginning" episode actually stays first. Persisted
  // so it survives an app kill; cleared once the user plays or reorders.
  String? _freshQueuedFrontKey;
  final Set<String> _locallyFinishedItems = {};

  StreamSubscription? _connectivitySub;
  Timer? _connectivityDebounce;
  bool _listeningToDownloads = false;
  String? _lastAuthKey;
  bool? _lastUseLocalServer;

  final Map<String, Set<String>> _knownEpisodeIds = {};

  List<dynamic> get libraries => _libraries;
  String? get selectedLibraryId => _selectedLibraryId;
  List<dynamic> get personalizedSections => _personalizedSections;
  List<dynamic> get series => _series;
  bool get isLoading => _isLoading;

  /// Whether [key] is still part of the Absorbing list. Used by cards and
  /// background work to stop touching an item the user just removed.
  bool isInAbsorbing(String key) =>
      _absorbingBookIds.contains(key) || _absorbingItemCache.containsKey(key);
  bool get isLoadingSeries => _isLoadingSeries;
  String? get errorMessage => _errorMessage;
  List<dynamic> get playlists => _playlists;
  bool get isLoadingPlaylists => _isLoadingPlaylists;
  List<dynamic> get collections => _collections;
  bool get isLoadingCollections => _isLoadingCollections;
  List<String> get sectionOrder => _sectionOrder;
  Set<String> get hiddenSectionIds => _hiddenSectionIds;
  bool get isOffline => _manualOffline || _networkOffline || _signedOut;
  bool get isManualOffline => _manualOffline;
  bool get isReconnecting => _isReconnecting;
  Set<String> get manualAbsorbAdds => _manualAbsorbAdds;
  Set<String> get manualAbsorbRemoves => _manualAbsorbRemoves;
  List<String> get absorbingBookIds => _absorbingBookIds;
  Map<String, Map<String, dynamic>> get absorbingItemCache =>
      _absorbingItemCache;

  /// The library an item belongs to, as far as this phone knows: the card
  /// cache, then download metadata, then whatever is playing.
  String? libraryIdOf(String itemId, {String? episodeId}) {
    final key = episodeId != null ? '$itemId-$episodeId' : itemId;
    final cached =
        _absorbingItemCache[key]?['libraryId'] as String? ??
        _absorbingItemCache[itemId]?['libraryId'] as String?;
    if (cached != null && cached.isNotEmpty) return cached;
    final downloaded = DownloadService().getInfo(key).libraryId;
    if (downloaded != null && downloaded.isNotEmpty) return downloaded;
    final player = AudioPlayerService();
    if (player.currentItemId == itemId) return player.currentLibraryId;
    return null;
  }

  String? get freshQueuedFrontKey => _freshQueuedFrontKey;

  Map<String, dynamic>? get selectedLibrary {
    if (_selectedLibraryId == null) return null;
    try {
      return _libraries.firstWhere((l) => l['id'] == _selectedLibraryId)
          as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Whether this account can see any podcast library at all.
  bool get hasPodcastLibrary => _libraries.any((l) =>
      l is Map && (l['mediaType'] as String? ?? 'book') == 'podcast');

  bool get isPodcastLibrary {
    final lib = selectedLibrary;
    if (lib == null) return false;
    return (lib['mediaType'] as String? ?? 'book') == 'podcast';
  }

  /// Whether one item is a podcast, from the item itself. The selected
  /// library is the wrong thing to ask when a list mixes types or was
  /// reached from elsewhere: with the unified library a podcast playing
  /// made a series list open its books as podcasts.
  bool isPodcastItem(Map<String, dynamic>? item) {
    final t = item?['mediaType'] as String?;
    if (t != null) return t == 'podcast';
    final media = item?['media'] as Map<String, dynamic>?;
    if (media != null) {
      if (media['episodes'] != null) return true;
      if (media['numTracks'] != null || media['audioFiles'] != null) {
        return false;
      }
    }
    return isPodcastLibrary;
  }

  String get selectedMediaType {
    final lib = selectedLibrary;
    if (lib == null) return 'book';
    return lib['mediaType'] as String? ?? 'book';
  }

  int get finishedCount =>
      _progressMap.values.where((p) => p['isFinished'] == true).length;

  int get finishedBooksCount => _progressMap.values.where((p) {
    if (p['isFinished'] != true) return false;
    final ep = p['episodeId'];
    return ep == null || (ep is String && ep.isEmpty);
  }).length;

  int get finishedEpisodesCount => _progressMap.values.where((p) {
    if (p['isFinished'] != true) return false;
    final ep = p['episodeId'];
    return ep is String && ep.isNotEmpty;
  }).length;

  int get finishedBooksThisYearCount {
    final year = DateTime.now().year;
    var count = 0;
    for (final p in _progressMap.values) {
      if (p['isFinished'] != true) continue;
      final ep = p['episodeId'];
      if (ep is String && ep.isNotEmpty) continue;
      final id = p['libraryItemId'];
      if (id is String && _yearHiddenIds.contains(id)) continue;
      final raw = p['finishedAt'];
      if (raw is! num) continue;
      final dt = DateTime.fromMillisecondsSinceEpoch(raw.toInt());
      if (dt.year == year) count++;
    }
    return count;
  }

  /// IDs of books finished this year, newest-first (by finishedAt).
  /// Podcasts are excluded. Used by the stats-screen detail sheet to load
  /// full item data on demand.
  List<String> get finishedBooksThisYearIds {
    final year = DateTime.now().year;
    final entries = <MapEntry<String, int>>[];
    for (final p in _progressMap.values) {
      if (p['isFinished'] != true) continue;
      final ep = p['episodeId'];
      if (ep is String && ep.isNotEmpty) continue;
      final raw = p['finishedAt'];
      if (raw is! num) continue;
      final ts = raw.toInt();
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      if (dt.year != year) continue;
      final id = p['libraryItemId'] as String?;
      if (id == null) continue;
      if (_yearHiddenIds.contains(id)) continue;
      entries.add(MapEntry(id, ts));
    }
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => e.key).toList();
  }

  /// Book ids the user hid from the local "finished this year" list.
  Set<String> get yearHiddenIds => _yearHiddenIds;

  int get finishedEpisodesThisYearCount {
    final year = DateTime.now().year;
    var count = 0;
    for (final p in _progressMap.values) {
      if (p['isFinished'] != true) continue;
      final ep = p['episodeId'];
      if (ep is! String || ep.isEmpty) continue;
      final raw = p['finishedAt'];
      if (raw is! num) continue;
      final dt = DateTime.fromMillisecondsSinceEpoch(raw.toInt());
      if (dt.year == year) count++;
    }
    return count;
  }

  Map<String, String> get mediaHeaders => _api?.mediaHeaders ?? {};

  Map<String, dynamic>? getSeriesBooksCache(String seriesId) =>
      _seriesBooksCache[seriesId];

  void setSeriesBooksCache(String seriesId, List<dynamic> books, int total) {
    _seriesBooksCache[seriesId] = {'books': books, 'total': total};
  }

  Map<String, dynamic>? getSubSeriesCache(String seriesId) =>
      _subSeriesCache[seriesId];

  void setSubSeriesCache(
    String seriesId,
    List<Map<String, dynamic>> subSeries,
    Set<String> assignedIds,
  ) {
    _subSeriesCache[seriesId] = {
      'subSeries': subSeries,
      'assignedIds': assignedIds,
    };
  }

  Map<String, dynamic>? getSeriesTabCache(String key) => _seriesTabCache[key];

  void setSeriesTabCache(
    String key,
    List<Map<String, dynamic>> items,
    int total,
  ) {
    _seriesTabCache[key] = {'items': items, 'total': total};
  }

  // Monotonic: only ever advances. A slow/stale personalized load that carries
  // a pre-change snapshot must not write an older timestamp over a newer one, or
  // it would mask a server change (e.g. an ebook file just added) from widgets
  // watching the tick.
  /// Chapters/tracks/duration/ebook summary used to skip full item reads when
  /// a list updatedAt changes but the book's media shape did not.
  Map<String, dynamic>? _summaryOfItem(Map<String, dynamic>? item) {
    final media = item?['media'];
    if (media is! Map) return null;
    final chapters = media['chapters'];
    final audioFiles = media['audioFiles'];
    final numChapters =
        (media['numChapters'] as num?)?.toInt() ??
        (chapters is List ? chapters.length : null);
    final numTracks =
        (media['numTracks'] as num?)?.toInt() ??
        (media['numAudioFiles'] as num?)?.toInt() ??
        (audioFiles is List ? audioFiles.length : null);
    final duration = (media['duration'] as num?)?.toDouble();
    String? ebookFormat = (media['ebookFormat'] as String?)?.trim();
    if (ebookFormat == null || ebookFormat.isEmpty) {
      final ef = media['ebookFile'];
      if (ef is Map) {
        final fmt = ef['ebookFormat'];
        if (fmt is String && fmt.isNotEmpty) {
          ebookFormat = fmt;
        } else {
          final meta = ef['metadata'];
          final ext = meta is Map ? meta['ext'] : null;
          if (ext is String && ext.isNotEmpty) {
            ebookFormat = ext.startsWith('.') ? ext.substring(1) : ext;
          }
        }
      }
    }
    final out = <String, dynamic>{};
    if (numChapters != null) out['chapters'] = numChapters;
    if (numTracks != null) out['tracks'] = numTracks;
    if (duration != null && duration > 0) out['duration'] = duration;
    if (ebookFormat != null && ebookFormat.isNotEmpty) {
      out['ebook'] = ebookFormat;
    }
    return out.isEmpty ? null : out;
  }

  bool _summaryMatches(
    Map<String, dynamic>? listSummary,
    Map<String, dynamic>? oldSummary,
  ) {
    if (listSummary == null || oldSummary == null) return false;
    var compared = false;
    for (final key in const ['chapters', 'tracks']) {
      final a = listSummary[key];
      final b = oldSummary[key];
      if (a is num && b is num) {
        compared = true;
        if (a.toInt() != b.toInt()) return false;
      }
    }
    final listDuration = listSummary['duration'];
    final oldDuration = oldSummary['duration'];
    if (listDuration is num && oldDuration is num) {
      compared = true;
      if ((listDuration - oldDuration).abs() > 0.5) return false;
    }
    final listEbook = listSummary['ebook'];
    final oldEbook = oldSummary['ebook'];
    if (listEbook is String && oldEbook is String) {
      compared = true;
      if (listEbook != oldEbook) return false;
    }
    return compared;
  }

  void registerUpdatedAt(
    String id,
    int ts, {
    bool invalidateCaches = true,
    bool notify = true,
    Map<String, dynamic>? item,
  }) {
    final summary = _summaryOfItem(item);
    if (summary != null) _itemListSummaries[id] = summary;
    final cur = _itemUpdatedAt[id];
    if (cur == null || ts > cur) {
      final advanced = cur != null && ts > cur;
      _itemUpdatedAt[id] = ts;
      // The home screen widget shows the playing book's cover.
      if (cur != null && AudioPlayerService().currentItemId == id) {
        HomeWidgetService().republishToWatch();
      }
      if (advanced && invalidateCaches) {
        _handleItemRevisionAdvanced(id);
      }
      // The batch callers (personalized / recent / library loads) only notify
      // when "something changed", so a cold-start ts registration can land with
      // NO rebuild - the absorbing card keeps painting the stale server-nots
      // (no ts) URL, which many servers answer with a default/blank cover.
      // Notify here so any watcher picks up the ts flip and re-resolves.
      if (notify) notifyListeners();
    }
    if (DownloadService().isDownloaded(id)) {
      unawaited(_refreshSavedCover(id, ts));
    }
  }

  /// A newer updatedAt arrived from a list / pull-to-refresh / background
  /// catch-up (not only the socket). Keep the per-item caches until a single
  /// fresh item fetch can compare the file list; let the player refresh its
  /// live chapter list, and re-check a finished book whose media grew.
  void _handleItemRevisionAdvanced(String id) {
    final finished =
        _locallyFinishedItems.contains(id) ||
        _progressMap[id]?['isFinished'] == true ||
        ((_localProgressOverrides[id] ?? 0) >= 0.999);
    final oldItem = finished ? JsonFileCache.readMap('library_item|$id') : null;
    final oldChapters = finished ? ChapterCache.read(id) : null;
    unawaited(
      _reconcileItemRevisionCaches(id, listSummary: _itemListSummaries[id]),
    );
    unawaited(AudioPlayerService().refreshChaptersFromServerIfCurrent(id));
    if (finished &&
        (oldItem != null ||
            SerialTrackingService.instance.infoFor(id) != null)) {
      unawaited(
        (this as LibraryProvider)._reevaluateFinishedAfterItemUpdate(
          id,
          oldItem,
          oldChapters,
        ),
      );
    } else if (!finished) {
      (this as LibraryProvider)._scheduleSerialStructureCheck(id);
    }
  }

  /// Fetch the fresh item once per revision and only then decide whether the
  /// cached playback session is still valid. Concurrent callers share the
  /// in-flight `getLibraryItem` future, and successful fetches already
  /// overwrite the item/chapter/manifest caches in `_fetchLibraryItem`; the
  /// session cache is reconciled by comparing the old track file identities
  /// against the new audio file list.
  Future<void> _reconcileItemRevisionCaches(
    String id, {
    Map<String, dynamic>? listSummary,
  }) async {
    final api = _api;
    if (api == null) return;
    final expectedUpdatedAt = _itemUpdatedAt[id];
    final key = '$id|${expectedUpdatedAt ?? 0}';
    if (!_revisionReconcileInFlight.add(key)) return;
    final authKey = _lastAuthKey;
    try {
      var item = recentItemForRevision(id);
      if (item == null) {
        final cached = await JsonFileCache.readMap('library_item|$id');
        if (cached == null) {
          final session = await SessionCache.load(itemId: id);
          if (session == null) return;
        } else if (listSummary != null &&
            _summaryMatches(listSummary, _summaryOfItem(cached))) {
          debugPrint(
            '[CacheTrace] revision reconcile $id: summary unchanged - '
            'skipping item fetch',
          );
          return;
        }
        if (_lastAuthKey != authKey) return;
        item = await api.getLibraryItem(id, expanded: false);
      }
      if (_lastAuthKey != authKey) return;
      if (item == null) {
        debugPrint(
          '[CacheTrace] revision reconcile $id: item fetch failed - '
          'keeping caches',
        );
        return;
      }
      final fetchedAt = (item['updatedAt'] as num?)?.toInt();
      final latestExpected = _itemUpdatedAt[id] ?? expectedUpdatedAt;
      if (latestExpected != null &&
          fetchedAt != null &&
          fetchedAt < latestExpected) {
        debugPrint(
          '[CacheTrace] revision reconcile $id: stale item '
          '($fetchedAt < $latestExpected) - keeping caches',
        );
        return;
      }
      ProgressSyncService().updateServerDurationFromItem(id, item);
      await SessionCache.reconcileWithItem(id, item);
      final finished =
          _locallyFinishedItems.contains(id) ||
          _progressMap[id]?['isFinished'] == true ||
          ((_localProgressOverrides[id] ?? 0) >= 0.999);
      final serial = SerialTrackingService.instance;
      final eligible =
          serial.isFollowed(id) ||
          (this as LibraryProvider)._absorbingBookIds.contains(id);
      if (!finished && eligible) {
        // The serial structure check has its own queue/cooldown and can yield
        // to playback or time out while this shared fetch is still running.
        // Always feed the fresh payload into tracking here so an appended
        // chapter cannot be missed just because the slow fetch outlived that
        // check's timeout.
        (this as LibraryProvider)._applySerialObservedItem(
          id,
          item,
          source: 'revision',
        );
      }
    } catch (e) {
      debugPrint('[CacheTrace] revision reconcile $id failed: $e');
    } finally {
      _revisionReconcileInFlight.remove(key);
    }
  }

  /// A fetched full item for [id] can serve revision followers such as the
  /// serial check and card refresh instead of starting another multi-MB GET.
  Map<String, dynamic>? recentItemForRevision(String id) {
    return _api?.recentLibraryItemForRevision(id, _itemUpdatedAt[id]);
  }

  /// A downloaded book shows its saved cover in Android Auto, on the watch
  /// and in the playback notification; this keeps that copy current when the
  /// cover changes on the server.
  Future<void> _refreshSavedCover(String id, int ts) async {
    final api = _api;
    if (api == null || AppPlatform.lacksDownloads) return;
    if (!await DownloadService().refreshCoverIfStale(api, id, ts)) return;
    AndroidAutoService.notifyItemUpdated(
      id,
      DateTime.now().millisecondsSinceEpoch,
    );
    AudioPlayerService().refreshArtwork(id);
    HomeWidgetService().republishToWatch();
  }

  /// Per-item "last changed on the server" tick, bumped on every socket
  /// item_updated. Widgets watch this to re-fetch when an item changes (e.g. an
  /// ebook file added to a book) without an app restart.
  int? itemUpdatedAt(String id) => _itemUpdatedAt[id];

  /// Low-level cover-presence setter. Only [registerHasCoverFromItem] calls it,
  /// and it currently only ever passes true - see [coverPresenceFromItem] for
  /// why no payload can assert the negative. The false branch stays so a caller
  /// that one day holds real evidence (a dedicated "no cover" field, a 404 the
  /// client is willing to cache) has somewhere to go.
  bool registerHasCover(String id, bool hasCover, {bool notify = true}) {
    // Set.add/remove report whether the set actually changed, so this notifies
    // only on a real transition. Registering is done in loops over whole pages
    // of library items, where an unconditional notify would rebuild the grid
    // once per row.
    final changed = hasCover
        ? _itemsWithoutCover.remove(id)
        : _itemsWithoutCover.add(id);
    if (changed && notify) notifyListeners();
    return changed;
  }

  /// [registerHasCover] fed straight from a library-item payload. Asserts
  /// nothing for partial payloads - see [coverPresenceFromItem].
  bool registerHasCoverFromItem(
    String? id,
    Map<String, dynamic>? item, {
    bool notify = true,
  }) {
    if (id == null) return false;
    final hasCover = coverPresenceFromItem(item);
    if (hasCover == null) return false;
    return registerHasCover(id, hasCover, notify: notify);
  }

  bool _isLikelyNetworkError(Object error) {
    return error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is HttpException;
  }

  static final _leadingNumber = RegExp(r'^[\d.]+');

  static double? _parseSequence(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final match = _leadingNumber.firstMatch(raw.trim());
    if (match == null) return null;
    return double.tryParse(match.group(0)!);
  }

  static (String?, double?) _extractSeries(Map<String, dynamic> item) {
    final media = item['media'] as Map<String, dynamic>? ?? {};
    final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
    final seriesRaw = metadata['series'];
    if (seriesRaw is List) {
      for (final s in seriesRaw) {
        if (s is Map<String, dynamic>) {
          final id = s['id'] as String?;
          final seq = _parseSequence((s['sequence'] ?? '').toString());
          if (id != null && seq != null) return (id, seq);
        }
      }
    } else if (seriesRaw is Map<String, dynamic>) {
      final id = seriesRaw['id'] as String?;
      final seq = _parseSequence((seriesRaw['sequence'] ?? '').toString());
      if (id != null && seq != null) return (id, seq);
    }
    return (null, null);
  }

  /// Every series [item] is in, numbered or not.
  static Set<String> _seriesIdsOf(Map<String, dynamic> item) {
    final media = item['media'];
    final metadata = media is Map ? media['metadata'] : null;
    final raw = metadata is Map ? metadata['series'] : null;
    return {
      for (final s in raw is List ? raw : [raw])
        if (s is Map && s['id'] is String) s['id'] as String,
    };
  }

  Map<String, dynamic>? _itemDataWithSeries(String itemId) {
    final cached = _absorbingItemCache[itemId];
    if (cached != null) {
      final (sid, _) = _extractSeries(cached);
      if (sid != null) return cached;
    }
    final dl = DownloadService().getInfo(itemId);
    if (dl.sessionData == null) return cached;
    try {
      final session = jsonDecode(dl.sessionData!) as Map<String, dynamic>;
      final libItem = session['libraryItem'] as Map<String, dynamic>?;
      if (libItem != null) {
        final (sid, _) = _extractSeries(libItem);
        if (sid != null) return libItem;
      }
    } catch (_) {}
    return cached;
  }

  void _showRollingToast(String message, {IconData? icon}) {
    showNavigatorOverlayToast(
      rootNavigatorKey.currentState,
      message,
      icon: icon,
    );
  }

  /// Look up [AppLocalizations] via the root navigator. Returns null if no
  /// context is mounted (e.g. very early startup); callers should provide
  /// English fallbacks.
  AppLocalizations? _l() {
    final ctx = rootNavigatorKey.currentContext;
    return ctx != null ? AppLocalizations.of(ctx) : null;
  }

  String? getCoverUrl(String? itemId, {int width = 400, int? updatedAt}) {
    if (itemId == null) return null;

    final isCompositeKey = itemId.length > 36;
    final apiItemId = isCompositeKey ? itemId.substring(0, 36) : itemId;

    final online = _api != null && !isOffline;

    // A local metadata override cover wins over the server cover so the
    // chosen art shows everywhere (grid, absorbing card), not just the
    // book sheet. Asked first: a book with no cover of its own is the one
    // most likely to have been given one here.
    final overrides = MetadataOverrideService();
    final overrideCover = online
        ? overrides.coverUrlFor(itemId)
        : overrides.coverFileFor(itemId);
    if (overrideCover != null) return overrideCover;

    if (_itemsWithoutCover.contains(apiItemId)) return null;

    final dl = DownloadService().getInfo(itemId);
    if (online) {
      final ts = updatedAt ?? _itemUpdatedAt[apiItemId];
      return _api!.getCoverUrl(apiItemId, width: width, updatedAt: ts);
    }

    final local =
        _usableLocalCover(dl.localCoverPath) ??
        DownloadService().syncLocalCoverProbe(apiItemId);
    if (local != null) return local;
    final keptCover = _usableLocalCover(
      DownloadService().keptEbook(itemId)?.localCoverPath,
    );
    if (keptCover != null) return keptCover;

    if (dl.status == DownloadStatus.none) {
      final match = DownloadService().downloadedItems
          .where(
            (d) =>
                d.itemId.startsWith('$itemId-') &&
                (_usableLocalCover(d.localCoverPath) != null ||
                    DownloadService().syncLocalCoverProbe(d.itemId) != null),
          )
          .firstOrNull;
      if (match != null) {
        final cover =
            _usableLocalCover(match.localCoverPath) ??
            DownloadService().syncLocalCoverProbe(match.itemId);
        if (cover != null) return cover;
      }
    }

    if (_api != null) return _api!.getCoverUrl(apiItemId, width: width);
    return dl.coverUrl;
  }

  /// Only a local cover file that actually exists and carries bytes wins the
  /// offline fallback. A missing or zero-length path (interrupted cover cache
  /// write) would otherwise blank the cover instead of falling through to the
  /// server, and brick it until the download is deleted.
  String? _usableLocalCover(String? path) {
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    if (file.lengthSync() == 0) return null;
    return path;
  }
}

/// Cover presence asserted by a library-item payload, or null when the payload
/// says nothing about it.
///
/// Returns true or null and NEVER false, because a library payload can prove a
/// cover exists but cannot prove one doesn't:
///
///  * `coverPath == null` is the NORMAL state of a book the server just added -
///    the cover file is generated a moment later. Reading that as "coverless"
///    pinned the id into `_itemsWithoutCover`, and since a pin is only ever
///    cleared by a later payload that *does* carry a path, a book whose
///    `item_updated` landed while the app was locked stayed wrong until a manual
///    refresh. Newly added books on the home shelves and the library grid showed
///    a text placeholder for exactly that reason.
///  * No `media` map at all means a PARTIAL payload (a progress-only socket
///    event, a series entity, a lite shelf entry).
///  * ABS's minified item projection drops the key entirely.
///
/// Dropping the pin costs nothing for genuinely coverless books: the cover
/// request 404s and `StableCachedNetworkImage`'s errorWidget renders the same
/// title placeholder, with the failure cached instead of refetched per rebuild.
/// The pin only ever traded a transient wrong answer for that.
bool? coverPresenceFromItem(Map<String, dynamic>? item) {
  final media = item?['media'];
  if (media is! Map<String, dynamic>) return null;
  final coverPath = media['coverPath'];
  if (coverPath is! String || coverPath.isEmpty) return null;
  return true;
}
