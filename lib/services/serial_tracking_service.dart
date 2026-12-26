import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'player_settings.dart';
import 'scoped_prefs.dart';
import 'user_account_service.dart';

/// The media shape that tells an appended chapter/file apart from a metadata
/// edit. Percentages and timestamps alone are not enough: Audiobookshelf bumps
/// updatedAt for cover/description edits too.
class SerialStructure {
  final int chapterCount;
  final double chaptersEnd;
  final double lastChapterStart;
  final int trackCount;
  final int episodeCount;
  final double duration;
  final int? updatedAt;
  final String title;
  final String author;
  final String? libraryId;

  const SerialStructure({
    required this.chapterCount,
    required this.chaptersEnd,
    required this.lastChapterStart,
    required this.trackCount,
    required this.episodeCount,
    required this.duration,
    required this.updatedAt,
    required this.title,
    required this.author,
    required this.libraryId,
  });
}

class SerialGrowth {
  final int addedChapters;
  final double addedSeconds;
  final double resumeAt;
  final bool autoFollowed;
  final double contentEnd;
  final int totalChapters;

  const SerialGrowth({
    required this.addedChapters,
    required this.addedSeconds,
    required this.resumeAt,
    required this.autoFollowed,
    required this.contentEnd,
    required this.totalChapters,
  });
}

class SerialTrack {
  final String itemId;
  bool followed;
  bool wasFinished;
  bool autoFollowDisabled;
  bool caughtUp;
  bool updateNoticeShown;
  bool pendingNoticeVisible;
  int? updatedAt;
  int chapterCount;
  double chaptersEnd;
  double lastChapterStart;
  int trackCount;
  int episodeCount;
  double duration;
  int pendingChapters;
  double pendingSeconds;
  double resumeAt;
  double resumeFromLastOldChapter;
  int growthEvents;
  int changedAt;
  String title;
  String author;
  String? libraryId;

  SerialTrack({
    required this.itemId,
    this.followed = false,
    this.wasFinished = false,
    this.autoFollowDisabled = false,
    this.caughtUp = false,
    this.updateNoticeShown = false,
    this.pendingNoticeVisible = false,
    this.updatedAt,
    this.chapterCount = 0,
    this.chaptersEnd = 0,
    this.lastChapterStart = 0,
    this.trackCount = 0,
    this.episodeCount = 0,
    this.duration = 0,
    this.pendingChapters = 0,
    this.pendingSeconds = 0,
    this.resumeAt = 0,
    this.resumeFromLastOldChapter = -1,
    this.growthEvents = 0,
    this.changedAt = 0,
    this.title = '',
    this.author = '',
    this.libraryId,
  });

  double get contentEnd => math.max(duration, chaptersEnd);

  bool get hasPendingUpdate => pendingChapters > 0 || pendingSeconds > 30;

  double pendingStart({required bool fromLastOldChapter}) {
    if (fromLastOldChapter &&
        resumeFromLastOldChapter >= 0 &&
        resumeFromLastOldChapter < resumeAt) {
      return resumeFromLastOldChapter;
    }
    return resumeAt;
  }

  Map<String, dynamic> toJson() => {
    'f': followed,
    'wf': wasFinished,
    if (autoFollowDisabled) 'afd': true,
    if (caughtUp) 'cu': true,
    if (updateNoticeShown) 'ns': true,
    if (updatedAt != null) 'ua': updatedAt,
    'c': chapterCount,
    'ce': chaptersEnd,
    if (lastChapterStart > 0) 'lcs': lastChapterStart,
    't': trackCount,
    'e': episodeCount,
    'd': duration,
    'pc': pendingChapters,
    'ps': pendingSeconds,
    'r': resumeAt,
    if (resumeFromLastOldChapter >= 0) 'rl': resumeFromLastOldChapter,
    'g': growthEvents,
    'at': changedAt,
    if (title.isNotEmpty) 'ti': title,
    if (author.isNotEmpty) 'au': author,
    if (libraryId != null) 'li': libraryId,
  };

