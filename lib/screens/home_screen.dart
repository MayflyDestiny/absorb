import '../utils/app_platform.dart';
import '../utils/desktop_workspace.dart';
import '../utils/phone_sideways.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/cover_accent.dart';
import '../widgets/absorbing_shared.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/api_service.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import '../services/ebook_cache.dart';
import '../services/cover_palette_cache.dart';
import '../services/narrated_books.dart';
import '../services/narration_service.dart';
import '../services/native_tab_bar.dart';
import '../widgets/ebook_router.dart';
import '../widgets/cover_badges.dart';
import '../widgets/overlay_toast.dart';
import '../widgets/narration_download_dialog.dart';
import '../widgets/desktop_batch_actions.dart';
import '../widgets/home_section.dart';
import '../widgets/absorb_page_header.dart';
import '../widgets/library_picker_sheet.dart';
import '../widgets/shimmer.dart';
import '../widgets/book_detail_sheet.dart';
import '../widgets/book_details_card.dart';
import '../widgets/card_buttons.dart';
import '../widgets/episode_list_sheet.dart';
import '../main.dart' show flatNotifier;
import '../widgets/home_customize_sheet.dart';
import '../widgets/stable_cached_network_image.dart'
    show coverCacheIdentity;
import '../widgets/playlist_detail_sheet.dart';
import '../widgets/collection_detail_sheet.dart';
import '../widgets/section_detail_sheet.dart';
import '../widgets/feature_hint.dart';
import '../widgets/offline_status_icon.dart';
import '../widgets/scroll_reveal.dart';
import '../widgets/section_labels.dart';
import 'app_shell.dart';
import '../l10n/app_localizations.dart';
import '../utils/duration_format.dart';
import '../widgets/cover_glow.dart';
import '../widgets/refresh_spin_icon.dart';
import '../widgets/tints.dart';
import '../utils/local_path.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final _player = AudioPlayerService();
  bool _hideEbookOnly = false;
  bool _rectangleCovers = false;
  bool _showSubtitles = false;
  bool _cardsOpenDetails = false;

  // ── Batch selection ──
  bool _selectionMode = false;
  bool _refreshing = false;
  bool _batchActionBusy = false;
  String? _bookMatchProgress;
  final Set<String> _selectedItemIds = {};

  void _resetSelectionState() {
    _selectionMode = false;
    _batchActionBusy = false;
    _selectedItemIds.clear();
  }

  void _clearSelection() {
    if (!_selectionMode && _selectedItemIds.isEmpty) return;
    setState(_resetSelectionState);
  }

  void _toggleSelection(Map<String, dynamic> item) {
    final itemId = item['id'] as String?;
    if (itemId == null) return;
    setState(() {
      _selectionMode = true;
      if (!_selectedItemIds.add(itemId)) _selectedItemIds.remove(itemId);
    });
  }

  /// A shelf entity is only selectable when it resolves to a plain library
  /// item: authors, series and episodes have no id the batch endpoints accept,
  /// and a playlist row wraps the real item one level down.
  Map<String, dynamic>? _selectableHomeItem(
    dynamic entity, {
    required String sectionType,
  }) {
    if (sectionType == 'author' ||
        sectionType == 'authors' ||
        sectionType == 'series' ||
        sectionType == 'episode') {
      return null;
    }
    if (entity is! Map<String, dynamic>) return null;
    var item = entity;
    if (sectionType == 'playlist') {
      if (entity['episodeId'] != null) return null;
      final nested = entity['libraryItem'];
      if (nested is! Map<String, dynamic>) return null;
      item = nested;
    }
    if (item['recentEpisode'] != null || item['id'] is! String) return null;
    return item;
  }

  /// Every selectable item on screen, deduped: the same book can sit in
  /// Continue Listening and in a shelf below it.
  List<Map<String, dynamic>> _selectableHomeItems() {
    final byId = <String, Map<String, dynamic>>{};
    for (final item in _cachedClItems ?? const <dynamic>[]) {
      final selectable = _selectableHomeItem(item, sectionType: 'book');
      final id = selectable?['id'] as String?;
      if (id != null) byId[id] = selectable!;
    }
    for (final section in _cachedSections ?? const <Map<String, dynamic>>[]) {
      final id = section['id'] as String? ?? '';
      if (id == 'continue-listening') continue;
      final type = id.startsWith('playlist:')
          ? 'playlist'
          : id.startsWith('collection:')
          ? 'collection'
          : (section['type'] as String? ?? 'book');
      final entities = _filterEbookOnly(
        section['entities'] as List<dynamic>? ?? const [],
        sectionType: section['type'] as String?,
      );
      for (final entity in entities) {
        final selectable = _selectableHomeItem(entity, sectionType: type);
        final itemId = selectable?['id'] as String?;
        if (itemId != null) byId[itemId] = selectable!;
      }
    }
    return byId.values.toList();
  }

  void _toggleSelectAll() {
    final ids = _selectableHomeItems()
        .map((item) => item['id'] as String)
        .toSet();
    setState(() {
      _selectionMode = true;
      if (ids.isNotEmpty && _selectedItemIds.containsAll(ids)) {
        _selectedItemIds.removeAll(ids);
      } else {
        _selectedItemIds.addAll(ids);
      }
    });
  }

  Future<void> _runBatchAction(Future<bool?> Function() action) async {
    if (_batchActionBusy) return;
    final visibleIds = _selectableHomeItems()
        .map((item) => item['id'] as String)
        .toSet();
    setState(() {
      _selectedItemIds.retainAll(visibleIds);
      if (_selectedItemIds.isEmpty) {
        _resetSelectionState();
      } else {
        _batchActionBusy = true;
      }
    });
    if (_selectedItemIds.isEmpty) return;
    final success = await action();
    if (!mounted) return;
    setState(() {
      _batchActionBusy = false;
      if (success == true) _resetSelectionState();
    });
  }

  // ── Scroll-to-hide bars ──
  /// Continuous 0..1 reveal value the AppShell mirrors onto the bottom nav.
  late final ScrollRevealDriver _revealDriver = ScrollRevealDriver(vsync: this);
  ValueListenable<double> get barsRevealNotifier => _revealDriver.notifier;
  void resetReveal() => _revealDriver.resetToShown();
  final _scrollController = ScrollController();

  // Cached filtered sections — invalidated when source data or settings change.
  List<Map<String, dynamic>>? _cachedSections;
  List<dynamic>? _cachedClItems;
  List<dynamic>? _lastSectionsRef;
  List<dynamic>? _lastPlaylistsRef;
  List<dynamic>? _lastCollectionsRef;
  List<String>? _lastSectionOrder;
  Set<String>? _lastHiddenIds;
  bool _lastHideEbook = false;
  bool _lastIsPodcast = false;

  // Which library the filtered section cache was built for. Switching
  // libraries drops it (the new library may have the same section count, so
  // content identity can't be relied on); merely reloading the same library
  // must not, or SWR repaints would flash blank.
  String? _cachedLibraryId;

  // Track player state to know when to re-fetch personalized sections.
  String? _lastKnownItemId;
  bool _lastKnownPlaying = false;

  @override
  void initState() {
    super.initState();
    _revealDriver.attach(_scrollController);
    _player.addListener(_onPlayerChanged);
    PlayerSettings.settingsChanged.addListener(_loadSettings);
    _loadSettings();
    Future.microtask(() {
      final lib = context.read<LibraryProvider>();
      if (lib.libraries.isEmpty) lib.loadLibraries();
      lib.refreshLocalProgress();
    });
    // Tell AppShell we're alive so its bottom-nav listener can attach now
    // rather than waiting on a postFrame retry that may never re-fire.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppShell.notifyScreenReady(0);
    });
  }

  // Which library the cover shape was resolved for; re-resolved when the
  // selected library changes (see build) or settings change.
  String? _coversLibraryId;

  Future<void> _loadSettings() async {
    final libId = mounted ? context.read<LibraryProvider>().selectedLibraryId : null;
    _coversLibraryId = libId;
    final results = await Future.wait([
      PlayerSettings.getHideEbookOnly(),
      PlayerSettings.getRectangleCoversFor(libId),
      PlayerSettings.getShowSubtitlesFor(libId),
      PlayerSettings.getHomeCardsOpenDetails(),
    ]);
    if (mounted) setState(() {
      _hideEbookOnly = results[0];
      _rectangleCovers = results[1];
      _showSubtitles = results[2];
      _cardsOpenDetails = results[3];
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh setting when returning to screen, but only if changed
    PlayerSettings.getHideEbookOnly().then((v) {
      if (mounted && v != _hideEbookOnly) setState(() => _hideEbookOnly = v);
    });
  }

  List<dynamic> _filterEbookOnly(List<dynamic> items, {String? sectionType}) {
    if (!_hideEbookOnly) return items;
    // Only book shelves can contain ebook-only entries. Series/author/
    // episode/playlist/collection shelves hold aggregate objects that have
    // no audio metadata and would all be incorrectly filtered out.
    if (sectionType != null && sectionType != 'book') return items;
    return items.where((e) {
      if (e is! Map<String, dynamic>) return true;
      // Personalized view entities may nest the item under 'libraryItem'
      final item = e.containsKey('libraryItem')
          ? e['libraryItem'] as Map<String, dynamic>? ?? e
          : e;
      return !PlayerSettings.isEbookOnly(item);
    }).toList();
  }

  /// Recompute cached filtered sections only when input data changes.
  void _refreshFilteredCache(LibraryProvider lib) {
    final sections = lib.personalizedSections;
    final playlists = lib.playlists;
    final collections = lib.collections;
    final isPod = lib.isPodcastLibrary;
    final sectionOrder = lib.sectionOrder;
    final hiddenIds = lib.hiddenSectionIds;
    if (identical(sections, _lastSectionsRef) &&
        identical(playlists, _lastPlaylistsRef) &&
        identical(collections, _lastCollectionsRef) &&
        identical(sectionOrder, _lastSectionOrder) &&
        identical(hiddenIds, _lastHiddenIds) &&
        _hideEbookOnly == _lastHideEbook &&
        isPod == _lastIsPodcast &&
        _cachedSections != null) {
      return; // cache is still valid
    }
    _lastSectionsRef = sections;
    _lastPlaylistsRef = playlists;
    _lastCollectionsRef = collections;
    _lastSectionOrder = sectionOrder;
    _lastHiddenIds = hiddenIds;
    _lastHideEbook = _hideEbookOnly;
    _lastIsPodcast = isPod;

    // Continue-listening items
    List<dynamic> clItems = [];
    final currentLibId = lib.selectedLibraryId;
    for (final section in sections) {
      if (section['id'] == 'continue-listening') {
        clItems = _filterEbookOnly(
            (section['entities'] as List<dynamic>?) ?? [],
            sectionType: section['type'] as String?);
        // Filter items to only the current library
        if (currentLibId != null) {
          clItems = clItems.where((item) {
            final itemLibId = (item as Map<String, dynamic>)['libraryId'] as String?;
            return itemLibId == null || itemLibId == currentLibId;
          }).toList();
        }
        break;
      }
    }
    if (isPod && clItems.isNotEmpty) {
      final seen = <String>{};
      clItems = clItems.where((item) {
        final id = (item as Map<String, dynamic>)['id'] as String? ?? '';
        return seen.add(id);
      }).toList();
    }
    _cachedClItems = clItems;
    // Filter all sections' entities to only the current library
    final allSections = lib.getOrderedHomeSections();
    if (currentLibId != null) {
      for (final section in allSections) {
        final entities = (section['entities'] as List<dynamic>?) ?? [];
        section['entities'] = entities.where((item) {
          if (item is! Map<String, dynamic>) return true;
          final itemLibId = item['libraryId'] as String?;
          return itemLibId == null || itemLibId == currentLibId;
        }).toList();
      }
    }
    _cachedSections = allSections;
  }

  @override
  void dispose() {
    _revealDriver.dispose();
    _scrollController.dispose();
    _player.removeListener(_onPlayerChanged);
    PlayerSettings.settingsChanged.removeListener(_loadSettings);
    super.dispose();
  }

  void _onPlayerChanged() {
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    lib.refreshLocalProgress();

    // Refresh only progress-driven shelves when the playing item changes or
    // playback stops. Keep Discover stable unless there is a full refresh.
    final currentId = _player.currentItemId;
    final playing = _player.isPlaying;
    final itemChanged = currentId != _lastKnownItemId;
    final stopped = _lastKnownPlaying && !playing;
    _lastKnownItemId = currentId;
    _lastKnownPlaying = playing;
    if (itemChanged || stopped) {
      unawaited(_refreshProgressShelvesAfterStart(lib, stopped));
    }

    if (itemChanged || stopped) {
      setState(() {});
    }
  }

  /// The progress-shelf refresh pulls the whole progress list plus every
  /// shelf (megabytes on a large library). Firing it the instant a new book
  /// starts competes with the first audio bytes, so let the player get a
  /// usable source first. Capped, and the shelves' own in-flight/cooldown
  /// gating still applies, so a refresh is never lost.
  Future<void> _refreshProgressShelvesAfterStart(
    LibraryProvider lib,
    bool stopped,
  ) async {
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < 10000 && _player.isLoadingOrBuffering) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted) return;
    // Force both edges: starting a book moves it to the top of the continue
    // shelf, and a stop (or leaving the app without pausing) can leave the
    // shelf's membership stale. The shelf data is what the user sees next, so
    // pay the 139 KB instead of letting the cooldown skip it.
    await lib.refreshProgressShelves(
      force: true,
      reason: stopped ? 'player-stopped' : 'player-item-changed',
    );
  }

  /// A heading that opens the whole shelf, over a row of big cover cards.
  /// Reading cards open the reader instead of playing.
  /// On a phone on its side the rows run on under the camera and the tabs,
  /// and start and end clear of them.
  EdgeInsets _clear(BuildContext context) => PhoneSideways.of(context)
      ? MediaQuery.paddingOf(context).copyWith(top: 0, bottom: 0)
      : EdgeInsets.zero;

  List<Widget> _heroShelf({
    required LibraryProvider lib,
    required String title,
    required IconData icon,
    required List<dynamic> items,
    required bool reading,
    required bool selectionAvailable,
  }) {
    if (items.isEmpty) return const <Widget>[];
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final clear = _clear(context);
    return <Widget>[
      SliverToBoxAdapter(
        child: GestureDetector(
          onTap: () => SectionDetailSheet.show(
            context,
            title: title,
            icon: icon,
            entities: items,
            coverAspectRatio: _rectangleCovers ? 2 / 3 : 1.0,
          ),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20 + clear.left, 24, 20 + clear.right, 0),
            child: Row(
              children: [
                Icon(icon, size: 16, color: cs.onSurfaceVariant),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: tt.titleSmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface.withValues(alpha: 0.8),
                    letterSpacing: 0.3,
                  )),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 16,
                  color: cs.onSurfaceVariant.withValues(alpha: 0.4)),
              const SizedBox(width: 12),
              Expanded(child: Container(height: 0.5,
                  color: cs.outlineVariant.withValues(alpha: 0.2))),
            ]),
          ),
        ),
      ),
      if (!reading && !_cardsOpenDetails)
        SliverToBoxAdapter(
          child: Padding(
            padding: clear,
            child: FeatureHint(
              prefKey: 'hint_continue_listening_gestures',
              message: l.homeTapCardToResume,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SizedBox(
            // Taller row when 2:3 covers are on; the card's
            // cover alone is ~225 with rectangle covers.
            height: _rectangleCovers ? 320 : 250,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(left: 20 + clear.left, right: 20 + clear.right),
              physics: const BouncingScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final item = items[i] as Map<String, dynamic>;
                return RepaintBoundary(child: _ContinueListeningCard(
                  item: item, lib: lib, player: _player,
                  rectangleCovers: _rectangleCovers,
                  reading: reading,
                  tapOpensDetails: _cardsOpenDetails,
                  selectionMode: selectionAvailable && _selectionMode,
                  selected: _selectedItemIds
                      .contains(item['id'] as String?),
                  onSelectionToggle: selectionAvailable &&
                          item['recentEpisode'] == null &&
                          item['id'] is String
                      ? () => _toggleSelection(item)
                      : null,
                ));
              },
            ),
          ),
        ),
      ),
    ];
  }

  static const _sectionIcons = {
    'continue-listening': Icons.play_circle_outline_rounded,
    'continue-reading': Icons.menu_book_rounded,
    'continue-series': Icons.auto_stories_rounded,
    'recently-added': Icons.new_releases_outlined,
    'listen-again': Icons.replay_rounded,
    'discover': Icons.explore_outlined,
    'episodes-recently-added': Icons.podcasts_rounded,
    'newest-episodes': Icons.podcasts_rounded,
    'downloaded-books': Icons.download_done_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;

    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final lib = context.watch<LibraryProvider>();
    final allLibraries = lib.libraries;
    final libraryName = lib.selectedLibrary?['name'] as String? ?? l.libraryFallback;
    // Cover shape can differ per library; re-resolve after a library switch.
    if (lib.selectedLibraryId != _coversLibraryId) {
      _coversLibraryId = lib.selectedLibraryId;
      PlayerSettings.getRectangleCoversFor(_coversLibraryId).then((v) {
        if (mounted && v != _rectangleCovers) setState(() => _rectangleCovers = v);
      });
      PlayerSettings.getShowSubtitlesFor(_coversLibraryId).then((v) {
        if (mounted && v != _showSubtitles) setState(() => _showSubtitles = v);
      });
    }
    if (lib.selectedLibraryId != _cachedLibraryId) {
      // A different library invalidates the filtered cache; the same library
      // mid-reload keeps it so the SWR-repainted shelves don't flash blank.
      _cachedLibraryId = lib.selectedLibraryId;
      _cachedSections = null;
      _cachedClItems = null;
      _lastSectionsRef = null;
    }
    _refreshFilteredCache(lib);

    final auth = context.watch<AuthProvider>();
    final selectionAvailable = !lib.isOffline;
    if (!selectionAvailable && _selectionMode) _resetSelectionState();
    // Only walked while selecting: this crosses every shelf, and home rebuilds
    // far too often to pay for that when there is nothing selected.
    final selectableItems = selectionAvailable && _selectionMode
        ? _selectableHomeItems()
        : const <Map<String, dynamic>>[];
    // Shelves reshuffle as progress changes, so drop anything that is no
    // longer on screen rather than acting on a book the user can't see.
    if (_selectionMode) {
      _selectedItemIds.retainAll(
        selectableItems.map((item) => item['id'] as String).toSet(),
      );
    }

    return Scaffold(
      backgroundColor: DesktopWorkspaceScope.pageColorOf(context) ?? scaffoldBg,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: !(_selectionMode && selectionAvailable)
          ? null
          : DesktopBatchActionBar(
              selectedCount: _selectedItemIds.length,
              selectableCount: selectableItems.length,
              busy: _batchActionBusy,
              busyLabel: _bookMatchProgress,
              canQuickMatch: !lib.isPodcastLibrary &&
                  (auth.isAdmin ||
                      (auth.isBookOrbit &&
                          auth.canUpdateMetadata &&
                          lib.selectedLibraryId != ApiService.bookDockLibraryId)),
              canMarkProgress: !lib.isPodcastLibrary,
              canDelete: auth.canDelete && !lib.isOffline,
              canDownload: !AppPlatform.lacksDownloads && !lib.isPodcastLibrary,
              onSelectAll: _toggleSelectAll,
              onClear: _clearSelection,
              onDownload: () => _runBatchAction(
                () => DesktopBatchActions.download(
                  context,
                  selectableItems
                      .where((i) => _selectedItemIds.contains(i['id']))
                      .toList(),
                ),
              ),
              onQuickMatch: () => _runBatchAction(() async {
                final ok = await DesktopBatchActions.quickMatch(
                  context,
                  _selectedItemIds.toList(),
                  onProgress: (done, total) {
                    if (mounted) setState(() => _bookMatchProgress = '$done/$total');
                  },
                );
                if (mounted) setState(() => _bookMatchProgress = null);
                return ok;
              }),
              onMarkFinished: () => _runBatchAction(
                () => DesktopBatchActions.setFinished(
                  context,
                  _selectedItemIds.toList(),
                  isFinished: true,
                ),
              ),
              onMarkUnfinished: () => _runBatchAction(
                () => DesktopBatchActions.setFinished(
                  context,
                  _selectedItemIds.toList(),
                  isFinished: false,
                ),
              ),
              onDelete: () => _runBatchAction(
                () => DesktopBatchActions.delete(
                  context,
                  _selectedItemIds.toList(),
                ),
              ),
            ),
      body: Stack(
        children: [
          if (!flatNotifier.value)
            Positioned.fill(
              // Reuse one cached glow layer and translate it with the scroll,
              // rather than rebuilding the full-screen gradient every tick.
              child: AnimatedBuilder(
                animation: _scrollController,
                child: const RepaintBoundary(child: CoverGlow()),
                builder: (context, child) {
                  final offset = _scrollController.hasClients
                      ? _scrollController.offset
                      : 0.0;
                  final limit = MediaQuery.sizeOf(context).height * 0.6;
                  return Transform.translate(
                    offset: Offset(0, -offset.clamp(0.0, limit)),
                    child: child,
                  );
                },
              ),
            ),
          SafeArea(
          left: !PhoneSideways.of(context),
          right: !PhoneSideways.of(context),
          // The list runs on underneath the floating pill, as on the library
          // and stats pages: a SafeArea that consumed the extendBody padding
          // would lift the whole page by the pill's height and leave a band
          // under the content. The 100dp end padding keeps the last row clear.
          bottom: !NativeTabBar.overPage,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollEndNotification) _revealDriver.settle();
              return false;
            },
            child: RefreshIndicator(
            onRefresh: () async {
              await lib.refresh();
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                // ── Top bar: ABSORB title + page name ──
                SliverToBoxAdapter(
                  child: AbsorbPageHeader(
                    title: l.homeTitle,
                    padding: EdgeInsets.fromLTRB(
                        20 + _clear(context).left, 12, 20 + _clear(context).right, 0),
                    trailing: OfflineStatusIcon(
                      onTapWhenOnline: () {
                        lib.setManualOffline(true);
                        final dl = DownloadService();
                        final player = AudioPlayerService();
                        final itemId = player.currentItemId;
                        final epId = player.currentEpisodeId;
                        final dlKey = epId != null && itemId != null
                            ? '$itemId-$epId'
                            : itemId;
                        if (dlKey == null || !dl.isDownloaded(dlKey)) {
                          player.stop();
                        }
                      },
                    ),
                    actions: [
                      if (selectionAvailable)
                        Tooltip(
                          message: _selectionMode
                              ? l.downloadsCancelSelection
                              : l.downloadsSelect,
                          child: IconButton(
                            onPressed: _batchActionBusy
                                ? null
                                : _selectionMode
                                ? _clearSelection
                                : () => setState(() => _selectionMode = true),
                            icon: Icon(
                              _selectionMode
                                  ? Icons.close_rounded
                                  : Icons.library_add_check_rounded,
                            ),
                          ),
                        ),
                      if (allLibraries.length > 1)
                        Material(
                          color: cs.onSurface.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => showLibraryPickerSheet(context, lib),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color:
                                        cs.onSurface.withValues(alpha: 0.08)),
                              ),
                              child: SizedBox(
                                height: 20,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                        lib.isPodcastLibrary
                                            ? Icons.podcasts_rounded
                                            : Icons.auto_stories_rounded,
                                        size: 18,
                                        color: cs.onSurfaceVariant),
                                    const SizedBox(width: 6),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 140),
                                      child: Text(libraryName,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurfaceVariant),
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.unfold_more_rounded,
                                        size: 18, color: cs.onSurfaceVariant),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (isDesktopWorkspace(context) && !lib.isOffline)
                        Tooltip(
                          message: l.refreshTooltip,
                          child: GestureDetector(
                            onTap: _refreshing
                                ? null
                                : () async {
                                    _clearSelection();
                                    setState(() => _refreshing = true);
                                    try {
                                      await lib.refresh();
                                    } finally {
                                      if (mounted) setState(() => _refreshing = false);
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: cs.onSurface.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: cs.onSurface.withValues(alpha: 0.08),
                                ),
                              ),
                              child: SizedBox(
                                height: 20,
                                child: RefreshSpinIcon(
                                  busy: _refreshing,
                                  size: 18,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!lib.isOffline)
                        GestureDetector(
                          onTap: () => HomeCustomizeSheet.show(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: cs.onSurface.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: cs.onSurface.withValues(alpha: 0.08)),
                            ),
                            child: SizedBox(height: 20, child: Icon(Icons.tune_rounded, size: 18, color: cs.onSurfaceVariant)),
                          ),
                        ),
                    ],
                  ),
                ),

                // (Continue Listening is now rendered in the generic sections loop below)

                // ── Loading shimmer ──
                if (lib.isLoading)
                  SliverPadding(
                    padding: _clear(context),
                    sliver: SliverList.list(children: const [
                      SizedBox(height: 16),
                      ShimmerHeroCard(),
                      SizedBox(height: 20),
                      ShimmerBookRow(),
                      SizedBox(height: 8),
                      ShimmerBookRow(),
                    ]),
                  ),

                // ── Error ──
                if (!lib.isLoading &&
                    lib.errorMessage != null &&
                    lib.personalizedSections.isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              size: 48, color: cs.error),
                          const SizedBox(height: 12),
                          Text(lib.errorMessage!,
                              style: tt.bodyLarge?.copyWith(color: cs.error)),
                          const SizedBox(height: 16),
                          FilledButton.tonal(
                              onPressed: lib.refresh,
                              child: Text(l.retry)),
                        ],
                      ),
                    ),
                  ),

                // ── Empty ──
                if (!lib.isLoading &&
                    lib.errorMessage == null &&
                    lib.personalizedSections.isEmpty &&
                    (lib.libraries.isNotEmpty || lib.isOffline))
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            lib.isOffline
                                ? Icons.download_for_offline_outlined
                                : Icons.library_music_outlined,
                            size: 48,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            lib.isOffline
                                ? l.noDownloadedBooks
                                : l.yourLibraryIsEmpty,
                            style: tt.bodyLarge?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          if (lib.isOffline) ...[
                            const SizedBox(height: 4),
                            Text(
                              l.downloadBooksWhileOnline,
                              style: tt.bodySmall?.copyWith(
                                color:
                                    cs.onSurfaceVariant.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                // ── All sections (including Continue Listening) ──
                if (!lib.isLoading)
                  ...(_cachedSections ?? []).expand((section) {
                    final id = section['id'] as String? ?? '';
                    final isPlaylist = id.startsWith('playlist:');
                    final isCollection = id.startsWith('collection:');

                    // Playlists/collections are server-only; hide when offline
                    if ((isPlaylist || isCollection) && lib.isOffline) return <Widget>[];

                    // Continue Listening and Continue Reading get the big
                    // cover cards.
                    if (id == 'continue-listening') {
                      return _heroShelf(
                        lib: lib,
                        title: l.continueListening,
                        icon: Icons.play_circle_outline_rounded,
                        items: _cachedClItems ?? const [],
                        reading: false,
                        selectionAvailable: selectionAvailable,
                      );
                    }
                    if (id == 'continue-reading') {
                      return _heroShelf(
                        lib: lib,
                        title: sectionLabel(id, section['label'] as String?, l),
                        icon: Icons.menu_book_rounded,
                        items: _filterEbookOnly(
                            (section['entities'] as List<dynamic>?) ?? [],
                            sectionType: section['type'] as String?),
                        reading: true,
                        selectionAvailable: selectionAvailable,
                      );
                    }

                    final label = sectionLabel(id, section['label'] as String?, l);
                    final entities = _filterEbookOnly(
                        (section['entities'] as List<dynamic>?) ?? [],
                        sectionType: section['type'] as String?);
                    final type = isPlaylist ? 'playlist'
                        : isCollection ? 'collection'
                        : (section['type'] ?? 'book');
                    if (entities.isEmpty) return <Widget>[];

                    VoidCallback? titleTap;
                    IconData sectionIcon;
                    if (isPlaylist) {
                      titleTap = () => PlaylistDetailSheet.show(
                          context, section['_playlistId'] as String);
                      sectionIcon = Icons.playlist_play_rounded;
                    } else if (isCollection) {
                      titleTap = () => CollectionDetailSheet.show(
                          context, section['_collectionId'] as String);
                      sectionIcon = section['_smartScope'] == true
                          ? Icons.filter_alt_rounded
                          : Icons.collections_bookmark_rounded;
                    } else if (id.startsWith('genre:')) {
                      sectionIcon = Icons.label_outline_rounded;
                      final sectionLabel = label;
                      titleTap = () => SectionDetailSheet.show(
                        context,
                        title: sectionLabel,
                        icon: sectionIcon,
                        entities: entities,
                        coverAspectRatio: _rectangleCovers ? 2 / 3 : 1.0,
                      );
                    } else {
                      sectionIcon = _sectionIcons[id] ?? Icons.album_outlined;
                      // Author/series sections don't have book-shaped entities,
                      // so skip the book-oriented SectionDetailSheet for them.
                      if (type != 'authors' && type != 'series') {
                        final sectionLabel = label;
                        titleTap = () => SectionDetailSheet.show(
                          context,
                          title: sectionLabel,
                          icon: sectionIcon,
                          entities: entities,
                          coverAspectRatio: _rectangleCovers ? 2 / 3 : 1.0,
                        );
                      }
                    }

                    return <Widget>[
                      SliverToBoxAdapter(
                        child: HomeSection(
                          title: label,
                          icon: sectionIcon,
                          entities: entities,
                          sectionType: type,
                          sectionId: id,
                          onTitleTap: _selectionMode ? null : titleTap,
                          coverAspectRatio: _rectangleCovers ? 2 / 3 : 1.0,
                          showSubtitles: _showSubtitles,
                          selectionMode: selectionAvailable && _selectionMode,
                          selectedItemIds: _selectedItemIds,
                          onSelectionToggle: selectionAvailable
                              ? _toggleSelection
                              : null,
                        ),
                      ),
                    ];
                  }),

                const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
              ],
            ),
          ),
          ),
        ),
        ],
      ),
    );
  }
}

