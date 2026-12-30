import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chapter_cache.dart';
import 'track_url.dart';
import 'user_account_service.dart';

/// Caches playback session metadata (track URLs, chapters, duration) per item
/// so the app can start playback immediately on cold start without waiting for
/// a `startPlaybackSession` network call.
///
/// It also keeps the playback session's id. Audio URLs for a direct-play
/// session are addressed as `/public/session/<id>/track/<n>`, where the id
/// itself is the credential: nothing in the source expires, so an hourly token
/// rotation no longer rebuilds the player mid-book. The id is only valid while
/// the server still holds that session - a start that finds it dead (server
/// restart, session closed elsewhere) drops it and asks for a fresh one.
///
/// Per-user scoped via active account prefix so accounts don't share caches.
class SessionCache {
  SessionCache._();

  static String _key(String itemId, String? episodeId) {
    final scope = UserAccountService().activeScopeKey;
    final prefix = scope.isEmpty ? '' : '$scope:';
    return episodeId != null
        ? '${prefix}session_cache_${itemId}_$episodeId'
        : '${prefix}session_cache_$itemId';
  }

  static String _activeSessionKey() {
    final scope = UserAccountService().activeScopeKey;
    final prefix = scope.isEmpty ? '' : '$scope:';
    return '${prefix}session_cache_active_id';
  }