  static SerialTrack fromJson(String itemId, Map<String, dynamic> j) =>
      SerialTrack(
        itemId: itemId,
        followed: j['f'] == true,
        wasFinished: j['wf'] == true,
        autoFollowDisabled: j['afd'] == true,
        caughtUp: j['cu'] == true,
        updateNoticeShown: j['ns'] == true,
        updatedAt: (j['ua'] as num?)?.toInt(),
        chapterCount: (j['c'] as num?)?.toInt() ?? 0,
        chaptersEnd: (j['ce'] as num?)?.toDouble() ?? 0,
        lastChapterStart: (j['lcs'] as num?)?.toDouble() ?? 0,
        trackCount: (j['t'] as num?)?.toInt() ?? 0,
        episodeCount: (j['e'] as num?)?.toInt() ?? 0,
        duration: (j['d'] as num?)?.toDouble() ?? 0,
        pendingChapters: (j['pc'] as num?)?.toInt() ?? 0,
        pendingSeconds: (j['ps'] as num?)?.toDouble() ?? 0,
        resumeAt: (j['r'] as num?)?.toDouble() ?? 0,
        resumeFromLastOldChapter: (j['rl'] as num?)?.toDouble() ?? -1,
        growthEvents: (j['g'] as num?)?.toInt() ?? 0,
        changedAt: (j['at'] as num?)?.toInt() ?? 0,
        title: j['ti'] as String? ?? '',
        author: j['au'] as String? ?? '',
        libraryId: j['li'] as String?,
      );
}

/// Tracks locally-followed serialized books and the last known media shape of
/// each book so an updatedAt trigger can be verified against real content
/// growth. Persisted per account through ScopedPrefs.
class SerialTrackingService extends ChangeNotifier {
  SerialTrackingService._();
  static final SerialTrackingService instance = SerialTrackingService._();

  static const _prefsKey = 'serial_tracking_v1';

