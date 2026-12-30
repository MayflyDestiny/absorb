import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:http/http.dart' as http;
import 'api_service.dart';
import 'download_service.dart';
import 'local_session_service.dart';
import 'playback_quiet_gate.dart';
import 'scoped_prefs.dart';
import 'serial_tracking_service.dart';
import 'sync_logic.dart';

/// Merge the server's progress rows into the stored `server_positions` map
/// off the UI isolate. Returns the encoded map when it changed, or null when
/// nothing moved. Kept top-level so [compute] can send it to a worker.
String? _mergeSeenServerPositions(Map<String, dynamic> message) {
  final current = message['current'] as String?;
  final entries = (message['entries'] as List?) ?? const [];
  Map<String, dynamic> seen;
  if (current == null || current.isEmpty) {
    seen = <String, dynamic>{};
  } else {
    try {
      final decoded = jsonDecode(current);
      seen = decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded as Map);
    } catch (_) {
      seen = <String, dynamic>{};
    }
  }
  var changed = false;
  for (final raw in entries) {
    if (raw is! Map) continue;
    final mp = raw;
    final itemId = mp['libraryItemId'] as String?;
    if (itemId == null) continue;
    final episodeId = mp['episodeId'] as String?;
    final key = episodeId != null ? '$itemId-$episodeId' : itemId;
    if (mp['isFinished'] == true) {
      if (seen.remove(key) != null) changed = true;
      continue;
    }
    // A percent with a currentTime of 0 is no place at all.
    if (mp['positionUnknown'] == true) continue;
    final time = (mp['currentTime'] as num?)?.toDouble() ?? 0;
    final update = (mp['lastUpdate'] as num?)?.toInt() ?? 0;
    if (time <= 0 || update <= 0) continue;
    final old = seen[key];
    final oldUpdate = (old is Map ? (old['u'] as num?)?.toInt() : null) ?? 0;
    if (oldUpdate > update) continue;
    if (oldUpdate == update &&
        (old is Map ? (old['t'] as num?)?.toDouble() : null) == time) {
      continue;
    }
    seen[key] = {
      't': time,
      'd': (mp['duration'] as num?)?.toDouble() ?? 0,
      'u': update,
    };
    changed = true;
  }
  return changed ? jsonEncode(seen) : null;
}

/// Manages local progress storage and server sync.
/// Progress is ALWAYS saved locally first, then synced to server when online.
/// All progress data is scoped to the active user account via ScopedPrefs.
class ProgressSyncService {
  static final ProgressSyncService _instance = ProgressSyncService._();
  factory ProgressSyncService() => _instance;
  ProgressSyncService._();

  /// The player owns a live session or is opening one. Opening a presence
  /// session here would close the session the audio/tokenless source uses.
  static bool Function()? presenceSessionBlocked;

  StreamSubscription? _connectivitySub;
  bool _isOnline = true;
  bool _isFlushing = false;
  bool _flushAgain = false;
  Completer<void>? _flushCompleter;
  bool _isFlushingOfflineListening = false;
  bool _localSessionsUnsupported = false;
  int _consecutiveFailures = 0;
  static const _maxConsecutiveFailures = 10;

  /// The `/play` client of an in-flight offline-listening flush, so a
  /// playback start can abort that multi-MB body instead of sharing the pipe
  /// with the first audio bytes. The ledger is only consumed after a
  /// successful sync+close, so an abort keeps every second for the next pass.
  http.Client? _flushSessionClient;
  bool _flushAborted = false;

  /// A flush opens a playback session whose `/play` body runs to several MB on
  /// a server that doesn't compress its API JSON - a handful of seconds of
  /// listening is not worth that. Hold the ledger until it holds this much, or
  /// until its oldest entry has waited [_offlineFlushMaxAge] (so listeners who
  /// only ever hear a few seconds still reach the server).
  static const _offlineFlushMinSeconds = 60;
  static const _offlineFlushMaxAge = Duration(minutes: 30);

  /// Initialize — start listening for connectivity changes.
  Future<void> init() async {
    final result = await Connectivity().checkConnectivity();
    _isOnline = !result.contains(ConnectivityResult.none);

    _connectivitySub = Connectivity().onConnectivityChanged.listen((result) {
      final wasOffline = !_isOnline;
      _isOnline = !result.contains(ConnectivityResult.none);
      if (_isOnline && wasOffline) {
        _consecutiveFailures = 0; // reset backoff on connectivity change
        flushPendingSync();
      }
    });
  }

  bool get isOnline => _isOnline;

