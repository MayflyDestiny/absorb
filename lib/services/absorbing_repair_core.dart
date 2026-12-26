/// Pure Dart helpers for the Absorbing / library repair flows.
///
/// Kept free of Flutter imports so the matching, duplicate detection and
/// position-mapping rules can be exercised by plain Dart scripts/tests.
library;

/// Why a server item is taken to be the same book as a missing one.
enum BookMatchKind {
  /// Same library folder path (`path`) - the strongest signal.
  path,

  /// Same title + subtitle and a shared author.
  titleAuthor,
}

/// The identity fields a library item is matched on when looking for the
/// replacement of an entry the server no longer has.
class BookRepairIdentity {
  final String title;
  final String subtitle;
  final String authorName;
  final String path;
  final Set<String> authorKeys;
  final Set<String> titleKeys;
  final Set<String> subtitleKeys;

  const BookRepairIdentity._({
    required this.title,
    required this.subtitle,
    required this.authorName,
    required this.path,
    required this.authorKeys,
    required this.titleKeys,
    required this.subtitleKeys,
  });

  factory BookRepairIdentity.fromItem(Map<String, dynamic>? item) {
    final media = item?['media'];
    final metadata = media is Map ? media['metadata'] : null;
    final map = metadata is Map ? metadata : const {};
    final title = (map['title'] as String?)?.trim() ?? '';
    final subtitle = (map['subtitle'] as String?)?.trim() ?? '';
    final authorName = (map['authorName'] as String?)?.trim() ?? '';
    final path = (item?['path'] as String?)?.trim() ?? '';

    final authorKeys = <String>{};
    void addAuthor(String? value) {
      final n = normalizeRepairText(value);
      if (n.isEmpty) return;
      authorKeys.add(n);
      // "A & B" / "A, B" are common ways of storing several authors in one
      // field; split so a reorder or separator change still matches.
      for (final part in n.split(RegExp(r'\s*(?:,|，|&|＆|/|、|\band\b)\s*'))) {
        if (part.isNotEmpty) authorKeys.add(part);
      }
    }

    addAuthor(authorName);
    final authors = map['authors'];
    if (authors is List) {
      for (final a in authors) {
        if (a is Map) addAuthor(a['name']?.toString());
      }
    }

    return BookRepairIdentity._(
      title: title,
      subtitle: subtitle,
      authorName: authorName,
      path: path,
      authorKeys: authorKeys,
      titleKeys: {
        normalizeRepairText(title),
      }..removeWhere((e) => e.isEmpty),
      subtitleKeys: {
        normalizeRepairText(subtitle),
      }..removeWhere((e) => e.isEmpty),
    );
  }

  bool get hasTitle => titleKeys.isNotEmpty;

  String get normalizedPath => normalizeRepairText(path)
      .replaceAll('\\', '/')
      .replaceAll(RegExp(r'/+'), '/')
      .replaceAll(RegExp(r'/$'), '');
}

/// Lower-case, trim and collapse whitespace; used for every identity compare
/// so punctuation/case differences between the old cache and a fresh server
/// item do not stop a match.
String normalizeRepairText(String? value) => (value ?? '')
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ');

/// Whether [candidate] is the same book as [original], and how it matched.
/// A missing item matches a valid new item when they share a non-empty
/// library folder path, or when title + subtitle and at least one author
/// match. Title/subtitle alone (no author on either side) is not enough.
BookMatchKind? matchBookForRepair(
  Map<String, dynamic>? original,
  Map<String, dynamic>? candidate,
) {
  if (original == null || candidate == null) return null;
  final oldId = original['id'] as String?;
  final newId = candidate['id'] as String?;
  if (oldId != null && newId != null && oldId == newId) return null;

  final a = BookRepairIdentity.fromItem(original);
  final b = BookRepairIdentity.fromItem(candidate);

  if (a.normalizedPath.isNotEmpty &&
      b.normalizedPath.isNotEmpty &&
      a.normalizedPath == b.normalizedPath) {
    return BookMatchKind.path;
  }

  final sameTitle = a.hasTitle &&
      b.hasTitle &&
      a.titleKeys.intersection(b.titleKeys).isNotEmpty &&
      a.subtitleKeys.length == b.subtitleKeys.length &&
      a.subtitleKeys.containsAll(b.subtitleKeys);
  if (!sameTitle) return null;

  final sameAuthor = a.authorKeys.isNotEmpty &&
      b.authorKeys.isNotEmpty &&
      a.authorKeys.intersection(b.authorKeys).isNotEmpty;
  return sameAuthor ? BookMatchKind.titleAuthor : null;
}