  final Map<String, SerialTrack> _items = {};
  bool _loaded = false;
  Future<void>? _loading;
  Timer? _saveTimer;
  bool _dirty = false;
  String _loadedScope = '';

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loading ??= load();
  }

  Future<void> load() async {
    final scope = UserAccountService().activeScopeKey;
    try {
      final everyStart = await PlayerSettings.getSerialUpdateNoticeEveryStart();
      final raw = await ScopedPrefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final e in decoded.entries) {
            final id = e.key.toString();
            // Keep an entry observed while prefs were still loading: it is
            // newer than what the disk snapshot knows.
            if (_items.containsKey(id)) continue;
            if (e.value is Map) {
              _items[id] = SerialTrack.fromJson(
                id,
                Map<String, dynamic>.from(e.value as Map),
              );
            }
          }
        }
      }
      for (final track in _items.values) {
        track.pendingNoticeVisible = track.hasPendingUpdate &&
            (everyStart || !track.updateNoticeShown);
      }
    } catch (e) {
      debugPrint('[Serial] failed to load tracking data: $e');
    } finally {
      _loaded = true;
      _loadedScope = scope;
      _loading = null;
      notifyListeners();
    }
  }

  Future<void> reloadForAccount() async {
    _saveTimer?.cancel();
    for (final t in _mutationSuppressTimers.values) {
      t.cancel();
    }
    _mutationSuppressTimers.clear();
    _mutationSuppressed.clear();
    final scope = UserAccountService().activeScopeKey;
    if (_dirty && scope == _loadedScope) {
      await _save();
    }
    _dirty = false;
    _loaded = false;
    _items.clear();
    notifyListeners();
    await load();
  }

  SerialTrack? infoFor(String itemId) {
    if (itemId.length > 36) return null;
    return _items[itemId];
  }

  bool isFollowed(String itemId) =>
      itemId.length <= 36 && _items[itemId]?.followed == true;

  bool hasPendingUpdate(String itemId) =>
      itemId.length <= 36 && (_items[itemId]?.hasPendingUpdate ?? false);

  bool shouldShowUpdateNotice(String itemId) {
    final t = itemId.length <= 36 ? _items[itemId] : null;
    return t != null && t.hasPendingUpdate && t.pendingNoticeVisible;
  }

  bool isUpdateNoticeMarked(String itemId) =>
      itemId.length <= 36 && (_items[itemId]?.updateNoticeShown ?? false);

  final Set<String> _mutationSuppressed = {};
  final Map<String, Timer> _mutationSuppressTimers = {};

  /// True while [itemId] is being repaired in place (plus a short settle
  /// window for delayed socket echoes). While suppressed, growth detection
  /// ignores the temporary missing-track scan state so it can never look like
  /// new chapters or auto-follow the book.
  bool isMutationSuppressed(String itemId) =>
      _mutationSuppressed.contains(itemId);

  void beginMutationSuppression(String itemId) {
    if (itemId.length > 36) return;
    _mutationSuppressTimers.remove(itemId)?.cancel();
    _mutationSuppressed.add(itemId);
  }

  /// End suppression once the repaired item is known. Its media shape becomes
  /// the new baseline silently (no growth, pending update or auto-follow), and
  /// suppression stays for a short settle window so delayed socket events
  /// carrying the intermediate state cannot trigger anything either.
  void finishMutationSuppression(
    String itemId,
    Map<String, dynamic>? repairedItem, {
    Duration settle = const Duration(seconds: 2),
  }) {
    if (itemId.length > 36) return;
    final existing = _items[itemId];
    final s = repairedItem == null ? null : structureOf(repairedItem);
    if (existing != null && s != null) {
      existing.updatedAt = s.updatedAt ?? existing.updatedAt;
      existing.chapterCount = s.chapterCount;
      existing.chaptersEnd = s.chaptersEnd;
      existing.lastChapterStart = s.lastChapterStart;
      existing.trackCount = s.trackCount;
      existing.episodeCount = s.episodeCount;
      existing.duration = s.duration;
      if (s.title.isNotEmpty) existing.title = s.title;
      if (s.author.isNotEmpty) existing.author = s.author;
      existing.libraryId ??= s.libraryId;
      _scheduleSave();
    }
    _mutationSuppressTimers.remove(itemId)?.cancel();
    _mutationSuppressTimers[itemId] = Timer(settle, () {
      _mutationSuppressTimers.remove(itemId);
      _mutationSuppressed.remove(itemId);
    });
  }

  void markUpdateNoticeShown(String itemId) {
    final t = itemId.length <= 36 ? _items[itemId] : null;
    if (t == null || !t.hasPendingUpdate || t.updateNoticeShown) return;
    t.updateNoticeShown = true;
    _scheduleSave();
  }

  /// Re-evaluate badge visibility after the "every cold start" setting changes.
  void refreshNoticeVisibility() {
    final everyStart = PlayerSettings.serialUpdateNoticeEveryStart;
    var changed = false;
    for (final t in _items.values) {
      final visible =
          t.hasPendingUpdate && (everyStart || !t.updateNoticeShown);
      if (t.pendingNoticeVisible != visible) {
        t.pendingNoticeVisible = visible;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  double resumeTimeFor(String itemId) {
    if (itemId.length > 36) return 0;
    final t = _items[itemId];
    if (t == null || !t.hasPendingUpdate) return 0;
    return t.resumeAt;
  }

  List<SerialTrack> get followedTracks =>
      _items.values.where((t) => t.followed).toList(growable: false);

  /// Extract the shape only from payloads that actually carry the media list.
  /// A minified shelf item (duration only, no chapters/audioFiles) must not be
  /// mistaken for an older, shorter version of the book.
  static SerialStructure? structureOf(
    Map<String, dynamic> item, {
    List<dynamic>? chaptersOverride,
  }) {
    if (item['mediaType'] == 'podcast') return null;
    final media = item['media'];
    if (media is! Map) return null;
    final mediaMap = Map<String, dynamic>.from(media);
    final metadata = mediaMap['metadata'];
    final meta = metadata is Map ? metadata : const {};
    final rawChapters = chaptersOverride ?? mediaMap['chapters'];
    final chapters = rawChapters is List ? rawChapters : const [];
    final audioFiles = mediaMap['audioFiles'];
    final episodes = mediaMap['episodes'];
    final hasMediaList = chapters.isNotEmpty ||
        (audioFiles is List && audioFiles.isNotEmpty) ||
        (episodes is List && episodes.isNotEmpty);
    if (!hasMediaList) return null;

    var chaptersEnd = 0.0;
    var lastChapterStart = 0.0;
    for (final ch in chapters) {
      if (ch is! Map) continue;
      final end = (ch['end'] as num?)?.toDouble() ?? 0;
      if (end > chaptersEnd) chaptersEnd = end;
      final start = (ch['start'] as num?)?.toDouble() ?? 0;
      if (start > lastChapterStart) lastChapterStart = start;
    }
    var audioDuration = 0.0;
    if (audioFiles is List) {
      for (final f in audioFiles) {
        if (f is! Map) continue;
        audioDuration += (f['duration'] as num?)?.toDouble() ?? 0;
      }
    }
    var duration = (mediaMap['duration'] as num?)?.toDouble() ?? 0;
    if (duration <= 0) duration = math.max(chaptersEnd, audioDuration);
    final chapterCount = chapters.length;
    final trackCount = audioFiles is List && audioFiles.isNotEmpty
        ? audioFiles.length
        : ((mediaMap['numAudioFiles'] as num?)?.toInt() ??
              (mediaMap['numTracks'] as num?)?.toInt() ??
              (mediaMap['numEpisodes'] as num?)?.toInt() ??
              0);
    final episodeCount = episodes is List
        ? episodes.length
        : ((mediaMap['numEpisodes'] as num?)?.toInt() ?? 0);
    if (chapterCount == 0 &&
        trackCount == 0 &&
        episodeCount == 0 &&
        duration <= 0) {
      return null;
    }
    return SerialStructure(
      chapterCount: chapterCount,
      chaptersEnd: chaptersEnd,
      lastChapterStart: lastChapterStart,
      trackCount: trackCount,
      episodeCount: episodeCount,
      duration: duration,
      updatedAt: (item['updatedAt'] as num?)?.toInt(),
      title: meta['title'] as String? ?? '',
      author: meta['authorName'] as String? ?? '',
      libraryId: item['libraryId'] as String?,
    );
  }

  /// Establish a baseline without comparing against anything, used when the
  /// pre-update snapshot is only available as a cached copy.
  void seedIfAbsent(
    String itemId,
    Map<String, dynamic> item, {
    List<dynamic>? fallbackChapters,
  }) {
    if (itemId.length > 36 || _items.containsKey(itemId)) return;
    final s = structureOf(item, chaptersOverride: fallbackChapters);
    if (s == null) return;
    _items[itemId] = SerialTrack(
      itemId: itemId,
      updatedAt: s.updatedAt,
      chapterCount: s.chapterCount,
      chaptersEnd: s.chaptersEnd,
      lastChapterStart: s.lastChapterStart,
      trackCount: s.trackCount,
      episodeCount: s.episodeCount,
      duration: s.duration,
      title: s.title,
      author: s.author,
      libraryId: s.libraryId,
    );
    _scheduleSave();
  }

  /// Observe a full item payload (detail fetch, player start, revision check).
  /// Returns non-null only when the media structure actually grew relative to
  /// the previous snapshot. updatedAt alone only updates the stored revision.
  SerialGrowth? observeItem(
    String itemId,
    Map<String, dynamic> item, {
    required bool hasProgress,
    required bool isFinished,
  }) {
    if (itemId.length > 36) return null;
    if (_mutationSuppressed.contains(itemId)) return null;
    final s = structureOf(item);
    if (s == null) return null;

    final existing = _items[itemId];
    if (existing == null) {
      _items[itemId] = SerialTrack(
        itemId: itemId,
        updatedAt: s.updatedAt,
        chapterCount: s.chapterCount,
        chaptersEnd: s.chaptersEnd,
        lastChapterStart: s.lastChapterStart,
        trackCount: s.trackCount,
        episodeCount: s.episodeCount,
        duration: s.duration,
        title: s.title,
        author: s.author,
        libraryId: s.libraryId,
      );
      _scheduleSave();
      return null;
    }

    if (s.title.isNotEmpty) existing.title = s.title;
    if (s.author.isNotEmpty) existing.author = s.author;
    existing.libraryId ??= s.libraryId;
    if (s.updatedAt != null &&
        (existing.updatedAt == null || s.updatedAt! > existing.updatedAt!)) {
      existing.updatedAt = s.updatedAt;
    }

    final chapterGrew = s.chapterCount > existing.chapterCount ||
        (s.chaptersEnd > existing.chaptersEnd + 30 &&
            s.chapterCount >= existing.chapterCount);
    final trackGrew = s.trackCount > existing.trackCount ||
        s.episodeCount > existing.episodeCount;
    final durationGrew = s.duration > existing.duration + 60;
    final hadShape = existing.chapterCount > 0 ||
        existing.trackCount > 0 ||
        existing.episodeCount > 0 ||
        existing.chaptersEnd > 0 ||
        existing.duration > 0;
    final grew = hadShape && (chapterGrew || trackGrew || durationGrew);
    final oldUnits = math.max(
      existing.chapterCount,
      math.max(existing.trackCount, existing.episodeCount),
    );
    final newUnits = math.max(
      s.chapterCount,
      math.max(s.trackCount, s.episodeCount),
    );

    SerialGrowth? result;
    if (grew) {
      final oldEnd = existing.contentEnd;
      final newEnd = math.max(s.chaptersEnd, s.duration);
      // Chapters and audio files can arrive in separate payloads (the server
      // updates the file list first, chapter alignment follows). Count the
      // combined unit ceiling so the same new file is not counted once as a
      // track and again when its chapter lands.
      final addedChapters = math.max(0, newUnits - oldUnits);
      final addedSeconds = newEnd > oldEnd ? newEnd - oldEnd : 0.0;
      if (addedChapters > 0 || addedSeconds > 0) {
        if (existing.resumeAt <= 0 && oldEnd > 0) {
          existing.resumeAt = oldEnd;
          final oldLastStart = existing.lastChapterStart;
          existing.resumeFromLastOldChapter =
              existing.chapterCount > 0 && oldLastStart >= 0 && oldLastStart <= oldEnd
                  ? oldLastStart
                  : oldEnd;
        }
        existing.pendingChapters += addedChapters;
        existing.pendingSeconds += addedSeconds;
        existing.growthEvents++;
        existing.changedAt = DateTime.now().millisecondsSinceEpoch;
        existing.updateNoticeShown = false;
        existing.pendingNoticeVisible = true;
        existing.wasFinished =
            existing.wasFinished || isFinished || existing.caughtUp;
        existing.caughtUp = false;
        var autoFollowed = false;
        if (!existing.followed &&
            !existing.autoFollowDisabled &&
            PlayerSettings.serialFollowMode != 'manual' &&
            (hasProgress || existing.growthEvents >= 2)) {
          existing.followed = true;
          autoFollowed = true;
        }
        result = SerialGrowth(
          addedChapters: addedChapters,
          addedSeconds: addedSeconds,
          resumeAt: existing.resumeAt > 0 ? existing.resumeAt : oldEnd,
          autoFollowed: autoFollowed,
          contentEnd: newEnd,
          totalChapters: s.chapterCount,
        );
      }
    }

    // An authoritative full item can also shrink (a newly added file was
    // deleted again). Fold that back into the pending count and lower the
    // baseline so re-adding the file later is detected as fresh growth.
    // Layout/minified payloads have no file or episode list here, so they can
    // never shrink the baseline.
    var shrunk = false;
    if (!grew && (s.trackCount > 0 || s.episodeCount > 0)) {
      final oldEnd = existing.contentEnd;
      final newEnd = math.max(s.chaptersEnd, s.duration);
      final removedUnits = math.max(0, oldUnits - newUnits);
      final removedSeconds = oldEnd > newEnd ? oldEnd - newEnd : 0.0;
      if (removedUnits > 0 || removedSeconds > 30) {
        if (existing.hasPendingUpdate) {
          if (removedUnits > 0) {
            existing.pendingChapters =
                math.max(0, existing.pendingChapters - removedUnits);
          }
          if (removedSeconds > 0) {
            existing.pendingSeconds =
                math.max(0.0, existing.pendingSeconds - removedSeconds);
          }
          if (existing.pendingChapters == 0 &&
              existing.pendingSeconds <= 30) {
            _clearPending(existing);
          }
        }
        if (removedUnits > 0) {
          if (s.chapterCount > 0 &&
              s.chapterCount < existing.chapterCount) {
            existing.chapterCount = s.chapterCount;
          }
          if (s.trackCount > 0 && s.trackCount < existing.trackCount) {
            existing.trackCount = s.trackCount;
          }
          if (s.episodeCount > 0 &&
              s.episodeCount < existing.episodeCount) {
            existing.episodeCount = s.episodeCount;
          }
          if (s.chaptersEnd > 0 && s.chaptersEnd < existing.chaptersEnd) {
            existing.chaptersEnd = s.chaptersEnd;
          }
          if (s.duration > 0 && s.duration < existing.duration) {
            existing.duration = s.duration;
          }
        }
        shrunk = true;
      }
    }

    // Keep monotonic peaks for metadata/minified touches so a smaller repack
    // cannot hide later growth, and a partial payload cannot shrink the baseline.
    if (s.chapterCount > existing.chapterCount) {
      existing.chapterCount = s.chapterCount;
    }
    if (s.chaptersEnd > existing.chaptersEnd) {
      existing.chaptersEnd = s.chaptersEnd;
    }
    if (s.lastChapterStart > 0) {
      existing.lastChapterStart = s.lastChapterStart;
    }
    if (s.trackCount > existing.trackCount) {
      existing.trackCount = s.trackCount;
    }
    if (s.episodeCount > existing.episodeCount) {
      existing.episodeCount = s.episodeCount;
    }
    if (s.duration > existing.duration) existing.duration = s.duration;

    _scheduleSave();
    if (result != null || shrunk) notifyListeners();
    return result;
  }

  Future<void> setFollowed(
    String itemId,
    bool value, {
    Map<String, dynamic>? item,
    bool hasProgress = false,
    bool isFinished = false,
  }) async {
    if (itemId.length > 36) return;
    if (!_loaded) await ensureLoaded();
    if (item != null) {
      observeItem(
        itemId,
        item,
        hasProgress: hasProgress,
        isFinished: false,
      );
    }
    final existing = _items[itemId];
    if (existing == null) {
      _items[itemId] = SerialTrack(
        itemId: itemId,
        followed: value,
        autoFollowDisabled: !value,
        caughtUp: value && isFinished,
      );
    } else {
      existing.followed = value;
      existing.autoFollowDisabled = !value;
      if (value) {
        if (isFinished) existing.caughtUp = true;
      } else {
        existing.caughtUp = false;
        _clearPending(existing);
      }
    }
    _scheduleSave(immediate: true);
    notifyListeners();
  }

  void toggleFollow(
    String itemId, {
    Map<String, dynamic>? item,
    bool hasProgress = false,
  }) {
    final next = !isFollowed(itemId);
    unawaited(setFollowed(
      itemId,
      next,
      item: item,
      hasProgress: hasProgress,
    ));
  }

  /// Called whenever playback saves a local position: once the listener gets
  /// past the start of the new chapters the pending update is considered seen.
  void markProgress(String itemId, double position, double duration) {
    if (itemId.length > 36) return;
    final t = _items[itemId];
    if (t == null) return;
    if (t.hasPendingUpdate) {
      if (t.resumeAt > 0 && position > t.resumeAt + 5) {
        _clearPending(t);
        t.caughtUp = false;
        _scheduleSave();
        notifyListeners();
      }
      return;
    }
    if (t.caughtUp && duration > 0 && position < duration - 2) {
      t.caughtUp = false;
      _scheduleSave();
      notifyListeners();
    }
  }

  bool isCaughtUp(String itemId) =>
      itemId.length <= 36 && (_items[itemId]?.caughtUp ?? false);

  void markCaughtUp(String itemId) {
    if (itemId.length > 36) return;
    final t = _items[itemId];
    if (t == null) return;
    _clearPending(t);
    t.caughtUp = true;
    _scheduleSave();
    notifyListeners();
  }

  double? lastChapterStartFor(String itemId) {
    if (itemId.length > 36) return null;
    final t = _items[itemId];
    if (t == null || t.chapterCount <= 0) return null;
    return t.lastChapterStart;
  }

  double pendingStartFor(String itemId, {required bool fromLastOldChapter}) {
    if (itemId.length > 36) return 0;
    final t = _items[itemId];
    if (t == null || !t.hasPendingUpdate) return 0;
    return t.pendingStart(fromLastOldChapter: fromLastOldChapter);
  }

  void clearPending(String itemId) {
    final t = _items[itemId];
    if (t == null || !t.hasPendingUpdate) return;
    _clearPending(t);
    _scheduleSave();
    notifyListeners();
  }

  void _clearPending(SerialTrack t) {
    t.pendingChapters = 0;
    t.pendingSeconds = 0;
    t.resumeAt = 0;
    t.resumeFromLastOldChapter = -1;
    t.wasFinished = false;
    t.changedAt = 0;
    t.updateNoticeShown = false;
    t.pendingNoticeVisible = false;
  }

  void _scheduleSave({bool immediate = false}) {
    _dirty = true;
    _saveTimer?.cancel();
    if (immediate) {
      unawaited(_save());
    } else {
      _saveTimer = Timer(const Duration(milliseconds: 350), () {
        unawaited(_save());
      });
    }
  }

  Future<void> _save() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_dirty) return;
    _dirty = false;
    try {
      final payload = <String, dynamic>{
        for (final e in _items.entries) e.key: e.value.toJson(),
      };
      await ScopedPrefs.setString(_prefsKey, jsonEncode(payload));
    } catch (e) {
      _dirty = true;
      debugPrint('[Serial] failed to save tracking data: $e');
    }
  }

  Future<void> flush() => _save();
}
