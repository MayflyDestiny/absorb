import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'adaptive_modal.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/api_service.dart';
import '../services/download_service.dart';
import '../services/ebook_cache.dart';
import '../services/image_epub.dart';
import '../services/offline_source.dart';
import '../services/narration_service.dart';
import '../services/read_along_files.dart';
import '../services/scoped_prefs.dart';
import '../services/server_backend.dart';
import '../services/web_address.dart';
import 'comic_reader_view.dart';
import 'ebook_reader_view.dart';
import 'pdf_reader_view.dart';
import 'foliate_reader_view.dart';
import 'overlay_toast.dart';
import 'reader_frame.dart';

/// Lower-cased ebook format (no dot) for an ABS ebookFile. Shares the cache's
/// format-first derivation so the router, cache and readers can never disagree
/// on what a file is.
String ebookExt(Map<String, dynamic>? ebookFile) {
  if (ebookFile == null) return '';
  final ext = ebookExtFromFile(ebookFile);
  return ext.startsWith('.') ? ext.substring(1) : ext;
}

bool canReadEbook(Map<String, dynamic>? ebookFile) {
  if (ebookFile == null) return false;
  final ext = ebookExt(ebookFile);
  // BookOrbit unpacks CBR and CB7 on the server and sends the pages.
  if (comicEbookFormats.contains(ext) && ServerBackend.active.isBookOrbit) return true;
  return readableEbookFormats.contains(ext);
}

/// Opens a book's ebook at a highlight. A downloaded ebook opens from the
/// reader cache, so this works offline. [title] is looked up when not given.
Future<void> openHighlightInReader(
  BuildContext context, {
  required String itemId,
  required String cfi,
  String? title,
  bool playNarration = false,
}) =>
    _openReaderById(context, itemId: itemId, cfi: cfi, title: title, playNarration: playNarration);

/// Opens a book's ebook where reading left off, knowing only its id.
Future<void> openReaderForItem(BuildContext context, String itemId) =>
    _openReaderById(context, itemId: itemId);