// Process-wide cache of cover-derived accent colors. Same cover URL never
// runs PaletteGenerator twice in a session - extraction is image-decode +
// k-means clustering, far too expensive to repeat as tiles scroll past.
final Map<String, Color> _accentCache = {};

// ══════════════════════════════════════════════════════════════
// Continue Listening Card — compact card with play button
// ══════════════════════════════════════════════════════════════

class _ContinueListeningCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final LibraryProvider lib;
  final AudioPlayerService player;
  final bool rectangleCovers;
  // A Continue Reading card: reading progress, and opens the reader.
  final bool reading;
  final bool tapOpensDetails;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onSelectionToggle;

  const _ContinueListeningCard({
    required this.item,
    required this.lib,
    required this.player,
    required this.rectangleCovers,
    this.reading = false,
    this.tapOpensDetails = false,
    this.selectionMode = false,
    this.selected = false,
    this.onSelectionToggle,
  });

  @override
  State<_ContinueListeningCard> createState() => _ContinueListeningCardState();
}

class _ContinueListeningCardState extends State<_ContinueListeningCard> {
  bool _isLoading = false;
  Color? _accent;
  String? _derivedCoverKey;

  static String _fmtRemaining(AppLocalizations l, double s) {
    if (s <= 0) return '';
    if (s < 60) return l.timeRemainingLessThanMinute;
    return l.timeRemaining(formatHm(s));
  }

