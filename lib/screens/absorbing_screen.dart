import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerCallback;
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../services/chromecast_service.dart';
import '../services/cover_blur_cache.dart';
import '../services/cover_palette_cache.dart';
import '../services/download_service.dart';
import '../services/queue_download_policy.dart';
import '../services/scoped_prefs.dart';
import '../utils/cover_accent.dart';
import '../widgets/absorb_page_header.dart';
import '../main.dart' show flatNotifier, rootNavigatorKey;
import '../widgets/cover_glow.dart';
import '../widgets/absorbing_card.dart';
import '../widgets/book_details_card.dart';
import '../utils/phone_sideways.dart';
import '../widgets/expressive.dart';
import '../widgets/glass_look.dart';
import '../widgets/refresh_spin_icon.dart';
import '../services/full_screen.dart';
import '../services/mini_window.dart';
import '../widgets/offline_status_icon.dart';
import '../widgets/overlay_toast.dart';
import '../widgets/series_books_sheet.dart';
import '../widgets/playlist_detail_sheet.dart';
import '../widgets/collection_detail_sheet.dart';
import '../widgets/episode_list_sheet.dart';
import '../widgets/stable_cached_network_image.dart'
    show coverCacheIdentity;
import '../l10n/app_localizations.dart';
import '../services/wording.dart';
import '../utils/desktop_workspace.dart';
import '../utils/haptics.dart';

const double _kAbsorbingDesktopPanelRailWidth = 48;
const double _kAbsorbingDesktopPanelDividerWidth = 1;
const double _kAbsorbingDesktopPlayerHorizontalPadding = 24;

double absorbingQueuePaneWidth(double paneWidth) =>
    (paneWidth * 0.32).clamp(340.0, 400.0).toDouble();

double absorbingDesktopPlayerLayoutWidth(double paneWidth) =>
    (paneWidth -
            absorbingQueuePaneWidth(paneWidth) -
            _kAbsorbingDesktopPanelRailWidth -
            _kAbsorbingDesktopPanelDividerWidth -
            _kAbsorbingDesktopPlayerHorizontalPadding)
        .clamp(0.0, double.infinity)
        .toDouble();

bool shouldUseCompactAbsorbingSidePanel(double paneWidth) =>
    absorbingDesktopPlayerLayoutWidth(paneWidth) <
    kAbsorbingDesktopRowLayoutWidth;

bool shouldOpenAbsorbingSidePanelByDefault(double paneWidth) =>
    !shouldUseCompactAbsorbingSidePanel(paneWidth);

enum DesktopAbsorbingPanelTab { chapters, queue }

class AbsorbingScreen extends StatefulWidget {
  const AbsorbingScreen({super.key});

  /// Global key for accessing the absorbing screen state
  static final globalKey = GlobalKey<_AbsorbingScreenState>();

  /// Scroll to the currently playing book card
  static void scrollToActive() {
    globalKey.currentState?._scrollToActiveCard();
  }

  /// Open the Manage Queue sheet from outside the screen (the nav-tab hold
  /// shortcut). Returns false when the screen hasn't been built yet, so the
  /// caller can switch to the tab and try again.
  static bool openQueueManager(BuildContext context) {
    final state = globalKey.currentState;
    if (state == null || !state.mounted) return false;
    final lib = context.read<LibraryProvider>();
    state._showReorderSheet(state.context, lib, state._getAbsorbingBooks(lib));
    return true;
  }

  /// Scroll to the first card (used when re-tapping the Absorbing tab)
  static void scrollToFirst() {
    final state = globalKey.currentState;
    if (state != null && state._pageController.hasClients) {
      state._pageController.animateToPage(0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    }
  }

  /// Puts a card still on its way to the front there at once, for when
  /// something is covering the move.
  static void landFront() {
    final state = globalKey.currentState;
    if (state == null || state._movingKey == null) return;
    state._frontMove.stop();
    state._finishFrontMove();
  }

  static void showPlaying() {}

  @override
  State<AbsorbingScreen> createState() => _AbsorbingScreenState();
}

class _AbsorbingScreenState extends State<AbsorbingScreen>
    with SingleTickerProviderStateMixin {
  final _player = AudioPlayerService();
  // viewportFraction is fixed at construction time, so we swap controllers
  // when orientation changes (preserving the current page index).
  PageController _pageController = PageController(viewportFraction: 0.92);

  final GlobalKey _cardAreaKey = GlobalKey();
  int _cardCount = 0;

  /// The middle card's place, for a book's details to open in.
  Rect? _cardSlot() {
    if (!mounted) return null;
    final box = _cardAreaKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final area = box.localToGlobal(Offset.zero) & box.size;
    if (PhoneSideways.of(context)) return area;
    final edgeToEdge = _pageController.viewportFraction > 0.92;
    final width = _cardCount == 1 ? area.width : area.width * _pageController.viewportFraction;
    final vPad = edgeToEdge ? 0.0 : (area.height * 0.01).clamp(2.0, 16.0);
    return Rect.fromCenter(
      center: area.center,
      width: width - (edgeToEdge ? 0 : 8),
      height: area.height - vPad * 2,
    );
  }

  Rect _sidewaysCard(BuildContext context) =>
      PhoneSideways.card(MediaQuery.sizeOf(context), SidewaysScope.paddingOf(context));
  final _cardKeys = <String, GlobalKey<AbsorbingCardState>>{};
  final _cardBoundaryKeys = <String, GlobalKey>{};
  // 当前窗口的邻居封面预热：滑到第 5/6 张前就把模糊图、清晰图和配色做好。
  final _prewarmedCoverIdentities = <String>{};
  bool _prewarmScheduled = false;
  int _prewarmRun = 0;
  // Card the user is actually looking at. Kept across list removals so the
  // PageView's numeric page cannot silently slide onto a different book.
  String? _visibleCardKey;
  int _lastBooksLength = 0;
  bool _pageReconcileScheduled = false;

  GlobalKey<AbsorbingCardState> _cardKey(String absorbingKey) {
    return _cardKeys.putIfAbsent(absorbingKey, () => GlobalKey<AbsorbingCardState>());
  }

  GlobalKey _cardBoundaryKey(String absorbingKey) {
    return _cardBoundaryKeys.putIfAbsent(absorbingKey, () => GlobalKey());
  }

  OverlayEntry? _pendingRemovalEntry;
  Completer<void>? _pendingRemovalStart;
  Timer? _pendingRemovalDisposeTimer;
  // Kept neutral: any removal may target a scrolled-to card, so the row must
  // never shrink/grow on removal (that read as deformation). The snapshot
  // overlay and page-clamped card layout handle the handoff.
  // Starts at 1 so ordinary builds are untouched.
  late final AnimationController _removalStageController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  // How far back the card taking over starts, which depends on the swipe
  // style: the stack leaves the next card deepest, carousel hands over at full
  // size, classic lifts it a touch.
  late Animation<double> _removalStageScale = _stageScaleFor('classic');

  Animation<double> _stageScaleFor(String style) {
    final begin = switch (style) {
      'stack' => 0.90,
      'carousel' => 1.0,
      _ => 0.96,
    };
    return Tween<double>(begin: begin, end: 1).animate(CurvedAnimation(
      parent: _removalStageController,
      curve: Curves.easeOutCubic,
    ));
  }

  /// The card snapshot is taken before the list removal. Insert it right away
  /// (identical pixels, invisible) so the next card can never flash at full
  /// size for the frame between the swap and the overlay; the dismissal itself
  /// starts only after the PageView has swapped in the next card.
  void _acceptRemovalSnapshot(ui.Image image, Rect rect) {
    _disposePendingRemovalSnapshot();
    if (!mounted) {
      image.dispose();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      image.dispose();
      return;
    }
    final start = Completer<void>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => CardDismissSnapshot(
        image: image,
        rect: rect,
        style: _dismissStyle,
        start: start.future,
        onDone: () {
          // Only the entry still owned by this state may be disposed. A slower
          // dismissal finishing during a newer removal must not kill it, and
          // OverlayEntry.remove() must never be called twice (mounted stays
          // true until the next frame's unmount).
          if (identical(_pendingRemovalStart, start)) {
            _disposePendingRemovalSnapshot();
          }
        },
      ),
    );
    overlay.insert(entry);
    _pendingRemovalEntry = entry;
    _pendingRemovalStart = start;
    // A removal must never scale the row: a scrolled-to card is just as wide
    // as the front one, so the old width heuristic squashed the row on
    // back-of-list removals too. Keep the stage neutral; the list swap plus
    // the page clamp in _styleCard keeps the replacement card at full size.
    _removalStageController.stop();
    _removalStageController.value = 1;
    _pendingRemovalDisposeTimer = Timer(const Duration(seconds: 2), () {
      if (!identical(_pendingRemovalStart, start)) return;
      debugPrint('[RemoveTrace] pending removal snapshot timed out');
      _disposePendingRemovalSnapshot();
    });
  }

  void _disposePendingRemovalSnapshot() {
    _pendingRemovalDisposeTimer?.cancel();
    _pendingRemovalDisposeTimer = null;
    final entry = _pendingRemovalEntry;
    _pendingRemovalEntry = null;
    _pendingRemovalStart = null;
    // `_pendingRemovalEntry` is cleared first, so this entry is removed once
    // even if an old onDone or the timeout fires again.
    if (entry != null && entry.mounted) entry.remove();
    // A snapshot that never got its list change must not leave the stage
    // frozen at the back-of-stack size.
    if (_removalStageController.value < 1) {
      _removalStageController.stop();
      _removalStageController.value = 1;
    }
  }

  /// Captures the card the user is looking at while it sits still, so a
  /// dismissal starts on the frame it is asked for instead of after a GPU
  /// read-back.
  void _warmVisibleShot() {
    var key = _visibleCardKey;
    if (key == null) {
      final books = _getAbsorbingBooks(context.read<LibraryProvider>());
      if (books.isEmpty) return;
      key = _absorbingKey(books.first);
    }
    _cardKey(key).currentState?.warmRemovalShot();
  }