  /// The server keeps one live playback session per device; creating a new
  /// one closes the previous. Remember which id is the newest so cached ids
  /// from other books are not tried as `/public/session/<id>` sources after
  /// the server already invalidated them (which cost a 404 stall before the
  /// direct-file fallback took over).
  static Future<String?> activeSessionId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_activeSessionKey());
      return (id == null || id.isEmpty) ? null : id;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setActiveSessionId(String? id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _activeSessionKey();
      if (id == null || id.isEmpty) {
        await prefs.remove(key);
        return;
      }
      if (prefs.getString(key) == id) return;
      await prefs.setString(key, id);
    } catch (e) {
      debugPrint('[SessionCache] Failed to set active session: $e');
    }
  }

  /// A URL kept for a later play must not keep the host or the access token it
  /// was minted with: the token rotates, the active server address can change
  /// (local LAN vs remote proxy), while the cached descriptor does not. Both
  /// are re-derived at start time from the canonical relative file path (see
  /// track_url.dart). External/CDN URLs with their own signed query are left
  /// untouched by that rule.
  static String _withoutToken(String url) => canonicalAbsTrackUrl(url);

  static List<dynamic> _canonicalTracks(List<dynamic> tracks) {
    return [
      for (final track in tracks)
        if (track is Map)
          if (track['contentUrl'] is String)
            {
              ...Map<String, dynamic>.from(track),
              'contentUrl': _withoutToken(track['contentUrl'] as String),
            }
          else
            track
        else
          track,
    ];
  }

  static List<dynamic> _withoutTokens(List<dynamic> tracks) =>
      _canonicalTracks(tracks);

  /// Identity of a track list in file order: inode + duration per track. A
  /// server playback session keeps the track order it was opened with, so a
  /// session id may only be paired with the list it was created for.
  static String _trackListSignature(List<dynamic> tracks) {
    final buf = StringBuffer();
    for (final t in tracks) {
      if (t is! Map) continue;
      final url = t['contentUrl'] as String? ?? '';
      final ino = _fileInoPattern.firstMatch(url)?.group(1) ?? '';
      final dur = (t['duration'] as num?)?.toDouble() ?? 0;
      buf
        ..write(ino)
        ..write(':')
        ..write(dur.toStringAsFixed(3))
        ..write(';');
    }
    return buf.toString();
  }

  /// Save session metadata for an item. Only stores what we need to rebuild
  /// the audio source on next play.
  static Future<void> save({
    required String itemId,
    String? episodeId,
    required List<dynamic> audioTracks,
    required List<dynamic> chapters,
    required double totalDuration,
    bool serverOrder = false,
    int? playMethod,
    String? sessionId,
    int? tracksSavedAt,
    int? savedAt,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cleanedTracks = _withoutTokens(audioTracks);
      final withSession =
          sessionId != null && sessionId.isNotEmpty && playMethod == 0;
      final data = {
        'audioTracks': cleanedTracks,
        'chapters': chapters,
        'totalDuration': totalDuration,
        'savedAt': savedAt ?? DateTime.now().millisecondsSinceEpoch,
        // When the track list itself was taken (savedAt is bumped every time
        // the session id is refreshed with the same tracks, so it cannot date
        // the tracks). Callers re-saving cached tracks pass the old stamp.
        'tracksSavedAt':
            tracksSavedAt ?? DateTime.now().millisecondsSinceEpoch,
        // audioTracks came from a full server session, so their index fields
        // are the authoritative public-session track indexes (not local list
        // positions). Only such a cache may drive a tokenless start.
        'serverOrder': serverOrder,
        if (playMethod != null) 'playMethod': playMethod,
        // Only a direct-play session's id addresses `/public/session/<id>/`.
        // The id is the credential: it is not derived from the access token,
        // so it survives token rotation.
        if (withSession) 'sessionId': sessionId,
        if (withSession) 'sessionTracks': _trackListSignature(cleanedTracks),
      };
      await prefs.setString(_key(itemId, episodeId), jsonEncode(data));
      // Cards read ChapterCache on cold start; playback is usually the first
      // place a book's chapters arrive (a full item fetch may lag behind or be
      // cancelled). Pod episodes keep their chapters in SessionCache only.
      if (episodeId == null) {
        unawaited(ChapterCache.seedFromPlayback(itemId, chapters));
      }
    } catch (e) {
      debugPrint('[SessionCache] Failed to save: $e');
    }
  }

  static final RegExp _fileInoPattern = RegExp(r'/file/([^/?#]+)');

  static List<String>? _trackFileInos(List<dynamic>? tracks) {
    if (tracks == null || tracks.isEmpty) return null;
    final inos = <String>[];
    for (final track in tracks) {
      if (track is! Map<String, dynamic>) return null;
      final url = track['contentUrl'] as String? ?? '';
      final ino = _fileInoPattern.firstMatch(url)?.group(1);
      if (ino == null || ino.isEmpty) return null;
      inos.add(ino);
    }
    return inos;
  }

  static bool _serverOrderedTrackList(List<dynamic>? tracks) {
    if (tracks == null || tracks.isEmpty) return false;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track is! Map<String, dynamic>) return false;
      if ((track['index'] as num?)?.toInt() != i + 1) return false;
    }
    return true;
  }

  static List<({String ino, double duration})>? _bookAudioFiles(
    Map<String, dynamic> item,
  ) {
    final media = item['media'];
    if (media is! Map) return null;
    final raw = media['audioFiles'];
    if (raw is! List || raw.isEmpty) return null;
    final audioFiles = raw.whereType<Map>().toList()
      ..sort(
        (a, b) =>
            ((a['index'] as num?) ?? 0).compareTo((b['index'] as num?) ?? 0),
      );
    final files = <({String ino, double duration})>[];
    for (final af in audioFiles) {
      final ino = af['ino']?.toString();
      if (ino == null || ino.isEmpty) return null;
      files.add((
        ino: ino,
        duration: (af['duration'] as num?)?.toDouble() ?? 0,
      ));
    }
    return files;
  }

  /// Reconcile the cached session metadata with a freshly fetched item after
  /// its server revision advanced. This replaces the old "clear everything as
  /// soon as updatedAt moves" behaviour: unchanged or append-only audio file
  /// lists keep the cached tracks (and the session id when the file list did
  /// not change), while a replaced/reordered file list still clears the cache.
  static Future<void> reconcileWithItem(
    String itemId,
    Map<String, dynamic> item,
  ) async {
    try {
      final cached = await load(itemId: itemId);
      final files = _bookAudioFiles(item);
      if (files == null || files.isEmpty) {
        // Podcasts/ebook-only items have no single book-level file list to
        // compare; keep the conservative clear for those shapes.
        if (cached != null) {
          debugPrint(
            '[CacheTrace] revision cleared session cache item=$itemId '
            '(no book audioFiles)',
          );
          await clear(itemId: itemId);
        }
        return;
      }
      if (cached == null) return;

      final oldTracks = cached['audioTracks'] as List<dynamic>?;
      final oldInos = _trackFileInos(oldTracks);
      if (oldInos == null) {
        debugPrint(
          '[CacheTrace] revision cleared session cache item=$itemId '
          '(unrecognised tracks)',
        );
        await clear(itemId: itemId);
        return;
      }

      var exact = oldInos.length == files.length;
      if (exact) {
        for (var i = 0; i < files.length; i++) {
          if (oldInos[i] != files[i].ino) {
            exact = false;
            break;
          }
        }
      }
      var appendOnly = false;
      if (!exact && oldInos.length < files.length) {
        appendOnly = true;
        for (var i = 0; i < oldInos.length; i++) {
          if (oldInos[i] != files[i].ino) {
            appendOnly = false;
            break;
          }
        }
      }
      if (!exact && !appendOnly) {
        debugPrint(
          '[CacheTrace] revision cleared session cache item=$itemId '
          '(files changed ${oldInos.length}->${files.length})',
        );
        await clear(itemId: itemId);
        return;
      }

      final media = item['media'] as Map;
      final chaptersRaw = media['chapters'];
      final chapters = chaptersRaw is List && chaptersRaw.isNotEmpty
          ? chaptersRaw
          : ((cached['chapters'] as List<dynamic>?) ?? const []);
      final mediaDuration = (media['duration'] as num?)?.toDouble() ?? 0;
      final filesDuration =
          files.fold<double>(0.0, (sum, file) => sum + file.duration);
      final totalDuration = mediaDuration > 0
          ? mediaDuration
          : (filesDuration > 0
              ? filesDuration
              : ((cached['totalDuration'] as num?)?.toDouble() ?? 0));
      final freshTracks = [
        for (var i = 0; i < files.length; i++)
          {
            'contentUrl': '/api/items/$itemId/file/${files[i].ino}',
            'index': i + 1,
            'duration': files[i].duration,
          },
      ];
      final now = DateTime.now().millisecondsSinceEpoch;
      final oldSavedAt = (cached['savedAt'] as num?)?.toInt();
      final oldPlayMethod = (cached['playMethod'] as num?)?.toInt();
      final oldSessionId = (cached['sessionId'] as String?)?.trim();
      final oldSessionSig = cached['sessionTracks'] as String?;
      final freshSig = _trackListSignature(freshTracks);
      final keepSessionId = exact &&
          oldSessionId != null &&
          oldSessionId.isNotEmpty &&
          (oldPlayMethod == null || oldPlayMethod == 0) &&
          oldSessionSig != null &&
          oldSessionSig == freshSig &&
          _serverOrderedTrackList(oldTracks);
      if (exact &&
          oldSessionId != null &&
          oldSessionId.isNotEmpty &&
          !keepSessionId) {
        debugPrint(
          '[CacheTrace] revision dropped session id item=$itemId '
          '(session track signature mismatch/unknown)',
        );
      }
      await save(
        itemId: itemId,
        audioTracks: freshTracks,
        chapters: chapters,
        totalDuration: totalDuration,
        serverOrder: true,
        playMethod: 0,
        sessionId: keepSessionId ? oldSessionId : null,
        tracksSavedAt: now,
        // A kept session id must keep its real age so the start still drops it
        // after 45 minutes; without an id the cache was just refreshed.
        savedAt: keepSessionId ? (oldSavedAt ?? now) : now,
      );
      if (exact) {
        debugPrint(
          '[CacheTrace] revision kept session cache item=$itemId '
          'files=${files.length} sessionId=${keepSessionId ? 'kept' : 'none'}',
        );
      } else {
        debugPrint(
          '[CacheTrace] revision extended session cache item=$itemId '
          'files ${oldInos.length}->${files.length} '
          '(sessionId ${keepSessionId ? 'kept' : 'dropped'})',
        );
      }
    } catch (e) {
      debugPrint('[SessionCache] Reconcile failed for $itemId: $e');
    }
  }

  /// Load cached session metadata. Returns null if not cached.
  static Future<Map<String, dynamic>?> load({
    required String itemId,
    String? episodeId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(itemId, episodeId));
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      // Legacy entries stored absolute host/token URLs (and older builds
      // re-saved them on every tokenless start). Normalise on read so every
      // consumer - URL builder, track signatures, matching - sees the same
      // canonical relative track identity as a fresh session.
      final tracks = data['audioTracks'];
      if (tracks is List) {
        data['audioTracks'] = _canonicalTracks(tracks);
      }
      return data;
    } catch (e) {
      debugPrint('[SessionCache] Failed to load: $e');
      return null;
    }
  }

  /// Keep the cached tracks/session id and replace only the chapter list after
  /// our own alignment POST or chapter edit succeeded.
  static Future<void> updateChapters(
    String itemId,
    List<dynamic> chapters, {
    String? episodeId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _key(itemId, episodeId);
      final raw = prefs.getString(key);
      if (raw == null) return;
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return;
      data['chapters'] = chapters;
      await prefs.setString(key, jsonEncode(data));
    } catch (e) {
      debugPrint('[SessionCache] Failed to update chapters: $e');
    }
  }

  /// Keep the cached tracks but drop the session id, after the server side of
  /// that session is known to be gone (it was closed, or a request for one of
  /// its tracks failed). The tracks themselves stay valid: they carry file
  /// identities, not credentials.
  static Future<void> forgetSession({
    required String itemId,
    String? episodeId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _key(itemId, episodeId);
      final raw = prefs.getString(key);
      if (raw == null) return;
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> ||
          (!data.containsKey('sessionId') &&
              !data.containsKey('sessionTracks'))) {
        return;
      }
      data.remove('sessionId');
      data.remove('sessionTracks');
      await prefs.setString(key, jsonEncode(data));
    } catch (e) {
      debugPrint('[SessionCache] Failed to forget session: $e');
    }
  }

  /// Clear the cache for a single item.
  static Future<void> clear({
    required String itemId,
    String? episodeId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (episodeId != null) {
        await prefs.remove(_key(itemId, episodeId));
      } else {
        // Clear the item key and any episode keys under it
        await prefs.remove(_key(itemId, null));
        final scope = UserAccountService().activeScopeKey;
        final prefix = scope.isEmpty ? '' : '$scope:';
        final itemPrefix = '${prefix}session_cache_${itemId}_';
        for (final k in prefs.getKeys().toList()) {
          if (k.startsWith(itemPrefix)) {
            await prefs.remove(k);
          }
        }
      }
    } catch (e) {
      debugPrint('[SessionCache] Failed to clear: $e');
    }
  }

  /// Approximate on-disk footprint of cached session metadata for the active
  /// user scope, in bytes (sum of stored strings encoded as UTF-8). Used by
  /// the settings clear-cache screen, which can't see SharedPreferences files
  /// directly.
  static Future<int> byteSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scope = UserAccountService().activeScopeKey;
      final prefix = scope.isEmpty ? '' : '$scope:';
      final cachePrefix = '${prefix}session_cache_';
      var total = 0;
      for (final k in prefs.getKeys().toList()) {
        if (k.startsWith(cachePrefix)) {
          final raw = prefs.getString(k);
          if (raw != null) total += utf8.encode(raw).length;
        }
      }
      return total;
    } catch (e) {
      debugPrint('[SessionCache] Failed to measure size: $e');
      return 0;
    }
  }

  /// Clear all session cache entries for the active user scope.
  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scope = UserAccountService().activeScopeKey;
      final prefix = scope.isEmpty ? '' : '$scope:';
      final cachePrefix = '${prefix}session_cache_';
      int cleared = 0;
      for (final k in prefs.getKeys().toList()) {
        if (k.startsWith(cachePrefix)) {
          await prefs.remove(k);
          cleared++;
        }
      }
      debugPrint('[SessionCache] Cleared $cleared entries');
    } catch (e) {
      debugPrint('[SessionCache] Failed to clear all: $e');
    }
  }
}