  Widget _buildCoverImage(String? coverUrl, ColorScheme cs, Map<String, String> headers) {
    final fallback = Container(
      color: cs.surfaceContainerHighest,
      child: Icon(widget.reading ? Icons.menu_book_rounded : Icons.headphones_rounded,
          size: 32, color: cs.onSurfaceVariant),
    );
    if (coverUrl == null) return fallback;

    final isLocal = isLocalFilePath(coverUrl);
    Widget image({required BoxFit fit}) {
      if (isLocal) {
        return Image.file(File(coverUrl), fit: fit,
            errorBuilder: (_, __, ___) => fallback);
      }
      return CachedNetworkImage(
        imageUrl: coverUrl,
        fit: fit,
        httpHeaders: headers,
        useOldImageOnUrlChange: true,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (_, __) => fallback,
        errorWidget: (_, __, ___) => fallback,
      );
    }

    // Rectangle mode: tile aspect (2:3) matches most book covers, so fill it.
    if (widget.rectangleCovers) return image(fit: BoxFit.cover);

    // Square mode: tile is 1:1. Most audiobook covers are square and fill it,
    // but rectangular covers would letterbox - fill the gaps with a blurred
    // copy of the cover (matches the absorbing card aesthetic). Both image()
    // calls share the same cached bytes by URL.
    return BlurPaddedCover(
      blurChild: softCover(coverUrl, headers: headers),
      child: image(fit: BoxFit.contain),
    );
  }