  void _schedulePendingRemovalSnapshot() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startPendingRemovalSnapshot();
    });
  }

  void _startPendingRemovalSnapshot() {
    final start = _pendingRemovalStart;
    if (start == null) return;
    _pendingRemovalDisposeTimer?.cancel();
    _pendingRemovalDisposeTimer = null;
    if (!start.isCompleted) start.complete();
    // Keep the stage neutral: the page clamp in _styleCard keeps the
    // replacement card at full size while the snapshot dismisses.
    _removalStageController.value = 1;
    // Warm the card that just took over, for the next removal.
    WidgetsBinding.instance.addPostFrameCallback((_) => _warmVisibleShot());
  }


  final _cast = ChromecastService();
  String _queueMode = 'off';
  // Raw per-type modes behind the derived _queueMode. peekUpNext keys off these
  // (and the merge flag) directly, so the Up Next stamp must too - otherwise a
  // change to the podcast mode that leaves the derived mode unchanged (e.g. the
  // second of two sequential writes when merged) never triggers a recompute.
  String _bookQueueMode = 'off';
  String _podcastQueueMode = 'off';
  String? _queuePlaylistId;
  String? _queueCollectionName;
  String _swipeStyle = 'classic';
  String _dismissStyle = 'classic';

  @override
  void initState() {
    super.initState();
    PlayerCardSlot.measure = _cardSlot;
    _lastSeenHasBook = _player.hasBook;
    _lastSeenIsPlaying = _player.isPlaying;
    _player.addListener(_rebuild);
    _cast.addListener(_rebuild);
    PlayerSettings.settingsChanged.addListener(_loadQueueMode);
    PlayerSettings.settingsChanged.addListener(_loadSwipeStyle);
    PlayerSettings.settingsChanged.addListener(_loadDismissStyle);
    // The card's corners (and the carousel clip around them) follow the
    // Expressive look, which can be flipped from Settings while this page is
    // still alive in the tab stack.
    expressiveNotifier.addListener(_onExpressiveChanged);
    _restoreLastFinished();
    _prefsReloaded = context.read<LibraryProvider>().prefsReloaded..addListener(_restoreLastFinished);
    _loadMergeLibraries();
    _loadQueueMode();
    _loadSwipeStyle();
    _loadDismissStyle();
    // Capture the first card once the startup work has settled, so the
    // read-back does not fight the first frames for the raster thread.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) _warmVisibleShot();
      });
    });
  }

  Listenable? _prefsReloaded;

  /// Also run after a sync or a restore, which can take the saved card away.
  Future<void> _restoreLastFinished() async {
    final saved = await ScopedPrefs.getString('absorbing_last_finished');
    final id = saved != null && saved.isNotEmpty ? saved : null;
    if (!mounted || id == _lastFinishedId) return;
    setState(() => _lastFinishedId = id);
  }

  Future<void> _loadMergeLibraries() async {
    final v = await PlayerSettings.getMergeAbsorbingLibraries();
    if (mounted && v != _mergeLibraries) setState(() => _mergeLibraries = v);
  }

  Future<void> _loadSwipeStyle() async {
    final style = await PlayerSettings.getCardSwipeStyle();
    if (!mounted || style == _swipeStyle) return;
    setState(() => _swipeStyle = style);
  }

  /// How a removed card leaves, chosen on its own in Settings rather than
  /// following the swipe style.
  Future<void> _loadDismissStyle() async {
    final style = await PlayerSettings.getCardDismissStyle();
    if (!mounted || style == _dismissStyle) return;
    setState(() {
      _dismissStyle = style;
      _removalStageScale = _stageScaleFor(style);
    });
  }

  /// A card shaped for how far it is from the middle of the row, in the
  /// chosen swipe style. [rawDist] is negative when it is to the right.
  Widget _styleCard({
    required double rawDist,
    required double cardWidth,
    required double hPad,
    required double vPad,
    required Widget child,
  }) {
    final distFromCenter = rawDist.abs();
    final padding = EdgeInsets.symmetric(horizontal: hPad, vertical: vPad);
    if (_swipeStyle == 'stack') {
      final under = rawDist.clamp(0.0, 2.0);
      final sink = Curves.easeOut.transform(under.clamp(0.0, 1.0));
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translate(under * cardWidth - sink * 10, sink * 6, 0.0)
          ..scale(1 - 0.07 * sink, 1 - 0.07 * sink, 1.0),
        child: Padding(
          padding: padding,
          child: Opacity(opacity: 1 - 0.35 * sink, child: child),
        ),
      );
    }
    if (_swipeStyle == 'carousel') {
      final open =
          Curves.easeOut.transform((1.0 - distFromCenter).clamp(0.0, 1.0));
      final full = cardWidth - hPad * 2;
      final sliver = full * 0.22;
      final width = sliver + (full - sliver) * open;
      final alignment = rawDist > 0
          ? Alignment.centerRight
          : (rawDist < 0 ? Alignment.centerLeft : Alignment.center);
      return Padding(
        padding: padding,
        child: Align(
          alignment: alignment,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(softCardCorners ? 34 : 24),
            child: SizedBox(
              width: width,
              height: double.infinity,
              child: OverflowBox(
                minWidth: full,
                maxWidth: full,
                child: child,
              ),
            ),
          ),
        ),
      );
    }
    final double scaleX;
    if (distFromCenter >= 1.0) {
      scaleX = 0.85;
    } else {
      final t = Curves.easeOut.transform(1.0 - distFromCenter);
      scaleX = 0.85 + (t * 0.15);
    }
    final freedSpace = cardWidth - cardWidth * scaleX;
    final direction = rawDist > 0 ? 1.0 : (rawDist < 0 ? -1.0 : 0.0);
    final translateX = direction * freedSpace * 0.45;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..translate(translateX, 0.0, 0.0)
        // Uniform scale: squashing only X distorted the neighbouring card
        // into a flattened sliver that stayed squashed when a rapid removal
        // interrupted the stage animation.
        ..scale(scaleX, scaleX, 1.0),
      child: Padding(padding: padding, child: child),
    );
  }

  /// 首帧/切 tab 动画结束后，预热当前页 ±2 以及前方 +3..+6 的邻居；滑动到
  /// 后面的卡片时模糊背景已经在前一步的窗口里做好，而不是滑到才生成。
  void _scheduleNeighborPrewarm(
    LibraryProvider lib,
    List<Map<String, dynamic>> books,
  ) {
    if (_prewarmScheduled || books.isEmpty) return;
    _prewarmScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 1800), () {
        if (!mounted) return;
        if (!TickerMode.of(context)) {
          _prewarmScheduled = false;
          return;
        }
        final currentLib = context.read<LibraryProvider>();
        _prewarmAroundPage(_currentPrewarmPage(), books, currentLib);
      });
    });
  }

  int _currentPrewarmPage() {
    if (!_pageController.hasClients) return _pageController.initialPage;
    return (_pageController.page ?? _pageController.initialPage.toDouble())
        .round();
  }

  /// Keep the visible card pinned when the list shrinks (a removal): the
  /// PageView's numeric page would otherwise point at a different book,
  /// re-initialising the card and flashing. Jump without animation; additions
  /// and reorders keep the normal PageView behaviour.
  void _syncVisiblePageAfterListChange(
    List<Map<String, dynamic>> books,
  ) {
    final previousLength = _lastBooksLength;
    if (books.length < previousLength) {
      _schedulePendingRemovalSnapshot();
    }
    if (books.isEmpty) {
      debugPrint(
        '[PageTrace] list empty prev=$_lastBooksLength visible=$_visibleCardKey',
      );
      _lastBooksLength = 0;
      _visibleCardKey = null;
      return;
    }
    if (books.length == 1) {
      debugPrint(
        '[PageTrace] single card prev=$_lastBooksLength key=${_absorbingKey(books[0])}',
      );
      _visibleCardKey = _absorbingKey(books[0]);
      _lastBooksLength = 1;
      return;
    }
    _lastBooksLength = books.length;
    final currentPage = _pageController.hasClients
        ? (_pageController.page ?? _pageController.initialPage.toDouble())
            .round()
            .clamp(0, books.length - 1)
            .toInt()
        : 0;
    if (previousLength != books.length) {
      debugPrint(
        '[PageTrace] list change $previousLength->${books.length} '
        'page=$currentPage visible=$_visibleCardKey',
      );
    }
    if (books.length >= previousLength) {
      // PageView keeps its numeric page across an insertion/reorder, so the
      // card the user is actually looking at becomes books[currentPage].
      // Refresh the key here; otherwise a later removal pins the book that
      // used to occupy this page and jumps to it (B1,C2,A3 -> remove B -> A).
      final pageKey = _absorbingKey(books[currentPage]);
      if (_visibleCardKey != pageKey) {
        debugPrint('[PageTrace] follow page=$currentPage key=$pageKey');
        _visibleCardKey = pageKey;
      }
      return;
    }
    if (_visibleCardKey == null) {
      _visibleCardKey = _absorbingKey(books[currentPage]);
      debugPrint(
        '[PageTrace] init visible=$_visibleCardKey page=$currentPage',
      );
    }
    if (!_pageController.hasClients || _pageReconcileScheduled) return;
    final visibleKey = _visibleCardKey;
    final existing = visibleKey == null
        ? -1
        : books.indexWhere((b) => _absorbingKey(b) == visibleKey);
    final target = existing >= 0 ? existing : currentPage;
    debugPrint(
      '[PageTrace] shrink visible=$visibleKey current=$currentPage '
      'existing=$existing target=$target',
    );
    _visibleCardKey = _absorbingKey(books[target]);
    _pageReconcileScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageReconcileScheduled = false;
      if (!mounted || !_pageController.hasClients) return;
      final rawPage = _pageController.page ?? 0;
      if ((rawPage - target).abs() > 0.01) {
        debugPrint('[PageTrace] jumpToPage ${rawPage.toStringAsFixed(2)}->$target');
        _pageController.jumpToPage(target);
      } else {
        debugPrint('[PageTrace] already on target $target');
      }
      final lib = context.read<LibraryProvider>();
      _prewarmAroundPage(target, books, lib);
    });
  }

  void _prewarmAroundPage(
    int page,
    List<Map<String, dynamic>> books,
    LibraryProvider lib,
  ) {
    unawaited(_runPrewarm(page, books, lib));
  }

  /// Prewarm the next cards one at a time, after the screen has settled:
  /// doing eight covers at once at launch was the cold-start stutter.
  Future<void> _runPrewarm(
    int page,
    List<Map<String, dynamic>> books,
    LibraryProvider lib,
  ) async {
    final run = ++_prewarmRun;
    for (final offset in const [1, 2]) {
      if (run != _prewarmRun || !mounted) return;
      final i = page + offset;
      if (i >= books.length) continue;
      await _prewarmCoverForIndex(i, books, lib);
      if (run != _prewarmRun || !mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }

  Future<void> _prewarmCoverForIndex(
    int index,
    List<Map<String, dynamic>> books,
    LibraryProvider lib,
  ) async {
    final book = books[index];
    final id = book['id'] as String?;
    if (id == null || id.isEmpty) return;
    final itemTs = (book['updatedAt'] as num?)?.toInt();
    final mapTs = lib.itemUpdatedAt(id);
    final ts = itemTs != null && (mapTs == null || itemTs >= mapTs)
        ? itemTs
        : mapTs;
    final url = lib.getCoverUrl(id, width: 1200, updatedAt: ts);
    if (url == null || url.isEmpty) return;
    final identity = coverCacheIdentity(url);
    if (!_prewarmedCoverIdentities.add(identity)) return;
    final ImageProvider provider = url.startsWith('/')
        ? FileImage(File(url))
        : CachedNetworkImageProvider(
            url,
            headers: lib.mediaHeaders,
            cacheKey: identity,
          );
    if (!mounted) return;
    // Decode at 400px for the 200px blur instead of full 1200px: the blur
    // hides detail anyway and this keeps the prewarm off the raster thread's
    // critical path. A disk hit skips the provider entirely.
    final lease = await CoverBlurCache.instance.acquire(
      ResizeImage(provider, width: 400),
      identity,
    );
    if (lease == null) return;
    try {
      final luminance = await topStripLuminance(lease.image);
      if (luminance != null) {
        CoverBlurCache.instance.rememberLuminance(identity, luminance);
        CoverPaletteCache.instance.storeLuminance(identity, luminance);
      }
    } finally {
      lease.release();
    }
    // Seed the accent cache too so the card skips its own palette pass when
    // it scrolls in (and the app shell can reuse it next launch).
    try {
      final accent = await CoverAccents.seed(url, provider);
      if (accent != null) {
        CoverPaletteCache.instance.storeAccent(identity, accent);
      }
    } catch (_) {}
  }

  String _activePlaylistChipLabel(LibraryProvider lib, AppLocalizations l) {
    final id = _queuePlaylistId;
    if (id == null) return l.queueModePlaylist;
    final match = lib.playlists.cast<Map<String, dynamic>>().where(
      (p) => p['id'] == id,
    ).firstOrNull;
    final n = match?['name'] as String?;
    if (n == null || n.isEmpty) return l.queueModePlaylist;
    return n.length > 24 ? '${n.substring(0, 23)}…' : n;
  }

  String _activeCollectionChipLabel(AppLocalizations l) {
    final n = _queueCollectionName;
    if (n == null || n.isEmpty) return l.queueModeCollection;
    return n.length > 24 ? '${n.substring(0, 23)}…' : n;
  }

  Future<void> _loadQueueMode() async {
    final lib = context.read<LibraryProvider>();
    String mode;
    final bm = await PlayerSettings.getBookQueueMode();
    final pm = await PlayerSettings.getPodcastQueueMode();
    final activeIsPodcast = _player.currentItemId == null
        ? lib.isPodcastLibrary
        : _player.currentEpisodeId != null;
    if (bm == 'playlist' || pm == 'playlist') {
      mode = 'playlist';
    } else if (bm == 'collection') {
      mode = activeIsPodcast ? pm : 'collection';
    } else if (_mergeLibraries) {
      // When merged, use the more restrictive of the two modes
      // (matches Settings screen's _mergedQueueMode logic)
      const order = ['off', 'manual', 'auto_next'];
      final bi = order.indexOf(bm);
      final pi = order.indexOf(pm);
      mode = order[(bi < pi ? bi : pi).clamp(0, 2)];
    } else {
      mode = activeIsPodcast ? pm : bm;
    }
    final qpId = await PlayerSettings.getQueuePlaylistId();
    final qcName = await PlayerSettings.getQueueCollectionName();
    final showUpNext = await PlayerSettings.getShowUpNextLabel();
    if (!mounted) return;
    // build() calls this on every pass, so a setState with nothing new would
    // schedule the next build and keep the screen rebuilding without end
    // (the merge dropped this guard from upstream and the page rebuilt every
    // frame even while another tab was showing).
    final changed = mode != _queueMode ||
        bm != _bookQueueMode ||
        pm != _podcastQueueMode ||
        qpId != _queuePlaylistId ||
        qcName != _queueCollectionName ||
        showUpNext != _showUpNextLabel;
    if (changed) {
      setState(() {
        _queueMode = mode;
        _bookQueueMode = bm;
        _podcastQueueMode = pm;
        _queuePlaylistId = qpId;
        _queueCollectionName = qcName;
        _showUpNextLabel = showUpNext;
      });
    }
    _refreshUpNext();
  }

  bool _showUpNextLabel = true;
  String? _upNextLabel;
  String? _upNextComputedFor;
  Future<void> _refreshUpNext() async {
    final lib = context.read<LibraryProvider>();
    final currentId = _player.currentEpisodeId != null
        ? '${_player.currentItemId}-${_player.currentEpisodeId}'
        : _player.currentItemId;
    // Key off the whole queue order, not just the first item - manual mode
    // walks the queue from the current item forward, so reordering items after
    // the front changes what's up next without changing the first key.
    final queueOrder = lib.absorbingBookIds.join(',');
    final stamp = '$_queueMode|$_bookQueueMode|$_podcastQueueMode|$_mergeLibraries'
        '|$_queuePlaylistId|$_queueCollectionName|$currentId|$queueOrder'
        '|${lib.upNextRevision}';
    if (stamp == _upNextComputedFor) return;
    _upNextComputedFor = stamp;
    final label = await lib.peekUpNext(currentItemId: currentId);
    if (!mounted) return;
    if (stamp != _upNextComputedFor) return;
    if (label != _upNextLabel) setState(() => _upNextLabel = label);
  }

  @override
  void dispose() {
    if (PlayerCardSlot.measure == _cardSlot) PlayerCardSlot.measure = null;
    _disposePendingRemovalSnapshot();
    _removalStageController.dispose();
    _player.removeListener(_rebuild);
    _cast.removeListener(_rebuild);
    PlayerSettings.settingsChanged.removeListener(_loadQueueMode);
    PlayerSettings.settingsChanged.removeListener(_loadSwipeStyle);
    PlayerSettings.settingsChanged.removeListener(_loadDismissStyle);
    expressiveNotifier.removeListener(_onExpressiveChanged);
    _prefsReloaded?.removeListener(_restoreLastFinished);
    _frontMove.dispose();
    _pageController.dispose();
    super.dispose();
  }

  String? _lastPlayingId;
  String? _lastPlayingEpisodeId;
  String? _lastFinishedId;
  bool _wasCasting = false;
  String? _lastCastItemId;
  String? _lastCastEpisodeId;
  bool _isSyncing = false;
  // When true, _getAbsorbingBooks keeps the original list order (no move-to-front).
  // Used during the slide-to-front animation so the user sees their book smoothly
  // slide to the beginning rather than the list instantly reordering underneath them.
  bool _suppressReorder = false;

  // A book that starts playing travels up to the front of the row: it rides
  // above the other cards, the ones it passes slide over a place to make
  // room, and the row follows it there. Then the list takes its new order,
  // with everything already where that puts it. The ticker keeps going when
  // the full player covers the page, so the move is done behind it.
  late final AnimationController _frontMove = AnimationController(
    vsync: const _UncoveredTickerProvider(),
    duration: const Duration(milliseconds: 560),
  )
    ..addListener(_followFrontMove)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _finishFrontMove();
    });
  String? _movingKey;
  double _moveFromPage = 0;

  double get _frontMoveT =>
      _movingKey == null ? 0 : Curves.easeInOutCubic.transform(_frontMove.value);

  /// The row's page right now, or null before it has been laid out.
  double? get _livePage {
    if (_pageController.hasClients &&
        _pageController.positions.length == 1 &&
        _pageController.position.haveDimensions) {
      return _pageController.page ?? _pageController.initialPage.toDouble();
    }
    return null;
  }

  void _startFrontMove(String key, int fromIndex) {
    if (_movingKey != null) {
      // Another book started while one was still moving: that one lands
      // first, then this one sets off.
      _frontMove.stop();
      _finishFrontMove(holdOrder: true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActiveCard());
      return;
    }
    _movingKey = key;
    _moveFromPage = _livePage ?? fromIndex.toDouble();
    _frontMove.forward(from: 0);
    setState(() {});
  }

  /// Keeps the row under the travelling card: it scrolls toward the front by
  /// however far the move has got.
  void _followFrontMove() {
    if (_movingKey == null || _moveFromPage <= 0 || !_pageController.hasClients) {
      return;
    }
    if (_pageController.positions.length != 1) return;
    final pos = _pageController.position;
    if (!pos.haveDimensions) return;
    // Cards set wider apart than the screen start with the first one's margin
    // already scrolled away.
    final fraction = _pageController.viewportFraction;
    final start = math.max(0.0, pos.viewportDimension * (fraction - 1) / 2);
    pos.jumpTo(start + _moveFromPage * (1 - _frontMoveT) * pos.viewportDimension * fraction);
  }

  void _finishFrontMove({bool holdOrder = false}) {
    final key = _movingKey;
    if (key == null) return;
    _movingKey = null;
    _suppressReorder = holdOrder;
    if (!mounted) return;
    context.read<LibraryProvider>().moveAbsorbingToFront(key);
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    setState(() {});
  }

  /// A card with the keys its removal snapshot and expansion rely on.
  Widget _cardFor(Map<String, dynamic> book) {
    final key = _absorbingKey(book);
    return RepaintBoundary(
      key: _cardBoundaryKey(key),
      child: AbsorbingCard(
        key: _cardKey(key),
        snapshotKey: _cardBoundaryKey(key),
        onRemovalSnapshot: _acceptRemovalSnapshot,
        item: book,
        player: _player,
      ),
    );
  }

  bool _mergeLibraries = false;
  bool? _lastSeenHasBook;
  bool? _lastSeenIsPlaying;
  bool? _lastSeenActiveSession;
  String? _lastSeenLibraryId;

  void _onExpressiveChanged() {
    if (mounted) setState(() {});
  }

  void _rebuild() {
    if (!mounted) return;

    final hasBookChanged = _player.hasBook != _lastSeenHasBook;
    final isPlayingChanged = _player.isPlaying != _lastSeenIsPlaying;
    // Stopping while already paused changes neither hasBook nor isPlaying, so
    // track the active-session flag too or the Up Next label can linger.
    final activeSessionChanged =
        _player.hasActiveSession != _lastSeenActiveSession;
    _lastSeenHasBook = _player.hasBook;
    _lastSeenIsPlaying = _player.isPlaying;
    _lastSeenActiveSession = _player.hasActiveSession;
    var shouldRebuild = hasBookChanged || isPlayingChanged || activeSessionChanged;

    // Detect item or episode change (same show, different episode counts as a change)
    final itemChanged = _player.currentItemId != _lastPlayingId;
    final episodeChanged = _player.currentEpisodeId != _lastPlayingEpisodeId;
    if (itemChanged || episodeChanged) _refreshUpNext();
    if (itemChanged || episodeChanged) {
      final wasPlayingId = _lastPlayingId;
      final wasEpisodeId = _lastPlayingEpisodeId;
      _lastPlayingId = _player.currentItemId;
      _lastPlayingEpisodeId = _player.currentEpisodeId;
      if (_player.hasBook) {
        // If this item was previously removed from Absorbing, un-block it now
        // that the user has explicitly played it again.
        final lib = context.read<LibraryProvider>();
        final playingKey = _player.currentEpisodeId != null
            ? '${_player.currentItemId!}-${_player.currentEpisodeId!}'
            : _player.currentItemId!;
        lib.unblockFromAbsorbing(playingKey,
          episodeTitle: _player.currentEpisodeTitle,
          episodeDuration: _player.currentEpisodeId != null ? _player.totalDuration : null,
        );
        // Persist so this item stays at front even if the app is killed
        _lastFinishedId = playingKey;
        ScopedPrefs.setString('absorbing_last_finished', playingKey);
        // Hold the list order while the playing card travels to the front,
        // so it moves there instead of popping into place.
        _suppressReorder = _pageController.hasClients;
        if (!_suppressReorder) {
          // No animation needed — persist the move-to-front immediately.
          lib.moveAbsorbingToFront(playingKey);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActiveCard());
      } else if (wasPlayingId != null && !_isSyncing) {
        // Playback stopped — keep this item at the front of the list.
        // Don't call markFinishedLocally here: actual completion is handled
        // by _onBookFinishedCallback, which fires from the player service.
        _suppressReorder = false;
        final finishedKey = wasEpisodeId != null
            ? '$wasPlayingId-$wasEpisodeId'
            : wasPlayingId;
        _lastFinishedId = finishedKey;
        ScopedPrefs.setString('absorbing_last_finished', finishedKey);
      }
      shouldRebuild = true;
    }

    // Track cast state — when casting starts, scroll to the card;
    // when it stops/disconnects, keep that card at front.
    // A cast picked up from a device that was already playing can be live
    // before the app knows which book it is.
    final nowCasting = _cast.isCasting && _cast.castingItemId != null;
    if (nowCasting && !_wasCasting) {
      // Casting just started — move cast card to front, same as local playback
      _lastCastItemId = _cast.castingItemId;
      _lastCastEpisodeId = _cast.castingEpisodeId;
      final castKey = _lastCastEpisodeId != null
          ? '$_lastCastItemId-$_lastCastEpisodeId'
          : _lastCastItemId!;
      final lib = context.read<LibraryProvider>();
      lib.unblockFromAbsorbing(castKey);
      _lastFinishedId = castKey;
      ScopedPrefs.setString('absorbing_last_finished', castKey);
      _suppressReorder = _pageController.hasClients;
      if (!_suppressReorder) {
        lib.moveAbsorbingToFront(castKey);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActiveCard());
    } else if (nowCasting) {
      _lastCastItemId = _cast.castingItemId;
      _lastCastEpisodeId = _cast.castingEpisodeId;
    } else if (_wasCasting && _lastCastItemId != null) {
      final finishedKey = _lastCastEpisodeId != null
          ? '$_lastCastItemId-$_lastCastEpisodeId'
          : _lastCastItemId!;
      _lastFinishedId = finishedKey;
      ScopedPrefs.setString('absorbing_last_finished', finishedKey);
      _lastCastItemId = null;
      _lastCastEpisodeId = null;
    }
    final castChanged = nowCasting != _wasCasting;
    _wasCasting = nowCasting;

    if (shouldRebuild || castChanged) {
      setState(() {});
    }
  }

  void _scrollToActiveCard({int retries = 2}) {
    if (!mounted) return;

    // Determine the active key — local player takes priority, then cast
    String? playingKey;
    if (_player.hasBook && _player.currentItemId != null) {
      playingKey = _player.currentEpisodeId != null
          ? '${_player.currentItemId!}-${_player.currentEpisodeId!}'
          : _player.currentItemId!;
    } else if (_cast.isCasting && _cast.castingItemId != null) {
      playingKey = _cast.castingEpisodeId != null
          ? '${_cast.castingItemId!}-${_cast.castingEpisodeId!}'
          : _cast.castingItemId!;
    }
    if (playingKey == null) return;

    final lib = context.read<LibraryProvider>();
    final books = _getAbsorbingBooks(lib);
    final idx = books.indexWhere((b) => _absorbingKey(b) == playingKey);
    if (idx > 0 && _suppressReorder && _pageController.hasClients) {
      // The playing card travels to the front above the row instead of the
      // whole row sliding all the way back.
      _startFrontMove(playingKey, idx);
    } else if (idx >= 0 && _pageController.hasClients) {
      if (_suppressReorder) {
        // Animate from the current page to 0 while keeping the original list order.
        // After the animation lands at 0, release suppression so the list properly
        // reorders with the playing item at index 0.
        _pageController
            .animateToPage(0,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOutCubic)
            .then((_) {
          if (!mounted) return;
          _suppressReorder = false;
          // Persist the played item at front so subsequent plays
          // maintain the correct order instead of reverting.
          if (playingKey != null) {
            context.read<LibraryProvider>().moveAbsorbingToFront(playingKey);
          }
          setState(() {});
        });
      } else {
        _pageController.animateToPage(idx,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic);
      }
    } else if (retries > 0) {
      // Book might not be in the list yet — retry after a rebuild
      _suppressReorder = false;
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _scrollToActiveCard(retries: retries - 1);
      });
    } else {
      _suppressReorder = false;
    }
  }

  Future<void> _stopAndRefresh(LibraryProvider lib) async {
    if (_isSyncing) return;
    // Capture what was playing before stopping, so _lastFinishedId survives
    // the _isSyncing guard in _rebuild and keeps the card at the front.
    if (_player.hasBook && _player.currentItemId != null) {
      final epId = _player.currentEpisodeId;
      _lastFinishedId = epId != null
          ? '${_player.currentItemId!}-$epId'
          : _player.currentItemId!;
      ScopedPrefs.setString('absorbing_last_finished', _lastFinishedId!);
    }
    setState(() => _isSyncing = true);
    if (_player.hasBook) {
      await _player.pause();
      await _player.stop();
    }
    lib.refreshLocalProgress();
    await lib.refresh();
    if (mounted) setState(() => _isSyncing = false);
  }

  /// Pull-to-refresh: sync progress to/from server without stopping playback.
  Future<void> _pullRefresh() async {
    final lib = context.read<LibraryProvider>();
    if (lib.isOffline) return;
    await lib.refresh();
  }


  /// Derive the absorbing key for an item map: compound "itemId-episodeId" for
  /// podcast episodes, plain "itemId" for books.
  String _absorbingKey(Map<String, dynamic> item) {
    // Explicit key stored by _updateAbsorbingCache
    final explicit = item['_absorbingKey'] as String?;
    if (explicit != null) return explicit;
    final itemId = item['id'] as String? ?? '';
    final re = item['recentEpisode'] as Map<String, dynamic>?;
    final epId = re?['id'] as String?;
    if (epId != null) return '$itemId-$epId';
    return itemId;
  }

  List<Map<String, dynamic>> _getAbsorbingBooks(LibraryProvider lib) {
    final removes = lib.manualAbsorbRemoves;
    final cache = lib.absorbingItemCache;

    // Quick lookup of fresh data — only from the in-progress sections.
    // For podcast episodes, key by compound "itemId-episodeId".
    const allowedSections = {'continue-listening', 'continue-series', 'downloaded-books'};
    final sectionLookup = <String, Map<String, dynamic>>{};
    for (final section in lib.personalizedSections) {
      final sectionId = section['id'] as String? ?? '';
      if (!allowedSections.contains(sectionId)) continue;
      for (final e in (section['entities'] as List<dynamic>? ?? [])) {
        if (e is Map<String, dynamic>) {
          final itemId = e['id'] as String?;
          if (itemId == null) continue;
          final re = e['recentEpisode'] as Map<String, dynamic>?;
          final epId = re?['id'] as String?;
          final key = epId != null ? '$itemId-$epId' : itemId;
          sectionLookup[key] = e;
        }
      }
    }

    // Build list from the persisted local absorbing set.
    // Books stay here even after the server removes them from continue-listening.
    // absorbingBookIds now contains compound keys for podcast episodes.
    final selectedLibraryId = lib.selectedLibraryId;
    final items = <Map<String, dynamic>>[];
    final skippedKeys = <String, String>{};
    for (final key in lib.absorbingBookIds) {
      if (removes.contains(key)) { skippedKeys[key] = 'removed'; continue; }
      // Prefer fresh data from current library's sections
      final fromSection = sectionLookup[key];
      if (fromSection != null) {
        items.add(fromSection);
        continue;
      }
      // Cache fallback — include if it matches the current library (or merge is on)
      final cached = cache[key];
      if (cached != null) {
        final itemLibId = cached['libraryId'] as String?;
        final mediaType = cached['mediaType'] as String?;
        final isPodItem = mediaType == 'podcast' || key.length > 36;
        if (_mergeLibraries || selectedLibraryId == null ||
            (itemLibId != null ? itemLibId == selectedLibraryId : isPodItem == lib.isPodcastLibrary)) {
          items.add(cached);
        } else {
          skippedKeys[key] = 'wrong library (item=$itemLibId, selected=$selectedLibraryId)';
        }
      } else {
        skippedKeys[key] = 'not in section or cache';
      }
    }
    // Offline-only fallback: surface all downloads that aren't already in the
    // absorbing list. Online we keep Absorbing focused on started/queued items;
    // offline the user has no other way to reach unstarted downloads, so we
    // merge them in. Started ones already appear via the absorbingBookIds path.
    if (lib.isOffline) {
      final seenKeys = items.map(_absorbingKey).toSet();
      for (final section in lib.personalizedSections) {
        if ((section['id'] as String?) != 'downloaded-books') continue;
        for (final e in (section['entities'] as List<dynamic>? ?? [])) {
          if (e is! Map<String, dynamic>) continue;
          final itemId = e['id'] as String?;
          if (itemId == null) continue;
          final re = e['recentEpisode'] as Map<String, dynamic>?;
          final epId = re?['id'] as String?;
          final key = epId != null ? '$itemId-$epId' : itemId;
          if (seenKeys.contains(key)) continue;
          if (removes.contains(key)) continue;
          items.add(e);
          seenKeys.add(key);
        }
      }
    }

    // If the currently playing/casting item isn't in the list, add it at the front.
    // For podcast episodes, match by compound key.
    // Skip if the playing item belongs to a different library type.
    final isPod = lib.isPodcastLibrary;

    // Determine active item — local player takes priority, then Chromecast
    String? activeId;
    String? activeEpId;
    String? activeTitle;
    String? activeAuthor;
    String? activeEpTitle;
    double activeDuration = 0;
    List<dynamic> activeChapters = [];

    if (_player.hasBook && _player.currentItemId != null) {
      activeId = _player.currentItemId;
      activeEpId = _player.currentEpisodeId;
      activeTitle = _player.currentTitle;
      activeAuthor = _player.currentAuthor;
      activeEpTitle = _player.currentEpisodeTitle;
      activeDuration = _player.totalDuration;
      activeChapters = _player.chapters;
    } else if (_cast.isCasting && _cast.castingItemId != null) {
      activeId = _cast.castingItemId;
      activeTitle = _cast.castingTitle;
      activeAuthor = _cast.castingAuthor;
      activeDuration = _cast.castingDuration;
      activeChapters = _cast.castingChapters;
    }

    if (activeId != null) {
      final activeIsPodcast = activeEpId != null;
      // Only show if the active item matches the current library type (or merge is on)
      if (_mergeLibraries || activeIsPodcast == isPod) {
        final activeKey = activeEpId != null ? '$activeId-$activeEpId' : activeId;

        // A manual removal must not be undone by the "keep the current book
        // on screen" synthesis below while stop() is still finishing.
        if (!removes.contains(activeKey)) {
          final existingIdx = items.indexWhere((b) => _absorbingKey(b) == activeKey);
          // Only pull the active item to the top while it's actually playing.
          // When paused, leave the queue order alone so a freshly-queued
          // "beginning" episode stays first instead of being bumped to 2nd.
          final activePlaying = _player.hasBook ? _player.isPlaying : _cast.isCasting;
          if (!_suppressReorder && existingIdx > 0 && activePlaying) {
            final item = items.removeAt(existingIdx);
            items.insert(0, item);
          } else if (existingIdx < 0) {
            // Synthesize entry for the currently active item
            final entry = <String, dynamic>{
              'id': activeId,
              'media': {
                'metadata': {
                  'title': activeTitle,
                  'authorName': activeAuthor,
                },
                'duration': activeDuration,
                'chapters': activeChapters,
              },
            };
            if (activeEpId != null) {
              entry['recentEpisode'] = {
                'id': activeEpId,
                'title': activeEpTitle ?? activeTitle,
                'duration': activeDuration,
              };
              entry['_absorbingKey'] = activeKey;
            }
            items.insert(0, entry);
          }
        }
      }
    }

    // When nothing is playing, keep the last-finished item at the front
    // Only if it matches the current library type
    if (!_player.hasBook && !_cast.isCasting && _lastFinishedId != null && !removes.contains(_lastFinishedId)) {
      // Compound podcast keys are "uuid-uuid" (>36 chars); plain book UUIDs are 36.
      final finishedIsPodcast = _lastFinishedId!.length > 36;
      if (_mergeLibraries || finishedIsPodcast == isPod) {
        final finishedIdx = items.indexWhere((b) => _absorbingKey(b) == _lastFinishedId);
        // Don't pull the last-finished item over a brand-new "beginning"
        // episode that's deliberately sitting at the top.
        final freshOnTop = items.isNotEmpty &&
            _absorbingKey(items[0]) == lib.freshQueuedFrontKey;
        if (finishedIdx > 0 && !freshOnTop) {
          final item = items.removeAt(finishedIdx);
          items.insert(0, item);
        }
      }
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    _loadMergeLibraries(); // refresh in case setting changed
    _loadQueueMode(); // refresh for current library type
    _refreshUpNext(); // stamp short-circuits when nothing changed
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final lib = context.watch<LibraryProvider>();
    // Targeted reads: the whole-query form would rebuild this screen on every
    // frame of a keyboard animation (the shell injects per-frame viewInsets),
    // and the card row is far too heavy for that.
    final mqSize = MediaQuery.sizeOf(context);
    final mqOrientation = MediaQuery.orientationOf(context);
    final isTablet = mqSize.shortestSide >= 600;
    final isPhoneLandscape = !isTablet && mqOrientation == Orientation.landscape;

    // Swap the PageController when orientation changes so we can go nearly
    // edge-to-edge on phone landscape while keeping the side peek in portrait.
    final sideways = PhoneSideways.of(context);
    final card = sideways ? _sidewaysCard(context) : Rect.zero;
    // On its side the next card waits past the tabs, which stand beside the
    // row with nothing between them and the page.
    final fraction = sideways
        ? 1 + (mqSize.width - card.width + 8) / card.width
        : (isPhoneLandscape ? 0.95 : 0.92);
    if ((_pageController.viewportFraction - fraction).abs() > 0.001) {
      final currentPage = _pageController.hasClients
          ? (_pageController.page ?? _pageController.initialPage.toDouble()).round()
          : 0;
      final oldController = _pageController;
      _pageController = PageController(
        initialPage: currentPage,
        viewportFraction: fraction,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => oldController.dispose());
    }

    // Reset carousel to first card when library changes
    if (lib.selectedLibraryId != _lastSeenLibraryId && _lastSeenLibraryId != null) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
    _lastSeenLibraryId = lib.selectedLibraryId;
    final dl = DownloadService();
    var books = _getAbsorbingBooks(lib);
    
    // When offline, only show downloaded books — but always keep the
    // currently playing/casting item visible so controls remain accessible.
    final effectiveOffline = lib.isOffline;
    if (effectiveOffline) {
      String? activeKey;
      if (_player.hasBook && _player.currentItemId != null) {
        activeKey = _player.currentEpisodeId != null
            ? '${_player.currentItemId!}-${_player.currentEpisodeId!}'
            : _player.currentItemId!;
      } else if (_cast.isCasting && _cast.castingItemId != null) {
        activeKey = _cast.castingEpisodeId != null
            ? '${_cast.castingItemId!}-${_cast.castingEpisodeId!}'
            : _cast.castingItemId!;
      }
      books = books.where((b) {
        if (activeKey != null && _absorbingKey(b) == activeKey) return true;
        final dlKey = _absorbingKey(b);
        return dl.isDownloaded(dlKey);
      }).toList();
    }

    _cardCount = books.length;

    final showBlockingLoader = lib.isLoading &&
        books.isEmpty &&
        !_player.hasBook &&
        !_cast.isCasting &&
        lib.personalizedSections.isEmpty;

    _syncVisiblePageAfterListChange(books);

    // 首帧后给前 6 张卡片预热模糊图/配色；第 5/6 张滑到时不再现场生成。
    if (books.isNotEmpty) _scheduleNeighborPrewarm(lib, books);

    final muted = cs.onSurfaceVariant;
    final subtleBg = cs.onSurface.withValues(alpha: 0.06);
    final subtleBorder = cs.onSurface.withValues(alpha: 0.08);

    return Scaffold(
      backgroundColor: scaffoldBg,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          if (!flatNotifier.value)
            const Positioned.fill(child: CoverGlow()),
          SafeArea(
        left: !sideways,
        right: !sideways,
        top: !sideways,
        bottom: !sideways,
        child: Builder(builder: (context) {
          final offlineIcon = OfflineStatusIcon(
            onTapWhenOnline: () {
              lib.setManualOffline(true);
              final dl = DownloadService();
              final itemId = _player.currentItemId;
              final epId = _player.currentEpisodeId;
              final dlKey = epId != null && itemId != null
                  ? '$itemId-$epId'
                  : itemId;
              if (dlKey == null || !dl.isDownloaded(dlKey)) {
                _stopAndRefresh(lib);
              }
            },
          );

                final headerActions = <Widget>[
                  if (_player.hasBook)
                    GestureDetector(
                      onTap: _isSyncing ? null : () => _stopAndRefresh(lib),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: subtleBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: subtleBorder),
                        ),
                        child: SizedBox(
                          height: 20,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isSyncing)
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: AdaptiveSpinner(
                                    strokeWidth: 1.5,
                                    color: muted,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.stop_rounded,
                                  size: 18,
                                  color: muted,
                                ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                l.absorbingStop,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (!effectiveOffline)
                    GestureDetector(
                      onTap: _isSyncing
                          ? null
                          : () async {
                              setState(() => _isSyncing = true);
                              await _pullRefresh();
                              if (mounted) setState(() => _isSyncing = false);
                            },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: subtleBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: subtleBorder),
                        ),
                        child: RefreshSpinIcon(
                          busy: _isSyncing,
                          size: 18,
                          color: muted,
                        ),
                      ),
                    ),
                  if (isDesktopWorkspace(context) && FullScreen.supported)
                    ValueListenableBuilder<bool>(
                      valueListenable: FullScreen.active,
                      builder: (context, on, _) => Tooltip(
                        message: on ? l.fullScreenLeave : l.fullScreenWindow,
                        child: GestureDetector(
                          key: const ValueKey('desktop-full-screen-button'),
                          onTap: FullScreen.toggle,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: subtleBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: subtleBorder),
                            ),
                            child: Icon(
                              on ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                              size: 18,
                              color: muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (isDesktopWorkspace(context) && MiniWindow.supported)
                    Tooltip(
                      message: l.miniPlayer,
                      child: GestureDetector(
                        key: const ValueKey('desktop-mini-player-button'),
                        onTap: MiniWindow.enter,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: subtleBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: subtleBorder),
                          ),
                          child: Icon(
                            Icons.picture_in_picture_alt_rounded,
                            size: 18,
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                  if (!isDesktopWorkspace(context) && books.isNotEmpty)
                    GestureDetector(
                      onTap: () => _showReorderSheet(context, lib, books),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: subtleBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: subtleBorder),
                        ),
                        child: SizedBox(
                          height: 20,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.reorder_rounded,
                                size: 18,
                                color: muted,
                              ),
                              if (_queueMode != 'off') ...[
                                const SizedBox(width: 4),
                                Text(
                                  _queueMode == 'playlist'
                                      ? _activePlaylistChipLabel(lib, l)
                                      : _queueMode == 'collection'
                                      ? _activeCollectionChipLabel(l)
                                      : _queueMode == 'auto_next'
                                      ? (_mergeLibraries
                                            ? l.queueModeAuto
                                            : lib.isPodcastLibrary
                                            ? l.queueModeShowLabel
                                            : l.queueModeSeriesLabel)
                                      : l.queueModeManual,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ];

                final pageDots = books.length > 1
                    ? _PageDots(
                        count: books.length,
                        controller: _pageController,
                      )
                    : null;

          // What plays next, shown inside the header's own lines so the
          // cards below don't move when it appears. Hidden when the
          // session is stopped (not merely paused): hasActiveSession
          // stays true while paused but goes false once the engine is
          // stopped, so a stopped session with items still in the queue
          // won't show a confusing "Nothing is up next".
          final upNextDark = Theme.of(context).brightness == Brightness.dark;
          final upNextHasNext = _upNextLabel != null;
          final upNextStyle = TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: upNextHasNext
                ? (upNextDark ? Colors.greenAccent[400] : Colors.green.shade700)
                : (upNextDark ? Colors.redAccent[200] : Colors.red.shade700),
          );
          final upNextLine =
              _player.hasActiveSession && _showUpNextLabel && _queueMode != 'off' && books.isNotEmpty
                  ? Text(
                      _upNextLabel != null ? l.upNext(_upNextLabel!) : l.nothingUpNext,
                      style: upNextStyle,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null;
          final holdUpNextLine = _showUpNextLabel && _queueMode != 'off';

          // Compact landscape header: one row containing the page name in
          // small type, offline icon, page dots, and actions, to give the
          // card more vertical breathing room.
          final landscapeHeader = Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
            child: Row(
              children: [
                Text(
                  Wording.of(context).absorbingTitle,
                  style: tt.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                offlineIcon,
                const SizedBox(width: 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, middle) => Row(
                      children: [
                        Expanded(child: pageDots ?? const SizedBox.shrink()),
                        if (upNextLine != null)
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: middle.maxWidth / 2),
                            child: upNextLine,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: headerActions),
              ],
            ),
          );

          final portraitHeader = AbsorbPageHeader(
            title: Wording.of(context).absorbingTitle,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            trailing: offlineIcon,
            actions: headerActions,
            actionsCaption: isDesktopWorkspace(context)
                ? null
                : upNextLine ??
                    (holdUpNextLine
                        ? Text(' ', style: upNextStyle)
                        : null),
          );

          final cardsContent = showBlockingLoader
                  ? Center(child: CircularProgressIndicator(strokeWidth: 2, color: cs.onSurface.withValues(alpha: 0.24)))
                  : books.isEmpty
                      ? _emptyState(cs, tt, effectiveOffline, l)
                      : books.length == 1
                          ? ScaleTransition(
                              scale: _removalStageScale,
                              child: LayoutBuilder(
                              builder: (context, constraints) {
                                final vPad = (isPhoneLandscape || PhoneSideways.of(context))
                                    ? 0.0
                                    : (constraints.maxHeight * 0.01).clamp(2.0, 16.0);
                                final hPad = (isPhoneLandscape || PhoneSideways.of(context)) ? 0.0 : 4.0;
                                return Padding(
                                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
                                  child: RepaintBoundary(
                                    key: _cardBoundaryKey(
                                      _absorbingKey(books[0]),
                                    ),
                                    child: AbsorbingCard(
                                      key: _cardKey(_absorbingKey(books[0])),
                                      snapshotKey: _cardBoundaryKey(
                                        _absorbingKey(books[0]),
                                      ),
                                      onRemovalSnapshot:
                                          _acceptRemovalSnapshot,
                                      item: books[0],
                                      player: _player,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                          : ScaleTransition(
                              scale: _removalStageScale,
                              child: LayoutBuilder(
                                builder: (context, viewport) {
                                  final cardWidth = viewport.maxWidth *
                                      _pageController.viewportFraction;
                                  final vPad = (isPhoneLandscape || PhoneSideways.of(context))
                                      ? 0.0
                                      : (viewport.maxHeight * 0.01)
                                          .clamp(2.0, 16.0);
                                  final hPad = PhoneSideways.of(context)
                                      ? math.max(0.0, (cardWidth - viewport.maxWidth) / 2)
                                      : (isPhoneLandscape ? 0.0 : 4.0);
                                  // Both the row and the card travelling to
                                  // the front follow the page and the move.
                                  final motion = Listenable.merge(
                                      [_pageController, _frontMove]);
                                  final movingIdx = _movingKey == null
                                      ? -1
                                      : books.indexWhere((b) =>
                                          _absorbingKey(b) == _movingKey);
                                  final row = PageView.builder(
                                    controller: _pageController,
                                    scrollDirection: Axis.horizontal,
                                    clipBehavior: Clip.none,
                                    // 和上游一致：静止时不额外构建邻页，避免冷启动
                                    // 一次初始化 3 张卡（每张都拉全量 item、做模糊和配色）；
                                    // 邻页封面由 _prewarmAroundPage 低优先级提前准备。
                                    allowImplicitScrolling: movingIdx > 0,
                                    onPageChanged: (i) {
                                      if (i >= 0 && i < books.length) {
                                        _visibleCardKey =
                                            _absorbingKey(books[i]);
                                      }
                                      _prewarmAroundPage(i, books, lib);
                                      _warmVisibleShot();
                                    },
                                    physics: const PageScrollPhysics(
                                        parent: ClampingScrollPhysics()),
                                    itemCount: books.length,
                                    itemBuilder: (_, i) {
                                      // The moving card is painted above the
                                      // row, so its slot here stays empty.
                                      if (i == movingIdx) {
                                        return const SizedBox.expand();
                                      }
                                      return AnimatedBuilder(
                                        animation: motion,
                                        builder: (context, child) {
                                          // Cards the moving one has passed
                                          // slide over a place to make room.
                                          final shift =
                                              movingIdx > 0 && i < movingIdx
                                                  ? _frontMoveT
                                                  : 0.0;
                                          final page =
                                              (_livePage ?? (i + shift))
                                                  .clamp(0.0, (books.length - 1).toDouble())
                                                  .toDouble();
                                          final card = _styleCard(
                                            rawDist: page - (i + shift),
                                            cardWidth: cardWidth,
                                            hPad: hPad,
                                            vPad: vPad,
                                            child: child!,
                                          );
                                          return shift == 0
                                              ? card
                                              : Transform.translate(
                                                  offset: Offset(
                                                      shift * cardWidth, 0),
                                                  child: card,
                                                );
                                        },
                                        child: _cardFor(books[i]),
                                      );
                                    },
                                  );
                                  final moving =
                                      movingIdx > 0 ? books[movingIdx] : null;
                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Positioned.fill(child: row),
                                      if (moving != null)
                                        AnimatedBuilder(
                                          animation: motion,
                                          builder: (context, child) {
                                            final at = movingIdx *
                                                (1 - _frontMoveT);
                                            final page = (_livePage ?? at)
                                                .clamp(0.0, (books.length - 1).toDouble())
                                                .toDouble();
                                            return Positioned(
                                              left: (viewport.maxWidth -
                                                          cardWidth) /
                                                      2 +
                                                  (at - page) * cardWidth,
                                              top: 0,
                                              width: cardWidth,
                                              height: viewport.maxHeight,
                                              child: _styleCard(
                                                rawDist: page - at,
                                                cardWidth: cardWidth,
                                                hPad: hPad,
                                                vPad: vPad,
                                                child: child!,
                                              ),
                                            );
                                          },
                                          child: _cardFor(moving),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            );

          if (sideways) {
            return _sidewaysPage(
              card: card,
              offlineIcon: offlineIcon,
              actions: headerActions,
              upNext: upNextLine,
              dots: showBlockingLoader ? null : pageDots,
              child: cardsContent,
            );
          }

        return Column(
          children: [
            // ── Header ──
            // Phone landscape uses the compact single-row header; everything
            // else (portrait, tablets in any orientation) keeps the full header.
            if (isPhoneLandscape) landscapeHeader else portraitHeader,
            // ── Page Dots (the compact landscape header inlines them) ──
            if (!isPhoneLandscape && pageDots != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: pageDots,
              ),
            // ── Cards (refreshable) ──
            Expanded(
              key: _cardAreaKey,
              child: cardsContent,
            ),
          ],
        );
        }),
     ),
        ],
      ),
    );
  }

  /// The page on a phone turned on its side: the card has all of it, with
  /// what is above the cards otherwise on its right half, over the controls.
  Widget _sidewaysPage({
    required Rect card,
    required Widget offlineIcon,
    required List<Widget> actions,
    required Widget? upNext,
    required Widget? dots,
    required Widget child,
  }) {
    final screen = MediaQuery.sizeOf(context);
    final inset = PhoneSideways.into(
      PhoneSideways.covered(SidewaysScope.paddingOf(context)),
      card,
      screen,
    );
    final controls = Rect.fromLTRB(
      (card.left + inset.left + card.right - inset.right) / 2,
      card.top,
      card.right - inset.right,
      card.bottom,
    );
    return Stack(
      children: [
        Positioned.fromRect(
          rect: card,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: inset.copyWith(bottom: 0),
              viewPadding: inset.copyWith(bottom: 0),
            ),
            child: KeyedSubtree(key: _cardAreaKey, child: child),
          ),
        ),
        Positioned(
          left: controls.left + 20,
          width: controls.width - 40,
          top: controls.top + 8,
          height: 32,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 12,
            children: [if (upNext != null) Flexible(child: upNext), offlineIcon, ...actions],
          ),
        ),
        if (dots != null)
          Positioned(
            left: controls.left + 20,
            width: controls.width - 40,
            bottom: screen.height - controls.bottom,
            child: Center(child: dots),
          ),
      ],
    );
  }

  Widget _emptyState(ColorScheme cs, TextTheme tt, bool isOffline, AppLocalizations l) {
    final lib = context.read<LibraryProvider>();
    final isPod = lib.isPodcastLibrary;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isOffline ? Icons.cloud_off_rounded
              : isPod ? Icons.podcasts_rounded : Icons.headphones_rounded,
            size: 64, color: cs.onSurface.withValues(alpha: 0.15)),
          const SizedBox(height: 16),
          Text(isOffline
              ? (isPod ? l.absorbingNoDownloadedEpisodes : l.absorbingNoDownloadedBooks)
              : (isPod ? l.absorbingNothingPlayingYet : Wording.of(context).absorbingNothingAbsorbingYet),
            style: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text(isOffline
              ? (isPod ? l.absorbingDownloadEpisodesToListen : l.absorbingDownloadBooksToListen)
              : (isPod ? l.absorbingStartEpisodeFromShows : l.absorbingStartBookFromLibrary),
            style: tt.bodySmall?.copyWith(color: cs.onSurface.withValues(alpha: 0.24))),
        ],
      ),
    );
  }

  void _showReorderSheet(BuildContext context, LibraryProvider lib, List<Map<String, dynamic>> books) {
    final keys = books.map((b) => _absorbingKey(b)).toList();
    final needsMoreRoom = MediaQuery.sizeOf(context).height < 600 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.2;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: needsMoreRoom ? 0.9 : 0.7,
        minChildSize: needsMoreRoom ? 0.85 : 0.5,
        maxChildSize: 1.0,
        builder: (_, scrollController) => _ReorderAbsorbingSheet(
          keys: keys,
          books: books,
          lib: lib,
          scrollController: scrollController,
          absorbingKeyFn: _absorbingKey,
          queueMode: _queueMode,
          isMerged: _mergeLibraries,
          isPodcast: lib.isPodcastLibrary,
          currentItemId: _player.currentEpisodeId != null
              ? '${_player.currentItemId}-${_player.currentEpisodeId}'
              : _player.currentItemId,
          onQueueModeChanged: (mode) async {
            if (mode == 'playlist') {
              final pid = await PlayerSettings.getQueuePlaylistId();
              if (pid == null) {
                if (context.mounted) {
                  final hint = AppLocalizations.of(context)!.queueModePlaylistHint;
                  showOverlayToast(context, hint,
                      icon: Icons.playlist_play_rounded);
                }
                return;
              }
              await PlayerSettings.setQueueModePlaylist(pid);
              unawaited(lib.syncQueueAutoDownloads());
              return;
            }
            if (_mergeLibraries || _queueMode == 'playlist') {
              await PlayerSettings.setBookQueueMode(mode);
              await PlayerSettings.setPodcastQueueMode(mode);
            } else {
              final isPod = _player.currentItemId == null
                  ? lib.isPodcastLibrary
                  : _player.currentEpisodeId != null;
              if (isPod) {
                await PlayerSettings.setPodcastQueueMode(mode);
              } else {
                await PlayerSettings.setBookQueueMode(mode);
              }
            }
            PlayerSettings.notifySettingsChanged();
            unawaited(lib.syncQueueAutoDownloads());
          },
        ),
      ),
    );
  }
}