/// One audio file row as found in `media.audioFiles`.
class RepairAudioTrack {
  final int position;
  final String ino;
  final double duration;
  final String path;

  const RepairAudioTrack({
    required this.position,
    required this.ino,
    required this.duration,
    required this.path,
  });

  String get key => ino.isNotEmpty
      ? 'ino:$ino'
      : (path.isNotEmpty ? 'path:$path' : 'pos:$position');
}

/// Duplicate rows in `media.audioFiles`: several entries pointing at the same
/// physical file (same `ino`, or same metadata path when ino is missing).
class DuplicateTracksInfo {
  final int totalTracks;
  final int duplicateGroups;
  final int extraTracks;

  const DuplicateTracksInfo({
    required this.totalTracks,
    required this.duplicateGroups,
    required this.extraTracks,
  });

  bool get hasDuplicates => duplicateGroups > 0;
}

/// Sorted `media.audioFiles` of [item]. Returns empty when the item carries
/// no file list (minified shelf payloads do not keep it).
List<RepairAudioTrack> repairAudioTracksOf(Map<String, dynamic>? item) {
  final media = item?['media'];
  final raw = media is Map ? media['audioFiles'] : null;
  if (raw is! List) return const [];
  final indexed = <(int, Map)>[];
  for (var i = 0; i < raw.length; i++) {
    final f = raw[i];
    if (f is! Map) continue;
    final idx = (f['index'] as num?)?.toInt() ?? i;
    indexed.add((idx, f));
  }
  indexed.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (var i = 0; i < indexed.length; i++)
      RepairAudioTrack(
        position: i,
        ino: indexed[i].$2['ino']?.toString() ?? '',
        duration: (indexed[i].$2['duration'] as num?)?.toDouble() ?? 0,
        path: (indexed[i].$2['metadata'] is Map
                ? (indexed[i].$2['metadata'] as Map)['path']?.toString()
                : null) ??
            '',
      ),
  ];
}

DuplicateTracksInfo findDuplicateAudioTracks(Map<String, dynamic>? item) {
  final tracks = repairAudioTracksOf(item);
  final counts = <String, int>{};
  for (final t in tracks) {
    counts[t.key] = (counts[t.key] ?? 0) + 1;
  }
  final dups = counts.entries.where((e) => e.value > 1).toList();
  final extra = dups.fold<int>(0, (sum, e) => sum + e.value - 1);
  return DuplicateTracksInfo(
    totalTracks: tracks.length,
    duplicateGroups: dups.length,
    extraTracks: extra,
  );
}

/// Ordered, de-duplicated inode values for an IN-PLACE repair of [item], or
/// null when the item has no duplicate rows or cannot use the tracks API.
///
/// ABS's `PATCH /api/items/:id/tracks` addresses audio files by `ino` only, so
/// every surviving track must carry one; duplicate groups that only share a
/// metadata path (or rows with no inode at all) have to keep the destructive
/// delete+rescan fallback. At least two unique tracks are needed because the
/// caller writes one fewer track than the scan expects, which is what makes
/// the scanner recalculate duration and chapters.
List<String>? repairInPlaceInos(Map<String, dynamic>? item) {
  if (!findDuplicateAudioTracks(item).hasDuplicates) return null;
  final tracks = repairAudioTracksOf(item);
  final seen = <String>{};
  final inos = <String>[];
  for (final t in tracks) {
    if (t.ino.isEmpty) return null;
    if (seen.add(t.ino)) inos.add(t.ino);
  }
  if (inos.length < 2 || inos.length == tracks.length) return null;
  return inos;
}