  /// Pull a vivid accent color from the cover. Uses PaletteGenerator instead
  /// of ColorScheme.fromImageProvider because Material 3's harmonized palette
  /// flattens vibrant covers into muted tones (a yellow/black cover ends up
  /// looking olive-green). The vibrant/dominant swatch keeps the original
  /// hue intact. Results are memoized in `_accentCache` so the same cover
  /// never runs the extraction twice in a session.
  void _deriveScheme(String? coverUrl) {
    final picked = pickedColorEverywhere();
    final key = '$picked|$coverUrl';
    if (key == _derivedCoverKey) return;
    _derivedCoverKey = key;
    // A color picked for everywhere is this card's color too.
    if (coverUrl == null || picked) {
      if (_accent != null) setState(() => _accent = null);
      return;
    }
    final cached = _accentCache[coverUrl];
    if (cached != null) {
      _accent = cached;
      return;
    }
    // 跨进程缓存：命中时直接跳过 PaletteGenerator，首页首次切换不再现场提取。
    final identity = coverCacheIdentity(coverUrl);
    final persisted = CoverPaletteCache.instance.accentFor(identity);
    if (persisted != null) {
      _accentCache[coverUrl] = persisted;
      _accent = persisted;
      return;
    }
    final ImageProvider provider;
    if (isLocalFilePath(coverUrl)) {
      provider = FileImage(File(coverUrl));
    } else {
      provider = CachedNetworkImageProvider(coverUrl, headers: widget.lib.mediaHeaders);
    }
    CoverAccents.seed(coverUrl, provider)
        .then((picked) {
          if (picked == null) return;
          _accentCache[coverUrl] = picked;
          CoverPaletteCache.instance.storeAccent(identity, picked);
          if (!mounted) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _accent = picked);
          });
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;