// ─── PAGE DOTS ──────────────────────────────────────────────

class _PageDots extends StatelessWidget {
  final int count;
  final PageController controller;
  const _PageDots({required this.count, required this.controller});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, constraints) {
      // Active dot is 20 wide, inactive is 6, each has horizontal padding on both sides.
      // Solve for padding: count * (6 + 2*pad) + (20 - 6) <= maxWidth
      // pad = (maxWidth - 14 - count * 6) / (count * 2)
      const double dotSize = 6;
      const double activeDotWidth = 20;
      final maxWidth = constraints.maxWidth;
      final extraActive = activeDotWidth - dotSize;
      final available = maxWidth - extraActive - count * dotSize;
      final hPad = (available / (count * 2)).clamp(1.5, 8.0);

      return ListenableBuilder(
        listenable: controller,
        builder: (_, __) {
          final page = controller.hasClients && controller.positions.length == 1 ? (controller.page ?? 0).round() : 0;
          // The compact phone header can leave less width than the dots'
          // minimum footprint (padding bottoms out at 1.5); an unclipped Row
          // then paints under the Stop button. Scale the whole strip down
          // instead when it genuinely doesn't fit.
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(count, (i) {
              final active = i == page;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => controller.animateToPage(i,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    width: active ? activeDotWidth : dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: active ? cs.onSurface.withValues(alpha: 0.54) : cs.onSurface.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              );
            }),
            ),
          );
        },
      );
    });
  }
}