/// Result of mapping an old playback position onto a rebuilt item's timeline.
class PositionMigration {
  final double currentTime;
  final double duration;
  final bool matchedByIno;
  final bool matchedByChapter;
  final String? oldIno;
  final int? oldTrackNumber;
  final int? newTrackNumber;
  final int oldTrackCount;
  final int newTrackCount;
  final double oldTime;
  final String? oldChapterTitle;
  final String? newChapterTitle;

  const PositionMigration({
    required this.currentTime,
    required this.duration,
    required this.matchedByIno,
    required this.matchedByChapter,
    required this.oldIno,
    required this.oldTrackNumber,
    required this.newTrackNumber,
    required this.oldTrackCount,
    required this.newTrackCount,
    required this.oldTime,
    required this.oldChapterTitle,
    required this.newChapterTitle,
  });

  double get shiftSeconds => currentTime - oldTime;

  String describe() {
    final by = matchedByIno
        ? 'inode ${oldIno ?? '?'} (#$oldTrackNumber -> #$newTrackNumber)'
        : matchedByChapter
            // Never log chapter titles: logs are user-shareable.
            ? 'chapter match'
            : 'proportional fallback';
    return 'position ${oldTime.toStringAsFixed(1)}s -> '
        '${currentTime.toStringAsFixed(1)}s ($by, '
        'tracks $oldTrackCount -> $newTrackCount)';
  }
}