    final item = widget.item;
    final lib = widget.lib;
    final player = widget.player;

    final itemId = item['id'] as String? ?? '';
    final media = item['media'] as Map<String, dynamic>? ?? {};
    final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
    final recentEpisode = item['recentEpisode'] as Map<String, dynamic>?;

    final title = recentEpisode != null
        ? (recentEpisode['title'] as String? ?? l.homeScreenEpisodeFallback)
        : (metadata['title'] as String? ?? l.unknown);
    final author = recentEpisode != null
        ? (metadata['title'] as String? ?? '')
        : (metadata['authorName'] as String? ?? '');

    final coverUrl = lib.getCoverUrl(itemId);
    _deriveScheme(coverUrl);

    final episodeId = recentEpisode?['id'] as String?;
    final progress = episodeId != null
        ? lib.getEpisodeProgress(itemId, episodeId)
        : lib.getProgress(itemId);
    final progressData = episodeId != null
        ? lib.getEpisodeProgressData(itemId, episodeId)
        : lib.getProgressData(itemId);
    final isCurrentItem = !widget.reading && player.currentItemId == itemId;
    final serverCurrentTime = (progressData?['currentTime'] as num?)?.toDouble() ?? 0;

    double currentTime;
    double totalDuration;
    if (isCurrentItem && player.hasBook) {
      currentTime = player.position.inMilliseconds / 1000.0;
      totalDuration = player.totalDuration;
    } else {
      currentTime = (progressData?['currentTime'] as num?)?.toDouble() ?? 0;
      totalDuration = (progressData?['duration'] as num?)?.toDouble() ??
          (recentEpisode != null
              ? (recentEpisode['duration'] as num?)?.toDouble() ?? 0
              : (media['duration'] as num?)?.toDouble() ?? 0);
      // Offline there is no server record, only what this phone saved.
      if (progressData == null && progress > 0) {
        currentTime = progress * totalDuration;
      }
    }