// ─── REORDER ABSORBING SHEET ──────────────────────────────────

class _ReorderAbsorbingSheet extends StatefulWidget {
  final List<String> keys;
  final List<Map<String, dynamic>> books;
  final LibraryProvider lib;
  final ScrollController scrollController;
  final String Function(Map<String, dynamic>) absorbingKeyFn;
  final String queueMode;
  final bool isMerged;
  final bool isPodcast;
  final ValueChanged<String> onQueueModeChanged;
  final String? currentItemId;

  const _ReorderAbsorbingSheet({
    required this.keys,
    required this.books,
    required this.lib,
    required this.scrollController,
    required this.absorbingKeyFn,
    required this.queueMode,
    required this.isMerged,
    required this.isPodcast,
    required this.onQueueModeChanged,
    required this.currentItemId,
  });

  @override
  State<_ReorderAbsorbingSheet> createState() => _ReorderAbsorbingSheetState();
}

class _ReorderAbsorbingSheetState extends State<_ReorderAbsorbingSheet> {
  late List<String> _order;
  late Map<String, Map<String, dynamic>> _booksByKey;
  late String _queueMode;
  late final DownloadService _downloads;
  late final AudioPlayerService _player;
  String? _currentItemId;
  final GlobalKey _currentRowKey = GlobalKey();