Future<void> _openReaderById(
  BuildContext context, {
  required String itemId,
  String? cfi,
  String? title,
  bool playNarration = false,
}) async {
  final l = AppLocalizations.of(context)!;
  final api = context.read<AuthProvider>().apiService;
  var ebookFile = await cachedEbookFileFor(itemId);
  if ((ebookFile == null || title == null) && api != null) {
    final item = await api.getLibraryItem(itemId);
    ebookFile ??= resolveEbookFile(item);
    if (title == null) {
      final media = item?['media'] as Map<String, dynamic>? ?? {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      title = metadata['title'] as String?;
    }
  }
  if (!context.mounted) return;
  if (ebookFile == null) {
    showOverlayToast(
      context,
      api == null ? l.bookmarksNotConnected : l.noEbookFileFound,
      icon: Icons.menu_book_outlined,
    );
    return;
  }
  await openEbookReader(
    context,
    itemId: itemId,
    title: title ?? '',
    ebookFile: ebookFile,
    openAtCfi: cfi,
    playFromOpenCfi: playNarration,
  );
}

/// Routes an ebook to the right reader for its format, or toasts when the
/// format isn't supported in-app. [openAtCfi] jumps an EPUB straight to a
/// saved location (a highlight) instead of resuming where reading left off.
/// [findText] hands an EPUB a transcript to fuzzy-locate once it has loaded
/// (Find in ebook), with [findChapterHint] naming the audio chapter it came from.
Future<void> openEbookReader(
  BuildContext context, {
  required String itemId,
  required String title,
  required Map<String, dynamic> ebookFile,
  String? openAtCfi,
  String? findText,
  String? findChapterHint,
  double? findPositionSeconds,
  double? openAtAudioSeconds,
  bool startReadAlong = false,
  bool playFromOpenCfi = false,
}) async {
  final ext = ebookExt(ebookFile);
  final Widget viewer;
  final readerReady = Completer<void>();
  ({Color bg, Color fg})? paper;
  if (ext == 'epub') {
    final themeId = await ScopedPrefs.getString(EbookReaderView.themeKey) ?? '';
    if (!context.mounted) return;
    paper = readerPaper(context, themeId);
    viewer = _EpubGate(
      itemId: itemId,
      title: title,
      ebookFile: ebookFile,
      readerReady: readerReady.future,
      epubReader: (file) => EbookReaderView(
          itemId: itemId, title: title, ebookFile: file, openAtCfi: openAtCfi,
          findText: findText, findChapterHint: findChapterHint,
          findPositionSeconds: findPositionSeconds, openAtAudioSeconds: openAtAudioSeconds,
          startReadAlong: startReadAlong, playFromOpenCfi: playFromOpenCfi, themeId: themeId),
    );
  } else if (comicEbookFormats.contains(ext)) {
    viewer = ComicReaderView(itemId: itemId, title: title, ebookFile: ebookFile);
  } else if (ext == 'pdf') {
    viewer = PdfReaderView(itemId: itemId, title: title, ebookFile: ebookFile);
  } else if (foliateEbookFormats.contains(ext)) {
    viewer = FoliateReaderView(itemId: itemId, title: title, ebookFile: ebookFile);
  } else {
    showOverlayToast(context, AppLocalizations.of(context)!.readerFormatUnsupported,
        icon: Icons.menu_book_outlined);
    return;
  }
  final route = MaterialPageRoute<void>(
      builder: (_) => SolidPopups(
            child: ReaderFrame(
              title: title,
              paper: paper,
              onReady: () {
                if (!readerReady.isCompleted) readerReady.complete();
              },
              child: viewer,
            ),
          ));
  WebAddress.instance.opened(route, WebLocation.readerPopup(itemId));
  try {
    final closed = Navigator.of(context, rootNavigator: true).push(route);
    ReaderBars.instance.opened(route);
    await closed;
  } finally {
    ReaderBars.instance.closed(route);
    WebAddress.instance.closed(route);
  }
}

/// Gets an EPUB onto the phone, then opens it in the EPUB reader, or in the
/// comic reader when its pages are all pictures (a scanned or comic-style
/// book has no text to lay out, so the EPUB reader can only shrink it).
class _EpubGate extends StatefulWidget {
  final String itemId;
  final String title;
  final Map<String, dynamic> ebookFile;
  final Future<void> readerReady;
  final Widget Function(Map<String, dynamic> ebookFile) epubReader;

  const _EpubGate({
    required this.itemId,
    required this.title,
    required this.ebookFile,
    required this.readerReady,
    required this.epubReader,
  });

  @override
  State<_EpubGate> createState() => _EpubGateState();
}

class _EpubGateState extends State<_EpubGate> {
  bool _decided = false;
  File? _imageEpub;
  late Map<String, dynamic> _ebookFile = widget.ebookFile;
  final Completer<void> _disposed = Completer<void>();

  @override
  void dispose() {
    if (!_disposed.isCompleted) _disposed.complete();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _decide();
  }

  // Any failure here falls through to the EPUB reader, which fetches the
  // file again and shows its own error.
  Future<void> _decide() async {
    File? imageEpub;
    try {
      final api = context.read<AuthProvider>().apiService;
      // Offline, the read-along copy's lookup can only wait out its timeout -
      // and its fallback (the last fetched details) is exactly what it would
      // end up using anyway.
      final offline = context.read<LibraryProvider>().isOffline;
      if (api is BookOrbitApiService && !offline) {
        final readAlong = await api.readAlongReaderFile(widget.itemId);
        if (readAlong != null && readAlong['ino'] != widget.ebookFile['ino']) {
          debugPrint('[EbookRouter] ${widget.itemId}: opening the read along EPUB ${readAlong['ino']} '
              'instead of ${widget.ebookFile['ino']}');
          _ebookFile = readAlong;
        }
      } else if (api != null) {
        // An Audiobookshelf read along found beside the primary EPUB, for a
        // book opened from somewhere that only knew the primary.
        final readAlong = ReadAlongFiles.fileFor(widget.itemId);
        if (readAlong != null && readAlong['ino'] != widget.ebookFile['ino']) {
          debugPrint('[EbookRouter] ${widget.itemId}: opening the read along EPUB ${readAlong['ino']} '
              'instead of ${widget.ebookFile['ino']}');
          _ebookFile = readAlong;
        } else if (!ReadAlongFiles.looked(widget.itemId)) {
          // A book not looked into yet gets its look in the background once
          // the reader has painted its first page: a cached book must open at
          // once, and the EPUB scan must not race the first page's Range
          // reads. A reader closed before that never starts the scan.
          unawaited(_lookForReadAlongAfterReady(api));
        }
      }
      // The image-book check needs a real file, and a book with no local copy
      // must not be pulled down just for it - the EPUB reader streams such a
      // book instead, and this check runs once a copy exists. A content-URI
      // export is skipped too: its descriptor is opened (and owned) by the
      // source resolver, so only a plain-path export counts here.
      final cached = await ebookCacheFileFor(widget.itemId, _ebookFile);
      File? localFile;
      if (cached.existsSync() && await cached.length() > 0) {
        localFile = cached;
      } else {
        final refs = await DownloadService().savedEbookVersionRefs(widget.itemId);
        final uri = refs[ebookVersionKey(_ebookFile)]?.uri;
        if (uri != null && !isContentUri(uri)) {
          final f = File(uri);
          if (f.existsSync() && await f.length() > 0) localFile = f;
        }
      }
      if (api != null && localFile != null) {
        final pages = await imageEpubPageCount(localFile);
        if (pages > 0) {
          debugPrint('[EbookRouter] ${widget.itemId} is $pages page pictures - opening as a comic');
          imageEpub = localFile;
        }
      }
    } catch (e) {
      debugPrint('[EbookRouter] image check skipped for ${widget.itemId}: $e');
    }
    if (!mounted) return;
    setState(() { _imageEpub = imageEpub; _decided = true; });
    if (imageEpub != null) ReaderFrame.ready(context);
  }

  Future<void> _lookForReadAlongAfterReady(ApiService api) async {
    await Future.any<void>([widget.readerReady, _disposed.future]);
    if (!mounted) return;
    // Let the first page settle its Range reads before scanning EPUBs.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    await _lookForReadAlong(api);
  }

  Future<void> _lookForReadAlong(ApiService api) async {
    try {
      // Reuse the item the detail sheet already fetched (or the disk cache);
      // fall back to the light endpoint. The old default expanded fetch was a
      // multi-MB payload competing with the first page's Range reads.
      var item = await api.getCachedLibraryItem(widget.itemId);
      if (!mounted) return;
      item ??= await api
          .getLibraryItem(widget.itemId, expanded: false)
          .timeout(const Duration(seconds: 12));
      if (!mounted || item == null) return;
      if (NarrationService.instance.hasReadAlongToLookFor(api, item)) {
        await NarrationService.instance
            .findReadAlong(api, item, cancelled: () => !mounted)
            .timeout(const Duration(seconds: 12));
      } else {
        await ReadAlongFiles.remember(widget.itemId, checked: const []);
      }
    } catch (e) {
      debugPrint('[EbookRouter] ${widget.itemId}: read along look did not finish: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_decided) return const SizedBox.expand();
    final imageEpub = _imageEpub;
    if (imageEpub != null) {
      return ComicReaderView(
        itemId: widget.itemId,
        title: widget.title,
        ebookFile: _ebookFile,
        imageEpub: imageEpub,
      );
    }
    return widget.epubReader(_ebookFile);
  }
}