    final accent = _accent ?? cs.primary;
    // Force the cover's hue/sat into a theme-appropriate lightness so each
    // card reads as its own tint rather than near-identical dark gray. Two
    // shades are used as gradient stops to add depth.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final HSLColor? bgHsl = _accent == null
        ? null
        : HSLColor.fromColor(accent).withSaturation(
            (HSLColor.fromColor(accent).saturation * (isDark ? 0.85 : 0.55))
                .clamp(0.0, 1.0));
    final Color cardBgTop = bgHsl != null
        ? bgHsl.withLightness(isDark ? 0.19 : 0.95).toColor()
        : (isCurrentItem
              ? cs.primary.withValues(alpha: Tints.faint)
              : cs.surfaceContainerHigh);
    final Color cardBgBottom = bgHsl != null
        ? bgHsl.withLightness(isDark ? 0.11 : 0.88).toColor()
        : cardBgTop;
    // The percent and progress bar sit on the tinted card bottom; a dark
    // cover accent on its own dark tint is invisible (and the reverse in
    // light mode). Keep the hue but force lightness contrast with the card.
    final Color rowAccent = bgHsl != null
        ? HSLColor.fromColor(accent)
            .withLightness(isDark ? 0.72 : 0.30)
            .withSaturation(
                HSLColor.fromColor(accent).saturation.clamp(0.35, 1.0))
            .toColor()
        : accent;
    // BookOrbit carries an ebook-only book's reading percent as its plain
    // progress, with no ebook field.
    final readSaved = widget.reading ? lib.getEbookProgress(itemId) : 0.0;
    final progressValue = widget.reading
        ? (readSaved > 0 ? readSaved : (PlayerSettings.isEbookOnly(item) ? progress : 0.0)).clamp(0.0, 1.0)
        : (totalDuration > 0 ? currentTime / totalDuration : progress).clamp(0.0, 1.0);
    final remaining = !widget.reading && totalDuration > 0 ? totalDuration - currentTime : 0.0;

    void resume() {
      if (_isLoading) return;
      // Nothing to play: an ebook-only book continues in the reader.
      if (recentEpisode == null && (widget.reading || PlayerSettings.isEbookOnly(item))) {
        _openEbook(context, itemId, title);
        return;
      }
      if (isCurrentItem) {
        if (player.isPlaying) {
          player.pause();
        } else {
          final playerPosSec = player.position.inMilliseconds / 1000.0;
          if (serverCurrentTime > playerPosSec + 5.0) {
            _startBook(context, itemId);
          } else {
            player.play(fromUi: true);
          }
        }
      } else {
        _startBook(context, itemId);
      }
    }