  /// Bring the playing item into view once a long series or playlist list
  /// lands, so a 170-book series doesn't open at book 1. Rows are one title
  /// and one subtitle line, so a rough jump gets close and ensureVisible on
  /// the now-built row finishes the job.
  void _scrollToCurrent(List<String> orderedKeys) {
    final current = _currentItemId;
    if (current == null) return;
    final index = orderedKeys.indexOf(current);
    if (index < 3) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = widget.scrollController;
      if (!controller.hasClients) return;
      final rowExtent = 60.0 * MediaQuery.textScalerOf(context).scale(1);
      final target = ((index - 2) * rowExtent)
          .clamp(0.0, controller.position.maxScrollExtent);
      controller.jumpTo(target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _currentRowKey.currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(ctx, alignment: 0.15);
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _order = List.from(widget.keys);
    _booksByKey = {
      for (final b in widget.books) widget.absorbingKeyFn(b): b,
    };
    _queueMode = widget.queueMode;
    _currentItemId = widget.currentItemId;
    _downloads = DownloadService()..addListener(_onDownloadsChanged);
    _player = AudioPlayerService()..addListener(_onPlayerChanged);
    PlayerSettings.settingsChanged.addListener(_refreshMode);
    PlayerSettings.getShowUpNextLabel().then((v) {
      if (mounted) setState(() => _showUpNext = v);
    });
    final showId = _currentPodcastShowId;
    if (showId != null) {
      PlayerSettings.getPodcastAdvanceDir(showId).then((v) {
        if (mounted && _currentPodcastShowId == showId) {
          setState(() => _podcastAdvanceDir = v);
        }
      });
    }
    unawaited(_refreshMode());
    unawaited(_loadModeContent());
  }

  bool _showUpNext = true;
  bool _queueAutoDownload = false;
  bool _queueDownloadSettingsLoaded = false;
  int _rollingDownloadCount = 3;
  String _podcastAdvanceDir = 'oldest_first';

  void _onDownloadsChanged() {
    if (mounted) setState(() {});
  }

  void _onPlayerChanged() {
    final itemId = _player.currentItemId;
    final episodeId = _player.currentEpisodeId;
    final nextKey = itemId == null
        ? null
        : episodeId == null
            ? itemId
            : '$itemId-$episodeId';
    if (!mounted || nextKey == _currentItemId) return;
    setState(() {
      _currentItemId = nextKey;
      _queueDownloadSettingsLoaded = false;
      _seriesBooks = null;
      _seriesId = null;
      _seriesName = null;
      _seriesLibraryId = null;
      _showEpisodes = null;
      _showItem = null;
      _showName = null;
    });
    final showId = _currentPodcastShowId;
    if (showId != null) {
      PlayerSettings.getPodcastAdvanceDir(showId).then((value) {
        if (mounted && _currentPodcastShowId == showId) {
          setState(() => _podcastAdvanceDir = value);
        }
      });
    }
    unawaited(_refreshMode());
    unawaited(_loadModeContent());
  }

  // Show id of the currently playing podcast, or null if a book (or nothing)
  // is playing. _currentItemId is the compound "<itemId>-<episodeId>" key for
  // podcasts, so a length past 36 means an episode is playing.
  String? get _currentPodcastShowId {
    final id = _currentItemId;
    if (id == null || id.length <= 36) return null;
    return id.substring(0, 36);
  }

  bool get _currentIsPodcast =>
      _currentPodcastShowId != null ||
      (_currentItemId == null && widget.isPodcast);

  /// The source whose own auto-download toggle governs this queue. Playlists
  /// and collections own theirs the same way a series does; the manual queue
  /// has no source, so it falls back to the global setting.
  String? get _activeAutoDownloadSourceId {
    if (_queueMode == 'auto_next') return _currentPodcastShowId ?? _seriesId;
    if (_queueMode == 'playlist' || _queueMode == 'collection') {
      return _activeQueueSourceId;
    }
    return null;
  }

  Future<void> _refreshQueueDownloadSettings() async {
    final queueMode = _queueMode;
    final sourceId = _activeAutoDownloadSourceId;
    final globalEnabled = await PlayerSettings.getQueueAutoDownload();
    final count = await PlayerSettings.getRollingDownloadCount();
    if (!mounted ||
        queueMode != _queueMode ||
        sourceId != _activeAutoDownloadSourceId) return;
    setState(() {
      _queueAutoDownload = resolveQueueAutoDownloadEnabled(
        queueMode: queueMode,
        globalEnabled: globalEnabled,
        activeSourceId: sourceId,
        activeSourceEnabled:
            sourceId != null && widget.lib.isRollingDownloadEnabled(sourceId),
      );
      _rollingDownloadCount = count;
      _queueDownloadSettingsLoaded = true;
    });
  }

  /// Name the thing the switch actually acts on, so it's clear the toggle is
  /// scoped to this series/playlist/collection and not to every queue.
  String _autoDownloadLabel(AppLocalizations l) {
    switch (_queueMode) {
      case 'auto_next':
        return _currentPodcastShowId != null
            ? l.autoDownloadThisShowLabel
            : l.autoDownloadThisSeriesLabel;
      case 'playlist':
        return l.autoDownloadThisPlaylistLabel;
      case 'collection':
        return l.autoDownloadThisCollectionLabel;
      default:
        return l.autoDownloadQueue;
    }
  }

  Future<void> _setQueueAutoDownload(bool value) async {
    final sourceId = _activeAutoDownloadSourceId;
    setState(() => _queueAutoDownload = value);
    if (sourceId != null) {
      if (value) {
        final kind = _queueMode == 'playlist'
            ? 'playlist'
            : _queueMode == 'collection'
                ? 'collection'
                : _currentPodcastShowId != null
                    ? 'podcast'
                    : 'series';
        await widget.lib.enableRollingDownload(sourceId, kind: kind);
      } else {
        await widget.lib.disableRollingDownload(sourceId);
      }
    } else {
      await PlayerSettings.setQueueAutoDownload(value);
    }
    unawaited(widget.lib.syncQueueAutoDownloads());
  }

  // Stage 3: mode-aware rendering. For auto_next we show the active series'
  // books; for playlist we show the active playlist's items. Cached here so
  // the list paints without a flash while the API call completes.
  List<Map<String, dynamic>>? _seriesBooks;
  String? _seriesId;
  String? _seriesName;
  // The series' own library: with libraries merged it can be another one.
  String? _seriesLibraryId;
  List<Map<String, dynamic>>? _playlistItems;
  String? _playlistId;
  String? _playlistName;
  List<Map<String, dynamic>>? _collectionBooks;
  String? _collectionId;
  String? _collectionName;
  // Set while a playlist / collection is the queue or is remembered after
  // playing something outside it, so its chip stays on offer.
  String? _rememberedPlaylistId;
  String? _rememberedCollectionName;
  String? _activeQueueSourceId;
  int _modeContentGeneration = 0;
  // Podcast auto_next: the current show's episodes (unsorted - the list sorts
  // by _podcastAdvanceDir at build so flipping the toggle reorders live).
  List<Map<String, dynamic>>? _showEpisodes;
  Map<String, dynamic>? _showItem;
  String? _showName;

  Future<void> _loadModeContent() async {
    final generation = ++_modeContentGeneration;
    if (_queueMode == 'auto_next') {
      // Discriminate on the playing item, not the library: a podcast can be
      // playing inside a book library (and vice versa). Podcast auto advances
      // within the current show; books advance through the series.
      if (_currentPodcastShowId != null) {
        await _loadShowEpisodes(generation);
      } else if (_currentItemId != null) {
        await _loadSeriesBooks(generation);
      }
    } else if (_queueMode == 'playlist') {
      await _loadPlaylistContent(generation);
    } else if (_queueMode == 'collection') {
      await _loadCollectionContent(generation);
    }
    if (!mounted || generation != _modeContentGeneration) return;
    await _refreshQueueDownloadSettings();
  }

  Future<void> _loadShowEpisodes(int generation) async {
    final showId = _currentPodcastShowId;
    if (showId == null) return;
    // The absorbing cache only holds per-episode synthetic entries, so fetch
    // the show fresh to get the full episode list.
    final item = await widget.lib.fetchLibraryItem(showId);
    if (!mounted ||
        generation != _modeContentGeneration ||
        _queueMode != 'auto_next' ||
        item == null ||
        _currentPodcastShowId != showId) {
      return;
    }
    final media = item['media'] as Map<String, dynamic>? ?? const {};
    final eps = (media['episodes'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final metadata = media['metadata'] as Map<String, dynamic>? ?? const {};
    setState(() {
      _showItem = item;
      _showEpisodes = eps;
      _showName = metadata['title'] as String?;
    });
  }

  Future<void> _loadSeriesBooks(int generation) async {
    final currentId = _currentItemId;
    if (currentId == null) return;
    final cache = widget.lib.absorbingItemCache;
    Map<String, dynamic>? data = cache[currentId];
    final auth = widget.lib;
    // Fall back to the server if we don't have full series metadata cached.
    if (data == null || widget.lib.extractSeries(data).$1 == null) {
      final fetched = await auth.fetchLibraryItem(currentId);
      if (fetched != null) data = fetched;
    }
    if (data == null) return;
    final (sid, _) = widget.lib.extractSeries(data);
    if (sid == null) return;
    final libraryId = data['libraryId'] as String? ?? widget.lib.selectedLibraryId;
    if (libraryId == null) return;
    final books = await auth.fetchBooksBySeries(libraryId, sid);
    if (!mounted ||
        generation != _modeContentGeneration ||
        _queueMode != 'auto_next' ||
        _currentItemId != currentId) {
      return;
    }
    // Pull the series name from the current book's metadata.
    final media = data['media'] as Map<String, dynamic>? ?? const {};
    final metadata = media['metadata'] as Map<String, dynamic>? ?? const {};
    final seriesRaw = metadata['series'];
    String? seriesName;
    if (seriesRaw is List) {
      for (final s in seriesRaw) {
        if (s is Map && s['id'] == sid) {
          seriesName = s['name'] as String?;
          break;
        }
      }
    } else if (seriesRaw is Map) {
      seriesName = seriesRaw['name'] as String?;
    }
    books.sort((a, b) {
      final seqA = widget.lib.extractSeries(a).$2 ?? double.maxFinite;
      final seqB = widget.lib.extractSeries(b).$2 ?? double.maxFinite;
      return seqA.compareTo(seqB);
    });
    setState(() {
      _seriesBooks = books;
      _seriesId = sid;
      _seriesName = seriesName;
      _seriesLibraryId = libraryId;
    });
    _scrollToCurrent(
      [for (final b in books) b['id'] as String? ?? ''],
    );
  }

  Future<void> _loadPlaylistContent(int generation) async {
    final pid =
        _activeQueueSourceId ?? await PlayerSettings.getQueuePlaylistId();
    if (pid == null) return;
    final pl = await widget.lib.fetchPlaylistById(pid);
    final currentPid = await PlayerSettings.getQueuePlaylistId();
    if (!mounted ||
        generation != _modeContentGeneration ||
        _queueMode != 'playlist' ||
        currentPid != pid ||
        pl == null) {
      return;
    }
    final items = ((pl['items'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    setState(() {
      _playlistItems = items;
      _playlistId = pid;
      _playlistName = pl['name'] as String?;
      _activeQueueSourceId = pid;
    });
    _scrollToCurrent([
      for (final item in items)
        item['episodeId'] != null
            ? '${item['libraryItemId']}-${item['episodeId']}'
            : item['libraryItemId'] as String? ?? '',
    ]);
  }

  Future<void> _loadCollectionContent(int generation) async {
    final cid =
        _activeQueueSourceId ?? await PlayerSettings.getQueueCollectionId();
    if (cid == null) return;
    final c = await widget.lib.fetchCollectionById(cid);
    final currentCid = await PlayerSettings.getQueueCollectionId();
    if (!mounted ||
        generation != _modeContentGeneration ||
        _queueMode != 'collection' ||
        currentCid != cid ||
        c == null) {
      return;
    }
    final books = ((c['books'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    setState(() {
      _collectionBooks = books;
      _collectionId = cid;
      _collectionName = c['name'] as String?;
      _activeQueueSourceId = cid;
    });
  }

  @override
  void dispose() {
    _downloads.removeListener(_onDownloadsChanged);
    _player.removeListener(_onPlayerChanged);
    PlayerSettings.settingsChanged.removeListener(_refreshMode);
    super.dispose();
  }

  Future<void> _refreshMode() async {
    final bm = await PlayerSettings.getBookQueueMode();
    final pm = await PlayerSettings.getPodcastQueueMode();
    String mode;
    if (bm == 'playlist' || pm == 'playlist') {
      mode = 'playlist';
    } else if (bm == 'collection') {
      mode = _currentIsPodcast ? pm : 'collection';
    } else if (widget.isMerged) {
      const order = ['off', 'manual', 'auto_next'];
      final bi = order.indexOf(bm);
      final pi = order.indexOf(pm);
      mode = order[(bi < pi ? bi : pi).clamp(0, 2)];
    } else {
      mode = _currentIsPodcast ? pm : bm;
    }
    final rememberedPlaylistId = await PlayerSettings.getQueuePlaylistId();
    final rememberedCollectionName =
        await PlayerSettings.getQueueCollectionName();
    final sourceId = mode == 'playlist'
        ? rememberedPlaylistId
        : mode == 'collection'
            ? await PlayerSettings.getQueueCollectionId()
            : null;
    if (!mounted) return;
    final modeChanged = mode != _queueMode;
    final sourceChanged = sourceId != _activeQueueSourceId;
    if (rememberedPlaylistId != _rememberedPlaylistId ||
        rememberedCollectionName != _rememberedCollectionName) {
      setState(() {
        _rememberedPlaylistId = rememberedPlaylistId;
        _rememberedCollectionName = rememberedCollectionName;
      });
    }
    if (modeChanged || sourceChanged) {
      setState(() {
        _queueMode = mode;
        _activeQueueSourceId = sourceId;
        _queueDownloadSettingsLoaded = false;
        if (modeChanged || mode == 'playlist') {
          _playlistItems = null;
          _playlistId = null;
          _playlistName = null;
        }
        if (modeChanged || mode == 'collection') {
          _collectionBooks = null;
          _collectionId = null;
          _collectionName = null;
        }
      });
      await _loadModeContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(children: [
        // Handle
        Center(child: Container(
          margin: const EdgeInsets.only(top: 8),
          width: 32, height: 4,
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        )),
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(children: [
            Expanded(child: Text(l.absorbingManageQueue,
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
            TextButton(
              onPressed: () {
                widget.lib.reorderAbsorbing(_order);
                Navigator.pop(context);
              },
              child: Text(l.absorbingDone),
            ),
          ]),
        ),
        // Queue mode toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'off', icon: const Icon(Icons.stop_rounded, size: 16), label: FittedBox(fit: BoxFit.scaleDown, child: Text(l.queueModeOff, maxLines: 1))),
              ButtonSegment(value: 'manual', icon: const Icon(Icons.queue_music_rounded, size: 16), label: FittedBox(fit: BoxFit.scaleDown, child: Text(l.queueModeManual, maxLines: 1))),
              ButtonSegment(value: 'auto_next', icon: const Icon(Icons.skip_next_rounded, size: 16),
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.isMerged ? l.queueModeAuto : _currentIsPodcast ? l.queueModeShowLabel : l.queueModeSeriesLabel, maxLines: 1))),
              // BookOrbit has no playlists.
              if (!context.read<AuthProvider>().isBookOrbit || _queueMode == 'playlist')
                ButtonSegment(value: 'playlist', icon: const Icon(Icons.playlist_play_rounded, size: 16), label: FittedBox(fit: BoxFit.scaleDown, child: Text(l.queueModePlaylist, maxLines: 1))),
              // Collection mode is entered via a collection's Play button, not
              // picked here - shown only while active so the selection is valid.
              if (_queueMode == 'collection')
                ButtonSegment(value: 'collection', icon: const Icon(Icons.collections_bookmark_rounded, size: 16), label: FittedBox(fit: BoxFit.scaleDown, child: Text(l.queueModeCollection, maxLines: 1))),
            ],
            selected: {_queueMode},
            onSelectionChanged: (v) {
              if (v.isNotEmpty) widget.onQueueModeChanged(v.first);
            },
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        if (_queueMode != 'off')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Column(children: [
              Row(children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_autoDownloadLabel(l),
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    Text(
                      _queueAutoDownload
                          ? l.autoDownloadQueueOnSubtitle(_rollingDownloadCount)
                          : l.autoDownloadQueueOffSubtitle,
                      style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant, fontSize: 11.5),
                    ),
                  ],
                )),
                if (_queueAutoDownload)
                  Tooltip(
                    message: l.keepNext,
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _rollingDownloadCount,
                        isDense: true,
                        items: const [2, 3, 4, 5]
                            .map((count) => DropdownMenuItem(
                                  value: count,
                                  child: Text('$count'),
                                ))
                            .toList(),
                        onChanged: _queueDownloadSettingsLoaded
                            ? (value) async {
                                if (value == null) return;
                                setState(() => _rollingDownloadCount = value);
                                await PlayerSettings.setRollingDownloadCount(value);
                                unawaited(widget.lib.syncQueueAutoDownloads());
                              }
                            : null,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Switch(
                  value: _queueAutoDownload,
                  onChanged: _queueDownloadSettingsLoaded
                      ? _setQueueAutoDownload
                      : null,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ]),
            ]),
          ),
        if (_queueMode != 'off')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(children: [
              Expanded(child: Text(l.showUpNextLabel,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
              Switch(
                value: _showUpNext,
                onChanged: (v) {
                  setState(() => _showUpNext = v);
                  PlayerSettings.setShowUpNextLabel(v);
                },
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ]),
          ),
        if (_queueMode == 'auto_next' && _currentPodcastShowId != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.reversePlayOrder,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                Text(
                  _podcastAdvanceDir == 'newest_first'
                      ? l.episodeListPlaysNewerToOlder
                      : l.episodeListPlaysOlderToNewer,
                  style: tt.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant, fontSize: 11.5),
                ),
              ])),
              Switch(
                value: _podcastAdvanceDir == 'newest_first',
                onChanged: (v) async {
                  final dir = v ? 'newest_first' : 'oldest_first';
                  setState(() => _podcastAdvanceDir = dir);
                  await PlayerSettings.setPodcastAdvanceDir(
                      _currentPodcastShowId!, dir);
                  unawaited(widget.lib.syncQueueAutoDownloads());
                },
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ]),
          ),
        if (_queueMode == 'auto_next' && !_currentIsPodcast && _seriesId != null)
          _modeHeaderButton(
            cs, tt,
            label: l.openSeries,
            subtitle: _seriesName,
            icon: Icons.collections_bookmark_rounded,
            onTap: () {
              final auth = context.read<AuthProvider>();
              final outer = rootNavigatorKey.currentContext ?? context;
              Navigator.pop(context);
              showSeriesBooksSheet(
                outer,
                seriesName: _seriesName ?? '',
                seriesId: _seriesId,
                books: const [],
                serverUrl: auth.serverUrl,
                token: auth.token,
                libraryId: _seriesLibraryId ?? widget.lib.selectedLibraryId,
              );
            },
          ),
        if (_queueMode == 'auto_next' && _currentPodcastShowId != null && _showItem != null)
          _modeHeaderButton(
            cs, tt,
            label: l.allEpisodes,
            subtitle: _showName,
            icon: Icons.podcasts_rounded,
            onTap: () {
              final outer = rootNavigatorKey.currentContext ?? context;
              Navigator.pop(context);
              EpisodeListSheet.show(outer, _showItem!);
            },
          ),
        if (_queueMode == 'playlist' && _playlistId != null)
          _modeHeaderButton(
            cs, tt,
            label: l.openPlaylist,
            subtitle: _playlistName,
            icon: Icons.playlist_play_rounded,
            onTap: () {
              final outer = rootNavigatorKey.currentContext ?? context;
              Navigator.pop(context);
              PlaylistDetailSheet.show(outer, _playlistId!);
            },
          ),
        if (_queueMode == 'collection' && _collectionId != null)
          _modeHeaderButton(
            cs, tt,
            label: l.openCollection,
            subtitle: _collectionName,
            icon: Icons.collections_bookmark_rounded,
            onTap: () {
              final outer = rootNavigatorKey.currentContext ?? context;
              Navigator.pop(context);
              CollectionDetailSheet.show(outer, _collectionId!);
            },
          ),
        Expanded(
          child: _buildQueueList(cs, tt, l, bottomInset),
        ),
      ]),
    );
  }

