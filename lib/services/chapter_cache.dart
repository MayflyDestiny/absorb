import 'json_file_cache.dart';

class ChapterCacheMeta {
  final List<dynamic> chapters;
  final int? updatedAt;
  final bool ebookKnown;
  final Map<String, dynamic>? ebookFile;
  const ChapterCacheMeta({
    required this.chapters,
    required this.updatedAt,
    required this.ebookKnown,
    required this.ebookFile,
  });
}

/// One item's chapter list, cached on its own.
///
/// The full item payload (`library_item|<id>`) carries audio files, ebook
/// entries and more; the chapter list itself is a few KB. Keeping it under its
/// own key lets a book whose full item was never cached paint its chapters
/// straight away while the expanded fetch runs in the background.
class ChapterCache {
  ChapterCache._();

  static String keyFor(String itemId) => 'chapters|$itemId';

  /// The cached chapters, or null when this book never had its item fetched.
  /// Callers treat it as a first paint, not as the source of truth: the
  /// expanded fetch always replaces it, and `item_updated` sits on the same
  /// invalidation path as the item cache.
  static Future<List<dynamic>?> read(String itemId) async {
    final map = await JsonFileCache.readMap(keyFor(itemId));
    final chapters = map?['chapters'];
    return chapters is List && chapters.isNotEmpty ? chapters : null;
  }

  /// Chapters plus the item's ebook availability, when that was recorded
  /// alongside them. [ebookKnown] is false for entries written before the
  /// ebook field existed.
  static Future<ChapterCacheMeta?> readMeta(String itemId) async {
    final map = await JsonFileCache.readMap(keyFor(itemId));
    if (map == null) return null;
    final chapters = map['chapters'];
    if (chapters is! List || chapters.isEmpty) return null;
    final known = map.containsKey('ebookFile');
    final raw = map['ebookFile'];
    return ChapterCacheMeta(
      chapters: chapters,
      updatedAt: (map['updatedAt'] as num?)?.toInt(),
      ebookKnown: known,
      ebookFile: raw is Map ? Map<String, dynamic>.from(raw) : null,
    );
  }

  static Future<void> write(
    String itemId,
    int? updatedAt,
    List<dynamic> chapters, {
    Map<String, dynamic>? ebookFile,
    bool ebookKnown = true,
  }) async {
    if (chapters.isEmpty) return;
    final data = <String, dynamic>{
      'updatedAt': updatedAt ?? 0,
      'chapters': chapters,
    };
    // Omit the key when the caller cannot tell whether the item has an ebook:
    // readMeta reports ebookKnown=false and the card still fetches the full
    // item to find out.
    if (ebookKnown) data['ebookFile'] = ebookFile;
    await JsonFileCache.write(keyFor(itemId), data);
  }

  /// Playback seeds the chapter cache before any full item fetch lands, so a
  /// cold-start card can paint chapter titles/progress straight away. Only
  /// fills a missing entry: an existing one came from the full item and may
  /// already carry the item's `updatedAt` and ebook knowledge.
  static Future<void> seedFromPlayback(
    String itemId,
    List<dynamic> chapters,
  ) async {
    if (chapters.isEmpty) return;
    try {
      if (await readMeta(itemId) != null) return;
      await write(itemId, 0, chapters, ebookKnown: false);
    } catch (_) {}
  }

  static Future<void> invalidate(String itemId) =>
      JsonFileCache.invalidate(keyFor(itemId));
}
