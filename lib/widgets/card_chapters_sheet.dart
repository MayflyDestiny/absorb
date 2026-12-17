import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../screens/app_shell.dart';
import '../services/audio_player_service.dart';
import '../services/serial_tracking_service.dart';
import '../services/chapter_lookup.dart';
import '../services/chromecast_service.dart';
import '../services/jump_undo.dart';
import '../utils/series_id.dart';
import 'absorbing_shared.dart';
import 'adaptive_modal.dart';
import 'expressive.dart';
import 'tints.dart';
import 'tonal_book_theme.dart';

void showChaptersSheet({
  required BuildContext context,
  required Color accent,
  required TextTheme tt,
  required List<dynamic> chapters,
  required double totalDuration,
  required double currentPosition,
  required bool isPlaybackActive,
  required bool isCastingThis,
  required double displaySpeed,
  required AudioPlayerService player,
  String? itemId,
}) {
  // The player holds the freshest chapter list while this book is loaded
  // (server updates are adopted live); prefer it over the card's snapshot.
  final liveChapters = (itemId != null &&
          player.currentItemId == itemId &&
          player.currentEpisodeId == null &&
          player.chapters.isNotEmpty)
      ? player.chapters
      : chapters;
  if (liveChapters.isEmpty) return;

  int currentIdx = -1;
  final serial = itemId == null ? null : SerialTrackingService.instance.infoFor(itemId);
  final caughtUp = itemId != null &&
      serial != null &&
      SerialTrackingService.instance.isFollowed(itemId) &&
      serial.caughtUp &&
      !serial.hasPendingUpdate;
  if (caughtUp) {
    currentIdx = liveChapters.length - 1;
  } else {
    for (int i = 0; i < liveChapters.length; i++) {
      final ch = liveChapters[i] as Map<String, dynamic>;
      final start = (ch['start'] as num?)?.toDouble() ?? 0;
      final end = (ch['end'] as num?)?.toDouble() ?? 0;
      if (currentPosition >= start && currentPosition < end) { currentIdx = i; break; }
    }
  }

  final sheetController = DraggableScrollableController();
  // Built once and handed back unchanged on every rebuild. Rebuilding the
  // body would re-run the header, the search field and every visible chapter
  // row, and rebuilding the sheet itself would make DraggableScrollableSheet
  // swap and dispose its extent. The keyboard moves the sheet with a
  // transform (see the builder below), so nothing here ever relayouts.
  Widget? sheetBody;
  Widget? sheet;
  showModalBottomSheet(
    context: context, isScrollControlled: true, useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      // Slide the sheet above the keyboard instead of resizing it. A resize
      // re-lays-out and re-rasters the whole sheet on every frame of the
      // keyboard animation, which reads as jank; the settings search is smooth
      // precisely because its page does nothing while the keyboard animates.
      // A translate only recomposites the sheet's (cached) layer.
      final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
      return LayoutBuilder(builder: (context, area) {
        return AnimatedBuilder(
          animation: sheetController,
          child: RepaintBoundary(
            child: sheet ??= DraggableScrollableSheet(
              controller: sheetController,
              expand: false, initialChildSize: 0.6, minChildSize: 0.05, snap: false, maxChildSize: 0.8,
              builder: (_, sc) => sheetBody ??= _ChaptersSheetBody(
                sc: sc,
                accent: accent,
                tt: tt,
                chapters: liveChapters,
                totalDuration: totalDuration,
                isPlaybackActive: isPlaybackActive,
                isCastingThis: isCastingThis,
                displaySpeed: displaySpeed,
                player: player,
                itemId: itemId,
                initialIndex: currentIdx,
              ),
            ),
          ),
          builder: (context, sheetChild) {
            // Cap the shift by the room left above the sheet. The user may
            // have dragged the sheet tall first; a fixed shift would then push
            // its header past the top of the screen. Following the extent live
            // keeps the header parked just under the top edge however tall the
            // sheet has grown.
            final extent =
                sheetController.isAttached ? sheetController.size : 0.6;
            final topEdge = area.maxHeight * (1 - extent);
            final shift = math.min(keyboard, math.max(0.0, topEdge - 12));
            return Transform.translate(
              offset: Offset(0, -shift),
              child: sheetChild,
            );
          },
        );
      });
    },
  ).whenComplete(() => sheetController.dispose());
}