  Widget _modeHeaderButton(
    ColorScheme cs,
    TextTheme tt, {
    required String label,
    String? subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  if (subtitle != null && subtitle.isNotEmpty)
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }

  Widget _buildQueueList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    if (_queueMode == 'auto_next') {
      if (_currentPodcastShowId != null) {
        return _buildShowEpisodesList(cs, tt, l, bottomInset);
      }
      // A book library with nothing playing has no series context to load, so
      // fall through to the manual queue rather than spinning forever.
      if (!_currentIsPodcast && _currentItemId != null) {
        return _buildSeriesList(cs, tt, l, bottomInset);
      }
      return _buildManualList(cs, tt, l, bottomInset);
    }
    if (_queueMode == 'playlist') {
      return _buildPlaylistList(cs, tt, l, bottomInset);
    }
    if (_queueMode == 'collection') {
      return _buildCollectionList(cs, tt, l, bottomInset);
    }
    return _buildManualList(cs, tt, l, bottomInset);
  }

  Widget _buildCollectionList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    final books = _collectionBooks;
    if (books == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (books.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            Wording.from(l).absorbingNothingAbsorbingYet,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: widget.scrollController,
      padding: EdgeInsets.only(bottom: bottomInset + 16),
      itemCount: books.length,
      itemBuilder: (context, i) {
        final book = books[i];
        final id = book['id'] as String? ?? '';
        return _readOnlyQueueItem(cs, tt, l, key: id, book: book, index: i);
      },
    );
  }