List<Map<String, dynamic>> _chaptersOf(Map<String, dynamic>? item) {
  final media = item?['media'];
  final raw = media is Map ? media['chapters'] : null;
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

double _mediaDurationOf(Map<String, dynamic>? item, double fallback) {
  final media = item?['media'];
  final d = media is Map ? (media['duration'] as num?)?.toDouble() : null;
  if (d != null && d > 0) return d;
  final sum = repairAudioTracksOf(item)
      .fold<double>(0, (acc, t) => acc + (t.duration > 0 ? t.duration : 0));
  return sum > 0 ? sum : fallback;
}

/// Map [oldCurrentTime] from the [oldItem] timeline to [newItem].
///
/// The primary key is the audio file's `ino`: the server keeps the same `ino`
/// for a physical file across a delete + re-add, so the track that was
/// playing can be found in the rebuilt list and the offset inside it carried
/// over. That matters when duplicate track rows sat before the current one -
/// a raw seconds copy would land minutes away from the same chapter.
///
/// When the file was re-encoded or the list is unavailable, fall back to the
/// chapter title at the old position, then to a proportional scaling.
PositionMigration computePositionMigration({
  required Map<String, dynamic>? oldItem,
  required Map<String, dynamic>? newItem,
  required double oldCurrentTime,
  required double oldDuration,
  bool oldFinished = false,
  List<dynamic>? manifestFiles,
}) {
  final oldTracks = _repairOldTracks(oldItem, manifestFiles);
  final newTracks = repairAudioTracksOf(newItem);
  final fallbackOldDuration = oldDuration > 0 ? oldDuration : oldCurrentTime;
  final oldTotal = _mediaDurationOf(oldItem, fallbackOldDuration);
  final newDuration = _mediaDurationOf(newItem, oldTotal);
  final oldChapters = _chaptersOf(oldItem);
  final newChapters = _chaptersOf(newItem);

  final oldTime = oldCurrentTime
      .clamp(0.0, oldTotal > 0 ? oldTotal : double.infinity)
      .toDouble();

  int? oldIdx;
  double oldTrackStart = 0;
  if (oldTracks.isNotEmpty) {
    var acc = 0.0;
    oldIdx = oldTracks.length - 1;
    for (var i = 0; i < oldTracks.length; i++) {
      final dur = oldTracks[i].duration > 0 ? oldTracks[i].duration : 0.0;
      if (oldTime < acc + dur || i == oldTracks.length - 1) {
        oldIdx = i;
        oldTrackStart = acc;
        break;
      }
      acc += dur;
    }
  }

  // Chapter at the old time, used for the report and as the first fallback.
  Map<String, dynamic>? oldChapterAt(double t) {
    if (oldChapters.isEmpty) return null;
    Map<String, dynamic>? last;
    for (final c in oldChapters) {
      final start = (c['start'] as num?)?.toDouble() ?? 0;
      final end = (c['end'] as num?)?.toDouble();
      if (t < start) break;
      last = c;
      if (end == null || t < end) return c;
    }
    return last;
  }

  final oldChapter = oldChapterAt(oldTime);
  final oldChapterTitle = oldChapter?['title']?.toString();
  double newTime;
  bool matchedByIno = false;
  bool matchedByChapter = false;
  int? newTrackNumber;
  String? oldIno;

  if (oldIdx != null && oldIdx < oldTracks.length) {
    oldIno = oldTracks[oldIdx].ino;
    final oldDur = oldTracks[oldIdx].duration;
    final offset = oldDur > 0
        ? (oldTime - oldTrackStart).clamp(0.0, oldDur).toDouble()
        : (oldTime - oldTrackStart);

    if (oldIno.isNotEmpty && newTracks.isNotEmpty) {
      final newIdx = newTracks.indexWhere((t) => t.ino == oldIno);
      if (newIdx >= 0) {
        var start = 0.0;
        for (var i = 0; i < newIdx; i++) {
          final d = newTracks[i].duration;
          if (d > 0) start += d;
        }
        final newTrackDur = newTracks[newIdx].duration;
        final clampedOffset =
            newTrackDur > 0 ? offset.clamp(0.0, newTrackDur).toDouble() : offset;
        newTime = start + clampedOffset;
        matchedByIno = true;
        newTrackNumber = newIdx + 1;
      } else {
        newTime = _fallbackPosition(
          oldTime: oldTime,
          oldTotal: oldTotal,
          newDuration: newDuration,
          oldChapter: oldChapter,
          oldChapters: oldChapters,
          newChapters: newChapters,
          onChapter: () => matchedByChapter = true,
        );
      }
    } else {
      newTime = _fallbackPosition(
        oldTime: oldTime,
        oldTotal: oldTotal,
        newDuration: newDuration,
        oldChapter: oldChapter,
        oldChapters: oldChapters,
        newChapters: newChapters,
        onChapter: () => matchedByChapter = true,
      );
    }
  } else {
    newTime = _fallbackPosition(
      oldTime: oldTime,
      oldTotal: oldTotal,
      newDuration: newDuration,
      oldChapter: oldChapter,
      oldChapters: oldChapters,
      newChapters: newChapters,
      onChapter: () => matchedByChapter = true,
    );
  }

  if (oldFinished && newDuration > 0) {
    // A finished book stays finished at the end of the rebuilt timeline.
    newTime = newDuration;
  }
  if (newDuration > 0) {
    newTime = newTime.clamp(0.0, newDuration).toDouble();
  } else if (newTime < 0) {
    newTime = 0;
  }

  final newChapter = oldChapterTitle == null
      ? null
      : _findChapterByTitle(newChapters, oldChapterTitle);

  return PositionMigration(
    currentTime: newTime,
    duration: newDuration > 0 ? newDuration : oldTotal,
    matchedByIno: matchedByIno,
    matchedByChapter: matchedByChapter,
    oldIno: oldIno,
    oldTrackNumber: oldIdx == null ? null : oldIdx + 1,
    newTrackNumber: newTrackNumber,
    oldTrackCount: oldTracks.length,
    newTrackCount: newTracks.length,
    oldTime: oldTime,
    oldChapterTitle: oldChapterTitle,
    newChapterTitle: newChapter?['title']?.toString(),
  );
}

List<RepairAudioTrack> _repairOldTracks(
  Map<String, dynamic>? oldItem,
  List<dynamic>? manifestFiles,
) {
  final fromItem = repairAudioTracksOf(oldItem);
  if (fromItem.isNotEmpty || manifestFiles == null) return fromItem;
  final out = <RepairAudioTrack>[];
  for (var i = 0; i < manifestFiles.length; i++) {
    final f = manifestFiles[i];
    if (f is! Map) continue;
    out.add(RepairAudioTrack(
      position: out.length,
      ino: f['ino']?.toString() ?? '',
      duration: (f['duration'] as num?)?.toDouble() ?? 0,
      path: '',
    ));
  }
  return out;
}

double _fallbackPosition({
  required double oldTime,
  required double oldTotal,
  required double newDuration,
  required Map<String, dynamic>? oldChapter,
  required List<Map<String, dynamic>> oldChapters,
  required List<Map<String, dynamic>> newChapters,
  required void Function() onChapter,
}) {
  final title = oldChapter?['title']?.toString();
  if (title != null && title.trim().isNotEmpty) {
    final match = _findChapterByTitle(newChapters, title);
    if (match != null) {
      final oldStart = (oldChapter?['start'] as num?)?.toDouble() ?? 0;
      final newStart = (match['start'] as num?)?.toDouble() ?? 0;
      onChapter();
      return newStart + (oldTime - oldStart);
    }
  }
  if (oldTotal <= 0 || newDuration <= 0) return oldTime;
  return (oldTime / oldTotal).clamp(0.0, 1.0) * newDuration;
}

Map<String, dynamic>? _findChapterByTitle(
  List<Map<String, dynamic>> chapters,
  String title,
) {
  final want = normalizeRepairText(title);
  if (want.isEmpty) return null;
  for (final c in chapters) {
    if (normalizeRepairText(c['title']?.toString()) == want) return c;
  }
  return null;
}

/// A valid server item that looks like the book a missing entry used to be.
class RepairBookCandidate {
  final Map<String, dynamic> item;
  final BookMatchKind matchKind;

  const RepairBookCandidate({required this.item, required this.matchKind});

  String get id => item['id'] as String? ?? '';
  String get title =>
      ((item['media'] as Map?)?['metadata'] as Map?)?['title']?.toString() ??
      '';
  String get subtitle =>
      ((item['media'] as Map?)?['metadata'] as Map?)?['subtitle']?.toString() ??
      '';
  String get author =>
      ((item['media'] as Map?)?['metadata'] as Map?)?['authorName']
              ?.toString() ??
      '';
  String get path => item['path']?.toString() ?? '';
  int get trackCount => repairAudioTracksOf(item).length;
  DuplicateTracksInfo get duplicates => findDuplicateAudioTracks(item);
  double get duration => _mediaDurationOf(item, 0);
}

/// One invalid (server-404) entry still shown in Absorbing.
class MissingAbsorbingEntry {
  final String oldId;
  final Map<String, dynamic>? oldItem;
  final bool inAbsorbing;
  final double currentTime;
  final double duration;
  final bool isFinished;
  final int oldTrackCount;
  final List<RepairBookCandidate> candidates;

  const MissingAbsorbingEntry({
    required this.oldId,
    required this.oldItem,
    required this.inAbsorbing,
    required this.currentTime,
    required this.duration,
    required this.isFinished,
    required this.oldTrackCount,
    required this.candidates,
  });

  String get title =>
      ((oldItem?['media'] as Map?)?['metadata'] as Map?)?['title']?.toString() ??
      '';
  String get subtitle =>
      ((oldItem?['media'] as Map?)?['metadata'] as Map?)?['subtitle']
              ?.toString() ??
      '';
  String get author =>
      ((oldItem?['media'] as Map?)?['metadata'] as Map?)?['authorName']
              ?.toString() ??
      '';
}


/// What else besides the listening position was carried over to the new item.
class RepairMigrationExtras {
  final int bookmarks;
  final bool ebookProgress;
  final int ebookAnnotations;
  final bool download;

  const RepairMigrationExtras({
    this.bookmarks = 0,
    this.ebookProgress = false,
    this.ebookAnnotations = 0,
    this.download = false,
  });
}

/// Result of migrating a stale entry: the mapped audio position plus the
/// extras that moved with it.
class RepairMigrationResult {
  final PositionMigration position;
  final RepairMigrationExtras extras;

  const RepairMigrationResult({
    required this.position,
    required this.extras,
  });
}
