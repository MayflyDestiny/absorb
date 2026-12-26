import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'absorbing_repair_core.dart';
export 'absorbing_repair_core.dart';

/// Every item of [libraryId], paging through the library endpoint until the
/// server's `total` is reached. Used by the repair scans; failures stop the
/// walk and return what was already fetched.
Future<List<Map<String, dynamic>>> fetchLibraryItemsForRepair(
  ApiService api,
  String libraryId, {
  int pageSize = 100,
  int maxPages = 30,
}) async {
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (var page = 0; page < maxPages; page++) {
    final data = await api.getLibraryItems(
      libraryId,
      page: page,
      limit: pageSize,
      sort: 'media.metadata.title',
      desc: 0,
      expanded: false,
    );
    if (data == null) break;
    final results = (data['results'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    for (final r in results) {
      final id = r['id'] as String?;
      if (id != null && seen.add(id)) out.add(r);
    }
    final total = (data['total'] as num?)?.toInt();
    if (results.isEmpty) break;
    if (total != null && out.length >= total) break;
    if (total == null && results.length < pageSize) break;
  }
  return out;
}

/// Find valid server items that match [oldItem] in [libraryId]. Matching
/// shelf rows are fetched in full so a candidate is only returned when the
/// server still has it (404 rows are dropped) and it carries audio files.
Future<List<RepairBookCandidate>> findRepairCandidates(
  ApiService api, {
  required Map<String, dynamic>? oldItem,
  required String libraryId,
  String? oldId,
  List<Map<String, dynamic>>? libraryItems,
}) async {
  if (oldItem == null) return const [];
  final list =
      libraryItems ?? await fetchLibraryItemsForRepair(api, libraryId);
  final exclude = oldId ?? oldItem['id'] as String?;
  final hits = <({String id, BookMatchKind kind})>[];
  for (final e in list) {
    final id = e['id'] as String?;
    if (id == null || id == exclude) continue;
    final kind = matchBookForRepair(oldItem, e);
    if (kind != null) hits.add((id: id, kind: kind));
  }
  if (hits.isEmpty) return const [];
  final oldHasAudio = repairAudioTracksOf(oldItem).isNotEmpty;
  final out = <RepairBookCandidate>[];
  for (final h in hits) {
    final full = await api.getLibraryItem(h.id, expanded: true);
    if (full == null) {
      // 404: a stale shelf row is not a valid replacement.
      continue;
    }
    final kind = matchBookForRepair(oldItem, full) ?? h.kind;
    final tracks = repairAudioTracksOf(full);
    if (oldHasAudio && tracks.isEmpty) continue;
    if ((full['media'] as Map?)?['metadata'] == null) continue;
    out.add(RepairBookCandidate(item: full, matchKind: kind));
  }
  out.sort((a, b) {
    if (a.matchKind != b.matchKind) {
      return a.matchKind == BookMatchKind.path ? -1 : 1;
    }
    final aa = (a.item['addedAt'] as num?)?.toInt() ?? 0;
    final bb = (b.item['addedAt'] as num?)?.toInt() ?? 0;
    return bb.compareTo(aa);
  });
  return out;
}

/// Run a scan/repair flow with logging so exported logs show exactly what
/// was matched and where the listening position moved.
void debugLogRepair(String message) => debugPrint('[Repair] $message');