  Widget _buildShowEpisodesList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    final eps = _showEpisodes;
    if (eps == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (eps.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            Wording.from(l).absorbingNothingAbsorbingYet,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
      );
    }
    final showId = _currentPodcastShowId;
    final newestFirst = _podcastAdvanceDir == 'newest_first';
    final sorted = [...eps]..sort((a, b) {
        final at = (a['publishedAt'] as num?)?.toInt() ?? 0;
        final bt = (b['publishedAt'] as num?)?.toInt() ?? 0;
        return newestFirst ? bt.compareTo(at) : at.compareTo(bt);
      });
    return ListView.builder(
      controller: widget.scrollController,
      padding: EdgeInsets.only(bottom: bottomInset + 16),
      itemCount: sorted.length,
      itemBuilder: (context, i) {
        final ep = sorted[i];
        final epId = ep['id'] as String? ?? '';
        return _readOnlyQueueItem(
          cs, tt, l,
          key: '$showId-$epId',
          book: _showItem ?? const {},
          index: i,
          episodeOverride: ep,
        );
      },
    );
  }

  Widget _buildSeriesList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    final books = _seriesBooks;
    if (books == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (books.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            Wording.from(l).absorbingNothingAbsorbingYet,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
      );
    }
    // Sort by series sequence (numeric leading).
    books.sort((a, b) {
      double seqOf(Map<String, dynamic> book) {
        final (_, seq) = widget.lib.extractSeries(book);
        return seq ?? double.maxFinite;
      }
      return seqOf(a).compareTo(seqOf(b));
    });
    return ListView.builder(
      controller: widget.scrollController,
      padding: EdgeInsets.only(bottom: bottomInset + 16),
      itemCount: books.length,
      itemBuilder: (context, i) {
        final book = books[i];
        final id = book['id'] as String? ?? '';
        return _readOnlyQueueItem(cs, tt, l, key: id, book: book, index: i);
      },
    );
  }

  Widget _buildPlaylistList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    final items = _playlistItems;
    if (items == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l.playlistAllFinished,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ),
      );
    }
    return ListView.builder(
      controller: widget.scrollController,
      padding: EdgeInsets.only(bottom: bottomInset + 16),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final libraryItemId = item['libraryItemId'] as String? ?? '';
        final episodeId = item['episodeId'] as String?;
        final key = episodeId != null ? '$libraryItemId-$episodeId' : libraryItemId;
        final book = item['libraryItem'] as Map<String, dynamic>? ?? const {};
        return _readOnlyQueueItem(
          cs, tt, l,
          key: key,
          book: book,
          index: i,
          episodeOverride: item['episode'] as Map<String, dynamic>?,
        );
      },
    );
  }

  Widget _downloadStatus(String key, ColorScheme cs) {
    if (_downloads.isDownloaded(key)) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Icon(Icons.download_done_rounded, size: 18, color: cs.primary),
      );
    }
    if (_downloads.isDownloading(key)) {
      final progress = _downloads.downloadProgress(key);
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            value: progress > 0 ? progress : null,
            strokeWidth: 2,
            color: cs.primary,
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _readOnlyQueueItem(
    ColorScheme cs,
    TextTheme tt,
    AppLocalizations l, {
    required String key,
    required Map<String, dynamic> book,
    required int index,
    Map<String, dynamic>? episodeOverride,
  }) {
    final media = book['media'] as Map<String, dynamic>? ?? const {};
    final metadata = media['metadata'] as Map<String, dynamic>? ?? const {};
    final title = metadata['title'] as String? ?? l.unknown;
    final author = metadata['authorName'] as String? ?? '';
    final epTitle = episodeOverride?['title'] as String?;
    final isFinished = widget.lib.isItemFinishedByKey(key);
    final isPlaying = _currentItemId == key;
    return Padding(
      key: isPlaying ? _currentRowKey : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // Tapping a series book or playlist item plays it. For playlist
          // items the user expects this to be the same as opening the item
          // from the playlist sheet; closing the manage queue sheet first.
          Navigator.pop(context);
          final api = context.read<AuthProvider>().apiService;
          if (api == null) return;
          late Future<String?> playback;
          if (key.length > 36) {
            // podcast compound key
            final showId = key.substring(0, 36);
            final epId = key.substring(37);
            playback = AudioPlayerService().playItem(
              api: api,
              itemId: showId,
              title: epTitle ?? title,
              author: title,
              coverUrl: widget.lib.getCoverUrl(showId),
              totalDuration: (episodeOverride?['duration'] as num?)?.toDouble() ?? 0,
              chapters: const [],
              episodeId: epId,
              episodeTitle: epTitle,
              libraryId: book['libraryId'] as String? ?? widget.lib.selectedLibraryId,
              fromUi: true,
            );
          } else {
            playback = AudioPlayerService().playItem(
              api: api,
              itemId: key,
              title: title,
              author: author,
              coverUrl: widget.lib.getCoverUrl(key),
              totalDuration: (media['duration'] as num?)?.toDouble() ?? 0,
              chapters: media['chapters'] as List<dynamic>? ?? const [],
              libraryId: book['libraryId'] as String? ?? widget.lib.selectedLibraryId,
              fromUi: true,
            );
          }
          unawaited(playback.then((error) async {
            if (error == null) {
              await widget.lib.syncQueueAutoDownloads();
            }
          }));
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isPlaying
                ? cs.primaryContainer.withValues(alpha: 0.25)
                : (isFinished ? cs.onSurface.withValues(alpha: 0.03) : Colors.transparent),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            SizedBox(
              width: 30,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('${index + 1}',
                    maxLines: 1,
                    softWrap: false,
                    style: tt.labelMedium?.copyWith(
                      color: isFinished ? cs.onSurface.withValues(alpha: 0.3) : cs.primary,
                      fontWeight: FontWeight.w700,
                    )),
              ),
            ),
            if (isFinished)
              Icon(Icons.check_circle_rounded,
                  size: 16, color: Colors.green.withValues(alpha: 0.5))
            else
              () {
                final progress = widget.lib.getProgress(key);
                return progress > 0
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 2.5,
                          backgroundColor: cs.surfaceContainerHighest,
                          color: cs.primary,
                        ),
                      )
                    : Icon(Icons.circle_outlined,
                        size: 16, color: cs.onSurface.withValues(alpha: 0.2));
              }(),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(epTitle ?? title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(
                        color: isFinished
                            ? cs.onSurface.withValues(alpha: 0.4)
                            : null,
                      )),
                  if (epTitle != null)
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))
                  else if (author.isNotEmpty)
                    Text(author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            _downloadStatus(key, cs),
          ]),
        ),
      ),
    );
  }

  Widget _buildManualList(ColorScheme cs, TextTheme tt, AppLocalizations l, double bottomInset) {
    return ReorderableListView.builder(
      scrollController: widget.scrollController,
      buildDefaultDragHandles: false,
      onReorderStart: (_) => Haptics.medium(),
      padding: EdgeInsets.only(bottom: bottomInset + 16),
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            color: cs.surfaceContainer,
            child: child,
          ),
          child: child,
        );
      },
      itemCount: _order.length,
      onReorder: (oldIdx, newIdx) {
        setState(() {
          if (newIdx > oldIdx) newIdx--;
          final item = _order.removeAt(oldIdx);
          _order.insert(newIdx, item);
        });
      },
      itemBuilder: (context, i) {
        final key = _order[i];
        final book = _booksByKey[key];
        if (book == null) return SizedBox.shrink(key: ValueKey(key));

              final media = book['media'] as Map<String, dynamic>? ?? {};
              final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
              final title = metadata['title'] as String? ?? l.unknown;
              final author = metadata['authorName'] as String? ?? '';
              final re = book['recentEpisode'] as Map<String, dynamic>?;
              final epTitle = re?['title'] as String?;
              final isFinished = widget.lib.isItemFinishedByKey(key);

              return Dismissible(
                key: ValueKey(key),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.remove_circle_outline_rounded, color: cs.error),
                ),
                onDismissed: (_) {
                  final removedKey = _order[i];
                  setState(() => _order.removeAt(i));
                  widget.lib.removeFromAbsorbing(removedKey);
                  widget.lib.reorderAbsorbing(_order);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isFinished ? cs.onSurface.withValues(alpha: 0.03) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(children: [
                      // Queue position number
                      SizedBox(width: 24, child: Text('${i + 1}',
                        style: tt.labelMedium?.copyWith(
                          color: isFinished ? cs.onSurface.withValues(alpha: 0.3) : cs.primary,
                          fontWeight: FontWeight.w700,
                        ))),
                      // Progress indicator
                      if (isFinished)
                        Icon(Icons.check_circle_rounded, size: 16, color: Colors.green.withValues(alpha: 0.5))
                      else ...[
                        () {
                          final progress = widget.lib.getProgress(key);
                          return progress > 0
                              ? SizedBox(width: 16, height: 16,
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 2.5,
                                    backgroundColor: cs.surfaceContainerHighest,
                                    color: cs.primary,
                                  ))
                              : Icon(Icons.circle_outlined, size: 16, color: cs.onSurface.withValues(alpha: 0.2));
                        }(),
                      ],
                      const SizedBox(width: 8),
                      // Title + subtitle
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(epTitle ?? title,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: tt.bodyMedium?.copyWith(
                              color: isFinished ? cs.onSurface.withValues(alpha: 0.4) : null,
                            )),
                          if (epTitle != null)
                            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          if (author.isNotEmpty && epTitle == null)
                            Text(author, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      )),
                      _downloadStatus(key, cs),
                      // Drag handle (long-press to avoid conflict with system home gesture)
                      _DragHandle(index: i, color: cs.onSurface),
                    ]),
                  ),
                ),
              );
            },
          );
  }
}