    void openDetails() {
      if (lib.isPodcastLibrary) {
        if (recentEpisode != null) {
          EpisodeDetailSheet.show(context, item, recentEpisode);
        } else {
          EpisodeListSheet.show(context, item);
        }
      } else {
        // The shelf already handed us a minified item. Seed the sheet with it
        // so the title/cover/actions paint on the first frame; _loadItem still
        // refines the full payload in the background (same as library tiles).
        showBookDetailSheet(context, itemId, initialItem: item);
      }
    }

    // Long-press opens the quick-actions sheet: book quick sheet for books,
    // episode quick sheet for a podcast episode. A bare podcast show falls back
    // to opening details.
    void openQuickActions() {
      if (recentEpisode != null) {
        EpisodeDetailSheet.showQuick(context, item, recentEpisode);
      } else if (lib.isPodcastLibrary) {
        openDetails();
      } else {
        showQuickActionsSheet(context, itemId, initialItem: item);
      }
    }

    final card = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cardBgTop, cardBgBottom],
          ),
        ),
        child: InkWell(
          onTap: widget.selectionMode
              ? widget.onSelectionToggle
              : widget.tapOpensDetails
                  ? openDetails
                  : resume,
          onLongPress: widget.selectionMode ? null : openQuickActions,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 150,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Floating cover with a colored glow
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.45),
                        blurRadius: 14,
                        spreadRadius: -2,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: AspectRatio(
                      aspectRatio: widget.rectangleCovers ? 2 / 3 : 1,
                      child: CoverOrigin(
                        item: item,
                        radius: 10,
                        cover: _buildCoverImage(coverUrl, cs, lib.mediaHeaders),
                        child: Stack(children: [
                  Positioned.fill(
                    child: _buildCoverImage(coverUrl, cs, lib.mediaHeaders),
                  ),
                  if (DownloadService().isDownloaded(playbackDownloadKey(itemId, episodeId)))
                    Builder(builder: (context) {
                      final dlKey = playbackDownloadKey(itemId, episodeId);
                      final dlCounts = DownloadService().chapterDownloadCounts(dlKey);
                      return Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: CoverStateBadges(
                          isDownloaded: true,
                          isFinished: false,
                          savedChapters: dlCounts?.saved ?? 0,
                          totalChapters: dlCounts?.total ?? 0,
                        ),
                      );
                    }),
                  if (isCurrentItem && player.isPlaying)
                    Positioned(
                      right: 6, bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.graphic_eq_rounded,
                            size: 14, color: Colors.white),
                      ),
                    ),
                  if (_isLoading)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.4),
                        child: const Center(
                          child: SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                      ]),
                      ),
                    ),
                  ),
                ),
              ),
              // Text + progress area
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Reserve 2 lines of title height so the author row
                      // stays in a consistent position whether the title
                      // wraps or not.
                      SizedBox(
                        height: 30,
                        child: Text(title, maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tt.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface,
                                height: 1.2)),
                      ),
                      if (author.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(author, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progressValue,
                          minHeight: 3,
                          backgroundColor: rowAccent.withValues(alpha: 0.22),
                          valueColor: AlwaysStoppedAnimation(rowAccent),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(children: [
                        Text('${(progressValue * 100).round()}%',
                            style: tt.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: rowAccent,
                                fontSize: 11)),
                        if (remaining > 0) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(_fmtRemaining(l, remaining),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant, fontSize: 10)),
                          ),
                        ],
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );

    if (!widget.selectionMode) return card;
    return Stack(
      children: [
        card,
        Positioned(
          top: 6,
          left: 6,
          child: IgnorePointer(
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.selected
                    ? cs.primary
                    : Colors.black.withValues(alpha: 0.55),
                border: Border.all(
                  color: widget.selected ? cs.primary : Colors.white70,
                ),
              ),
              child: Icon(
                widget.selected ? Icons.check_rounded : Icons.circle_outlined,
                size: 17,
                color: widget.selected ? cs.onPrimary : Colors.white70,
              ),
            ),
          ),
        ),
        if (widget.selected)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.primary, width: 3),
                  color: cs.primary.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openEbook(BuildContext context, String itemId, String title) async {
    final l = AppLocalizations.of(context)!;
    setState(() => _isLoading = true);
    var ebookFile = resolveEbookFile(widget.item) ?? await cachedEbookFileFor(itemId);
    if (ebookFile == null && context.mounted) {
      final api = context.read<AuthProvider>().apiService;
      if (api != null) {
        try {
          ebookFile = resolveEbookFile(await api.getLibraryItem(itemId));
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (ebookFile == null) {
      showOverlayToast(context, l.noEbookFileFound, icon: Icons.menu_book_outlined);
      return;
    }
    await openEbookReader(context, itemId: itemId, title: title, ebookFile: ebookFile);
  }

  Future<void> _startBook(BuildContext context, String itemId) async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    final api = auth.apiService;
    if (api == null) {
      setState(() => _isLoading = false);
      return;
    }
    // Check if this is a podcast with a recentEpisode
    final recentEpisode = widget.item['recentEpisode'] as Map<String, dynamic>?;

    if (recentEpisode != null) {
      // Podcast episode — play the recent episode directly
      final l = AppLocalizations.of(context)!;
      final episodeId = recentEpisode['id'] as String? ?? '';
      final episodeTitle = recentEpisode['title'] as String? ?? l.homeScreenEpisodeFallback;
      final media = widget.item['media'] as Map<String, dynamic>? ?? {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      final showTitle = metadata['title'] as String? ?? '';
      final epDuration = (recentEpisode['duration'] as num?)?.toDouble() ?? 0;
      final coverUrl = widget.lib.getCoverUrl(itemId);
      // Let playItem shape the episode's single file from what the card
      // already holds instead of waiting for the show item over the network.
      final episodeSnapshot = <String, dynamic>{
        ...widget.item,
        'media': {
          ...media,
          'episodes': [recentEpisode],
        },
      };
      final episodeStart =
          (widget.lib.getEpisodeProgressData(itemId, episodeId)?['currentTime']
                      as num?)
                  ?.toDouble() ??
              0;
      final error = await widget.player.playItem(
        api: api,
        itemId: itemId,
        title: episodeTitle,
        author: showTitle,
        coverUrl: coverUrl,
        totalDuration: epDuration,
        chapters: [],
        itemSnapshot: episodeSnapshot,
        startTime: episodeStart,
        episodeId: episodeId,
        episodeTitle: episodeTitle,
        libraryId: widget.item['libraryId'] as String?,
        fromUi: true,
      );
      if (mounted) {
        if (error != null) showErrorToast(context, error);
        setState(() => _isLoading = false);
      }
      return;
    }

    // An Audiobookshelf EPUB that reads itself aloud streams from the server,
    // so offline it has to be on the phone already.
    if (!auth.isBookOrbit &&
        widget.lib.isOffline &&
        NarratedBooks.contains(itemId) &&
        !NarrationService.instance.hasLocalAudio(itemId)) {
      setState(() => _isLoading = false);
      if (DownloadService().isDownloading(itemId)) {
        showOverlayToast(context, AppLocalizations.of(context)!.narrationDownloadStarted,
            icon: Icons.download_rounded);
        return;
      }
      final media = widget.item['media'] as Map<String, dynamic>? ?? {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      await showNarrationDownloadDialog(
        context,
        itemId: itemId,
        title: metadata['title'] as String? ?? '',
        author: metadata['authorName'] as String?,
        coverUrl: widget.lib.getCoverUrl(itemId),
        libraryId: widget.item['libraryId'] as String?,
      );
      return;
    }

    final String title;
    final String author;
    double duration;
    List<dynamic> chapters;
    String? libraryId;
    Map<String, dynamic>? itemSnapshot;
    final downloads = DownloadService();
    if (downloads.isDownloaded(itemId)) {
      // The download carries everything the player needs, so a book on the
      // phone starts without asking the server, offline or not.
      final media = widget.item['media'] as Map<String, dynamic>? ?? {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      final info = downloads.getInfo(itemId);
      title = metadata['title'] as String? ?? info.title ?? '';
      author = metadata['authorName'] as String? ?? info.author ?? '';
      duration = (media['duration'] as num?)?.toDouble() ?? 0;
      chapters = (media['chapters'] as List<dynamic>?) ?? [];
      libraryId = widget.item['libraryId'] as String? ?? info.libraryId;
      final cached = downloads.getCachedSessionData(itemId);
      if (cached != null && (duration <= 0 || chapters.isEmpty)) {
        try {
          final session = jsonDecode(cached) as Map<String, dynamic>;
          if (duration <= 0) {
            duration = (session['duration'] as num?)?.toDouble() ?? 0;
          }
          if (chapters.isEmpty) {
            chapters = session['chapters'] as List<dynamic>? ?? [];
          }
        } catch (_) {}
      }
    } else {
      // The shelf item already carries title/author/duration for most
      // shelves, but a cold continue-listening entry can arrive without
      // chapters. Read the disk copy when there is one, yet never block the
      // start on the expanded network item: that 30s fetch is what left a
      // book not yet in "正在收听" silent for half a minute. playItem starts
      // from the shelf payload and the chapters land afterwards.
      var media = widget.item['media'] as Map<String, dynamic>? ?? {};
      var fullItem = widget.item;
      bool hasChapters(Map<String, dynamic> m) =>
          (m['chapters'] as List<dynamic>?)?.isNotEmpty ?? false;
      if (!hasChapters(media)) {
        final cached = await api.getCachedLibraryItem(itemId);
        if (cached != null) {
          fullItem = cached;
          media = cached['media'] as Map<String, dynamic>? ?? {};
        }
      }
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      title = metadata['title'] as String? ?? '';
      author = metadata['authorName'] as String? ?? '';
      duration = (media['duration'] is num)
          ? (media['duration'] as num).toDouble()
          : 0.0;
      chapters = (media['chapters'] as List<dynamic>?) ?? [];
      libraryId = fullItem['libraryId'] as String?;
      itemSnapshot = fullItem;
    }
    final coverUrl = widget.lib.getCoverUrl(itemId);
    final savedStart =
        (widget.lib.getProgressData(itemId)?['currentTime'] as num?)
            ?.toDouble() ??
        0;

    // Start playback
    final error = await widget.player.playItem(
      api: api,
      itemId: itemId,
      title: title,
      author: author,
      coverUrl: coverUrl,
      totalDuration: duration,
      chapters: chapters,
      itemSnapshot: itemSnapshot,
      startTime: savedStart,
      libraryId: libraryId,
      fromUi: true,
    );
    if (error != null && mounted) showErrorToast(context, error);
    if (error == null && widget.player.chapters.isEmpty) {
      _backfillChapters(api, itemId);
    }

    // Ensure this book is on the absorbing list (clear any manual remove)
    if (context.mounted) {
      context.read<LibraryProvider>().addToAbsorbing(itemId);
    }

    if (mounted) setState(() => _isLoading = false);
    // Navigate to absorbing screen
    if (context.mounted) AppShell.goToAbsorbing(context);
  }

  /// Chapters were missing from the shelf payload, so the play started
  /// without them. Fetch the full item only after the start has settled -
  /// the body can be multi-MB and must not split the pipe with the first
  /// audio bytes - then adopt its chapter list. Canceled by stop/removal.
  void _backfillChapters(ApiService api, String itemId) {
    unawaited(() async {
      try {
        final player = AudioPlayerService();
        final wait = Stopwatch()..start();
        while (wait.elapsedMilliseconds < 60000 &&
            !player.backgroundItemFetchAllowed) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          if (player.currentItemId != itemId) return;
        }
        if (player.currentItemId != itemId ||
            !player.backgroundItemFetchAllowed) {
          return;
        }
        debugPrint('[BgTrace] backfill start settled $itemId');
        // Give the first seconds of audio room before the bulk read.
        await Future<void>.delayed(const Duration(seconds: 2));
        if (player.currentItemId != itemId ||
            !player.backgroundItemFetchAllowed) {
          return;
        }
        // The start's item leg may already have written the item cache; use
        // it only when it actually carries chapters, otherwise fetch.
        var item = await api.getCachedLibraryItem(itemId);
        var chapters =
            (item?['media'] as Map<String, dynamic>?)?['chapters']
                as List<dynamic>? ??
            const <dynamic>[];
        if (chapters.isEmpty) {
          debugPrint('[BgTrace] backfill fetch start $itemId');
          item = await api.fetchLibraryItemBackground(itemId);
          if (item == null) return;
          chapters =
              (item['media'] as Map<String, dynamic>?)?['chapters']
                  as List<dynamic>? ??
              const <dynamic>[];
        } else {
          debugPrint('[BgTrace] backfill cache hit $itemId');
        }
        if (chapters.isNotEmpty && player.currentItemId == itemId) {
          final adopted = player.applyFreshServerChapters(
            chapters,
            item: item,
          );
          debugPrint(
            '[BgTrace] backfill ${adopted ? 'adopted' : 'deferred'} $itemId',
          );
        }
      } catch (_) {}
    }());
  }
}