  /// Save progress locally and mark it as a pending change to sync.
  Future<void> saveLocal({
    required String itemId,
    required double currentTime,
    required double duration,
    required double speed,
    bool? isFinished,
  }) async {
    final existing = await getLocal(itemId);
    // Preserve existing isFinished flag if not explicitly provided
    isFinished ??= existing?['isFinished'] as bool? ?? false;
    // Tripwire for the progress-loss family: a save that moves an item
    // backward by minutes is almost always a bug upstream, not listening.
    final previous = (existing?['currentTime'] as num?)?.toDouble();
    if (previous != null && previous - currentTime > 300) {
      debugPrint(
        '[ProgressDiag] $itemId local save drops '
        '${previous.toStringAsFixed(1)}s -> ${currentTime.toStringAsFixed(1)}s',
      );
    }
    final data = {
      'itemId': itemId,
      'currentTime': currentTime,
      'duration': duration,
      'speed': speed,
      'isFinished': isFinished,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
    await ScopedPrefs.setString('progress_$itemId', jsonEncode(data));
    SerialTrackingService.instance.markProgress(itemId, currentTime, duration);
    if (_staysOnPhone(itemId)) return;

    final pendingList = await ScopedPrefs.getStringList('pending_syncs');
    if (!pendingList.contains(itemId)) {
      pendingList.add(itemId);
      await ScopedPrefs.setStringList('pending_syncs', pendingList);
    }
  }

  /// Keep a finish the server could not be told about (a work firewall, say)
  /// so the next flush delivers it.
  Future<void> saveFinishedOffline(String itemId, double duration) async {
    final existing = await getLocal(itemId);
    debugPrint('[Sync] Finished $itemId offline - queued for the next sync');
    await saveLocal(
      itemId: itemId,
      currentTime: duration,
      duration: duration,
      speed: (existing?['speed'] as num?)?.toDouble() ?? 1.0,
      isFinished: true,
    );
  }

  /// Cache server-known progress locally without marking it as a pending sync.
  /// Skips items with a pending sync so unsynced local writes (e.g. a finished
  /// state saved while offline) are not clobbered by a stale server snapshot.
  /// Returns true if the cache was written, false if it was refused.
  ///
  /// [overridePending] is for the flush itself: it has just compared the
  /// pending entry against a fresh server read and decided the server wins,
  /// so the guard would only be refusing the very entry being resolved.
  ///
  /// [serverUpdate] is the server entry's own lastUpdate: an entry no newer
  /// than this device's last save is refused, since a server list can be
  /// read from a cache taken before that save went up.
  Future<bool> cacheServerProgress({
    required String itemId,
    required double currentTime,
    required double duration,
    bool isFinished = false,
    bool overridePending = false,
    int? serverUpdate,
  }) async {
    final pendingList = await ScopedPrefs.getStringList('pending_syncs');
    if (!overridePending && pendingList.contains(itemId)) {
      debugPrint('[Sync] Skipping server cache for $itemId - pending local sync would be clobbered (isFinished=$isFinished)');
      return false;
    }
    if (serverUpdate != null) {
      final savedAt = await getSavedTimestamp(itemId);
      if (savedAt > 0 && serverUpdate <= savedAt) {
        debugPrint('[Sync] Skipping server cache for $itemId - '
            '${currentTime.toStringAsFixed(1)}s ($serverUpdate) is older than the save here ($savedAt)');
        return false;
      }
    }
    final data = {
      'itemId': itemId,
      'currentTime': currentTime,
      'duration': duration,
      'speed': 1.0,
      'isFinished': isFinished,
      'timestamp': 0,
    };
    await ScopedPrefs.setString('progress_$itemId', jsonEncode(data));
    return true;
  }

  /// Cache the server's progress rows for [entries] in one pass: one read of
  /// `pending_syncs`, one batch read of the stored progress records, and only
  /// the rows that actually changed are written back. Used by the foreground
  /// refresh loop so a large library doesn't issue hundreds of read/write
  /// sequences on the UI isolate.
  Future<void> cacheServerProgressBatch(
    Iterable<({
      String itemId,
      double currentTime,
      double duration,
      int? serverUpdate,
    })> entries,
  ) async {
    final list = entries.toList();
    if (list.isEmpty) return;
    final pending = (await ScopedPrefs.getStringList('pending_syncs')).toSet();
    final keys = <String>[];
    final candidates = <({
      String itemId,
      double currentTime,
      double duration,
      int? serverUpdate,
    })>[];
    for (final e in list) {
      if (pending.contains(e.itemId)) continue;
      candidates.add(e);
      keys.add('progress_${e.itemId}');
    }
    if (candidates.isEmpty) return;
    final existing = await ScopedPrefs.getStrings(keys);
    final writes = <String, String>{};
    var skippedOlder = 0;
    for (final e in candidates) {
      final raw = existing['progress_${e.itemId}'];
      Map<String, dynamic>? old;
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) old = decoded;
        } catch (_) {}
      }
      final serverUpdate = e.serverUpdate;
      if (serverUpdate != null) {
        final savedAt = (old?['timestamp'] as num?)?.toInt() ?? 0;
        if (savedAt > 0 && serverUpdate <= savedAt) {
          skippedOlder++;
          continue;
        }
      }
      // Already holds this exact server snapshot (timestamp 0 is how a
      // server-cached row is marked): don't rewrite it on every refresh.
      if (old != null &&
          old['currentTime'] == e.currentTime &&
          old['duration'] == e.duration &&
          old['isFinished'] == false &&
          old['speed'] == 1.0 &&
          old['timestamp'] == 0) {
        continue;
      }
      final data = {
        'itemId': e.itemId,
        'currentTime': e.currentTime,
        'duration': e.duration,
        'speed': 1.0,
        'isFinished': false,
        'timestamp': 0,
      };
      writes['progress_${e.itemId}'] = jsonEncode(data);
    }
    if (writes.isNotEmpty) await ScopedPrefs.setStrings(writes);
    if (skippedOlder > 0 || writes.isNotEmpty) {
      debugPrint('[Sync] Cached server progress: ${writes.length} written, '
          '$skippedOlder older than local, ${list.length} total');
    }
  }

  /// Get locally saved progress for an item.
  Future<Map<String, dynamic>?> getLocal(String itemId) async {
    final json = await ScopedPrefs.getString('progress_$itemId');
    if (json == null) return null;
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Get the saved currentTime for an item (for resuming).
  Future<double> getSavedPosition(String itemId) async {
    final data = await getLocal(itemId);
    return (data?['currentTime'] as num?)?.toDouble() ?? 0;
  }

  /// Get the saved timestamp (milliseconds since epoch) for an item.
  Future<int> getSavedTimestamp(String itemId) async {
    final data = await getLocal(itemId);
    return (data?['timestamp'] as num?)?.toInt() ?? 0;
  }

  /// Whether the given item has unsynced local progress. Callers can use this
  /// to avoid clobbering offline-listening progress with a stale server snapshot.
  Future<bool> hasPendingSync(String itemId) async {
    final pendingList = await ScopedPrefs.getStringList('pending_syncs');
    return pendingList.contains(itemId);
  }

  /// Delete locally saved progress for an item.
  Future<void> deleteLocal(String itemId) async {
    await ScopedPrefs.remove('progress_$itemId');
    final pendingList = await ScopedPrefs.getStringList('pending_syncs');
    pendingList.remove(itemId);
    await ScopedPrefs.setStringList('pending_syncs', pendingList);
    await (_seenWrites = _seenWrites.then((_) async {
      final seen = await _seenPositions();
      if (seen.remove(itemId) != null) {
        await ScopedPrefs.setString(_seenKey, jsonEncode(seen));
      }
    }).catchError((Object e) => debugPrint('[Sync] Seen server position for $itemId not removed: $e')));
    await clearUnknownStart(itemId);
  }

  static const _seenKey = 'server_positions';

  Future<Map<String, dynamic>> _seenPositions() async {
    final json = await ScopedPrefs.getString(_seenKey);
    if (json == null) return {};
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[Sync] Seen server positions unreadable, starting over: $e');
      return {};
    }
  }

  /// Keep the positions the server reports, with the server's own time, so a
  /// start with no server to ask (offline, or after a restart) still knows
  /// where a book was left on another device. Kept apart from this device's
  /// own saves: nothing here is ever pushed. Written once, and only when
  /// something changed.
  Future<void> rememberServerProgress(Iterable<Map<String, dynamic>> entries) =>
      _seenWrites = _seenWrites
          .then((_) => _rememberServerProgress(entries.toList()))
          .catchError((Object e) => debugPrint('[Sync] Seen server positions not saved: $e'));

  // One read-modify-write of the stored map at a time.
  Future<void> _seenWrites = Future.value();

  Future<void> _rememberServerProgress(List<Map<String, dynamic>> entries) async {
    if (entries.isEmpty) return;
    final current = await ScopedPrefs.getString(_seenKey);
    // A full progress list can be hundreds of books: parsing, merging and
    // re-encoding it on the UI isolate is exactly the work that stalled the
    // first scroll after unlocking. Keep small deltas inline; send the whole
    // list to a worker isolate.
    final message = <String, dynamic>{
      'current': current,
      'entries': entries,
    };
    final updated = entries.length >= 24
        ? await compute(_mergeSeenServerPositions, message)
        : _mergeSeenServerPositions(message);
    if (updated != null) await ScopedPrefs.setString(_seenKey, updated);
  }

  /// The last position the server reported for an item:
  /// `{t: seconds, d: duration, u: server lastUpdate}`.
  Future<Map<String, dynamic>?> getServerSeen(String itemId) async =>
      (await _seenPositions())[itemId] as Map<String, dynamic>?;

  /// Where to start when the server can't be asked: this device's own save
  /// or the last position the server reported, decided the way a start that
  /// does reach the server decides.
  Future<double> bestKnownPosition(String itemId) async {
    final local = await getLocal(itemId);
    final localTime = (local?['currentTime'] as num?)?.toDouble() ?? 0;
    final seen = await getServerSeen(itemId);
    if (seen == null) return localTime;
    return SyncLogic.resumeSpot(
      localTime: localTime,
      localTimestamp: (local?['timestamp'] as num?)?.toInt() ?? 0,
      serverTime: (seen['t'] as num?)?.toDouble() ?? 0,
      serverTimestamp: (seen['u'] as num?)?.toInt() ?? 0,
      hasPendingSync: await hasPendingSync(itemId),
      downloaded: true,
    );
  }

  static const _unknownStartsKey = 'unknown_position_starts';

  /// A book started with no server to ask and no position known for it, so
  /// it began at the start. The server may hold a place this device never
  /// saw; until that is checked, nothing from here is pushed over it.
  Future<void> markUnknownStart(String itemId) async {
    final list = await ScopedPrefs.getStringList(_unknownStartsKey);
    if (list.contains(itemId)) return;
    debugPrint('[Sync] $itemId started with no known position - '
        'a further position on the server will not be pushed over');
    await ScopedPrefs.setStringList(_unknownStartsKey, [...list, itemId]);
  }

  Future<void> clearUnknownStart(String itemId) async {
    final list = await ScopedPrefs.getStringList(_unknownStartsKey);
    if (!list.remove(itemId)) return;
    await ScopedPrefs.setStringList(_unknownStartsKey, list);
  }

  Future<bool> isUnknownStart(String itemId) async =>
      (await ScopedPrefs.getStringList(_unknownStartsKey)).contains(itemId);

  /// For a book started with no known position: the server's progress row
  /// when it holds a place further along than [localTime], which must not
  /// be pushed over. A row at or behind it settles the question for good.
  Future<Map<String, dynamic>?> serverAheadOfUnknownStart(
      ApiService api, String itemId, double localTime) async {
    if (!await isUnknownStart(itemId)) return null;
    final row = await api.getItemProgress(itemId);
    if (row == null) return null;
    final serverTime = (row['currentTime'] as num?)?.toDouble() ?? 0;
    if (row['isFinished'] == true || serverTime > localTime + 1.0) return row;
    await clearUnknownStart(itemId);
    return null;
  }

  /// The duration sent with a progress write becomes the divisor for the
  /// server's percentage, so a bad local duration corrupts the displayed
  /// percent forever even while currentTime stays right (abs issue #5468).
  /// Prefer the item's own server-side duration whenever it can be fetched.
  final Map<String, double> _serverDurationCache = {};

  /// Record a duration already known from the playback session/item at start
  /// time, so a later progress sync doesn't fetch the whole item just to learn
  /// it.
  void rememberServerDuration(String itemId, double duration) {
    if (duration > 0) _serverDurationCache[itemId] = duration;
  }

  /// The freshest item duration cached for [itemId], or null if unknown.
  double? knownServerDuration(String itemId) => _serverDurationCache[itemId];

  /// Keep the cached duration in step with a fresh library item. The live
  /// player can still hold the pre-update timeline after an appended file, so
  /// without this a later pause flush PATCHes the old duration and leaves a
  /// stale progress fraction even though currentTime is right.
  void updateServerDurationFromItem(String itemId, Map<String, dynamic> item) {
    if (itemId.isEmpty) return;
    final media = item['media'];
    if (media is! Map) return;
    var duration = (media['duration'] as num?)?.toDouble() ?? 0;
    if (duration <= 0) {
      final files = media['audioFiles'];
      if (files is List) {
        for (final f in files) {
          if (f is Map) duration += (f['duration'] as num?)?.toDouble() ?? 0;
        }
      }
    }
    if (duration <= 0) return;
    final previous = _serverDurationCache[itemId];
    _serverDurationCache[itemId] = duration;
    if (previous != null && (previous - duration).abs() > 1) {
      debugPrint('[Sync] $itemId: progress duration updated '
          '${previous.toStringAsFixed(0)}s -> ${duration.toStringAsFixed(0)}s');
    }
  }

  Future<double> serverTrustedDuration(
      ApiService api, String itemId, double localDuration) async {
    final cached = _serverDurationCache[itemId];
    if (cached != null) return cached;
    final isCompound = itemId.length > 36;
    final apiItemId = isCompound ? itemId.substring(0, 36) : itemId;
    final episodeId = isCompound ? itemId.substring(37) : null;
    try {
      // Disk copy only: a progress sync must never download a multi-MB item
      // just to learn its duration. The playback start seeds the memory cache;
      // this is the next-best source when it didn't (e.g. an external start).
      final item = await api.getCachedLibraryItem(apiItemId);
      final media = item?['media'] as Map<String, dynamic>?;
      double serverDur = 0;
      if (episodeId != null) {
        for (final e in (media?['episodes'] as List<dynamic>? ?? const [])) {
          if (e is Map<String, dynamic> && e['id'] == episodeId) {
            serverDur = (e['duration'] as num?)?.toDouble() ?? 0;
            break;
          }
        }
      } else {
        serverDur = (media?['duration'] as num?)?.toDouble() ?? 0;
      }
      if (serverDur > 0) {
        if ((serverDur - localDuration).abs() > 1) {
          debugPrint('[Sync] $itemId: using server duration '
              '${serverDur.toStringAsFixed(0)}s over local '
              '${localDuration.toStringAsFixed(0)}s');
        }
        _serverDurationCache[itemId] = serverDur;
        return serverDur;
      }
    } catch (_) {}
    debugPrint(
      '[Sync] $itemId: no cached server duration - using local '
      '${localDuration.toStringAsFixed(0)}s',
    );
    return localDuration;
  }

  /// Another account's download keeps its place on this phone only: the
  /// server signed in now can have a different book under the same id.
  bool _staysOnPhone(String itemId) => DownloadService().isFromOtherAccount(itemId);

  /// Sync a single item to the server. Returns true if synced.
  Future<bool> syncToServer({
    required ApiService api,
    required String itemId,
    String? sessionId,
  }) async {
    if (!_isOnline) {
      debugPrint('[Sync] Skipped — offline');
      return false;
    }
    if (_staysOnPhone(itemId)) return true;

    final data = await getLocal(itemId);
    if (data == null) {
      debugPrint('[Sync] Skipped — no local data for $itemId');
      return false;
    }

    final currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
    final duration = (data['duration'] as num?)?.toDouble() ?? 0;
    final isFinished = data['isFinished'] as bool? ?? false;
    debugPrint(
      '[Sync] Syncing progress: currentTime=${currentTime.toStringAsFixed(1)}s, '
      'duration=${duration.toStringAsFixed(1)}s, finished=$isFinished',
    );

    try {
      final ahead = await serverAheadOfUnknownStart(api, itemId, currentTime);
      if (ahead != null) {
        debugPrint('[Sync] Not sending $itemId: it started here with no known position and the server '
            'is further along (${ahead['currentTime']}s) - kept for the next flush to settle');
        return false;
      }
      if (sessionId != null) {
        await api.syncPlaybackSession(
          sessionId,
          currentTime: currentTime,
          duration: duration,
        );
      } else {
        final ok = await api.updateProgress(
          itemId,
          currentTime: currentTime,
          duration: await serverTrustedDuration(api, itemId, duration),
          isFinished: isFinished ? true : null,
        );
        if (!ok) {
          debugPrint('[Sync] Server did not take $itemId - keeping it pending');
          return false;
        }
      }

      final pendingList = await ScopedPrefs.getStringList('pending_syncs');
      pendingList.remove(itemId);
      await ScopedPrefs.setStringList('pending_syncs', pendingList);

      debugPrint('[Sync] Synced $itemId: ${currentTime}s');
      return true;
    } catch (e) {
      debugPrint('[Sync] Failed for $itemId: $e');
      return false;
    }
  }

  /// Flush all pending syncs (call when coming back online).
  /// Compares local vs server timestamps — last-write-wins.
  Future<void> flushPendingSync({ApiService? api, int maxItems = 5}) async {
    if (!_isOnline || api == null) return;

    if (_isFlushing) {
      _flushAgain = true;
      final activeFlush = _flushCompleter;
      if (activeFlush != null) await activeFlush.future;
      return;
    }

    _isFlushing = true;
    final flushCompleter = Completer<void>();
    _flushCompleter = flushCompleter;
    var pendingAtStart = 0;
    var offlineHeld = false;
    try {
      final pendingList = List<String>.from(
          await ScopedPrefs.getStringList('pending_syncs'));

      if (pendingList.isEmpty) {
        // Nothing to listen-sync, but reading and offline listening time
        // still wait on this flush; returning here left them queued and the
        // retry below rescheduling for nothing.
        await _flushOfflineListeningTimeInternal(api: api);
        await _flushPendingEbookProgress(api);
        return;
      }
      pendingAtStart = pendingList.length;

      final batch = pendingList.take(maxItems).toList();
      debugPrint('[Sync] Flushing ${batch.length}/${pendingList.length} pending syncs');

      for (final itemId in batch) {
        final data = await getLocal(itemId);
        if (data == null || _staysOnPhone(itemId)) {
          final updated = await ScopedPrefs.getStringList('pending_syncs');
          updated.remove(itemId);
          await ScopedPrefs.setStringList('pending_syncs', updated);
          continue;
        }

        final localTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
        final localDuration = (data['duration'] as num?)?.toDouble() ?? 0;
        final localTimestamp = (data['timestamp'] as num?)?.toInt() ?? 0;
        if (localTime <= 0) {
          final updated = await ScopedPrefs.getStringList('pending_syncs');
          updated.remove(itemId);
          await ScopedPrefs.setStringList('pending_syncs', updated);
          continue;
        }

        try {
          final serverProgress = await api.getItemProgress(itemId);
          if (serverProgress != null) {
            final serverTimestamp = (serverProgress['lastUpdate'] as num?)?.toInt() ?? 0;
            final serverTime = (serverProgress['currentTime'] as num?)?.toDouble() ?? 0;

            // Check if there's pending offline listening time for this item.
            // If so, the server doesn't have the full picture yet - always
            // push local to avoid overwriting progress with a stale position.
            final hasOfflineListening =
                (await ScopedPrefs.getInt('offline_listening_$itemId') ?? 0) > 0;

            // Started here with nothing to go on: a further place on the
            // server was never seen here, so it is not this device's to undo.
            final keepServer = await isUnknownStart(itemId) &&
                (serverProgress['isFinished'] == true || serverTime > localTime + 1.0);
            if (keepServer ||
                SyncLogic.shouldPullServer(
                  serverTimestamp: serverTimestamp,
                  serverTime: serverTime,
                  localTimestamp: localTimestamp,
                  localTime: localTime,
                  hasOfflineListening: hasOfflineListening,
                )) {
              debugPrint(keepServer
                  ? '[Sync] $itemId started here with no known position - keeping the server\'s $serverTime s over local $localTime s'
                  : '[Sync] Server is newer for $itemId: server=$serverTime s ($serverTimestamp) vs local=$localTime s ($localTimestamp) — pulling');
              // The player may have saved again while the server read was in
              // flight. Then the entry we compared is gone: leave it pending
              // and let the next flush compare the new one, which will push.
              final latest = await getLocal(itemId);
              final latestTimestamp =
                  (latest?['timestamp'] as num?)?.toInt() ?? 0;
              if (latestTimestamp != localTimestamp) {
                debugPrint('[Sync] Local changed during the pull for $itemId - comparing again on the next flush');
                continue;
              }
              // This entry lost to the server, so it is no longer worth
              // protecting: replace it and clear it from pending. Refusing the
              // write here (as the clobber guard used to) and keeping the
              // entry pending retried every 250ms forever - hundreds of
              // server reads a minute, and the other device's newer position
              // never landed.
              await cacheServerProgress(
                itemId: itemId,
                currentTime: serverTime,
                duration: localDuration,
                isFinished: serverProgress['isFinished'] as bool? ?? false,
                overridePending: true,
              );
              final updated = await ScopedPrefs.getStringList('pending_syncs');
              updated.remove(itemId);
              await ScopedPrefs.setStringList('pending_syncs', updated);
              if (_consecutiveFailures > 0) {
                debugPrint('[Sync] Backoff reset (was $_consecutiveFailures)');
                _consecutiveFailures = 0;
              }
              continue;
            }
            debugPrint('[Sync] Local is newer for $itemId: local=$localTime s ($localTimestamp) vs server=$serverTime s ($serverTimestamp) — pushing');
          }

          // Use the direct progress endpoint instead of creating a new
          // playback session.  Creating a session can invalidate the
          // player's active session on the server, causing subsequent
          // in-playback syncs to silently fail.
          final isCompound = itemId.length > 36;
          final apiItemId = isCompound ? itemId.substring(0, 36) : itemId;
          final episodeId = isCompound ? itemId.substring(37) : null;

          final localFinished = data['isFinished'] as bool? ?? false;
          final syncDuration =
              await serverTrustedDuration(api, itemId, localDuration);
          final bool pushed;
          if (episodeId != null) {
            pushed = await api.updateEpisodeProgress(
              apiItemId, episodeId,
              currentTime: localTime,
              duration: syncDuration,
              isFinished: localFinished ? true : null,
            );
          } else {
            pushed = await api.updateProgress(
              apiItemId,
              currentTime: localTime,
              duration: syncDuration,
              isFinished: localFinished ? true : null,
            );
          }
          if (!pushed) {
            // Dropping it as flushed is how a refused push lost a position
            // overnight: the next start resumed from the stale spot.
            debugPrint('[Sync] Push for $itemId did not reach the server - keeping it for the next flush');
            _consecutiveFailures++;
            break;
          }
          debugPrint('[Sync] Flushed $itemId via progress update: ${localTime}s');
          await clearUnknownStart(itemId);
          // Reset backoff on success - a successful response proves
          // the server is reachable, so resume normal sync behaviour.
          if (_consecutiveFailures > 0) {
            debugPrint('[Sync] Backoff reset (was $_consecutiveFailures)');
            _consecutiveFailures = 0;
          }

          final updated = await ScopedPrefs.getStringList('pending_syncs');
          updated.remove(itemId);
          await ScopedPrefs.setStringList('pending_syncs', updated);
        } catch (e) {
          debugPrint('[Sync] Flush failed for $itemId: $e');
          // Stop the batch on any network/TLS error - don't keep hammering
          final msg = e.toString();
          if (msg.contains('SocketException') ||
              msg.contains('connection abort') ||
              msg.contains('HandshakeException') ||
              msg.contains('CERTIFICATE_VERIFY_FAILED') ||
              msg.contains('Connection refused') ||
              msg.contains('Connection reset') ||
              msg.contains('timed out') ||
              msg.contains('TimeoutException') ||
              msg.contains('Network is unreachable')) {
            debugPrint('[Sync] Network/TLS error - stopping flush');
            _consecutiveFailures++;
            break;
          }
        }
      }
      // Also flush offline listening time and queued ebook positions while
      // we have a connection
      if (_consecutiveFailures == 0) {
        offlineHeld = await _flushOfflineListeningTimeInternal(api: api);
        await _flushPendingEbookProgress(api);
      }
    } finally {
      _isFlushing = false;
      if (!flushCompleter.isCompleted) flushCompleter.complete();
      if (identical(_flushCompleter, flushCompleter)) {
        _flushCompleter = null;
      }
    }

    final remaining = await ScopedPrefs.getStringList('pending_syncs');
    final pendingOffline = await ScopedPrefs.getStringList('pending_offline_listening');
    final pendingEbook = await getPendingEbookProgress();
    // A small offline ledger was held back on purpose: nothing else is waiting
    // to be retried, so don't schedule another pass (it would spin, and the
    // next foreground triggers the real attempt anyway).
    final heldOnly = offlineHeld &&
        _consecutiveFailures == 0 &&
        !_flushAgain &&
        remaining.isEmpty &&
        pendingEbook.isEmpty;
    if (!heldOnly &&
        (_flushAgain || remaining.isNotEmpty || pendingOffline.isNotEmpty || pendingEbook.isNotEmpty) &&
        _isOnline) {
      _flushAgain = false;

      // A flush that cleared nothing without a network error is stuck on
      // something the next attempt will hit again (a server error, an entry
      // that keeps losing the comparison). The 250ms fast retry is for
      // finishing a partial batch, not for that - count it as a failure so
      // the backoff below applies instead of hammering the server.
      if (_consecutiveFailures == 0 &&
          pendingAtStart > 0 &&
          remaining.length >= pendingAtStart) {
        _consecutiveFailures++;
        debugPrint('[Sync] Flush made no progress (${remaining.length} still pending) - backing off');
      }
      // Exponential backoff: 5s, 10s, 20s, 40s, ... capped at 5 minutes
      if (_consecutiveFailures >= _maxConsecutiveFailures) {
        debugPrint('[Sync] Too many consecutive failures ($_consecutiveFailures) - waiting for next connectivity change');
        return;
      }
      final clampedDelay = SyncLogic.backoffDelay(_consecutiveFailures);
      debugPrint('[Sync] Scheduling retry in ${clampedDelay.inSeconds}s (failures=$_consecutiveFailures)');

      unawaited(
        Future<void>.delayed(clampedDelay, () {
          return flushPendingSync(api: api, maxItems: maxItems);
        }),
      );
    } else {
      _flushAgain = false;
    }
  }

  // ── Ebook reading progress (durable offline queue) ──

  /// Push an ebook position to the server. A failed PATCH is persisted
  /// (newest position per item) and retried by flushPendingSync when
  /// connectivity returns, so pages read offline survive an app restart.
  Future<void> pushEbookProgress(
    ApiService api,
    String itemId, {
    required String location,
    required double progress,
  }) async {
    final ok = _isOnline &&
        await api.updateEbookProgress(itemId,
            ebookLocation: location, ebookProgress: progress);
    debugPrint('[Sync] ebook spot for $itemId ${ok ? 'saved' : 'not saved'}'
        '${api.lastEbookProgressStatus == null ? '' : ' status=${api.lastEbookProgressStatus}'}'
        ' pct=${(progress * 100).toStringAsFixed(2)} at $location');
    if (ok) {
      await _removePendingEbook(itemId);
      return;
    }
    if (_isOnline && api.lastEbookProgressRefused) {
      debugPrint('[Sync] Not queueing the ebook position for $itemId: the server has no such book or this account cannot open it');
      await DownloadService().saveOtherAccountReadingSpot(itemId, location, progress);
      await _removePendingEbook(itemId);
      return;
    }
    final pending = await getPendingEbookProgress();
    pending[itemId] = {
      'loc': location,
      'prog': progress,
      'ts': DateTime.now().millisecondsSinceEpoch,
    };
    await ScopedPrefs.setString('pending_ebook_progress', jsonEncode(pending));
    debugPrint('[Sync] Queued ebook progress for $itemId (offline or PATCH failed)');
  }

  /// Queued ebook positions whose PATCH hasn't landed yet
  /// (itemId -> {loc, prog, ts}).
  Future<Map<String, Map<String, dynamic>>> getPendingEbookProgress() async {
    final raw = await ScopedPrefs.getString('pending_ebook_progress');
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));
    } catch (_) {
      return {};
    }
  }

  /// Forget a queued position the server has since moved past, so the retry
  /// can't put the older place back.
  Future<void> dropPendingEbookProgress(String itemId) => _removePendingEbook(itemId);

  Future<void> _removePendingEbook(String itemId) async {
    final pending = await getPendingEbookProgress();
    if (pending.remove(itemId) == null) return;
    await ScopedPrefs.setString('pending_ebook_progress', jsonEncode(pending));
  }

  Future<void> _flushPendingEbookProgress(ApiService api) async {
    final pending = await getPendingEbookProgress();
    if (pending.isEmpty) return;
    debugPrint('[Sync] Flushing ${pending.length} pending ebook positions');
    for (final entry in pending.entries) {
      final loc = entry.value['loc'] as String?;
      final prog = (entry.value['prog'] as num?)?.toDouble();
      if (loc == null || prog == null) {
        await _removePendingEbook(entry.key);
        continue;
      }
      final ok = await api.updateEbookProgress(entry.key,
          ebookLocation: loc, ebookProgress: prog);
      if (ok) {
        await _removePendingEbook(entry.key);
        _consecutiveFailures = 0;
      } else if (api.lastEbookProgressRefused) {
        // Another server's download read here, a book since deleted, or one this
        // account lost access to: the server will never take it, and retrying held up the rest.
        debugPrint('[Sync] Dropping the queued ebook position for ${entry.key}: the server has no such book or this account cannot open it');
        await DownloadService().saveOtherAccountReadingSpot(entry.key, loc, prog);
        await _removePendingEbook(entry.key);
      } else {
        // Server unreachable - let the existing backoff schedule the retry.
        _consecutiveFailures++;
        break;
      }
    }
  }

  // ── Offline listening time tracking ──

  /// Add listening time for an item that was played offline.
  Future<void> addOfflineListeningTime(String itemId, int seconds) async {
    if (seconds <= 0) return;
    final key = 'offline_listening_$itemId';
    final existing = await ScopedPrefs.getInt(key) ?? 0;
    await ScopedPrefs.setInt(key, existing + seconds);
    // Stamp when this ledger entry first became pending: the flush uses it to
    // hold small amounts instead of opening a multi-MB `/play` for seconds.
    final sinceKey = 'offline_listening_since_$itemId';
    if ((await ScopedPrefs.getInt(sinceKey) ?? 0) <= 0) {
      await ScopedPrefs.setInt(
        sinceKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    debugPrint('[Sync] Offline listening +${seconds}s for $itemId (total=${existing + seconds}s)');

    // Track which items have pending offline time
    final pending = await ScopedPrefs.getStringList('pending_offline_listening');
    if (!pending.contains(itemId)) {
      pending.add(itemId);
      await ScopedPrefs.setStringList('pending_offline_listening', pending);
    }
  }

  /// Buffer listening time for an item that is streaming with a live server
  /// session. This is a durable safety net only: the live session sync is what
  /// reports the time, and [reduceStreamingPendingTime] clears the buffer once
  /// a sync confirms. Whatever survives a kill is shipped by
  /// [migrateOrphanStreamingTime] on the next launch, so the most that can be
  /// lost is one accrual tick.
  Future<void> addStreamingPendingTime(String itemId, int seconds) async {
    if (seconds <= 0) return;
    final key = 'streaming_pending_$itemId';
    final existing = await ScopedPrefs.getInt(key) ?? 0;
    await ScopedPrefs.setInt(key, existing + seconds);
    final pending = await ScopedPrefs.getStringList('pending_streaming_listening');
    if (!pending.contains(itemId)) {
      pending.add(itemId);
      await ScopedPrefs.setStringList('pending_streaming_listening', pending);
    }
  }

  Future<int> getStreamingPendingTime(String itemId) async =>
      await ScopedPrefs.getInt('streaming_pending_$itemId') ?? 0;

  /// Clear [seconds] from the streaming safety buffer after a sync confirmed
  /// that much listening reached the server. Anything accrued during the
  /// in-flight sync is left for the next round.
  Future<void> reduceStreamingPendingTime(String itemId, int seconds) async {
    if (seconds <= 0) return;
    final key = 'streaming_pending_$itemId';
    final cur = await ScopedPrefs.getInt(key) ?? 0;
    final next = cur - seconds;
    if (next > 0) {
      await ScopedPrefs.setInt(key, next);
    } else {
      await ScopedPrefs.remove(key);
      final pending =
          List<String>.from(await ScopedPrefs.getStringList('pending_streaming_listening'));
      pending.remove(itemId);
      await ScopedPrefs.setStringList('pending_streaming_listening', pending);
    }
  }

  /// On launch, a non-empty streaming buffer means a stream was killed before
  /// its last span synced. Move it into the offline ledger so the normal flush
  /// ships it (via a fresh session). Run once at startup before playback opens
  /// any new streaming session.
  Future<void> migrateOrphanStreamingTime() async {
    final pending = List<String>.from(
        await ScopedPrefs.getStringList('pending_streaming_listening'));
    if (pending.isEmpty) return;
    for (final itemId in pending) {
      final key = 'streaming_pending_$itemId';
      final secs = await ScopedPrefs.getInt(key) ?? 0;
      if (secs > 0) await addOfflineListeningTime(itemId, secs);
      await ScopedPrefs.remove(key);
    }
    await ScopedPrefs.setStringList('pending_streaming_listening', []);
  }

  /// Bank time saved by playback speed: [elapsedSeconds] of wall-clock
  /// listening at [speed]. Exact even with constant speed changes because it
  /// samples whatever speed is live each time listening accrues. Stored
  /// per-account; shown on the stats page.
  Future<void> addTimeSaved(int elapsedSeconds, double speed) async {
    if (elapsedSeconds <= 0 || (speed - 1.0).abs() < 0.01) return;
    final saved = elapsedSeconds * (speed - 1.0);
    final current = await ScopedPrefs.getDouble('stats_time_saved') ?? 0.0;
    await ScopedPrefs.setDouble('stats_time_saved', current + saved);
    if (await ScopedPrefs.getInt('stats_time_saved_since') == null) {
      await ScopedPrefs.setInt(
          'stats_time_saved_since', DateTime.now().millisecondsSinceEpoch);
    }
  }

  /// Flush accumulated offline listening time to the server by creating
  /// a session, syncing the accumulated time, and closing it.
  /// Called externally (e.g. from library_provider) and also internally
  /// from flushPendingSync's retry loop.
  Future<void> flushOfflineListeningTime({required ApiService api}) async {
    if (!_isOnline) return;
    await _flushOfflineListeningTimeInternal(api: api);
  }

  /// Hold background work back while a start owns the pipe: it is loading, or
  /// it just sounded and its first bytes are still settling. Bounded, so a
  /// caller is never parked for long; `false` means the pipe is still taken.
  Future<bool> _yieldToPlaybackStart({
    Duration budget = const Duration(seconds: 4),
  }) async {
    final gate = Stopwatch()..start();
    while (PlaybackQuietGate.ownsPipe()) {
      if (gate.elapsedMilliseconds >= budget.inMilliseconds) return false;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return true;
  }

  /// A playback start just took the network pipe. Stop an offline-listening
  /// flush that is already running: close its in-flight `/play` client (the
  /// quiet gate only holds back flushes that START after a start, which left
  /// an already-downloading multi-MB body competing for the whole load) and
  /// make its loop bail out. The ledger is left untouched, so the same
  /// listening time is reported by the next flush pass.
  void abortInFlightFlushForPlaybackStart() {
    if (_flushSessionClient == null && !_isFlushingOfflineListening) return;
    _flushAborted = true;
    final client = _flushSessionClient;
    _flushSessionClient = null;
    if (client != null) {
      debugPrint(
        '[Sync] Aborting the in-flight offline listening flush for a '
        'playback start - ledger kept',
      );
      client.close();
    }
  }

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  Map<String, dynamic> _listeningSession({
    required String itemId,
    required String? episodeId,
    required double currentTime,
    required double duration,
    required int seconds,
    required DateTime now,
  }) {
    final started = now.subtract(Duration(seconds: seconds));
    String two(int v) => v.toString().padLeft(2, '0');
    return {
      'id': LocalSessionService().newSessionId(),
      'libraryItemId': itemId,
      'episodeId': episodeId,
      'mediaType': episodeId != null ? 'podcast' : 'book',
      'duration': duration,
      'startTime': currentTime - seconds < 0 ? 0.0 : currentTime - seconds,
      'currentTime': currentTime,
      'timeListening': seconds,
      'startedAt': started.millisecondsSinceEpoch,
      'updatedAt': now.millisecondsSinceEpoch,
      'date': '${now.year}-${two(now.month)}-${two(now.day)}',
      'dayOfWeek': _weekdays[now.weekday - 1],
    };
  }

  /// The server lists a session under the names it carries, the way its own
  /// sessions show an episode under the show.
  Future<void> _addTitles(ApiService api, Map<String, dynamic> session) async {
    try {
      final item = await api.getLibraryItem(session['libraryItemId'] as String);
      final media = item?['media'] as Map<String, dynamic>?;
      final meta = media?['metadata'] as Map<String, dynamic>?;
      final epId = session['episodeId'];
      if (epId == null) {
        session['displayTitle'] = meta?['title'];
        session['displayAuthor'] = meta?['authorName'];
        return;
      }
      final episode = (media?['episodes'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((e) => e['id'] == epId)
          .firstOrNull;
      session['displayTitle'] = episode?['title'];
      session['displayAuthor'] = meta?['title'];
    } catch (_) {}
  }

  Future<bool> _flushOfflineListeningTimeInternal({required ApiService api}) async {
    // Guard against concurrent runs. Without this, "back online" triggers
    // both the external flushOfflineListeningTime and flushPendingSync's
    // internal tail-call to this method, producing duplicate listening
    // sessions on the server.
    if (_isFlushingOfflineListening) return false;
    _isFlushingOfflineListening = true;
    _flushAborted = false;
    var heldBack = false;
    try {
      final pending = List<String>.from(
          await ScopedPrefs.getStringList('pending_offline_listening'));
      if (pending.isEmpty) return false;
      // Crediting this listening time needs a playback session. Open it in
      // presence mode (read only the session id, drop the track list): the
      // full `/play` body is 4.2 MB on this server, and this flush runs right
      // when the app comes back - exactly when the listener reaches for play.
      // A start that lands mid-request closes the client and the ledger is
      // kept; flushPendingSync schedules another pass.
      final startWait = Stopwatch()..start();
      if (!await _yieldToPlaybackStart()) {
        debugPrint(
          '[Sync] Offline listening flush deferred - a playback start owns the pipe',
        );
        return false;
      }
      if (startWait.elapsedMilliseconds > 500) {
        debugPrint(
          '[Sync] Offline listening flush waited ${startWait.elapsedMilliseconds}ms for the start',
        );
      }
      final flushed = <String>{};

      debugPrint('[Sync] Flushing offline listening time for ${pending.length} item(s)');

      for (final itemId in pending) {
        if (_flushAborted) {
          debugPrint(
            '[Sync] Offline listening flush aborted for a playback start - '
            'ledger kept',
          );
          break;
        }
        final key = 'offline_listening_$itemId';
        final idKey = 'offline_session_id_$itemId';
        final seconds = await ScopedPrefs.getInt(key) ?? 0;
        final sinceKey = 'offline_listening_since_$itemId';
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (seconds <= 0) {
          await ScopedPrefs.remove(key);
          await ScopedPrefs.remove(sinceKey);
          flushed.add(itemId);
          continue;
        }

        // Hold small ledgers: a flush's `/play` body is multi-MB, so a few
        // seconds of listening is not worth a round trip. Missing stamp means
        // a legacy entry - flush it rather than strand it.
        final sinceMs = await ScopedPrefs.getInt(sinceKey) ?? 0;
        final aged = sinceMs <= 0 ||
            nowMs - sinceMs >= _offlineFlushMaxAge.inMilliseconds;
        if (seconds < _offlineFlushMinSeconds && !aged) {
          heldBack = true;
          debugPrint(
            '[Sync] Offline listening for $itemId held at ${seconds}s '
            '(flush at ${_offlineFlushMinSeconds}s or after '
            '${_offlineFlushMaxAge.inMinutes}min)',
          );
          continue;
        }

        if (presenceSessionBlocked?.call() ?? false) {
          debugPrint(
            '[Sync] Presence session blocked by the player session/full '
            'session request - ledger kept for $itemId',
          );
          continue;
        }

        final data = await getLocal(itemId);
        var currentTime = (data?['currentTime'] as num?)?.toDouble() ?? 0;
        final duration = (data?['duration'] as num?)?.toDouble() ?? 0;

        // The session opened below carries a position, and the server writes
        // that position into progress. This ledger entry can be hours older
        // than the server's own position (another device, or this one, carried
        // on listening since), so report the time at whichever position is
        // further in. Crediting listening must never drag progress backwards.
        try {
          final serverProgress = await api.getItemProgress(itemId);
          final serverTime =
              (serverProgress?['currentTime'] as num?)?.toDouble() ?? 0;
          if (serverTime > currentTime) {
            debugPrint(
                '[Sync] Server is ahead for $itemId (${serverTime}s vs ${currentTime}s) - reporting listening at the server position');
            currentTime = serverTime;
          }
        } catch (e) {
          debugPrint('[Sync] Could not read server progress for $itemId: $e');
        }

        // A ledger holding more listening than the item is long is not a real
        // backlog, it is an accrual that ran away - a player that reported
        // playing while its position stood still. Report what is plausible and
        // say what was dropped rather than writing fiction into the stats.
        var reported = seconds;
        if (duration > 0 && reported > duration) {
          debugPrint(
              '[Sync] Offline listening for $itemId holds ${seconds}s but the item is only ${duration.round()}s - reporting ${duration.round()}s and dropping the rest');
          reported = duration.round();
        }

        try {
          final isCompound = itemId.length > 36;
          final apiItemId = isCompound ? itemId.substring(0, 36) : itemId;
          final episodeId = isCompound ? itemId.substring(37) : null;

          // Audiobookshelf closes every open session of this device when a
          // new one starts, so opening one here cut off the stream the player
          // had just started (GH #488). A phone-made session leaves it alone.
          var sent = false;
          if (api.isBookOrbit || !_localSessionsUnsupported) {
            final session = _listeningSession(
              itemId: apiItemId,
              episodeId: episodeId,
              currentTime: currentTime,
              duration: duration,
              seconds: reported,
              now: DateTime.now(),
            );
            // The same id until it lands: one that got there but went
            // unanswered is then updated by the next try, not doubled.
            session['id'] = await ScopedPrefs.getString(idKey) ?? session['id'];
            await ScopedPrefs.setString(idKey, session['id'] as String);
            if (!api.isBookOrbit) await _addTitles(api, session);
            // The batch route also lets go of a book BookOrbit no longer has.
            final result = api.isBookOrbit
                ? await api.syncLocalSessionsAll([session])
                : await api.syncLocalSession(session);
            if (result.serverTooOld) {
              _localSessionsUnsupported = true;
            } else {
              sent = result.ok;
              if (!sent) {
                debugPrint(
                  '[Sync] Server did not take the offline listening for $itemId - keeping it',
                );
                _consecutiveFailures++;
                break;
              }
            }
          }
          if (!sent) {
          // Caller-owned client: a playback start that lands mid-download
          // closes it (see [abortInFlightFlushForPlaybackStart]) so the
          // request stops taking the pipe from the start.
          final client = http.Client();
          _flushSessionClient = client;
          String? sid;
          try {
            sid = await api.startPlaybackSessionPresence(
              apiItemId,
              client,
              episodeId: episodeId,
              timeout: const Duration(seconds: 20),
            );
          } finally {
            if (identical(_flushSessionClient, client)) {
              _flushSessionClient = null;
            }
            client.close();
          }
          if (_flushAborted) {
            // The id may have landed just as the start took the pipe: still
            // don't report this item (the ledger is kept) - close the session
            // it opened and let the next pass ship the time.
            if (sid != null) {
              unawaited(api.closePlaybackSession(sid));
            }
            debugPrint(
              '[Sync] Offline listening flush aborted for a playback start - '
              'ledger kept',
            );
            break;
          }

          if (sid == null) {
            // The presence head could not be read (unexpected body shape,
            // truncation, or a server that changed its JSON). Fall back to
            // the full /play body once so the ledger still ships; this path
            // only runs when the cheap route failed.
            debugPrint(
              '[Sync] Presence session unavailable for $itemId - '
              'trying the full /play session',
            );
            final fallbackClient = http.Client();
            _flushSessionClient = fallbackClient;
            try {
              final sessionData = await api.startPlaybackSessionCancellable(
                apiItemId,
                fallbackClient,
                episodeId: episodeId,
                timeout: const Duration(seconds: 20),
              );
              sid = sessionData?['id'] as String?;
            } catch (e) {
              debugPrint('[Sync] Full /play fallback failed for $itemId: $e');
            } finally {
              if (identical(_flushSessionClient, fallbackClient)) {
                _flushSessionClient = null;
              }
              fallbackClient.close();
            }
            if (_flushAborted) {
              if (sid != null) unawaited(api.closePlaybackSession(sid));
              debugPrint(
                '[Sync] Offline listening flush aborted for a playback start - '
                'ledger kept',
              );
              break;
            }
            if (sid == null) {
              debugPrint(
                '[Sync] Could not open a session for offline listening of '
                '$itemId - ledger kept',
              );
              _consecutiveFailures++;
              break;
            }
          }
          final synced = await api.syncPlaybackSession(
            sid,
            currentTime: currentTime,
            duration: duration,
            timeListened: reported,
          );
          if (!synced) {
            // The session may have expired or the server refused the body;
            // keeping the ledger lets the next pass open a fresh session
            // instead of silently dropping this listening time.
            debugPrint(
              '[Sync] Offline-listening sync rejected for $itemId - '
              'ledger kept',
            );
            unawaited(api.closePlaybackSession(sid));
            _consecutiveFailures++;
            break;
          }
          // The time is on the server once sync returns. A failed close must
          // not keep the ledger and report the same listening again on the
          // next flush.
          try {
            await api.closePlaybackSession(sid);
          } catch (e) {
            debugPrint(
              '[Sync] Closing offline-listening session $sid failed: $e',
            );
          }
          debugPrint('[Sync] Flushed ${reported}s offline listening for $itemId');
          // A successful session proves the server is reachable; don't let an
          // older failure keep the next flush in backoff.
          _consecutiveFailures = 0;
          } else {
            debugPrint(
              '[Sync] Flushed ${reported}s offline listening for $itemId',
            );
            _consecutiveFailures = 0;
          }
          await ScopedPrefs.remove(idKey);
          // Subtract only what we actually synced. Any ticks added to the
          // key during the flush (e.g. a +60s tick that fired while the
          // server session was in flight) are preserved for the next run
          // instead of being wiped by an outright remove.
          final current = await ScopedPrefs.getInt(key) ?? 0;
          final remaining = current - seconds;
          if (remaining > 0) {
            await ScopedPrefs.setInt(key, remaining);
            // What remains accrued during this flush: restart its wait.
            await ScopedPrefs.setInt(sinceKey, nowMs);
          } else {
            await ScopedPrefs.remove(key);
            await ScopedPrefs.remove(sinceKey);
            flushed.add(itemId);
          }
        } catch (e) {
          if (_flushAborted) {
            // The closed client surfaces as a ClientException; this is a
            // deliberate yield to a playback start, not a server failure.
            debugPrint(
              '[Sync] Offline listening flush aborted for a playback start - '
              'ledger kept',
            );
            break;
          }
          debugPrint('[Sync] Failed to flush offline listening for $itemId: $e');
          final msg = e.toString();
          if (msg.contains('SocketException') ||
              msg.contains('TimeoutException') ||
              msg.contains('timed out') ||
              msg.contains('Connection refused') ||
              msg.contains('Network is unreachable')) {
            _consecutiveFailures++;
            break;
          }
        }
      }

      // Only remove successfully flushed items from pending list
      if (flushed.isNotEmpty) {
        final remaining = List<String>.from(
            await ScopedPrefs.getStringList('pending_offline_listening'));
        remaining.removeWhere((id) => flushed.contains(id));
        await ScopedPrefs.setStringList('pending_offline_listening', remaining);
      }
      return heldBack;
    } finally {
      _flushAborted = false;
      _flushSessionClient = null;
      _isFlushingOfflineListening = false;
    }
  }

  void dispose() {
    _connectivitySub?.cancel();
  }
}