// ─── DRAG HANDLE WITH HOLD FEEDBACK ─────────────────────────

class _DragHandle extends StatefulWidget {
  final int index;
  final Color color;
  const _DragHandle({required this.index, required this.color});

  @override
  State<_DragHandle> createState() => _DragHandleState();
}

class _DragHandleState extends State<_DragHandle> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  // Match ReorderableDelayedDragStartListener's default delay
  static const _holdDuration = Duration(milliseconds: 500);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _holdDuration);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        Haptics.medium();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDown(PointerDownEvent _) {
    _controller.forward(from: 0);
  }

  void _onUp(PointerEvent _) {
    _controller.stop();
    _controller.reset();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onDown,
      onPointerUp: _onUp,
      onPointerCancel: _onUp,
      child: ReorderableDelayedDragStartListener(
        index: widget.index,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final ready = _controller.isCompleted;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: ready ? widget.color.withValues(alpha: 0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.drag_handle_rounded, size: 20,
                color: widget.color.withValues(alpha: ready ? 0.7 : 0.3)),
            );
          },
        ),
      ),
    );
  }
}

/// Ticks even while the page is covered, unlike a State's own tickers, so a
/// move started just before the full player opens over the page still
/// finishes behind it.
class _UncoveredTickerProvider implements TickerProvider {
  const _UncoveredTickerProvider();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}