class _ChaptersSheetBody extends StatefulWidget {
  final ScrollController sc;
  final Color accent;
  final TextTheme tt;
  final List<dynamic> chapters;
  final double totalDuration;
  final bool isPlaybackActive;
  final bool isCastingThis;
  final double displaySpeed;
  final AudioPlayerService player;
  final String? itemId;
  final int initialIndex;

  const _ChaptersSheetBody({
    required this.sc,
    required this.accent,
    required this.tt,
    required this.chapters,
    required this.totalDuration,
    required this.isPlaybackActive,
    required this.isCastingThis,
    required this.displaySpeed,
    required this.player,
    this.itemId,
    required this.initialIndex,
  });

  @override
  State<_ChaptersSheetBody> createState() => _ChaptersSheetBodyState();
}

class _ChaptersSheetBodyState extends State<_ChaptersSheetBody> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchOpen = false;
  String _query = '';

  /// Stable per-chapter keys so a chapter's row can be located by its number
  /// (and scrolled to the top with [Scrollable.ensureVisible]) without relying
  /// on any assumed row height.
  final Map<int, GlobalKey> _rowKeys = {};
  final GlobalKey _listKey = GlobalKey();

  /// The chapters being shown, held in state rather than read straight off
  /// [widget.chapters] so a server-side chapter edit (the ABS web UI is the
  /// usual editor for a Docker deployment) can land while the sheet is open.
  /// Seeded from the widget and replaced only on a genuine change - see
  /// [_onPlayerChanged].
  late List<dynamic> _chapters = widget.chapters;

  @override
  void initState() {
    super.initState();
    _syncOfflineFilter();
    _recomputeVisibleIndices();
    widget.player.addListener(_onPlayerChanged);
    // Open the list at the currently-playing chapter so the selection badge
    // and the visible rows agree on what's "now". A single first-frame jumpTo
    // (uniform rows -> exact pixel math) lands straight on the right chapter;
    // waiting for the entrance to finish only showed chapter 1 then flashed
    // over to the current one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialIndex > 0) {
        _anchorAtTop(widget.initialIndex);
      }
    });
  }

  /// Picks up a chapter list the player adopted from the server.
  ///
  /// The player also calls notifyListeners for unrelated reasons, so the
  /// comparison is what decides whether to rebuild - a cover update must not
  /// re-render the list. The search filter is recomputed only when the chapter
  /// count moved, since that is the only way a visible row's meaning changes.
  void _onPlayerChanged() {
    if (!mounted) return;
    final live = widget.player.chapters;
    // Offline mode rebuilds the list (only downloaded chapters are shown), so
    // a flipper needs to reach the recompute even when the chapter list itself
    // didn't change. [_syncOfflineFilter] re-reads the snapshot and reports
    // whether it actually changed; position ticks return false - the downloaded
    // set doesn't move with the clock (and the player memoizes the decode).
    final offlineFlip = _syncOfflineFilter();
    if (ChapterLookup.equivalent(_chapters, live) && !offlineFlip) return;
    final countChanged = live.length != _chapters.length || offlineFlip;
    setState(() {
      _chapters = live;
      if (countChanged) _recomputeVisibleIndices();
    });
  }

  int get _groupSize => 50;

  /// Original indices into [_chapters] matching the current query (all of
  /// them when empty). Keeping the original index means a row's number and its
  /// "finished" tick stay tied to the real chapter, not the filtered position.
  /// Recomputed only when the query changes — rebuilding the whole list on
  /// every build (including every frame of the sheet's entrance animation)
  /// was pure allocation churn for thousand-chapter books.
  List<int> _visibleIndices = const [];

  /// Offline state snapshot backing [_visibleIndices]: while offline the sheet
  /// shows ONLY the downloaded chapters (jumping a non-downloaded chapter would
  /// just no-op, so it is better the list simply doesn't show it). Updated only
  /// when [widget.player.offlineActive] flips, keeping position ticks cheap.
  bool _offlineShown = false;
  Set<int> _downloadedShown = const {};

  /// Re-reads the offline snapshot backing [_visibleIndices] and returns
  /// whether it CHANGED, so [_onPlayerChanged] knows a rebuild is needed.
  /// While offline the sheet shows ONLY the downloaded chapters (jumping a
  /// non-downloaded chapter would just no-op, so it is better the list simply
  /// doesn't show it). Position ticks run this every frame and mostly return
  /// false; the snapshot copy is only rebuilt on an actual change.
  bool _syncOfflineFilter() {
    final offline = widget.player.offlineActive;
    final downloaded =
        offline ? widget.player.downloadedChapterIndices : const <int>[];
    if (_offlineShown == offline &&
        _downloadedShown.length == downloaded.length &&
        downloaded.every(_downloadedShown.contains)) {
      return false;
    }
    _offlineShown = offline;
    _downloadedShown = offline ? Set.of(downloaded) : const <int>{};
    return true;
  }

  void _recomputeVisibleIndices() {
    final q = _query.trim().toLowerCase();
    _visibleIndices = [
      for (var i = 0; i < _chapters.length; i++)
        if ((!_offlineShown || _downloadedShown.contains(i)) &&
            (q.isEmpty ||
                ((_chapters[i] as Map<String, dynamic>)['title'] as String? ?? '')
                    .toLowerCase()
                    .contains(q)))
          i,
    ];
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    widget.player.removeListener(_onPlayerChanged);
    super.dispose();
  }

  void _setQuery(String v) => setState(() {
          _query = v;
          _recomputeVisibleIndices();
        });

  /// 打开搜索时把 sheet 展开到 80%（不是满高），上方仍留出一点上下文；
  /// 配合键盘上方的 Padding，搜索框和结果有足够空间，又不会整屏压满。
  void _setSearchOpen(bool open) {
    if (open == _searchOpen) return;
    setState(() {
      _searchOpen = open;
      if (!open) {
        _query = '';
        _searchCtrl.clear();
        _recomputeVisibleIndices();
      }
    });
  }

  void _toggleSearch() => _setSearchOpen(!_searchOpen);

  void _closeSearch() => _setSearchOpen(false);

  void _jumpTo(int index) {
    if (_searchOpen) _closeSearch();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchorAtTop(index);
    });
  }

  /// True uniform height of a chapter row. Rows are single-line [ListTile]s
  /// drawn at 56 via the list's [ListView.itemExtent], so the pixel-math scroll
  /// below is exact without measuring (a first-frame measure+setState just
  /// added a second layout to the entrance frame it was trying to smooth).
  final double _rowHeight = 56;

  /// Visible (filtered-list) position of an original chapter index. With an
  /// empty query the filtered list is the identity, so this is just [index].
  int _visiblePositionOf(int index) {
    final q = _query.trim();
    if (q.isEmpty) return index;
    return _visibleIndices.indexOf(index);
  }

  void _anchorAtTop(int index) {
    if (!mounted) return;
    if (index < 0) return;
    if (_anchorNow(index)) return;
    if (!widget.sc.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _anchorAtTop(index);
      });
      return;
    }
    final pos = widget.sc.position;
    final vpos = _visiblePositionOf(index);
    // Rows are uniform ([itemExtent] == [_rowHeight], measured in the same
    // frame), so pixel math places the row exactly — the extra post-frame
    // [Scrollable.ensureVisible] snap was a redundant second layout.
    pos.jumpTo((vpos * _rowHeight).clamp(0.0, pos.maxScrollExtent).toDouble());
  }

  bool _anchorNow(int index) {
    final ctx = _rowKeys[index]?.currentContext;
    if (ctx == null) return false;
    Scrollable.ensureVisible(ctx, alignment: 0.0, duration: Duration.zero);
    return true;
  }

  /// Original index of the chapter currently occupying the top edge of the
  /// list. With uniform rows and an exact [itemExtent] this is simple pixel
  /// math; filtering maps the visible slot back to the real chapter.
  int _topVisibleOriginalIndex() {
    if (!widget.sc.hasClients) {
      return widget.initialIndex >= 0 ? widget.initialIndex : 0;
    }
    final pos = widget.sc.position;
    final vis = _visibleIndices;
    if (vis.isEmpty) return 0;
    final vpos = (pos.pixels / _rowHeight).floor();
    return vis[vpos.clamp(0, vis.length - 1)];
  }

  void _openIndexSheet() {
    final n = _chapters.length;
    // Which group is actually on screen right now: derive it from the real
    // row positions so the highlighted range follows the list instead of
    // being stuck on the chapter the sheet originally opened at.
    final topIdx = _topVisibleOriginalIndex().clamp(0, n - 1);
    final curPage = topIdx ~/ _groupSize;
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final groups = (n + _groupSize - 1) ~/ _groupSize;
    // Uniform label area: every range button gets a label box of the widest
    // natural *label* width (e.g. "1001-1050"), so the text spans the same
    // block in every button instead of 1-50 looking narrower than its peers.
    final labelPaint = TextPainter(
      text: TextSpan(text: '', style: widget.tt.labelMedium),
      textDirection: Directionality.of(context),
    );
    var widestLabel = 0.0;
    for (var g = 0; g < groups; g++) {
      final t =
          '${g * _groupSize + 1}-${((g + 1) * _groupSize).clamp(0, n)}';
      labelPaint.text = TextSpan(text: t, style: widget.tt.labelMedium);
      labelPaint.layout();
      if (labelPaint.width > widestLabel) widestLabel = labelPaint.width;
    }
    labelPaint.dispose();
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  Center(
                    child: Text(
                      l.chapterIndex,
                      style: widget.tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Text(
                        l.chaptersCount(n),
                        style: widget.tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 44,
                  ),
                  itemCount: groups,
                  itemBuilder: (_, g) => ChoiceChip(
                    label: SizedBox(
                      width: widestLabel,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          '${g * _groupSize + 1}-${((g + 1) * _groupSize).clamp(0, n)}',
                          maxLines: 1,
                        ),
                      ),
                    ),
                    selected: g == curPage,
                    selectedColor: widget.accent.withValues(alpha: 0.18),
                    labelStyle: widget.tt.labelMedium?.copyWith(
                      fontWeight: g == curPage
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: g == curPage
                          ? widget.accent
                          : cs.onSurfaceVariant,
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    labelPadding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: 6,
                    ),
                    onSelected: (_) {
                      _jumpTo(g * _groupSize);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chapterTile(int idx, AppLocalizations l, ColorScheme cs) {
    final ch = _chapters[idx] as Map<String, dynamic>;
    final chTitle = ch['title'] as String? ?? l.chapterNumber(idx + 1);
    final start = (ch['start'] as num?)?.toDouble() ?? 0;
    final end = (ch['end'] as num?)?.toDouble() ?? 0;
    final cast = ChromecastService();
    final pos = widget.isCastingThis
        ? cast.castPosition.inMilliseconds / 1000.0
        : (widget.player.currentItemId != null
              ? widget.player.position.inMilliseconds / 1000.0
              : 0.0);
    // Latch-aware "current" so a jump in progress highlights the jumped-to
    // chapter instead of the previous chapter's tail (position containment
    // would read that tail until the stream crosses the target's start).
    final activeIdx = widget.isPlaybackActive && !widget.isCastingThis
        ? widget.player.currentChapterIndex
        : null;
    final restingIdx = !widget.isPlaybackActive &&
            !widget.isCastingThis &&
            widget.initialIndex >= 0
        ? widget.initialIndex
        : null;
    final isCurrent = restingIdx != null
        ? idx == restingIdx
        : widget.isPlaybackActive &&
            (activeIdx != null ? activeIdx == idx : pos >= start && pos < end);
    final isFinished = restingIdx != null
        ? idx < restingIdx
        : widget.isPlaybackActive && pos >= end;
    final pct = widget.totalDuration > 0
        ? (end / widget.totalDuration * 100).round()
        : 0;
    return ListTile(
      key: _rowKeys.putIfAbsent(idx, () => GlobalKey()),
      dense: true,
      selected: isCurrent,
      selectedTileColor: widget.accent.withValues(alpha: 0.1),
      leading: SizedBox(
        width: 32,
        child: isFinished
            ? Center(
                child: Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: cs.onSurfaceVariant.withValues(alpha: 0.4),
                ),
              )
            : Center(
                child: Text(
                  '${idx + 1}',
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: widget.tt.labelMedium?.copyWith(
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
                    color: isCurrent ? widget.accent : cs.onSurfaceVariant,
                  ),
                ),
              ),
      ),
      title: Text(
        chTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.tt.bodyMedium?.copyWith(
          fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
          color: isCurrent
              ? cs.onSurface
              : isFinished
              ? cs.onSurface.withValues(alpha: 0.4)
              : cs.onSurface.withValues(alpha: 0.7),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$pct%',
            style: widget.tt.labelSmall?.copyWith(
              color: isCurrent
                  ? widget.accent.withValues(alpha: 0.7)
                  : cs.onSurface.withValues(alpha: 0.24),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            fmtDur((end - start) / widget.displaySpeed),
            style: widget.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
      onTap: () async {
        // "章节跳转确认" gate: OFF (default) asks before EVERY chapter jump;
        // ON only asks when the book isn't already loaded in the player — an
        // active book jumps straight, skipping the dialog.
        final alwaysConfirm =
            !await PlayerSettings.getConfirmEveryChapterJump();
        // A DEEP backward jump from an active book asks for confirmation
        // regardless of the gate above: on a long chapter list a fling that
        // decelerates onto a row can register as a tap, and an accidental
        // "-11 chapters / 96 minutes" regression costs the listener an hour
        // of re-listening before they notice. The time band is 5 minutes -
        // wide enough that restarting the current chapter early stays
        // frictionless, narrow enough to catch the one-chapter/-8-minute
        // regressions seen in the field. Small steps stay instant on
        // purpose, and forward jumps never replay anything.
        final deepBackJump = widget.isPlaybackActive &&
            ((activeIdx != null && activeIdx - idx >= 3) ||
                pos - start >= 300.0);
        if (widget.isPlaybackActive && !alwaysConfirm && !deepBackJump) {
          if (widget.isCastingThis) {
            await JumpUndo.around(
              () => cast.seekTo(Duration(seconds: start.round())),
              casting: true,
            );
          } else {
            await JumpUndo.around(() => widget.player.seekToChapterIndex(idx));
          }
          Navigator.pop(context);
          return;
        }
        final canAct = widget.isPlaybackActive || widget.itemId != null;
        if (!canAct) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dlg) => AlertDialog(
            title: Text(l.cardChaptersPlayFromChapterTitle),
            content: Text(l.cardChaptersPlayFromChapterContent(chTitle)),
            actions: [
                      TextButton(onPressed: () => Navigator.pop(dlg, false), child: Text(l.cancel)),
                      FilledButton(onPressed: () => Navigator.pop(dlg, true), child: Text(l.cardChaptersPlay)),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
        Navigator.pop(context); // Close chapter sheet first
        if (widget.isPlaybackActive) {
          if (widget.isCastingThis) {
            await JumpUndo.around(
              () => cast.seekTo(Duration(seconds: start.round())),
              casting: true,
            );
          } else {
            await JumpUndo.around(() => widget.player.seekToChapterIndex(idx));
          }
          return;
        }
        final api = context.read<AuthProvider>().apiService;
        if (api == null) return;
        final lib = context.read<LibraryProvider>();
        // Prefer the disk-cached item — the sheet is already showing this
        // book's chapter/timing data on screen, so a weak link should never
        // gate a chapter jump behind a full network fetch. Fall back to the
        // network when the item was never cached — or when the grid has seen
        // a newer snapshot of it: a server-side chapter edit bumps the item's
        // updatedAt, and jumping onto the stale boundaries would start the
        // playback in the wrong place.
        final cachedItem = await api.getCachedLibraryItem(widget.itemId!);
        Map<String, dynamic>? fullItem = cachedItem;
        final gridTs = lib.itemUpdatedAt(widget.itemId!);
        final cachedTs = (cachedItem?['updatedAt'] as num?)?.toInt() ?? 0;
        if (cachedItem == null ||
            (gridTs != null && gridTs > cachedTs && !lib.isOffline)) {
          fullItem = await api.getLibraryItem(widget.itemId!);
        }
        if (fullItem == null) return;
        final media = fullItem['media'] as Map<String, dynamic>? ?? {};
        final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
        final title = metadata['title'] as String? ?? '';
        final author = metadata['authorName'] as String? ?? '';
        final coverUrl = lib.getCoverUrl(widget.itemId!);
        final dur = (media['duration'] is num)
            ? (media['duration'] as num).toDouble()
            : widget.totalDuration;
        final mediaChapters = (media['chapters'] as List<dynamic>?)
                ?.whereType<Map<String, dynamic>>()
                .toList() ??
            [];
        final chs = mediaChapters.isNotEmpty ? mediaChapters : _chapters;
        await widget.player.playItem(
          api: api,
          itemId: widget.itemId!,
          title: title,
          author: author,
          coverUrl: coverUrl,
          totalDuration: dur,
          chapters: chs,
          startTime: start,
          forceStartTime: true,
          libraryId: fullItem['libraryId'] as String?,
          seriesId: seriesIdFromItem(fullItem),
        );
        AppShell.goToAbsorbingGlobal();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final visible = _visibleIndices;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).bottomSheetTheme.backgroundColor,
        borderRadius: sheetCorners(context),
        border: Border(
          top: BorderSide(
            color: widget.accent.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          SheetHandle(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.chaptersCount(
                      _offlineShown ? _downloadedShown.length : _chapters.length,
                    ),
                    style: widget.tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _IconLabelButton(
                  icon: Icons.search_rounded,
                  label: l.search,
                  accent: widget.accent,
                  active: _searchOpen,
                  onTap: _toggleSearch,
                ),
                // The range-jump index only makes sense over the FULL chapter
                // list; offline (downloaded subset only) it would page through
                // gaps, so hide it.
                if (!_offlineShown) ...[
                  const SizedBox(width: 4),
                  _IconLabelButton(
                    icon: Icons.format_list_numbered_rounded,
                    label: l.chapterIndex,
                    accent: widget.accent,
                    onTap: _openIndexSheet,
                  ),
                ],
              ],
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: _setQuery,
                style: widget.tt.bodyMedium,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.search,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _closeSearch,
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: widget.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          if (_searchOpen) const SizedBox(height: 8),
          const SizedBox(height: 8),
          if (visible.isEmpty &&
              (_query.trim().isNotEmpty || _offlineShown))
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l.noResultsFound,
                    style: widget.tt.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                key: _listKey,
                controller: widget.sc,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemExtent: _rowHeight,
                cacheExtent: 250,
                itemCount: visible.length,
                itemBuilder: (_, i) => _chapterTile(visible[i], l, cs),
              ),
            ),
        ],
      ),
    );
  }
}

class _IconLabelButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  final bool active;

  const _IconLabelButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: active ? accent : cs.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? accent : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chapter list shared by the card chapter sheet and embedded player panels.
///
/// Set [closeOnSelection] to false when the list is embedded in a persistent
/// desktop panel. Chapter taps will still seek or start playback without
/// closing the surrounding route.
class CardChaptersList extends StatelessWidget {
  final Color accent;
  final List<dynamic> chapters;
  final double totalDuration;
  final double currentPosition;
  final bool isPlaybackActive;
  final bool isCastingThis;
  final double displaySpeed;
  final AudioPlayerService player;
  final String? itemId;
  final ScrollController? scrollController;
  final bool closeOnSelection;

  /// Just the chapter's name and length on each row.
  final bool plain;

  /// Called once a chapter has been picked.
  final VoidCallback? onSelected;

  /// The height of one row, for scrolling the list to a chapter.
  static double get rowHeight => 48.0 + ExpressiveListItem.extraHeight;

  const CardChaptersList({
    super.key,
    required this.accent,
    required this.chapters,
    required this.totalDuration,
    required this.currentPosition,
    required this.isPlaybackActive,
    required this.isCastingThis,
    required this.displaySpeed,
    required this.player,
    this.itemId,
    this.scrollController,
    this.closeOnSelection = false,
    this.plain = false,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final cast = ChromecastService();
    final Stream<Duration>? positionStream = isCastingThis
        ? cast.castPositionStream
        : isPlaybackActive
        ? player.absolutePositionStream
        : null;

    return StreamBuilder<Duration>(
      stream: positionStream,
      initialData: Duration(milliseconds: (currentPosition * 1000).round()),
      builder: (context, snapshot) {
        final position = isCastingThis
            ? cast.castPosition.inMilliseconds / 1000.0
            : isPlaybackActive
            ? (snapshot.data ?? player.position).inMilliseconds / 1000.0
            : currentPosition;
        final tt = Theme.of(context).textTheme;
        final cs = Theme.of(context).colorScheme;
        final l = AppLocalizations.of(context)!;
        final accent = popupAccent(context, this.accent);

        return ListView.builder(
          controller: scrollController,
          // The pop-up list opens scrolled to the current chapter, so its
          // rows are held to the height that scroll is worked out with. A
          // desktop draws list rows shorter than a phone does.
          itemExtent: plain ? rowHeight : null,
          itemCount: chapters.length,
          itemBuilder: (_, i) {
            final chapter = chapters[i] as Map<String, dynamic>;
            final chapterTitle =
                chapter['title'] as String? ?? l.chapterNumber(i + 1);
            final start = (chapter['start'] as num?)?.toDouble() ?? 0;
            final end = (chapter['end'] as num?)?.toDouble() ?? 0;
            final isCurrent = (isPlaybackActive || plain) &&
                position >= start &&
                position < end;
            final isFinished = isPlaybackActive && position >= end;
            final percent = totalDuration > 0
                ? (end / totalDuration * 100).round()
                : 0;

            return ExpressiveListItem(
              index: i,
              count: chapters.length,
              selected: isCurrent,
              accent: accent,
              child: ListTile(
              dense: true,
              selected: isCurrent,
              selectedTileColor: ExpressiveListItem.on ? Colors.transparent : accent.withValues(alpha: Tints.faint),
              leading: plain ? null : SizedBox(
                width: 28,
                child: isFinished
                    ? Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: cs.onSurfaceVariant.withValues(alpha: 0.4),
                      )
                    : Text(
                        '${i + 1}',
                        textAlign: TextAlign.center,
                        style: tt.labelMedium?.copyWith(
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: isCurrent ? accent : cs.onSurfaceVariant,
                        ),
                      ),
              ),
              title: Text(
                chapterTitle,
                maxLines: plain ? 1 : null,
                overflow: plain ? TextOverflow.ellipsis : null,
                style: tt.bodyMedium?.copyWith(
                  fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                  color: isCurrent
                      ? cs.onSurface
                      : isFinished
                      ? cs.onSurface.withValues(alpha: 0.4)
                      : cs.onSurface.withValues(alpha: 0.7),
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!plain) Text(
                    '$percent%',
                    style: tt.labelSmall?.copyWith(
                      color: isCurrent
                          ? accent.withValues(alpha: 0.7)
                          : cs.onSurface.withValues(alpha: 0.24),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (!plain) const SizedBox(width: 8),
                  Text(
                    fmtDur((end - start) / displaySpeed),
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              onTap: () => _selectChapter(
                context,
                chapterTitle: chapterTitle,
                start: start,
              ),
            ));
          },
        );
      },
    );
  }

  Future<void> _selectChapter(
    BuildContext context, {
    required String chapterTitle,
    required double start,
  }) async {
    final seekPosition = Duration(seconds: start.round());
    if (isPlaybackActive) {
      if (isCastingThis) {
        ChromecastService().seekTo(seekPosition);
      } else {
        player.seekTo(seekPosition);
      }
      if (closeOnSelection && context.mounted) Navigator.pop(context);
      onSelected?.call();
      return;
    }

    if (itemId == null) return;
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.cardChaptersPlayFromChapterTitle),
        content: Text(l.cardChaptersPlayFromChapterContent(chapterTitle)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l.cardChaptersPlay),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    if (closeOnSelection) Navigator.pop(context);
    onSelected?.call();
    final api = auth.apiService;
    if (api == null) return;

    final fullItem = await api.getLibraryItem(itemId!);
    if (fullItem == null) return;
    final media = fullItem['media'] as Map<String, dynamic>? ?? {};
    final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
    final title = metadata['title'] as String? ?? '';
    final author = metadata['authorName'] as String? ?? '';
    final coverUrl = lib.getCoverUrl(itemId!);
    final duration = (media['duration'] is num)
        ? (media['duration'] as num).toDouble()
        : 0.0;
    final resolvedChapters = (media['chapters'] as List<dynamic>?) ?? [];
    await player.playItem(
      api: api,
      itemId: itemId!,
      title: title,
      author: author,
      coverUrl: coverUrl,
      totalDuration: duration,
      chapters: resolvedChapters,
      startTime: start,
      forceStartTime: true,
      libraryId: fullItem['libraryId'] as String?,
    );
    AppShell.goToAbsorbingGlobal();
  }
}
