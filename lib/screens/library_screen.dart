import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:io' show ProcessInfo;
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/api_service.dart';
import '../services/native_tab_bar.dart';
import '../widgets/expressive.dart';
import '../services/book_search_index.dart';
import '../services/socket_service.dart';
import '../services/download_service.dart';
import '../services/audio_player_service.dart';
import '../services/json_file_cache.dart';
import '../services/serial_tracking_service.dart';
import '../widgets/tints.dart';
import '../widgets/reduce_motion.dart';
import '../widgets/absorb_page_header.dart';
import '../widgets/library_picker_sheet.dart';
import '../widgets/library_search_results.dart';
import '../widgets/podcast_episode_feed.dart';
import '../main.dart'
    show flatNotifier, snappyTransitionsNotifier;
import '../widgets/library_sort_filter_sheet.dart';
import '../widgets/desktop_batch_actions.dart';
import '../widgets/overlay_toast.dart';
import '../widgets/library_books_tab.dart';
import '../widgets/library_series_tab.dart';
import '../widgets/library_authors_tab.dart';
import '../widgets/library_narrators_tab.dart';
import '../widgets/library_lists_tab.dart';
import '../widgets/collection_detail_sheet.dart';
import '../widgets/playlist_detail_sheet.dart';
import 'admin_podcasts_screen.dart';
import 'app_shell.dart';
import 'book_requests_screen.dart';
import 'upcoming_releases_screen.dart';
import '../widgets/audible_series_sheet.dart' show showAudibleRegionPicker;
import 'package:flutter/rendering.dart'
    show SliverConstraints, SliverGridLayout, SliverGridRegularTileLayout, axisDirectionIsReversed;
import '../utils/desktop_workspace.dart';
import '../utils/app_platform.dart';
import '../widgets/books_sheet_shared.dart'
    show coverGridCount, coverGridTextScale, CoverGridScope;
import '../widgets/offline_status_icon.dart';
import '../widgets/rmab_config_sheet.dart'
    show kRmabBaseUrlKey, kRmabApiTokenKey;
import '../widgets/rmab_search_results_sheet.dart';
import '../widgets/scroll_reveal.dart';
import '../services/scoped_prefs.dart';
import '../services/server_backend.dart';
import '../services/user_account_service.dart';
import '../l10n/app_localizations.dart';
import 'smart_scope_editor_screen.dart';
import '../widgets/new_list_flow.dart';
import '../widgets/cover_glow.dart';
import '../widgets/refresh_spin_icon.dart';
import '../widgets/book_dock_batch.dart';
import '../widgets/adaptive_modal.dart';

/// Responsive grid column count based on available width and the cover size
/// setting; scales up on tablets/iPads.
int responsiveGridCount(BuildContext context) => coverGridCount(context);

/// Bottom padding for the library tab grids/lists so the last row clears the
/// floating tab bar (`Library/Series/Authors/Narrators`) plus the AppShell
/// `NavigationBar` once both reappear at the end of a scroll. When the bars
/// hide-on-scroll then snap back, the viewport shrinks but the scroll offset
/// stays put, so the bottom items end up closer to the pill than steady-state
/// math would suggest. This value keeps a comfortable gap even in that case.
/// Room under the grid for the playing pill and the nav bar, which the
/// desktop workspace does not have.
double libraryGridBottomPadding(BuildContext context) =>
    isDesktopWorkspace(context)
        ? 80
        // Nothing sits at the bottom of a phone on its side.
        : NativeTabBar.sideways
        ? 40
        // The glass tab bar and pill row never scroll away, so the last row
        // needs extra room to clear them.
        : (NativeTabBar.overPage ? 230 : 180);

const double kDesktopLibraryTileMaxExtent = 220;

/// [crossAxisCount] is the phone column count from the cover size setting;
/// without it the count falls back to the width. [mainAxisExtent] sizes the
/// cell outright (subtitled tiles), on every layout.
SliverGridDelegate libraryGridDelegateForWidth(
  double width, {
  required bool desktopWorkspace,
  required double childAspectRatio,
  double desktopMaxCrossAxisExtent = kDesktopLibraryTileMaxExtent,
  int? crossAxisCount,
  double? mainAxisExtent,
}) {
  if (desktopWorkspace) {
    return SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: desktopMaxCrossAxisExtent,
      childAspectRatio: childAspectRatio,
      mainAxisExtent: mainAxisExtent,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
    );
  }
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: crossAxisCount ?? (width / 130).floor().clamp(3, 10),
    childAspectRatio: childAspectRatio,
    mainAxisExtent: mainAxisExtent,
    crossAxisSpacing: 10,
    mainAxisSpacing: 10,
  );
}

/// Desktop cover grid whose cells are exactly cover plus labels. A fixed
/// aspect ratio only fits one tile size; the desktop zoom makes tiles as wide
/// as 200+ px, where the ratio left a tall blank strip under every title.
class CoverTileGridDelegate extends SliverGridDelegate {
  const CoverTileGridDelegate({
    required this.maxCrossAxisExtent,
    required this.coverAspectRatio,
    required this.labelHeight,
    this.spacing = 10,
  });

  final double maxCrossAxisExtent;
  final double coverAspectRatio;
  final double labelHeight;
  final double spacing;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final width = constraints.crossAxisExtent;
    // Same column rule as SliverGridDelegateWithMaxCrossAxisExtent.
    final count = max(1, (width / (maxCrossAxisExtent + spacing)).ceil());
    final tileWidth = max(0.0, (width - spacing * (count - 1)) / count);
    final tileHeight = tileWidth / coverAspectRatio + labelHeight;
    return SliverGridRegularTileLayout(
      crossAxisCount: count,
      mainAxisStride: tileHeight + spacing,
      crossAxisStride: tileWidth + spacing,
      childMainAxisExtent: tileHeight,
      childCrossAxisExtent: tileWidth,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(CoverTileGridDelegate oldDelegate) =>
      oldDelegate.maxCrossAxisExtent != maxCrossAxisExtent ||
      oldDelegate.coverAspectRatio != coverAspectRatio ||
      oldDelegate.labelHeight != labelHeight ||
      oldDelegate.spacing != spacing;
}

/// Height of a book tile's labels under the cover: the gap, a title line and
/// an author line, plus a subtitle line when shown. Line heights follow
/// labelSmall's 1.45 at the tile's text scale.
double coverTileLabelHeight(BuildContext context, {required bool subtitle}) {
  final scale = coverGridTextScale(context);
  final scaler = MediaQuery.textScalerOf(context);
  final title = scaler.scale(11 * scale) * 1.45;
  final line = scaler.scale(10 * scale) * 1.45;
  return 5 + title + line + (subtitle ? line : 0) + 4;
}

SliverGridDelegate libraryGridDelegate(
  BuildContext context, {
  required double childAspectRatio,
  double desktopMaxCrossAxisExtent = kDesktopLibraryTileMaxExtent,
  int? crossAxisCount,
  double? mainAxisExtent,
}) {
  return libraryGridDelegateForWidth(
    MediaQuery.sizeOf(context).width,
    desktopWorkspace: isDesktopWorkspace(context),
    childAspectRatio: childAspectRatio,
    desktopMaxCrossAxisExtent: desktopMaxCrossAxisExtent,
    crossAxisCount: crossAxisCount,
    mainAxisExtent: mainAxisExtent,
  );
}


// ─── Sort modes ──────────────────────────────────────────────
enum LibrarySort {
  recentlyAdded,
  alphabetical,
  authorName,
  authorFirstLast,
  publishedYear,
  duration,
  fileSize,
  lastUpdated,
  fileCreated,
  lastModified,
  progress,
  dateStarted,
  dateFinished,
  episodeCount,
  sequence,
  random,
  totalDuration,
  seriesTotalDuration,
  lastBookAdded,
  lastBookUpdated,
}

// ─── Filter modes ────────────────────────────────────────────
enum LibraryFilter {
  none,
  notFinished,
  inProgress,
  finished,
  notStarted,
  downloaded,
  subscribed,
  following,
  inASeries,
  hasEbook,
  noEbook,
  hasSupplementaryEbook,
  noSupplementaryEbook,
  series,
  author,
  narrator,
  language,
  publisher,
  publishedDecade,
  noTracks,
  singleTrack,
  multipleTracks,
  abridged,
  issues,
  feedOpen,
  explicit,
  missingMetadata,
  genre,
  tag,
  // BookOrbit only: one reading status, carried as the filter value.
  readStatus,
}

extension LibraryFilterProgressValue on LibraryFilter {
  String? get progressValue => switch (this) {
    LibraryFilter.notFinished => 'not-finished',
    LibraryFilter.inProgress => 'in-progress',
    LibraryFilter.finished => 'finished',
    LibraryFilter.notStarted => 'not-started',
    _ => null,
  };
}

enum MissingMetadataField {
  asin,
  isbn,
  subtitle,
  authors,
  publishedYear,
  series,
  description,
  genres,
  tags,
  narrators,
  publisher,
  language,
  cover,
  chapters,
}

extension MissingMetadataFieldValue on MissingMetadataField {
  String get filterValue => switch (this) {
    MissingMetadataField.asin => 'asin',
    MissingMetadataField.isbn => 'isbn',
    MissingMetadataField.subtitle => 'subtitle',
    MissingMetadataField.authors => 'authors',
    MissingMetadataField.publishedYear => 'publishedYear',
    MissingMetadataField.series => 'series',
    MissingMetadataField.description => 'description',
    MissingMetadataField.genres => 'genres',
    MissingMetadataField.tags => 'tags',
    MissingMetadataField.narrators => 'narrators',
    MissingMetadataField.publisher => 'publisher',
    MissingMetadataField.language => 'language',
    MissingMetadataField.cover => 'cover',
    MissingMetadataField.chapters => 'chapters',
  };
}

String missingMetadataFieldLabel(
  AppLocalizations l,
  MissingMetadataField field,
) => switch (field) {
  MissingMetadataField.asin => l.asinLabel,
  MissingMetadataField.isbn => l.isbnLabel,
  MissingMetadataField.subtitle => l.subtitleLabel,
  MissingMetadataField.authors => l.libraryTabAuthors,
  MissingMetadataField.publishedYear => l.publishedYear,
  MissingMetadataField.series => l.libraryTabSeries,
  MissingMetadataField.description => l.descriptionLabel,
  MissingMetadataField.genres => l.genresLabel,
  MissingMetadataField.tags => l.tagsLabel,
  MissingMetadataField.narrators => l.libraryTabNarrators,
  MissingMetadataField.publisher => l.publisherLabel,
  MissingMetadataField.language => l.languageLabel,
  MissingMetadataField.cover => l.editTabCover,
  MissingMetadataField.chapters => l.chapters,
};

String _encodedLibraryFilter(String group, String value) =>
    '$group.${base64Encode(utf8.encode(value))}';

String? buildLibraryFilterQuery(
  LibraryFilter filter, {
  String? genre,
  String? tag,
  String? filterValue,
  MissingMetadataField? missingMetadata,
}) {
  final progressValue = filter.progressValue;
  if (progressValue != null) {
    return _encodedLibraryFilter('progress', progressValue);
  }
  return switch (filter) {
    LibraryFilter.hasEbook => _encodedLibraryFilter('ebooks', 'ebook'),
    LibraryFilter.noEbook => _encodedLibraryFilter('ebooks', 'no-ebook'),
    LibraryFilter.hasSupplementaryEbook =>
      _encodedLibraryFilter('ebooks', 'supplementary'),
    LibraryFilter.noSupplementaryEbook =>
      _encodedLibraryFilter('ebooks', 'no-supplementary'),
    LibraryFilter.series when filterValue != null =>
      _encodedLibraryFilter('series', filterValue),
    LibraryFilter.author when filterValue != null =>
      _encodedLibraryFilter('authors', filterValue),
    LibraryFilter.narrator when filterValue != null =>
      _encodedLibraryFilter('narrators', filterValue),
    LibraryFilter.language when filterValue != null =>
      _encodedLibraryFilter('languages', filterValue),
    LibraryFilter.publisher when filterValue != null =>
      _encodedLibraryFilter('publishers', filterValue),
    LibraryFilter.publishedDecade when filterValue != null =>
      _encodedLibraryFilter('publishedDecades', filterValue),
    LibraryFilter.noTracks => _encodedLibraryFilter('tracks', 'none'),
    LibraryFilter.singleTrack => _encodedLibraryFilter('tracks', 'single'),
    LibraryFilter.multipleTracks => _encodedLibraryFilter('tracks', 'multi'),
    LibraryFilter.abridged => 'abridged',
    LibraryFilter.issues => 'issues',
    LibraryFilter.feedOpen => 'feed-open',
    LibraryFilter.explicit => 'explicit',
    LibraryFilter.genre when genre != null =>
      _encodedLibraryFilter('genres', genre),
    LibraryFilter.tag when tag != null => _encodedLibraryFilter('tags', tag),
    LibraryFilter.readStatus when filterValue != null =>
      _encodedLibraryFilter('readStatus', filterValue),
    LibraryFilter.missingMetadata when missingMetadata != null =>
      _encodedLibraryFilter('missing', missingMetadata.filterValue),
    _ => null,
  };
}

bool libraryFilterSupportsMediaType(
  LibraryFilter filter, {
  required bool isPodcast,
}) {
  if (!isPodcast) return filter != LibraryFilter.subscribed;
  return switch (filter) {
    LibraryFilter.none ||
    LibraryFilter.subscribed ||
    LibraryFilter.genre ||
    LibraryFilter.tag ||
    LibraryFilter.language ||
    LibraryFilter.issues ||
    LibraryFilter.feedOpen ||
    LibraryFilter.explicit => true,
    _ => false,
  };
}

/// The sort a BookOrbit server actually runs for [sort]. It has no duration
/// sort, only one author order, file dates are its date added, and it keeps
/// no last-listened time to sort progress by.
LibrarySort librarySortForServer(LibrarySort sort) {
  if (!ServerBackend.active.isBookOrbit) return sort;
  return switch (sort) {
    LibrarySort.authorFirstLast => LibrarySort.authorName,
    LibrarySort.progress => LibrarySort.dateStarted,
    LibrarySort.duration ||
    LibrarySort.fileCreated ||
    LibrarySort.lastModified => LibrarySort.recentlyAdded,
    _ => sort,
  };
}

/// BookOrbit has no supplementary ebooks, track counts, abridged or explicit
/// flags, or RSS feeds to filter on. Audiobookshelf has no reading statuses.
bool libraryFilterSupportedOnServer(LibraryFilter filter) {
  if (!ServerBackend.active.isBookOrbit) {
    return filter != LibraryFilter.readStatus;
  }
  return switch (filter) {
    LibraryFilter.hasSupplementaryEbook ||
    LibraryFilter.noSupplementaryEbook ||
    LibraryFilter.singleTrack ||
    LibraryFilter.multipleTracks ||
    LibraryFilter.abridged ||
    LibraryFilter.feedOpen ||
    LibraryFilter.explicit => false,
    _ => true,
  };
}

bool missingMetadataSupportedOnServer(MissingMetadataField field) {
  if (!ServerBackend.active.isBookOrbit) return true;
  return switch (field) {
    MissingMetadataField.asin ||
    MissingMetadataField.subtitle ||
    MissingMetadataField.narrators ||
    MissingMetadataField.chapters => false,
    _ => true,
  };
}

bool libraryFilterRequiresValue(LibraryFilter filter) => switch (filter) {
  LibraryFilter.series ||
  LibraryFilter.author ||
  LibraryFilter.narrator ||
  LibraryFilter.language ||
  LibraryFilter.publisher ||
  LibraryFilter.publishedDecade ||
  LibraryFilter.readStatus => true,
  _ => false,
};

/// Series-tab progress filter. Computed client-side from per-book progress
/// because the ABS server's `?filter=` param doesn't support series-level
/// progress queries (only book-level). When a filter is active the series
/// tab fetches all pages upfront so the client-side join is correct.
enum SeriesFilter { none, notFinished, inProgress, finished, notStarted }

bool seriesProgressMatchesFilter(
  SeriesFilter filter, {
  required int bookCount,
  required int startedCount,
  required int finishedCount,
}) => switch (filter) {
  SeriesFilter.notFinished => finishedCount < bookCount,
  SeriesFilter.finished => finishedCount == bookCount,
  SeriesFilter.notStarted => startedCount == 0,
  SeriesFilter.inProgress => startedCount > 0 && finishedCount < bookCount,
  SeriesFilter.none => true,
};

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => LibraryScreenState();
}

class LibraryScreenState extends State<LibraryScreen>
    with TickerProviderStateMixin {
  // ── Search state ──
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  bool _rmabConfigured = false;

  /// GlobalKey on the SearchBar so its Element (and the TextField + focus
  /// inside) survives the tree swap when `_isInSearchMode` flips. Without
  /// this, typing the first character unmounts the tabbed tree, the
  /// SearchBar element is destroyed, and the keyboard drops.
  final _searchBarKey = GlobalKey();
  Timer? _debounce;

  /// Whether the search bar has active text.
  bool get isSearchActive => _searchController.text.trim().isNotEmpty;

  /// Clear the search and return to the browse grid.
  void clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
    _focusNode.unfocus();
    _revealDriver.resetToShown();
  }

  /// The "Exit search on open" setting: after a book opens from the search
  /// results, leave the search behind so coming back shows the library grid.
  Future<void> _exitSearchAfterOpen() async {
    if (!await PlayerSettings.getSearchExitOnOpen()) return;
    if (!mounted) return;
    clearSearch();
  }

  /// Give focus to the search bar (used by the app-icon "Search" shortcut).
  void focusSearch() {
    if (!mounted) return;
    _revealDriver.resetToShown();
    FocusScope.of(context).requestFocus(_focusNode);
    // Delay the explicit keyboard-show so focus has time to attach to the
    // text field and any in-flight navigation (popping Downloads/Bookmarks,
    // fading into the Library tab) can settle. Without this delay the IME
    // connection isn't ready yet and TextInput.show is a no-op.
    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      if (!_focusNode.hasFocus) {
        FocusScope.of(context).requestFocus(_focusNode);
      }
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    });
  }

  /// 同一 query 30 秒内复用上一次的服务端结果：在搜索框里改一个字再改回来
  /// 是最常见的手势，每次重打一遍全表扫描既慢又压服务器。
  static const Duration _searchCacheTtl = Duration(seconds: 30);
  final Map<String, _SearchCacheEntry> _searchCache = {};

  List<dynamic> _searchBookResults = [];
  List<dynamic> _searchSeriesResults = [];
  List<dynamic> _searchAuthorResults = [];
  List<String> _searchNarratorResults = [];
  List<String> _searchTagResults = [];
  List<String> _searchGenreResults = [];
  List<Map<String, dynamic>> _searchEpisodeResults = [];
  List<String>? _allNarratorsCache;
  String? _allNarratorsCacheLibraryId;
  bool _isSearching = false;
  bool _hasSearched = false;
  // One server search in flight at a time; the newest query typed meanwhile
  // waits in _pendingSearch. _searchGen drops responses that a newer query
  // (or clearing the search) has made stale.
  int _searchGen = 0;
  bool _searchInFlight = false;
  String? _pendingSearch;
  bool get _isInSearchMode => _searchController.text.trim().isNotEmpty;

  // ── Batch selection (books tab and authors tab) ──
  bool _selectionMode = false;
  bool _refreshingTab = false;
  bool _batchActionBusy = false;
  bool _matchingAuthors = false;
  String? _matchingAuthorId;
  int _authorMatchPosition = 0;
  int _authorMatchTotal = 0;
  String? _bookMatchProgress;
  final Set<String> _selectedItemIds = {};
  int? _lastSelectedVisibleIndex;

  // ── Tab state ──
  TabController? _tabController;
  int _currentTab = 0;
  final GlobalKey _pillBarKey = GlobalKey();
  final List<GlobalKey> _tabKeys = List.generate(5, (_) => GlobalKey());
  double _pillLeft = 0;
  double _pillWidth = 0;
  // Fades the tab content out/in around a switch. Settled at 1.0 so the first
  // frame is fully opaque.
  late final AnimationController _tabTransition;
  // 水平位移单独一个控制器：出场滑向切换方向的反侧，入场从目标方向滑回中心。
  // 打断在途切换时从当前偏移继续，避免快速连点导致位置跳变。
  late final AnimationController _tabSlide;
  late final Listenable _tabAnimations;
  double _tabSlideFrom = 0;
  double _tabSlideTo = 0;
  // 内容水平位移的方向：1 = 切到更大的索引（胶囊向右），-1 = 反向。
  int _tabDirection = 1;
  // 出场稍快、入场稍慢，配合 24dp 的小位移形成“推动”感。
  static const Duration _tabOutDuration = Duration(milliseconds: 160);
  static const Duration _tabInDuration = Duration(milliseconds: 220);
  static const double _tabSlideDistance = 24;
  // Tab being switched to while the fade-out runs; a newer tap updates it so
  // rapid taps land on the last selection instead of being dropped.
  int? _pendingTab;
  // Podcast libraries: 0 = Shows grid, 1 = Episodes feed.
  int _podcastView = 0;
  // 播客库“节目/单集”的共享胶囊，单独测量；和主 tab 栏一样用滑动胶囊，
  // 而不是每个按钮自己 fade 背景。
  final GlobalKey _podcastPillBarKey = GlobalKey();
  final List<GlobalKey> _podcastTabKeys = List.generate(2, (_) => GlobalKey());
  double _podcastPillLeft = 0;
  double _podcastPillWidth = 0;
  int? _pendingPodcastView;

  // ── Browse state (Library tab) ──
  bool _collapseSeries = false;
  LibrarySort _sort = LibrarySort.recentlyAdded;
  bool _sortAsc = false; // false = desc (newest/longest first), true = asc
  LibraryFilter _filter = LibraryFilter.none;
  String? _genreFilter;
  String? _tagFilter;
  String? _filterValue;
  String? _filterValueLabel;
  MissingMetadataField? _missingMetadataFilter;

  /// Set to true the first time the user (or a chip tap via
  /// AppShell.openLibraryWith*FilterGlobal) explicitly changes the filter.
  /// `_restoreSortFilter` checks this before overwriting filter state from
  /// SharedPreferences — fixes the cold-start race where a tag/genre chip
  /// tap on a freshly opened app got clobbered by the prefs restore that
  /// runs in postFrame right after the library widget mounts.
  bool _filterOverriddenByUser = false;
  List<String> _availableGenres = [];
  List<String> _availableTags = [];
  List<Map<String, String>> _availableSeriesFilters = [];
  List<Map<String, String>> _availableAuthorFilters = [];
  List<String> _availableNarrators = [];
  List<String> _availableLanguages = [];
  List<String> _availablePublishers = [];
  List<String> _availablePublishedDecades = [];
  bool _hideEbookOnly = false;
  final List<Map<String, dynamic>> _items = [];

  // ── Collections / Playlists (Library tab) ──
  List<Map<String, dynamic>> _collections = [];
  List<Map<String, dynamic>> _playlists = [];
  // Keyed on "<accountScope>|<libraryId>" so it reloads on a library OR account
  // switch - playlists are per-user, so switching accounts must drop the old
  // user's lists.
  String? _listsLoadedKey;
  Future<void>? _listsLoadFuture;
  String? _listsLoadingKey;
  // Lists tab (collections/playlists). The tab is the 5th pill, only shown
  // when there's at least one list; re-tapping the active Lists pill flips
  // between collections and playlists.
  LibrarySort _listsSort = LibrarySort.alphabetical;
  bool _listsSortAsc = true;
  final _listsScrollController = ScrollController();
  // The Lists tab is always offered. It used to appear only once lists were
  // known to exist, which made "the request failed", "the server returned
  // none" and "you have none" all look identical - an absent tab, with nowhere
  // to say which it was (#362).
  bool _listsFailed = false;

  bool _isLoadingPage = false;
  bool _hasMore = true;
  // The last page request timed out or errored: the grid shows a retry in the
  // loader slot and stops auto-fetching until the user asks.
  bool _loadFailed = false;
  // Auto-reconnect after a failed grid page. A bounded, backed-off retry lets a
  // slow network recover on its own instead of leaving the grid stuck on the
  // retry button until the user acts. Reset on success and on any fresh view.
  Timer? _loadRetryTimer;
  int _loadRetryAttempt = 0;
  static const _maxLoadRetryAttempts = 3;
  static const List<Duration> _loadRetryDelays = [
    Duration(seconds: 3),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];
  // Tracks the offline state so the grid reloads when it flips (offline shows
  // only downloads; back online shows the full library again).
  bool _wasOffline = false;
  int _page = 0;
  int _totalItems = 0;
  int? _randomSeed;
  int _loadGeneration = 0; // prevents stale async loads from corrupting state
  // One-shot refresh scheduled after a cold-start cache restore so the grid,
  // filter chips and lists converge to the server even if no socket event or
  // scroll ever triggers a load. Pending every restore to avoid re-fetching.
  Timer? _cacheRefreshTimer;
  // Largest grid page. The first request asks for 20 so something paints
  // fast, then sizes double (20, 40, 80) and stay at 80: on a slow server a
  // page costs roughly per item, and 80 at a time means a screenful or more
  // between waits instead of one.
  static const _pageSize = 80;
  // Raw items received for the current view; page*limit offsets are computed
  // from it so the growing page sizes stay aligned.
  int _loadedCount = 0;

  final _scrollController = ScrollController();

  // ── Series tab state ──
  final List<Map<String, dynamic>> _seriesItems = [];
  bool _isLoadingSeriesPage = false;
  bool _hasMoreSeries = true;
  int _seriesPage = 0;
  int _totalSeries = 0;
  LibrarySort _seriesSort = LibrarySort.alphabetical;
  bool _seriesSortAsc = true;
  SeriesFilter _seriesFilter = SeriesFilter.none;
  final _seriesScrollController = ScrollController();

  // ── Podcast-specific sort (persisted separately) ──
  LibrarySort _podcastSort = LibrarySort.recentlyAdded;
  bool _podcastSortAsc = false;

  // ── Authors tab state ──
  List<Map<String, dynamic>> _authors = [];
  bool _isLoadingAuthors = false;
  bool _authorsLoaded = false;
  // Authors come in pages of 100, sorted server-side, so a library with tens
  // of thousands of authors never needs one response holding all of them.
  int _authorsPage = 0;
  bool _hasMoreAuthors = true;
  int _totalAuthors = 0;
  int _authorsGen = 0;
  static const _authorsPageSize = 100;
  LibrarySort _authorSort = LibrarySort.alphabetical;
  bool _authorSortAsc = true;
  final _authorsScrollController = ScrollController();

  // ── Narrators tab state ──
  List<String> _narrators = [];
  // Book count per narrator, from the narrators endpoint; empty until it
  // answers. Drives the "number of books" sort and the count on each row.
  Map<String, int> _narratorCounts = {};
  bool _isLoadingNarrators = false;
  bool _narratorsLoaded = false;
  LibrarySort _narratorSort = LibrarySort.alphabetical;
  bool _narratorSortAsc = true;
  final _narratorsScrollController = ScrollController();

  // ── Cover layout ──
  bool _rectangleCovers = false;
  bool _showSubtitles = false;
  bool _listView = false;
  double get _coverAspectRatio => _rectangleCovers ? 2 / 3 : 1.0;

  // ── Scroll-to-hide bars ──
  /// Continuous 0..1 reveal: 1 = header + nav fully visible, 0 = both hidden.
  /// Drives the header SizeTransition, the floating tab bar, and the AppShell
  /// bottom nav in lockstep.
  late final ScrollRevealDriver _revealDriver = ScrollRevealDriver(vsync: this);
  ValueListenable<double> get barsRevealNotifier => _revealDriver.notifier;
  void resetReveal() => _revealDriver.resetToShown();

  /// Called externally (e.g. from AppShell) to focus the search field.
  void requestSearchFocus() {
    _focusNode.requestFocus();
  }

  String? _lastLibraryId;

  // With the glass tab bar on, the floating pill row is a native glass
  // capsule above the tabs. It is only up while this page's bars are showing.
  String? _glassPillSignature;
  bool _glassPillHidden = false;
  bool _glassPillFailed = false;

  void _dropGlassPill() {
    if (_glassPillSignature == null) return;
    _glassPillSignature = null;
    _glassPillHidden = false;
    unawaited(NativeTabBar.removePill());
  }

  /// True when the native pill row replaces the Flutter one.
  bool get _glassPillInUse => NativeTabBar.active.value && !NativeTabBar.sideways && !_glassPillFailed;

  Future<void> _syncGlassPill() async {
    if (!mounted || !_glassPillInUse) return;
    final hasRow = _tabController != null && !_isInSearchMode;
    if (!hasRow) {
      _dropGlassPill();
      return;
    }
    // It also gives its place to the selection bar while books are picked.
    final hidden = NativeTabBar.shownPage.value != 1 || _selectionMode;
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final labels = [
      l.libraryTabLibrary,
      l.libraryTabSeries,
      l.libraryTabAuthors,
      l.libraryTabNarrators,
      'Lists',
    ];
    final tint = cs.primary.toARGB32();
    final dark = cs.brightness == Brightness.dark;
    final signature = '${labels.join('|')};$_currentTab;$tint;$dark';
    if (signature != _glassPillSignature) {
      final first = _glassPillSignature == null;
      _glassPillSignature = signature;
      // A new row starts hidden so it can't flash over another page.
      if (first) {
        _glassPillHidden = true;
        unawaited(NativeTabBar.setPillHidden(true));
      }
      final shown = await NativeTabBar.showPill(
        labels: labels,
        selected: _currentTab,
        tintArgb: tint,
        dark: dark,
      );
      if (!mounted) return;
      if (!shown) {
        // Could not draw it: go back to the Flutter pill row.
        debugPrint('[NativeTabs] falling back to the Flutter pill row');
        _glassPillSignature = null;
        _glassPillHidden = false;
        setState(() => _glassPillFailed = true);
        return;
      }
    }
    if (hidden != _glassPillHidden) {
      _glassPillHidden = hidden;
      unawaited(NativeTabBar.setPillHidden(hidden));
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePill());
    _tabTransition = AnimationController(
      vsync: this,
      duration: _tabInDuration,
      value: 1.0,
    );
    _tabSlide = AnimationController(vsync: this, duration: _tabOutDuration);
    _tabAnimations = Listenable.merge([_tabTransition, _tabSlide]);
    _wasOffline = context.read<LibraryProvider>().isOffline;
    // Reveal driver is fed by NotificationListener at the screen level —
    // works across multiple per-tab scroll controllers in the IndexedStack
    // without needing to re-attach on every tab switch.
    // Load initial page once the library is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initTabController();
      _tryInitialLoad();
    });
    // Tell AppShell we're alive so its bottom-nav listener can attach now
    // rather than waiting on a postFrame retry that may never re-fire.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppShell.notifyScreenReady(1);
    });
    _loadRmabConfigured();
    _loadBookRequests();
    SocketService().addAuthorsChangedListener(_onAuthorsChanged);
    SocketService().addItemRemovedListener(_onItemRemoved);
    BookSearchIndex().addForgottenListener(_onSearchItemForgotten);
  }

  // 打开即自愈：详情层确认条目已被服务器删除后，搜索结果里的幻影同步移除，
  // 用户不用再搜一次才能看到它消失。
  void _onSearchItemForgotten(String itemId) {
    if (!mounted) return;
    setState(() {
      _searchBookResults.removeWhere(
        (r) => ((r['libraryItem'] as Map<String, dynamic>?)?['id']) == itemId,
      );
    });
  }

  // A book deleted on the server or added to a library out of Book Dock
  // leaves the grid right away, without reloading it.
  void _onItemRemoved(Map<String, dynamic> data) {
    final id = data['id'];
    if (!mounted || id is! String) return;
    final index = _items.indexWhere((i) => !i.containsKey('collapsedSeries') && i['id'] == id);
    if (index < 0) return;
    setState(() {
      _items.removeAt(index);
      if (_totalItems > 0) _totalItems--;
    });
  }

  // Live-refresh the authors tab when authors change on the server (edits,
  // quick-match, books moving around). Silent swap - no spinner flag - so an
  // open tab doesn't flash while it updates.
  Timer? _authorsRefreshDebounce;
  void _onAuthorsChanged() {
    if (!mounted || !_authorsLoaded) return;
    _authorsRefreshDebounce?.cancel();
    _authorsRefreshDebounce = Timer(const Duration(seconds: 2), () async {
      if (!mounted || !_authorsLoaded) return;
      final lib = context.read<LibraryProvider>();
      final api = context.read<AuthProvider>().apiService;
      if (api == null || lib.selectedLibraryId == null || lib.isOffline) return;
      // Re-fetch the pages already on screen and swap them in.
      final libId = lib.selectedLibraryId!;
      final pages = _authorsPage;
      final gen = _authorsGen;
      final fresh = <Map<String, dynamic>>[];
      int? total;
      for (var p = 0; p < pages; p++) {
        final result = await api.getLibraryAuthorsPage(
          libId,
          page: p,
          limit: _authorsPageSize,
          sort: _authorServerSort,
          desc: _authorSortAsc ? 0 : 1,
        );
        if (!mounted || gen != _authorsGen || result == null) return;
        fresh.addAll(_authorPageResults(result));
        total = (result['total'] as num?)?.toInt() ?? total;
      }
      setState(() {
        _authors = fresh;
        _sortAuthors();
        if (total != null) _totalAuthors = total;
      });
    });
  }

  // BookOrbit's own requests, offered in place of ReadMeABook when the
  // account can use them.
  bool _bookRequestsOn = false;

  Future<void> _loadBookRequests() async {
    final api = context.read<AuthProvider>().apiService;
    final on = api != null && (await api.bookRequestAccess()).canRequest;
    if (mounted && on != _bookRequestsOn) setState(() => _bookRequestsOn = on);
  }

  void _openBookRequests() {
    final q = _searchController.text.trim();
    BookRequestsScreen.open(context, query: q);
  }

  Future<void> _loadRmabConfigured() async {
    final base = await ScopedPrefs.getString(kRmabBaseUrlKey);
    final token = await ScopedPrefs.getString(kRmabApiTokenKey);
    if (!mounted) return;
    final next = (base ?? '').isNotEmpty && (token ?? '').isNotEmpty;
    debugPrint('[RMAB] library: _rmabConfigured=$next');
    if (next != _rmabConfigured) {
      setState(() => _rmabConfigured = next);
    }
  }

  void _initTabController() {
    final lib = context.read<LibraryProvider>();
    if (!lib.isPodcastLibrary) {
      // 5 = Library/Series/Authors/Narrators/Lists. The Lists pill is only
      // shown when lists exist; since the views are an IndexedStack (no swipe),
      // an unreachable 5th slot is harmless.
      _tabController = TabController(length: 5, vsync: this);
      _tabController!.addListener(_onTabChanged);
      // 首帧构建时 TabController 还没创建，浮动 tab 栏因此没有挂载，initState
      // 里的那次胶囊测量会落空。这里补一次重建让 tab 栏出现，之后它会在布局
      // 结束后自动补测胶囊位置。
      if (mounted) setState(() {});
    }
  }

  void _onTabChanged() {
    if (_tabController == null) return;
    final newTab = _tabController!.index;
    if (newTab == _currentTab) {
      _pendingTab = null;
      // A tap back to the tab still on screen cancels the in-flight fade-out.
      // Leaving the controller at 0 (or half-faded) would blank the library
      // content; forward() also cancels the pending reverse, so its completion
      // handler never commits a stale tab.
      _tabTransition.duration = _tabInDuration;
      // 透明度只会走完剩余的淡入距离，位移用同样的时长才同步。
      _slideTabTo(0, _tabInDuration * (1 - _tabTransition.value));
      _tabTransition.forward();
      return;
    }
    // A newer selection supersedes any in-flight one, so rapid taps resolve to
    // the last tab instead of being ignored.
    _pendingTab = newTab;
    // 出场阶段：旧内容朝切换方向的反侧滑出（切到右边则向左滑）。
    _tabDirection = newTab > _currentTab ? 1 : -1;
    if (PlayerSettings.einkMode || snappyTransitionsNotifier.value) {
      _commitPendingTab();
      return;
    }
    // Already fading out: the running completion handler commits the (possibly
    // updated) _pendingTab, so don't start a second fade. 位移从当前位置改道
    // 到新方向，不重新开始。
    if (_tabTransition.status == AnimationStatus.reverse) {
      _slideTabTo(-_tabDirection * _tabSlideDistance, _tabOutDuration);
      return;
    }
    _tabTransition.duration = _tabOutDuration;
    _slideTabTo(-_tabDirection * _tabSlideDistance, _tabOutDuration);
    _tabTransition.reverse().then(
      (_) {
        // Only commit when the fade-out actually finished; a newer forward()
        // (returning to the current tab) cancels this future and must not
        // swap the content underneath the fade-in.
        if (mounted && _tabTransition.isDismissed) _commitPendingTab();
      },
      onError: (Object _) {
        // Preempted by a newer forward()/reverse(); nothing to commit.
      },
    );
  }

  /// 在当前帧布局完成后补测一次胶囊。tab 栏可能在本帧才挂载（首帧、从搜索
  /// 返回、切换库类型），直接测量会拿不到上下文，所以统一放到 postFrame。
  void _scheduleMeasurePill() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePill());
  }

  void _measurePill() {
    final barCtx = _pillBarKey.currentContext;
    final tabCtx = _tabKeys[_currentTab].currentContext;
    if (barCtx == null || tabCtx == null) return;
    final barBox = barCtx.findRenderObject() as RenderBox;
    final tabBox = tabCtx.findRenderObject() as RenderBox;
    final pos = tabBox.localToGlobal(Offset.zero, ancestor: barBox);
    final size = tabBox.size;
    if ((_pillLeft - pos.dx).abs() > 0.5 || (_pillWidth - size.width).abs() > 0.5) {
      if (mounted) {
        setState(() {
          _pillLeft = pos.dx;
          _pillWidth = size.width;
        });
      }
    }
  }

  /// 当前内容相对中心点的水平位移（像素）。
  double get _tabDx {
    final t = Curves.easeInOutCubic.transform(_tabSlide.value);
    return _tabSlideFrom + (_tabSlideTo - _tabSlideFrom) * t;
  }

  /// 从当前位移平滑滑到 [target]。起点取实时值，所以打断在途动画也不会跳。
  void _slideTabTo(double target, Duration duration) {
    final current = _tabDx;
    if ((current - target).abs() < 0.5) {
      _snapTabSlide(target);
      return;
    }
    _tabSlideFrom = current;
    _tabSlideTo = target;
    _tabSlide
      ..duration = duration
      ..forward(from: 0);
  }

  /// 不做动画，直接把位移设到 [dx]。只在内容不可见或不需要动画时调用。
  void _snapTabSlide(double dx) {
    _tabSlide.stop();
    _tabSlideFrom = dx;
    _tabSlideTo = dx;
    _tabSlide.value = 1;
  }

  void _commitPendingTab() {
    final target = _pendingTab;
    if (!mounted || target == null) return;
    _pendingTab = null;
    // e-ink / 快速模式不做动画，其余模式入场从目标方向那一侧滑回中心。
    final animate = !(PlayerSettings.einkMode || snappyTransitionsNotifier.value);
    // 最终目标可能和最初点的不同（快速连点），入场方向以最终目标为准。
    _tabDirection = target > _currentTab ? 1 : -1;
    if (animate) {
      // 换页发生在透明度为 0 的时刻，先把新内容摆到目标侧，下一帧再滑进来。
      _snapTabSlide(_tabDirection * _tabSlideDistance);
    }
    setState(() => _currentTab = target);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePill());
    // Reset reveal so the SliverAppBar is fully visible after a tab switch.
    _revealDriver.resetToShown();
    PlayerSettings.setLibraryTab(target);
    // Lazy load data for the tab.
    if (target == 1 && _seriesItems.isEmpty && !_isLoadingSeriesPage) {
      _loadSeriesPage();
    } else if (target == 2 && !_authorsLoaded && !_isLoadingAuthors) {
      _loadAuthors();
    } else if (target == 3 && !_narratorsLoaded && !_isLoadingNarrators) {
      _loadNarrators();
    } else if (target == 4) {
      _loadLists();
    }
    if (!animate) {
      _snapTabSlide(0);
      _tabTransition.value = 1.0;
    } else {
      _tabTransition.duration = _tabInDuration;
      // 新 tab 的首帧构建/布局最重：先让它在 opacity 0 完成一帧，再开始淡入，
      // 避免动画第一帧卡顿（与 AppShell 底栏切换的处理一致）。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _currentTab != target || _pendingTab != null) return;
        if (_tabTransition.isDismissed) {
          _slideTabTo(0, _tabInDuration);
          _tabTransition.forward();
        }
      });
    }
  }

  /// 播客库“节目/单集”切换复用主 tab 的淡出/位移控制器：两种库不会同时
  /// 出现，因此不会和书籍 tab 的切换互相打断。
  void _switchPodcastView(int newView) {
    if (newView == _podcastView) return;
    _pendingPodcastView = newView;
    _tabDirection = newView > _podcastView ? 1 : -1;
    if (PlayerSettings.einkMode || snappyTransitionsNotifier.value) {
      _commitPendingPodcastView();
      return;
    }
    if (_tabTransition.status == AnimationStatus.reverse) {
      _slideTabTo(-_tabDirection * _tabSlideDistance, _tabOutDuration);
      return;
    }
    _tabTransition.duration = _tabOutDuration;
    _slideTabTo(-_tabDirection * _tabSlideDistance, _tabOutDuration);
    _tabTransition.reverse().then(
      (_) {
        if (mounted && _tabTransition.isDismissed) {
          _commitPendingPodcastView();
        }
      },
      onError: (Object _) {
        // Preempted by a newer switch; nothing to commit.
      },
    );
  }

  void _commitPendingPodcastView() {
    final target = _pendingPodcastView;
    if (!mounted || target == null) return;
    _pendingPodcastView = null;
    final animate = !(PlayerSettings.einkMode || snappyTransitionsNotifier.value);
    _tabDirection = target > _podcastView ? 1 : -1;
    if (animate) {
      // 新内容先摆到目标方向那一侧，下一帧再滑回中心并淡入。
      _snapTabSlide(_tabDirection * _tabSlideDistance);
    }
    setState(() => _podcastView = target);
    PlayerSettings.setPodcastView(target);
    _scheduleMeasurePodcastPill();
    _revealDriver.resetToShown();
    if (!animate) {
      _snapTabSlide(0);
      _tabTransition.value = 1.0;
    } else {
      _tabTransition.duration = _tabInDuration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _podcastView != target ||
            _pendingPodcastView != null) {
          return;
        }
        if (_tabTransition.isDismissed) {
          _slideTabTo(0, _tabInDuration);
          _tabTransition.forward();
        }
      });
    }
  }

  void _scheduleMeasurePodcastPill() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePodcastPill());
  }

  void _measurePodcastPill() {
    final barCtx = _podcastPillBarKey.currentContext;
    final tabCtx = _podcastTabKeys[_podcastView].currentContext;
    if (barCtx == null || tabCtx == null) return;
    final barBox = barCtx.findRenderObject() as RenderBox;
    final tabBox = tabCtx.findRenderObject() as RenderBox;
    final pos = tabBox.localToGlobal(Offset.zero, ancestor: barBox);
    final size = tabBox.size;
    if ((_podcastPillLeft - pos.dx).abs() > 0.5 ||
        (_podcastPillWidth - size.width).abs() > 0.5) {
      if (mounted) {
        setState(() {
          _podcastPillLeft = pos.dx;
          _podcastPillWidth = size.width;
        });
      }
    }
  }

  void _onLibraryProviderChanged() {
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    // Reload collections/playlists when the library OR account changes; keyed
    // on account scope + libraryId inside _loadLists, so this is a no-op when
    // nothing relevant changed.
    _loadLists();
    if (lib.selectedLibraryId != _lastLibraryId &&
        lib.selectedLibraryId != null) {
      _lastLibraryId = lib.selectedLibraryId;
      // The cache-restore refresh no longer applies to the old library's view.
      _cacheRefreshTimer?.cancel();
      _cacheRefreshTimer = null;
      _resetLoadRetry();
      _loadGeneration++;
      _loadBookRequests();
      // Cover shape and subtitles can differ per library.
      PlayerSettings.getRectangleCoversFor(lib.selectedLibraryId).then((v) {
        if (mounted && v != _rectangleCovers)
          setState(() => _rectangleCovers = v);
      });
      PlayerSettings.getShowSubtitlesFor(lib.selectedLibraryId).then((v) {
        if (mounted && v != _showSubtitles) setState(() => _showSubtitles = v);
      });
      PlayerSettings.getLibraryListViewFor(lib.selectedLibraryId).then((v) {
        if (mounted && v != _listView) setState(() => _listView = v);
      });

      // Rebuild tab controller if library type changed
      final needsTabs = !lib.isPodcastLibrary;
      final hasTabs = _tabController != null;
      if (needsTabs != hasTabs) {
        _tabController?.removeListener(_onTabChanged);
        _tabController?.dispose();
        if (needsTabs) {
          _tabController = TabController(length: 5, vsync: this);
          _tabController!.addListener(_onTabChanged);
        } else {
          _tabController = null;
        }
        _currentTab = 0;
      }

      setState(() {
        _podcastView = 0;
        _items.clear();
        _page = 0;
        _hasMore = true;
        _isLoadingPage = false;
        _availableGenres = [];
        _availableTags = [];
        _availableSeriesFilters = [];
        _availableAuthorFilters = [];
        _availableNarrators = [];
        _availableLanguages = [];
        _availablePublishers = [];
        _availablePublishedDecades = [];
        // Clear series and author data
        _seriesItems.clear();
        _seriesPage = 0;
        _hasMoreSeries = true;
        _isLoadingSeriesPage = false;
        _totalSeries = 0;
        _authors.clear();
        _authorsLoaded = false;
        _isLoadingAuthors = false;
        _authorsPage = 0;
        _hasMoreAuthors = true;
        _totalAuthors = 0;
        _authorsGen++;
        _narrators.clear();
        _narratorCounts = {};
        _narratorsLoaded = false;
        _isLoadingNarrators = false;
        _listsFailed = false;
        _allNarratorsCache = null;
        _allNarratorsCacheLibraryId = null;
        _searchNarratorResults = [];
        // New library, so any prior chip-driven override no longer
        // applies — let `_restoreSortFilter` set the new library's
        // saved filter freely.
        _filterOverriddenByUser = false;
      });
      _revealDriver.resetToShown();
      // Restore sort/filter for the new library type, then load
      _restoreSortFilter().then((_) {
        if (mounted) _loadPage();
      });
      _loadFilterData();
    }
  }

  void _tryInitialLoad() {
    final lib = context.read<LibraryProvider>();
    PlayerSettings.getHideEbookOnly().then((v) {
      if (mounted) setState(() => _hideEbookOnly = v);
    });
    PlayerSettings.getCollapseSeries().then((v) {
      if (mounted) setState(() => _collapseSeries = v);
    });
    PlayerSettings.getLibraryListView().then((v) {
      if (mounted && v != _listView) setState(() => _listView = v);
    });
    PlayerSettings.getRectangleCoversFor(lib.selectedLibraryId).then((v) {
      if (mounted) setState(() => _rectangleCovers = v);
    });
    PlayerSettings.getShowSubtitlesFor(lib.selectedLibraryId).then((v) {
      if (mounted) setState(() => _showSubtitles = v);
    });
    PlayerSettings.getLibraryListViewFor(lib.selectedLibraryId).then((v) {
      if (mounted) setState(() => _listView = v);
    });
    _restoreSortFilter().then((_) async {
      if (!mounted) return;
      _lastLibraryId = lib.selectedLibraryId;
      lib.addListener(_onLibraryProviderChanged);
      if (lib.selectedLibraryId != null) {
        // SWR: paint the Books grid and filter chips from the on-disk cache
        // first when the current view was cached recently; only load from the
        // network when there is nothing renderable.
        final restoredItems = await _restoreItemsCache();
        final restoredFilter = await _restoreFilterDataCache();
        final restoredLists = await _restoreListsCache();
        if (!mounted) return;
        if (!restoredItems) _loadPage();
        if (!restoredFilter) _loadFilterData();
        if (!restoredLists) _loadLists();
        // Anything came from the cache, it is (by definition) stale: schedule
        // a quiet network refresh that no longer depends on the socket or on
        // the user scrolling. Cold start, dead socket, idle screen — the grid
        // still converges.
        if (restoredItems || restoredFilter || restoredLists) {
          _schedulePostRestoreRefresh();
        }
      } else {
        lib.addListener(_onLibraryChanged);
      }
    });
    PlayerSettings.settingsChanged.addListener(_onSettingsChanged);
    SerialTrackingService.instance.addListener(_onSerialTrackingChanged);
  }

  // SWR paints stale data at cold start. A timer fires ~1.5s later and quietly
  // re-pulls grid, filter chips and lists from the network so the screen
  /// converges without waiting on the (possibly dead) socket or user scroll.
  /// Canceled on dispose or when the active library switches.
  void _schedulePostRestoreRefresh() {
    if (_cacheRefreshTimer != null) return;
    _cacheRefreshTimer = Timer(const Duration(milliseconds: 1500), () {
      _cacheRefreshTimer = null;
      if (!mounted) return;
      final lib = context.read<LibraryProvider>();
      final api = context.read<AuthProvider>().apiService;
      if (api == null || lib.isOffline || lib.selectedLibraryId == null) return;
      // The cached grid may have been persisted in a fully-scrolled state
      // (_hasMore == false), which would make _loadPageMerge early-return and
      // never revalidate. Reset pagination so the refresh re-fetches page 0
      // and merges in place (identity-preserving), converging to server truth
      // even when the socket is dead.
      _page = 0;
      _loadedCount = 0;
      _hasMore = true;
      _loadPageMerge();
      _loadFilterData();
      _refreshLists();
    });
  }

  void _sortFollowingItems(List<Map<String, dynamic>> items) {
    final serial = SerialTrackingService.instance;
    int updatedAtOf(Map<String, dynamic> item) {
      final id = item['id'] as String? ?? '';
      final live = serial.infoFor(id)?.updatedAt ?? 0;
      final mapTs = (item['updatedAt'] as num?)?.toInt() ?? 0;
      return live > mapTs ? live : mapTs;
    }
    items.sort((a, b) {
      final ia = serial.infoFor(a['id'] as String? ?? '');
      final ib = serial.infoFor(b['id'] as String? ?? '');
      final pa = ia != null && ia.hasPendingUpdate ? 0 : 1;
      final pb = ib != null && ib.hasPendingUpdate ? 0 : 1;
      if (pa != pb) return pa.compareTo(pb);
      final ca = ia?.changedAt ?? 0;
      final cb = ib?.changedAt ?? 0;
      if (pa == 0 && ca != cb) return cb.compareTo(ca);
      final ua = updatedAtOf(a);
      final ub = updatedAtOf(b);
      if (ua != ub) return ub.compareTo(ua);
      final ta = ((a['media'] as Map?)?['metadata'] as Map?)?['title'] as String? ?? '';
      final tb = ((b['media'] as Map?)?['metadata'] as Map?)?['title'] as String? ?? '';
      return ta.toLowerCase().compareTo(tb.toLowerCase());
    });
  }

  bool _isFollowingItem(Map<String, dynamic> item) =>
      SerialTrackingService.instance.isFollowed(item['id'] as String? ?? '');

  /// Load a fresh page and merge with existing items, preserving Map identity
  /// to avoid UI flicker. Only clears if the server returns an empty first page
  /// (which shouldn't happen unless the library is actually empty).
  Future<void> _loadPageMerge() async {
    if (_isLoadingPage || !_hasMore) return;
    setState(() {
      _isLoadingPage = true;
      _loadFailed = false;
    });
    final gen = ++_loadGeneration;

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (lib.selectedLibraryId == null) {
      setState(() => _isLoadingPage = false);
      return;
    }

    // Offline fallback: show downloaded items instead of hitting the API
    if (api == null || lib.isOffline) {
      _loadOfflinePage(lib);
      return;
    }

    String sort;
    int desc;
    switch (_sort) {
      case LibrarySort.recentlyAdded:
        sort = 'addedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.alphabetical:
        sort = 'media.metadata.title';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.authorName:
        sort = lib.isPodcastLibrary
            ? 'media.metadata.author'
            : 'media.metadata.authorNameLF';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.authorFirstLast:
        sort = 'media.metadata.authorName';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.publishedYear:
        sort = 'media.metadata.publishedYear';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.duration:
      case LibrarySort.totalDuration:
      case LibrarySort.seriesTotalDuration:
        sort = 'media.duration';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.fileSize:
        sort = 'size';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastUpdated:
      case LibrarySort.lastBookUpdated:
        sort = 'updatedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastBookAdded:
        sort = 'addedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.fileCreated:
        sort = 'birthtimeMs';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastModified:
        sort = 'mtimeMs';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.progress:
        sort = 'progress';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.dateStarted:
        sort = 'progress.createdAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.dateFinished:
        sort = 'progress.finishedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.episodeCount:
        sort = 'media.numTracks';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.sequence:
        sort = 'sequence';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.random:
        sort = 'addedAt';
        desc = 1;
        break;
    }

    final filter = buildLibraryFilterQuery(
      _filter,
      genre: _genreFilter,
      tag: _tagFilter,
      filterValue: _filterValue,
      missingMetadata: _missingMetadataFilter,
    );
    final filterDownloaded = _filter == LibraryFilter.downloaded;
    final filterSubscribed = _filter == LibraryFilter.subscribed;
    final filterFollowing = _filter == LibraryFilter.following && !lib.isPodcastLibrary;
    final useClientFilter = filterDownloaded || filterSubscribed || filterFollowing;
    final fetchAll = _sort == LibrarySort.random || useClientFilter;

    if (fetchAll) {
      // For fetchAll, we still need to replace since it's a full reload
      // But we'll merge at the page level to preserve identity where possible
      const fetchLimit = 500;
      int fetchPage = 0;
      int total = 0;
      final freshItems = <Map<String, dynamic>>[];
      while (mounted && gen == _loadGeneration) {
        final result = await api.getLibraryItems(
          lib.selectedLibraryId!,
          page: fetchPage,
          limit: fetchLimit,
          sort: sort,
          desc: desc,
          filter: filter,
          collapseSeries:
              _collapseSeries && !useClientFilter && !lib.isPodcastLibrary,
        );
        if (result == null) {
          debugPrint('[LibPage] fetch-all page=$fetchPage failed, showing '
              'what loaded so far');
        }
        if (result == null || !mounted || gen != _loadGeneration) break;
        final results = (result['results'] as List<dynamic>?) ?? [];
        total = (result['total'] as int?) ?? 0;
        for (final r in results) {
          if (r is Map<String, dynamic>) {
            final id = r['id'] as String?;
            final ts = r['updatedAt'] as num?;
            if (id != null && ts != null) {
              lib.registerUpdatedAt(id, ts.toInt(), item: r, notify: false);
            }
            lib.registerHasCoverFromItem(id, r, notify: false);
            if (filterDownloaded && !DownloadService().isDownloaded(id ?? ''))
              continue;
            if (filterSubscribed && !lib.isPodcastSubscribed(id ?? ''))
              continue;
            if (filterFollowing && !_isFollowingItem(r)) continue;
            if (_hideEbookOnly && PlayerSettings.isEbookOnly(r)) continue;
            freshItems.add(r);
          }
        }
        fetchPage++;
        if (fetchPage * fetchLimit >= total) break;
      }
      if (mounted && gen == _loadGeneration) {
        if (filterFollowing) {
          _sortFollowingItems(freshItems);
          _mergeItems(freshItems, freshItems.length);
          final kept = _items.where(_isFollowingItem).toList();
          _sortFollowingItems(kept);
          setState(() {
            _items
              ..clear()
              ..addAll(kept);
            _totalItems = kept.length;
            _hasMore = false;
            _isLoadingPage = false;
          });
          _writeItemsCache();
        } else {
          _mergeItems(freshItems, total);
          _writeItemsCache();
        }
      }
    } else {
      // Normal pagination: merge first page, append subsequent pages
      if (_page == 0) _loadedCount = 0;
      final limit =
          _loadedCount < 40 ? 20 : (_loadedCount < 80 ? 40 : _pageSize);
      final pageIndex = _loadedCount ~/ limit;
      debugPrint('[LibPage] request page=$pageIndex limit=$limit loaded=$_loadedCount');
      final result = await api.getLibraryItems(
        lib.selectedLibraryId!,
        page: pageIndex,
        limit: limit,
        sort: sort,
        desc: desc,
        filter: filter,
        collapseSeries: _collapseSeries && !lib.isPodcastLibrary,
      );

      if (result != null && mounted && gen == _loadGeneration) {
        final results = (result['results'] as List<dynamic>?) ?? [];
        final total = (result['total'] as int?) ?? 0;
        final freshItems = <Map<String, dynamic>>[];
        for (final r in results) {
          if (r is Map<String, dynamic>) {
            final id = r['id'] as String?;
            final ts = r['updatedAt'] as num?;
            if (id != null && ts != null)
              lib.registerUpdatedAt(id, ts.toInt(), item: r, notify: false);
            lib.registerHasCoverFromItem(id, r, notify: false);
            if (_hideEbookOnly && PlayerSettings.isEbookOnly(r)) continue;
            freshItems.add(r);
          }
        }
        if (pageIndex == 0) {
          _mergeItems(freshItems, total);
        } else {
          // Append subsequent pages. A repeated offset (see _loadPage) can
          // deliver items we already own; dedupe by id so the cache never
          // accumulates duplicates across cold starts.
          final existingIds = _items
              .map<String?>((e) => e['id'] as String?)
              .whereType<String>()
              .toSet();
          final unique = <Map<String, dynamic>>[];
          for (final r in freshItems) {
            final id = r['id'] as String?;
            if (id == null || existingIds.add(id)) unique.add(r);
          }
          setState(() {
            _items.addAll(unique);
            _loadedCount += results.length;
            _page++;
            _hasMore = results.length >= limit && unique.isNotEmpty;
            _isLoadingPage = false;
          });
          _writeItemsCache();
        }
      } else if (mounted && gen == _loadGeneration) {
        setState(() {
          _loadFailed = true;
          _isLoadingPage = false;
        });
      }
    }
  }

  /// Merge fresh items into _items, preserving existing Map identity.
  /// This prevents UI flicker by keeping the same Map objects for unchanged items.
  void _mergeItems(List<Map<String, dynamic>> freshItems, int total) {
    // Build lookup of existing items by ID
    final existingById = <String, Map<String, dynamic>>{};
    for (final item in _items) {
      final id = item['id'] as String?;
      if (id != null) existingById[id] = item;
    }

    final merged = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    for (final fresh in freshItems) {
      final id = fresh['id'] as String?;
      if (id == null) continue;
      seenIds.add(id);

      if (existingById.containsKey(id)) {
        // Update existing map in place to preserve identity
        final existing = existingById[id]!;
        existing.addAll(fresh);
        merged.add(existing);
      } else {
        // New item
        merged.add(fresh);
      }
    }

    // Keep items that existed locally but not in fresh (e.g., local-only items)
    for (final existing in _items) {
      final id = existing['id'] as String?;
      if (id != null && !seenIds.contains(id)) {
        seenIds.add(id);
        merged.add(existing);
      }
    }

    setState(() {
      _resetSelectionState();
      _items
        ..clear()
        ..addAll(merged);
      _totalItems = total;
      _page = 1; // First page merged
      _loadedCount = merged.length;
      _hasMore = freshItems.isNotEmpty; // If we got items, there might be more
      _isLoadingPage = false;
    });
    _writeItemsCache();
  }

  Future<void> _restoreSortFilter() async {
    final results = await Future.wait([
      PlayerSettings.getLibrarySort(),
      PlayerSettings.getLibrarySortAsc(),
      PlayerSettings.getLibraryFilter(),
      PlayerSettings.getLibraryGenreFilter(),
      PlayerSettings.getSeriesSort(),
      PlayerSettings.getSeriesSortAsc(),
      PlayerSettings.getAuthorSort(),
      PlayerSettings.getAuthorSortAsc(),
      PlayerSettings.getPodcastSort(),
      PlayerSettings.getPodcastSortAsc(),
      PlayerSettings.getLibraryTab(),
      PlayerSettings.getNarratorSort(),
      PlayerSettings.getNarratorSortAsc(),
      PlayerSettings.getLibraryTagFilter(),
      PlayerSettings.getLibrarySeriesFilter(),
      PlayerSettings.getListsSort(),
      PlayerSettings.getListsSortAsc(),
      PlayerSettings.getLibraryMissingMetadataFilter(),
      PlayerSettings.getLibraryFilterValue(),
      PlayerSettings.getLibraryFilterValueLabel(),
      PlayerSettings.getPodcastFilter(),
      PlayerSettings.getPodcastGenreFilter(),
      PlayerSettings.getPodcastTagFilter(),
      PlayerSettings.getPodcastFilterValue(),
      PlayerSettings.getPodcastFilterValueLabel(),
      PlayerSettings.getPodcastView(),
    ]);
    if (!mounted) return;
    final sortName = results[0] as String;
    final sortAsc = results[1] as bool;
    final filterName = results[2] as String;
    final genreFilter = results[3] as String;
    final seriesSortName = results[4] as String;
    final seriesSortAsc = results[5] as bool;
    final authorSortName = results[6] as String;
    final authorSortAsc = results[7] as bool;
    final podcastSortName = results[8] as String;
    final podcastSortAsc = results[9] as bool;
    final savedTab = results[10] as int;
    final narratorSortName = results[11] as String;
    final narratorSortAsc = results[12] as bool;
    final tagFilter = results[13] as String;
    final seriesFilterName = results[14] as String;
    final listsSortName = results[15] as String;
    final listsSortAsc = results[16] as bool;
    final missingMetadataFilterName = results[17] as String;
    final libraryFilterValue = results[18] as String;
    final libraryFilterValueLabel = results[19] as String;
    final podcastFilterName = results[20] as String;
    final podcastGenreFilter = results[21] as String;
    final podcastTagFilter = results[22] as String;
    final podcastFilterValue = results[23] as String;
    final podcastFilterValueLabel = results[24] as String;
    final lib = context.read<LibraryProvider>();
    final isPodcast = lib.isPodcastLibrary;
    if (!mounted) return;
    setState(() {
      // Book library sort/filter
      _sort = librarySortForServer(LibrarySort.values.firstWhere(
        (s) => s.name == sortName,
        orElse: () => LibrarySort.recentlyAdded,
      ));
      _sortAsc = sortAsc;
      if (_sort == LibrarySort.random) _randomSeed = Random().nextInt(100000);
      // Don't restore filter from prefs if the user (typically via a
      // chip tap from an open detail sheet) already set one during this
      // session — that race would otherwise undo their selection on cold
      // start when the library widget is mounting for the first time.
      if (!_filterOverriddenByUser) {
        final restoredFilterName = isPodcast ? podcastFilterName : filterName;
        _filter = LibraryFilter.values.firstWhere(
          (f) => f.name == restoredFilterName,
          orElse: () => LibraryFilter.none,
        );
        if (!libraryFilterSupportsMediaType(
              _filter,
              isPodcast: isPodcast,
            ) ||
            !libraryFilterSupportedOnServer(_filter)) {
          _filter = LibraryFilter.none;
        }
        final restoredGenre = isPodcast ? podcastGenreFilter : genreFilter;
        final restoredTag = isPodcast ? podcastTagFilter : tagFilter;
        final restoredValue = isPodcast
            ? podcastFilterValue
            : libraryFilterValue;
        final restoredValueLabel = isPodcast
            ? podcastFilterValueLabel
            : libraryFilterValueLabel;
        _genreFilter = _filter == LibraryFilter.genre && restoredGenre.isNotEmpty
            ? restoredGenre
            : null;
        _tagFilter = _filter == LibraryFilter.tag && restoredTag.isNotEmpty
            ? restoredTag
            : null;
        _filterValue = libraryFilterRequiresValue(_filter) &&
                restoredValue.isNotEmpty
            ? restoredValue
            : null;
        _filterValueLabel = _filterValue == null
            ? null
            : (restoredValueLabel.isNotEmpty
                  ? restoredValueLabel
                  : _filterValue);
        _missingMetadataFilter = isPodcast
            ? null
            : MissingMetadataField.values
                  .where((field) => field.name == missingMetadataFilterName)
                  .firstOrNull;
        if (_missingMetadataFilter != null &&
            !missingMetadataSupportedOnServer(_missingMetadataFilter!)) {
          _missingMetadataFilter = null;
        }
        if (_filter == LibraryFilter.missingMetadata &&
            _missingMetadataFilter == null) {
          _filter = LibraryFilter.none;
        }
        if (libraryFilterRequiresValue(_filter) && _filterValue == null) {
          _filter = LibraryFilter.none;
        }
        if (!isPodcast &&
            _sort == LibrarySort.sequence &&
            !(_filter == LibraryFilter.series &&
                _filterValue != null &&
                _filterValue != 'no-series')) {
          _sort = LibrarySort.alphabetical;
          _sortAsc = true;
        }
      }
      _seriesSort = LibrarySort.values.firstWhere(
        (s) => s.name == seriesSortName,
        orElse: () => LibrarySort.alphabetical,
      );
      _seriesSortAsc = seriesSortAsc;
      _seriesFilter = SeriesFilter.values.firstWhere(
        (f) => f.name == seriesFilterName,
        orElse: () => SeriesFilter.none,
      );
      _authorSort = LibrarySort.values.firstWhere(
        (s) => s.name == authorSortName,
        orElse: () => LibrarySort.alphabetical,
      );
      _authorSortAsc = authorSortAsc;
      _narratorSort = LibrarySort.values.firstWhere(
        (s) => s.name == narratorSortName,
        orElse: () => LibrarySort.alphabetical,
      );
      _narratorSortAsc = narratorSortAsc;
      _listsSort = LibrarySort.values.firstWhere(
        (s) => s.name == listsSortName,
        orElse: () => LibrarySort.alphabetical,
      );
      _listsSortAsc = listsSortAsc;
      // Podcast sort
      _podcastSort = LibrarySort.values.firstWhere(
        (s) => s.name == podcastSortName,
        orElse: () => LibrarySort.recentlyAdded,
      );
      _podcastSortAsc = podcastSortAsc;
      // Apply podcast settings if currently on a podcast library
      if (isPodcast) {
        _sort = _podcastSort;
        _sortAsc = _podcastSortAsc;
      }
      // Restore last active tab (only for book libraries with tabs).
      const maxRestorableTab = 4;
      if (!isPodcast && savedTab > 0 && savedTab <= maxRestorableTab) {
        _currentTab = savedTab;
        _tabController?.animateTo(savedTab);
      }
      // Podcast libraries: restore the Shows/Episodes pill the same way
      // book libraries restore their tab.
      if (isPodcast) {
        _podcastView = (results.last as int) == 1 ? 1 : 0;
      }
    });
    // Lazy load data for the restored tab
    if (!isPodcast &&
        savedTab == 1 &&
        _seriesItems.isEmpty &&
        !_isLoadingSeriesPage) {
      _loadSeriesPage();
    } else if (!isPodcast &&
        savedTab == 2 &&
        !_authorsLoaded &&
        !_isLoadingAuthors) {
      _loadAuthors();
    } else if (!isPodcast &&
        savedTab == 3 &&
        !_narratorsLoaded &&
        !_isLoadingNarrators) {
      _loadNarrators();
    }
  }

  void _onSettingsChanged() {
    Future.wait([
      PlayerSettings.getHideEbookOnly(),
      PlayerSettings.getCollapseSeries(),
      PlayerSettings.getRectangleCoversFor(
        context.read<LibraryProvider>().selectedLibraryId,
      ),
      PlayerSettings.getShowSubtitlesFor(
        context.read<LibraryProvider>().selectedLibraryId,
      ),
      PlayerSettings.getLibraryListViewFor(
        context.read<LibraryProvider>().selectedLibraryId,
      ),
    ]).then((values) {
      final newHideEbook = values[0];
      final newCollapse = values[1];
      final newRectCovers = values[2];
      final newShowSubtitles = values[3];
      final newListView = values[4];
      if (!mounted) return;
      final coversChanged = newRectCovers != _rectangleCovers;
      if (coversChanged) {
        setState(() => _rectangleCovers = newRectCovers);
      }
      if (newShowSubtitles != _showSubtitles) {
        setState(() => _showSubtitles = newShowSubtitles);
      }
      if (newListView != _listView) {
        setState(() => _listView = newListView);
      }
      if (newHideEbook != _hideEbookOnly || newCollapse != _collapseSeries) {
        _loadGeneration++;
        setState(() {
          _hideEbookOnly = newHideEbook;
          _collapseSeries = newCollapse;
          _items.clear();
          _page = 0;
          _hasMore = true;
          _isLoadingPage = false;
        });
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
        _loadPage();
      }
    });
  }

  void _onSerialTrackingChanged() {
    if (!mounted || _currentTab != 0 || _filter != LibraryFilter.following) {
      return;
    }
    final kept = _items.where(_isFollowingItem).toList();
    _sortFollowingItems(kept);
    setState(() {
      _items
        ..clear()
        ..addAll(kept);
      _totalItems = kept.length;
    });
  }

  void _onLibraryChanged() {
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    if (lib.selectedLibraryId != null && _items.isEmpty && !_isLoadingPage) {
      lib.removeListener(_onLibraryChanged);
      // Same SWR path the cold-start restore uses: paint the cached grid
      // first, only hit the network when there is nothing renderable. If the
      // library id only arrives after login, a bare _loadPage() would spin
      // on the spinner while the cache sits on disk.
      _restoreItemsCache().then((restored) {
        if (!mounted) return;
        if (!restored) {
          _loadPage();
        } else {
          _schedulePostRestoreRefresh();
        }
        _loadFilterData();
      });
    }
  }

  Future<void> _loadFilterData() async {
    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null || lib.selectedLibraryId == null) return;
    final filterData = await api.getLibraryFilterData(lib.selectedLibraryId!);
    if (filterData != null && mounted) {
      final genres = filterData['genres'] as List<dynamic>? ?? [];
      final tags = filterData['tags'] as List<dynamic>? ?? [];
      final series = filterData['series'] as List<dynamic>? ?? [];
      final authors = filterData['authors'] as List<dynamic>? ?? [];
      final narrators = filterData['narrators'] as List<dynamic>? ?? [];
      final languages = filterData['languages'] as List<dynamic>? ?? [];
      final publishers = filterData['publishers'] as List<dynamic>? ?? [];
      final publishedDecades =
          filterData['publishedDecades'] as List<dynamic>? ?? [];
      String unwrap(dynamic v) =>
          v is Map ? (v['name'] as String? ?? '') : v.toString();
      setState(() {
        _availableGenres =
            genres.map(unwrap).where((g) => g.isNotEmpty).toList()
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        _availableTags = tags.map(unwrap).where((t) => t.isNotEmpty).toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        _availableSeriesFilters = series
            .whereType<Map>()
            .map(
              (value) => {
                'id': value['id']?.toString() ?? '',
                'name': value['name']?.toString() ?? '',
              },
            )
            .where(
              (value) =>
                  value['id']!.isNotEmpty && value['name']!.isNotEmpty,
            )
            .toList()
          ..sort(
            (a, b) => a['name']!.toLowerCase().compareTo(
              b['name']!.toLowerCase(),
            ),
          );
        _availableAuthorFilters = authors
            .whereType<Map>()
            .map(
              (value) => {
                'id': value['id']?.toString() ?? '',
                'name': value['name']?.toString() ?? '',
              },
            )
            .where(
              (value) =>
                  value['id']!.isNotEmpty && value['name']!.isNotEmpty,
            )
            .toList()
          ..sort(
            (a, b) => a['name']!.toLowerCase().compareTo(
              b['name']!.toLowerCase(),
            ),
          );
        _availableNarrators = narrators
            .map(unwrap)
            .where((value) => value.isNotEmpty)
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        _availableLanguages = languages
            .map(unwrap)
            .where((value) => value.isNotEmpty)
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        _availablePublishers = publishers
            .map(unwrap)
            .where((value) => value.isNotEmpty)
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        _availablePublishedDecades = publishedDecades
            .map(unwrap)
            .where((value) => value.isNotEmpty)
            .toList()
          ..sort();
      });
      unawaited(_writeFilterDataCache());
    }
  }

  @override
  void dispose() {
    SocketService().removeAuthorsChangedListener(_onAuthorsChanged);
    SocketService().removeItemRemovedListener(_onItemRemoved);
    BookSearchIndex().removeForgottenListener(_onSearchItemForgotten);
    _cacheRefreshTimer?.cancel();
    _loadRetryTimer?.cancel();
    _authorsRefreshDebounce?.cancel();
    _debounce?.cancel();
    _searchController.dispose();
    _focusNode.dispose();
    _revealDriver.dispose();
    _scrollController.dispose();
    _seriesScrollController.dispose();
    _authorsScrollController.dispose();
    _narratorsScrollController.dispose();
    _listsScrollController.dispose();
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    _tabTransition.dispose();
    _tabSlide.dispose();
    PlayerSettings.settingsChanged.removeListener(_onSettingsChanged);
    SerialTrackingService.instance.removeListener(_onSerialTrackingChanged);
    try {
      final lib = context.read<LibraryProvider>();
      lib.removeListener(_onLibraryChanged);
      lib.removeListener(_onLibraryProviderChanged);
    } catch (_) {}
    super.dispose();
  }

  // Pagination is now triggered by the NotificationListener inside each tab
  // widget, which calls back into _loadPage / _loadSeriesPage when the user
  // approaches the bottom of the visible scroll view.

  // ══════════════════════════════════════════════════════════════
  // LIBRARY TAB - Load a page of items
  // ══════════════════════════════════════════════════════════════

  // ── On-disk Books-tab cache (per-account, stale-while-revalidate) ──

  /// How old a library cache entry may be before we fall back to a fresh
  /// network load instead of restoring it.
  ///
  /// Long enough that a normal cold start almost always paints the cached
  /// grid/chips/lists instantly (no spinner), relying on the ~1.5s post-restore
  /// refresh ([_schedulePostRestoreRefresh] → [_loadPageMerge]) to quietly
  /// converge to server truth. The merge preserves Map identity so the stale →
  /// fresh swap never flickers.
  static const _libraryCacheTtl = Duration(days: 7);

  DateTime? _lastItemsCacheWriteAt;

  String _itemsCacheKey() {
    final lib = context.read<LibraryProvider>();
    final filter = buildLibraryFilterQuery(
      _filter,
      genre: _genreFilter,
      tag: _tagFilter,
      filterValue: _filterValue,
      missingMetadata: _missingMetadataFilter,
    );
    final libId = lib.selectedLibraryId ?? '';
    return 'library_items|$libId|${_sort.name}|$_sortAsc|$filter'
        '|$_collapseSeries|$_hideEbookOnly|${lib.isPodcastLibrary}';
  }

  /// Restore the Books tab from the on-disk cache for the current view.
  /// Returns true when `_items` was populated (so the caller skips the eager
  /// network load this turn).
  Future<bool> _restoreItemsCache() async {
    // Random sort's seed is (re)generated every session (see _restoreSortFilter),
    // so a cached ordering is meaningless — always fetch a fresh shuffle.
    if (_sort == LibrarySort.random) return false;
    if (_isLoadingPage || _items.isNotEmpty) return false;
    final cached = await JsonFileCache.readMap(
      _itemsCacheKey(),
      maxAge: _libraryCacheTtl,
    );
    if (cached == null || !mounted) return false;
    final items = cached['items'] as List<dynamic>?;
    if (items == null || items.isEmpty) return false;
    // Re-register what the previous session merged, so cover URLs keep the
    // same &ts= revision as the disk-cache keys that were persisted under it.
    // Without this, cold starts render bare (no-ts) URLs, every tile keys
    // differently than what's on disk, and the grid refetches the full cover
    // download before the ~1.5s post-restore refresh "fixes" the URLs.
    final lib = context.read<LibraryProvider>();
    for (final r in items.whereType<Map<String, dynamic>>()) {
      final id = r['id'] as String?;
      final ts = r['updatedAt'] as num?;
      if (id != null && ts != null) {
        lib.registerUpdatedAt(id, ts.toInt(), item: r, notify: false);
      }
      lib.registerHasCoverFromItem(id, r, notify: false);
    }
    setState(() {
      // Dedupe by id while restoring — earlier buggy sessions persisted grids
      // that had grown duplicate copies of the last book on every cold start.
      final seen = <String>{};
      _items.clear();
      for (final r in items.whereType<Map<String, dynamic>>()) {
        final id = r['id'] as String?;
        if (id == null || seen.add(id)) _items.add(r);
      }
      _loadedCount = (cached['loadedCount'] as num?)?.toInt() ?? _items.length;
      _page = (cached['page'] as num?)?.toInt() ?? 0;
      _hasMore = (cached['hasMore'] as bool?) ?? false;
      _totalItems = (cached['total'] as num?)?.toInt() ?? _items.length;
    });
    return true;
  }

  /// Persist the current Books-tab items set (throttled, since scrolling loads
  /// rewrite it every page).
  void _writeItemsCache() {
    final now = DateTime.now();
    if (_lastItemsCacheWriteAt != null &&
        now.difference(_lastItemsCacheWriteAt!) < const Duration(seconds: 30)) {
      return;
    }
    _lastItemsCacheWriteAt = now;
    final key = _itemsCacheKey();
    unawaited(
      JsonFileCache.write(key, {
        'items': _items,
        'loadedCount': _loadedCount,
        'page': _page,
        'hasMore': _hasMore,
        'total': _totalItems,
      }),
    );
  }

  /// Restore the filter-chip data (genres/tags/authors/...) from disk so the
  /// filter sheet paints instantly. Returns true when restored.
  Future<bool> _restoreFilterDataCache() async {
    final libId = context.read<LibraryProvider>().selectedLibraryId;
    if (libId == null) return false;
    final cached = await JsonFileCache.readMap(
      'library_filter_data|$libId',
      maxAge: _libraryCacheTtl,
    );
    if (cached == null || !mounted) return false;
    setState(() {
      _availableGenres = (cached['genres'] as List<dynamic>? ?? const [])
          .whereType<String>().toList();
      _availableTags = (cached['tags'] as List<dynamic>? ?? const [])
          .whereType<String>().toList();
      _availableSeriesFilters = _mapOfNameId(cached['series']);
      _availableAuthorFilters = _mapOfNameId(cached['authors']);
      _availableNarrators = (cached['narrators'] as List<dynamic>? ?? const [])
          .whereType<String>().toList();
      _availableLanguages = (cached['languages'] as List<dynamic>? ?? const [])
          .whereType<String>().toList();
      _availablePublishers = (cached['publishers'] as List<dynamic>? ?? const [])
          .whereType<String>().toList();
      _availablePublishedDecades =
          (cached['publishedDecades'] as List<dynamic>? ?? const [])
              .whereType<String>().toList();
    });
    return true;
  }

  static List<Map<String, String>> _mapOfNameId(dynamic raw) {
    final list = (raw as List<dynamic>? ?? const []);
    return list
        .whereType<Map>()
        .map(
          (v) => {
            'id': v['id']?.toString() ?? '',
            'name': v['name']?.toString() ?? '',
          },
        )
        .where((v) => v['id']!.isNotEmpty && v['name']!.isNotEmpty)
        .toList();
  }

  Future<void> _writeFilterDataCache() {
    final libId = context.read<LibraryProvider>().selectedLibraryId;
    if (libId == null) return Future.value();
    return JsonFileCache.write('library_filter_data|$libId', {
      'genres': _availableGenres,
      'tags': _availableTags,
      'series': _availableSeriesFilters,
      'authors': _availableAuthorFilters,
      'narrators': _availableNarrators,
      'languages': _availableLanguages,
      'publishers': _availablePublishers,
      'publishedDecades': _availablePublishedDecades,
    });
  }

  Future<void> _loadPage() async {
    if (_isLoadingPage || !_hasMore) return;
    _loadRetryTimer?.cancel();
    setState(() {
      _isLoadingPage = true;
      _loadFailed = false;
    });
    final gen = ++_loadGeneration;

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (lib.selectedLibraryId == null) {
      setState(() => _isLoadingPage = false);
      return;
    }

    // Offline fallback: show downloaded items instead of hitting the API
    if (api == null || lib.isOffline) {
      _loadOfflinePage(lib);
      return;
    }

    String sort;
    int desc;
    switch (_sort) {
      case LibrarySort.recentlyAdded:
        sort = 'addedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.alphabetical:
        sort = 'media.metadata.title';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.authorName:
        sort = lib.isPodcastLibrary
            ? 'media.metadata.author'
            : 'media.metadata.authorNameLF';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.authorFirstLast:
        sort = 'media.metadata.authorName';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.publishedYear:
        sort = 'media.metadata.publishedYear';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.duration:
      case LibrarySort.totalDuration:
      case LibrarySort.seriesTotalDuration:
        sort = 'media.duration';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastBookAdded:
        sort = 'addedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.fileSize:
        sort = 'size';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastUpdated:
      case LibrarySort.lastBookUpdated:
        sort = 'updatedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.fileCreated:
        sort = 'birthtimeMs';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.lastModified:
        sort = 'mtimeMs';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.progress:
        sort = 'progress';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.dateStarted:
        sort = 'progress.createdAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.dateFinished:
        sort = 'progress.finishedAt';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.episodeCount:
        sort = 'media.numTracks';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.sequence:
        sort = 'sequence';
        desc = _sortAsc ? 0 : 1;
        break;
      case LibrarySort.random:
        sort = 'addedAt';
        desc = 1;
        break;
    }

    final filter = buildLibraryFilterQuery(
      _filter,
      genre: _genreFilter,
      tag: _tagFilter,
      filterValue: _filterValue,
      missingMetadata: _missingMetadataFilter,
    );
    // Downloaded filter is client-side — handled after loading

    final filterDownloaded = _filter == LibraryFilter.downloaded;
    final filterSubscribed = _filter == LibraryFilter.subscribed;
    final filterFollowing = _filter == LibraryFilter.following && !lib.isPodcastLibrary;
    final useClientFilter = filterDownloaded || filterSubscribed || filterFollowing;
    final fetchAll = _sort == LibrarySort.random || useClientFilter;

    if (fetchAll) {
      // Paginate through ALL items for client-side filters / random sort
      const fetchLimit = 500;
      int fetchPage = 0;
      int total = 0;
      while (mounted && gen == _loadGeneration && !lib.isOffline) {
        final result = await api.getLibraryItems(
          lib.selectedLibraryId!,
          page: fetchPage,
          limit: fetchLimit,
          sort: sort,
          desc: desc,
          filter: filter,
          collapseSeries:
              _collapseSeries && !useClientFilter && !lib.isPodcastLibrary,
        );
        if (result == null) {
          debugPrint('[LibPage] fetch-all page=$fetchPage failed, showing '
              'what loaded so far');
        }
        if (result == null || !mounted || gen != _loadGeneration) break;
        final results = (result['results'] as List<dynamic>?) ?? [];
        total = (result['total'] as int?) ?? 0;
        for (final r in results) {
          if (r is Map<String, dynamic>) {
            final id = r['id'] as String?;
            final ts = r['updatedAt'] as num?;
            if (id != null && ts != null) {
              lib.registerUpdatedAt(id, ts.toInt(), item: r, notify: false);
            }
            lib.registerHasCoverFromItem(id, r, notify: false);
            if (filterDownloaded && !DownloadService().isDownloaded(id ?? ''))
              continue;
            if (filterSubscribed && !lib.isPodcastSubscribed(id ?? ''))
              continue;
            if (filterFollowing && !_isFollowingItem(r)) continue;
            if (_hideEbookOnly && PlayerSettings.isEbookOnly(r)) continue;
            _items.add(r);
          }
        }
        fetchPage++;
        if (fetchPage * fetchLimit >= total) break;
      }
      if (mounted && gen == _loadGeneration) {
        setState(() {
          if (filterFollowing) {
            _items.removeWhere((item) => !_isFollowingItem(item));
            _sortFollowingItems(_items);
            _totalItems = _items.length;
          } else {
            _totalItems = useClientFilter ? _items.length : total;
          }
          if (_sort == LibrarySort.random && !filterFollowing) {
            _items.shuffle(Random(_randomSeed));
          }
          _hasMore = false;
          _isLoadingPage = false;
        });
        _writeItemsCache();
      }
    } else {
      if (_page == 0) _loadedCount = 0;
      // Each size divides the count loaded so far (20, 40, 80, 160, ...),
      // which is what a page*limit offset needs.
      final limit =
          _loadedCount < 40 ? 20 : (_loadedCount < 80 ? 40 : _pageSize);
      final pageIndex = _loadedCount ~/ limit;
      debugPrint('[LibPage] request page=$pageIndex limit=$limit loaded=$_loadedCount');
      final sw = Stopwatch()..start();
      final result = await api.getLibraryItems(
        lib.selectedLibraryId!,
        page: pageIndex,
        limit: limit,
        sort: sort,
        desc: desc,
        filter: filter,
        collapseSeries: _collapseSeries && !lib.isPodcastLibrary,
      );

      if (result != null && mounted && gen == _loadGeneration) {
        final results = (result['results'] as List<dynamic>?) ?? [];
        final total = (result['total'] as int?) ?? 0;
        final existingIds = _items
            .map<String?>((e) => e['id'] as String?)
            .whereType<String>()
            .toSet();
        setState(() {
          _totalItems = total;
          var added = 0;
          for (final r in results) {
            if (r is Map<String, dynamic>) {
              final id = r['id'] as String?;
              final ts = r['updatedAt'] as num?;
              if (id != null && ts != null)
                lib.registerUpdatedAt(id, ts.toInt(), item: r, notify: false);
lib.registerHasCoverFromItem(id, r, notify: false);
              if (_hideEbookOnly && PlayerSettings.isEbookOnly(r)) continue;
              // A retried/aligned offset (pageIndex = loadedCount ~/ limit
              // floors when loadedCount isn't a multiple of limit) can hand
              // back items we already own. Dedupe by id so the cold-start
              // cache can't grow duplicates every launch.
              if (id == null || existingIds.add(id)) {
                _items.add(r);
                added++;
              }
            }
          }
          _loadedCount += results.length;
          _page++;
          // Compare raw server results to page size, not filtered _items to total.
          // Client-side filters (e.g. hide-ebook-only) reduce _items below total,
          // which would leave _hasMore permanently true and the loader spinning.
          _hasMore = results.length >= limit && added > 0;
          // Alpha: memory next to the page count, for the dense-grid OOM
          // kills (no [CRASH] line, log just stops). rss is the whole
          // process; imgCache is Flutter's decoded-cover cache (count/MB, and
          // how many are still on screen). Strip once the grid is proven.
          final imgCache = PaintingBinding.instance.imageCache;
          final rssMb = kIsWeb ? -1 : ProcessInfo.currentRss ~/ 1048576;
          debugPrint(
            '[LibPage] page=$pageIndex ms=${sw.elapsedMilliseconds} results=${results.length} pageSize=$limit loaded=$_loadedCount filtered=${_items.length} total=$total hideEbook=$_hideEbookOnly hasMore=$_hasMore '
            'rss=${rssMb}MB imgCache=${imgCache.currentSize}/${imgCache.currentSizeBytes ~/ 1048576}MB live=${imgCache.liveImageCount} cols=${responsiveGridCount(context)}',
          );
          _isLoadingPage = false;
        });
        _writeItemsCache();
        _resetLoadRetry();
      } else if (mounted && gen == _loadGeneration) {
        // Timed out or errored. Show a retry in the loader slot instead of a
        // spinner, and stop the fill loop refetching on every rebuild - on a
        // struggling server that was one more request every 15s, forever.
        debugPrint('[LibPage] page=$pageIndex limit=$limit failed after '
            '${sw.elapsedMilliseconds}ms, scheduling retry');
        setState(() {
          _isLoadingPage = false;
          _loadFailed = true;
        });
        _scheduleLoadRetry();
      }
    }
  }

  /// Arrange one bounded, backed-off retry of the failed grid page so a slow
  /// network recovers on its own. Skipped while offline (the offline view owns
  /// the screen then) and once the attempt budget is spent, which leaves the
  /// manual retry button as the final fallback.
  void _scheduleLoadRetry() {
    if (_loadRetryAttempt >= _maxLoadRetryAttempts) return;
    final lib = context.read<LibraryProvider>();
    if (lib.isOffline || lib.selectedLibraryId == null) return;
    final delay = _loadRetryDelays[_loadRetryAttempt];
    _loadRetryAttempt++;
    debugPrint('[LibPage] auto-retry $_loadRetryAttempt/$_maxLoadRetryAttempts '
        'in ${delay.inSeconds}s');
    _loadRetryTimer?.cancel();
    _loadRetryTimer = Timer(delay, () {
      if (!mounted) return;
      _loadPage();
    });
  }

  /// Clear the auto-retry budget - call whenever a load succeeds or a fresh
  /// view is set up, so a new context gets its own retries.
  void _resetLoadRetry() {
    _loadRetryTimer?.cancel();
    _loadRetryTimer = null;
    _loadRetryAttempt = 0;
  }

  /// Offline fallback: populate the grid from downloaded items.
  void _loadOfflinePage(LibraryProvider lib) {
    final l = AppLocalizations.of(context)!;
    final isPodcast = lib.isPodcastLibrary;
    final selectedId = lib.selectedLibraryId;
    final downloads = DownloadService().downloadedItems.where((dl) {
      final libraryId = dl.libraryId;
      if (libraryId != null && libraryId.isNotEmpty && selectedId != null) {
        return libraryId == selectedId;
      }
      return (dl.itemId.length > 36) == isPodcast;
    }).toList();

    final items = <Map<String, dynamic>>[];
    for (final dl in downloads) {
      double duration = 0;
      List<dynamic> chapters = [];
      if (dl.sessionData != null) {
        try {
          final session = jsonDecode(dl.sessionData!) as Map<String, dynamic>;
          duration = (session['duration'] as num?)?.toDouble() ?? 0;
          chapters = session['chapters'] as List<dynamic>? ?? [];
        } catch (_) {}
      }
      items.add({
        'id': dl.itemId,
        'media': {
          'metadata': {
            'title': dl.title ?? l.libraryScreenUnknownTitle,
            'authorName': dl.author ?? '',
          },
          'duration': duration,
          'chapters': chapters,
        },
      });
    }

    if (_filter == LibraryFilter.following && !isPodcast) {
      items.removeWhere((item) => !_isFollowingItem(item));
      _sortFollowingItems(items);
    } else {
      // Sort alphabetically by title for a clean offline view
      items.sort((a, b) {
        final ta = ((a['media'] as Map)['metadata'] as Map)['title'] as String;
        final tb = ((b['media'] as Map)['metadata'] as Map)['title'] as String;
        return ta.toLowerCase().compareTo(tb.toLowerCase());
      });
    }

    setState(() {
      _items.clear();
      _items.addAll(items);
      _totalItems = items.length;
      _hasMore = false;
      _isLoadingPage = false;
    });
  }

  // ══════════════════════════════════════════════════════════════
  // SERIES TAB - Load a page of series
  // ══════════════════════════════════════════════════════════════
  /// Whether [series] matches [filter] based on per-book progress aggregated
  /// from [LibraryProvider]. Used by the series tab's client-side filter
  /// (the ABS server doesn't support series-level progress filters).
  bool _seriesMatchesFilter(
    Map<String, dynamic> series,
    SeriesFilter filter,
    LibraryProvider lib,
  ) {
    if (filter == SeriesFilter.none) return true;
    final books = series['books'] as List<dynamic>? ?? const [];
    // Servers that send only libraryItemIds (no books) still give us enough
    // for a progress filter.
    final ids = books.isNotEmpty
        ? books
            .whereType<Map<String, dynamic>>()
            .map((b) => b['id'] as String? ?? '')
            .where((id) => id.isNotEmpty)
            .toList()
        : ((series['libraryItemIds'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[]);
    if (ids.isEmpty) return false;

    var finishedCount = 0;
    var startedCount = 0;
    for (final id in ids) {
      final pd = lib.getProgressData(id);
      final isFinished = pd?['isFinished'] == true;
      final progress = lib.getProgress(id);
      if (isFinished) {
        finishedCount++;
        startedCount++;
      } else if (progress > 0.001) {
        startedCount++;
      }
    }

    return seriesProgressMatchesFilter(
      filter,
      bookCount: ids.length,
      startedCount: startedCount,
      finishedCount: finishedCount,
    );
  }

  Future<void> _loadSeriesPage() async {
    if (_isLoadingSeriesPage) return;
    if (_seriesFilter == SeriesFilter.none && !_hasMoreSeries) return;
    setState(() => _isLoadingSeriesPage = true);

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null || lib.selectedLibraryId == null) {
      setState(() => _isLoadingSeriesPage = false);
      return;
    }

    String sort;
    switch (_seriesSort) {
      case LibrarySort.alphabetical:
        sort = 'name';
        break;
      case LibrarySort.recentlyAdded:
        sort = 'addedAt';
        break;
      case LibrarySort.totalDuration:
        sort = 'numBooks';
        break;
      case LibrarySort.seriesTotalDuration:
        sort = 'totalDuration';
        break;
      case LibrarySort.lastBookAdded:
        sort = 'lastBookAdded';
        break;
      case LibrarySort.lastBookUpdated:
        sort = 'lastBookUpdated';
        break;
      default:
        sort = 'name';
        break;
    }

    // ── Filtered mode: paginate the same way as the unfiltered path, but
    // apply the client-side filter to each page and only append matches.
    // hasMore is driven by the unfiltered server total so pagination stops
    // when we've actually exhausted the source. Auto-refire when matches
    // are sparse so the user doesn't see an empty list on libraries where
    // the filter only hits a few series per page.
    if (_seriesFilter != SeriesFilter.none) {
      const filteredPageSize = 100;
      final result = await api.getLibrarySeries(
        lib.selectedLibraryId!,
        page: _seriesPage,
        limit: filteredPageSize,
        sort: sort,
        desc: _seriesSortAsc ? 0 : 1,
      );
      if (!mounted) return;
      if (result == null) {
        setState(() => _isLoadingSeriesPage = false);
        return;
      }
      final results = (result['results'] as List<dynamic>?) ?? [];
      final unfilteredTotal = (result['total'] as int?) ?? 0;
      final matching = results
          .whereType<Map<String, dynamic>>()
          .where((s) => _seriesMatchesFilter(s, _seriesFilter, lib))
          .toList();
      setState(() {
        _seriesItems.addAll(matching);
        _seriesPage++;
        // hasMore = there's still source data left, regardless of how many
        // pages matched.
        _hasMoreSeries =
            (_seriesPage * filteredPageSize) < unfilteredTotal &&
            results.isNotEmpty;
        // The visible count is what the user sees; track it for the InfoRow.
        _totalSeries = _seriesItems.length;
        _isLoadingSeriesPage = false;
      });
      // Filter sparsity guard: if the user just activated this filter and
      // we don't have enough visible results to fill the screen, keep
      // pulling pages until we either have ~20 matches or run out.
      if (_hasMoreSeries && _seriesItems.length < 20) {
        Future.microtask(_loadSeriesPage);
      }
      return;
    }

    // For large libraries (250+ series), serve cached data on first load
    final cacheKey = '${lib.selectedLibraryId}:$sort:${_seriesSortAsc ? 0 : 1}';
    if (_seriesPage == 0 && _seriesItems.isEmpty) {
      final cached = lib.getSeriesTabCache(cacheKey);
      if (cached != null) {
        final cachedTotal = (cached['total'] as int?) ?? 0;
        if (cachedTotal >= 250) {
          final items = (cached['items'] as List<Map<String, dynamic>>?) ?? [];
          if (items.isNotEmpty && mounted) {
            setState(() {
              _seriesItems.addAll(items);
              _totalSeries = cachedTotal;
              _seriesPage = (items.length / 50).ceil();
              _hasMoreSeries = items.length < cachedTotal;
              _isLoadingSeriesPage = false;
            });
            // Refresh in background
            _refreshSeriesInBackground(api, lib, sort, cacheKey);
            return;
          }
        }
      }
    }

    final sw = Stopwatch()..start();
    final result = await api.getLibrarySeries(
      lib.selectedLibraryId!,
      page: _seriesPage,
      limit: 50,
      sort: sort,
      desc: _seriesSortAsc ? 0 : 1,
    );

    if (result != null && mounted) {
      final results = (result['results'] as List<dynamic>?) ?? [];
      final total = (result['total'] as int?) ?? 0;
      final first =
          results.isNotEmpty ? results.first as Map<String, dynamic>? : null;
      debugPrint('[SeriesPage] page=$_seriesPage ms=${sw.elapsedMilliseconds} '
          'results=${results.length} total=$total '
          'firstBooks=${(first?['books'] as List?)?.length} '
          'firstKeys=${first?.keys.join(',')}');
      setState(() {
        _totalSeries = total;
        for (final r in results) {
          if (r is Map<String, dynamic>) {
            _seriesItems.add(r);
          }
        }
        _seriesPage++;
        _hasMoreSeries = _seriesItems.length < total;
        _isLoadingSeriesPage = false;
      });
      // Update cache
      if (total >= 250) {
        lib.setSeriesTabCache(
          cacheKey,
          List<Map<String, dynamic>>.from(_seriesItems),
          total,
        );
      }
    } else if (mounted) {
      debugPrint('[SeriesPage] page=$_seriesPage failed after '
          '${sw.elapsedMilliseconds}ms');
      setState(() => _isLoadingSeriesPage = false);
    }
  }

  Future<void> _refreshSeriesInBackground(
    ApiService api,
    LibraryProvider lib,
    String sort,
    String cacheKey,
  ) async {
    final allItems = <Map<String, dynamic>>[];
    int page = 0;
    int total = 0;
    // Only refresh libraries of up to 5000 series (100 pages). A 244k-book
    // library has far more, and walking them all was thousands of heavy
    // requests every time the tab opened, queued ahead of whatever the user
    // tapped next; there the on-demand paging is all we do.
    while (page < 100) {
      final result = await api.getLibrarySeries(
        lib.selectedLibraryId!,
        page: page,
        limit: 50,
        sort: sort,
        desc: _seriesSortAsc ? 0 : 1,
      );
      if (result == null) break;
      final results = (result['results'] as List<dynamic>?) ?? [];
      total = (result['total'] as int?) ?? 0;
      if (total > 5000) {
        debugPrint('[SeriesPage] background refresh skipped: $total series');
        return;
      }
      for (final r in results) {
        if (r is Map<String, dynamic>) allItems.add(r);
      }
      if (allItems.length >= total || results.isEmpty) break;
      page++;
    }
    if (allItems.isNotEmpty && mounted) {
      lib.setSeriesTabCache(cacheKey, allItems, total);
      setState(() {
        _seriesItems.clear();
        _seriesItems.addAll(allItems);
        _totalSeries = total;
        _seriesPage = (allItems.length / 50).ceil();
        _hasMoreSeries = allItems.length < total;
      });
    }
  }

  // ══════════════════════════════════════════════════════════════
  // AUTHORS TAB - Load all authors
  // ══════════════════════════════════════════════════════════════
  String get _authorServerSort => switch (_authorSort) {
        LibrarySort.totalDuration => 'numBooks',
        LibrarySort.recentlyAdded => 'addedAt',
        _ => 'name',
      };

  List<Map<String, dynamic>> _authorPageResults(Map<String, dynamic>? result) =>
      ((result?['results'] ?? result?['authors']) as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  void _resetAuthors() {
    _authorsGen++;
    setState(() {
      _authors.clear();
      _authorsLoaded = false;
      _isLoadingAuthors = false;
      _authorsPage = 0;
      _hasMoreAuthors = true;
      _totalAuthors = 0;
    });
  }

  Future<void> _loadAuthors() async {
    if (_isLoadingAuthors || (_authorsLoaded && !_hasMoreAuthors)) return;
    setState(() => _isLoadingAuthors = true);

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null || lib.selectedLibraryId == null) {
      setState(() {
        _isLoadingAuthors = false;
        _authorsLoaded = true;
        _hasMoreAuthors = false;
      });
      return;
    }

    final gen = _authorsGen;
    final result = await api.getLibraryAuthorsPage(
      lib.selectedLibraryId!,
      page: _authorsPage,
      limit: _authorsPageSize,
      sort: _authorServerSort,
      desc: _authorSortAsc ? 0 : 1,
    );
    if (!mounted || gen != _authorsGen) return;
    final results = _authorPageResults(result);
    final total = (result?['total'] as num?)?.toInt();
    setState(() {
      final seen = _authors.map((a) => a['id']).toSet();
      final fresh = results.where((a) => !seen.contains(a['id'])).toList();
      _authors.addAll(fresh);
      _sortAuthors();
      _authorsPage++;
      _totalAuthors = total ?? _authors.length;
      // A server that ignores paging answers with everything at once, which
      // shows as a page of the wrong size or nothing new.
      _hasMoreAuthors = result != null &&
          fresh.isNotEmpty &&
          results.length == _authorsPageSize &&
          (total == null || _authors.length < total);
      _isLoadingAuthors = false;
      _authorsLoaded = true;
    });
  }

  void _sortAuthors() {
    _authors.sort((a, b) {
      if (_authorSort == LibrarySort.totalDuration) {
        final aCount = a['numBooks'] as int? ?? 0;
        final bCount = b['numBooks'] as int? ?? 0;
        return _authorSortAsc
            ? aCount.compareTo(bCount)
            : bCount.compareTo(aCount);
      }
      if (_authorSort == LibrarySort.recentlyAdded) {
        final aAdded = (a['addedAt'] as num?)?.toInt() ?? 0;
        final bAdded = (b['addedAt'] as num?)?.toInt() ?? 0;
        return _authorSortAsc
            ? aAdded.compareTo(bAdded)
            : bAdded.compareTo(aAdded);
      }
      final aName = (a['name'] as String? ?? '').toLowerCase();
      final bName = (b['name'] as String? ?? '').toLowerCase();
      return _authorSortAsc ? aName.compareTo(bName) : bName.compareTo(aName);
    });
  }

  Future<void> _loadNarrators() async {
    if (_isLoadingNarrators) return;
    setState(() => _isLoadingNarrators = true);

    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null || lib.selectedLibraryId == null) {
      setState(() {
        _isLoadingNarrators = false;
        _narratorsLoaded = true;
      });
      return;
    }

    final libId = lib.selectedLibraryId!;
    final narrators = await api.getLibraryNarrators(libId);
    if (!mounted) return;
    setState(() {
      _narrators = narrators;
      _sortNarrators();
      _isLoadingNarrators = false;
      _narratorsLoaded = true;
    });
    // Book counts come from a separate endpoint that walks every book with a
    // narrator, so they land after the names and re-sort the list then.
    final counts = await api.getLibraryNarratorCounts(libId);
    if (!mounted || counts.isEmpty || lib.selectedLibraryId != libId) return;
    setState(() {
      _narratorCounts = counts;
      _sortNarrators();
    });
  }

  void _sortNarrators() {
    _narrators.sort((a, b) {
      final aLower = a.toLowerCase();
      final bLower = b.toLowerCase();
      if (_narratorSort == LibrarySort.totalDuration) {
        final aCount = _narratorCounts[a] ?? 0;
        final bCount = _narratorCounts[b] ?? 0;
        if (aCount != bCount) {
          return _narratorSortAsc
              ? aCount.compareTo(bCount)
              : bCount.compareTo(aCount);
        }
        return aLower.compareTo(bLower);
      }
      return _narratorSortAsc
          ? aLower.compareTo(bLower)
          : bLower.compareTo(aLower);
    });
  }

  // ── Change sort and reload ──
  void _changeSort(LibrarySort newSort) {
    if (_currentTab == 1) {
      _changeSeriesSort(newSort);
      return;
    }
    if (_currentTab == 2) {
      _changeAuthorSort(newSort);
      return;
    }
    if (_currentTab == 3) {
      _changeNarratorSort(newSort);
      return;
    }
    if (_currentTab == 4) {
      _changeListsSort(newSort);
      return;
    }

    final isPodcast = context.read<LibraryProvider>().isPodcastLibrary;
    if (newSort == _sort) {
      // Tapping the same sort toggles direction (except Random)
      if (newSort == LibrarySort.random) return;
      setState(() {
        _sortAsc = !_sortAsc;
        _items.clear();
        _page = 0;
        _hasMore = true;
        _isLoadingPage = false;
      });
      if (isPodcast) {
        _podcastSortAsc = _sortAsc;
        PlayerSettings.setPodcastSortAsc(_sortAsc);
      } else {
        PlayerSettings.setLibrarySortAsc(_sortAsc);
      }
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      _loadPage();
      return;
    }
    setState(() {
      _sort = newSort;
      // Smart defaults: A-Z and Length start ascending, others start descending
      _sortAsc =
          newSort == LibrarySort.alphabetical ||
          newSort == LibrarySort.authorName ||
          newSort == LibrarySort.authorFirstLast ||
          newSort == LibrarySort.duration ||
          newSort == LibrarySort.sequence;
      _items.clear();
      _page = 0;
      _hasMore = true;
      _isLoadingPage = false;
      if (newSort == LibrarySort.random) {
        _randomSeed = Random().nextInt(100000);
      }
    });
    if (isPodcast) {
      _podcastSort = _sort;
      _podcastSortAsc = _sortAsc;
      PlayerSettings.setPodcastSort(_sort.name);
      PlayerSettings.setPodcastSortAsc(_sortAsc);
    } else {
      PlayerSettings.setLibrarySort(_sort.name);
      PlayerSettings.setLibrarySortAsc(_sortAsc);
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _loadPage();
  }

  void _changeSeriesSort(LibrarySort newSort) {
    if (newSort == _seriesSort) {
      setState(() {
        _seriesSortAsc = !_seriesSortAsc;
      });
    } else {
      setState(() {
        _seriesSort = newSort;
        _seriesSortAsc = newSort == LibrarySort.alphabetical;
      });
    }
    setState(() {
      _seriesItems.clear();
      _seriesPage = 0;
      _hasMoreSeries = true;
      _isLoadingSeriesPage = false;
    });
    PlayerSettings.setSeriesSort(_seriesSort.name);
    PlayerSettings.setSeriesSortAsc(_seriesSortAsc);
    if (_seriesScrollController.hasClients) _seriesScrollController.jumpTo(0);
    _loadSeriesPage();
  }

  void _changeAuthorSort(LibrarySort newSort) {
    if (newSort == _authorSort) {
      setState(() {
        _authorSortAsc = !_authorSortAsc;
      });
    } else {
      setState(() {
        _authorSort = newSort;
        _authorSortAsc = newSort == LibrarySort.alphabetical;
      });
    }
    PlayerSettings.setAuthorSort(_authorSort.name);
    PlayerSettings.setAuthorSortAsc(_authorSortAsc);
    if (context.read<LibraryProvider>().isOffline) {
      setState(() => _sortAuthors());
    } else {
      // The server's order is the one that counts, and reshuffling what was
      // already here did not always match it, so the list comes back fresh.
      _resetAuthors();
      _loadAuthors();
    }
    if (_authorsScrollController.hasClients) _authorsScrollController.jumpTo(0);
  }

  void _changeNarratorSort(LibrarySort newSort) {
    if (newSort == _narratorSort) {
      setState(() {
        _narratorSortAsc = !_narratorSortAsc;
      });
    } else {
      setState(() {
        _narratorSort = newSort;
        _narratorSortAsc = newSort == LibrarySort.alphabetical;
      });
    }
    PlayerSettings.setNarratorSort(_narratorSort.name);
    PlayerSettings.setNarratorSortAsc(_narratorSortAsc);
    setState(() => _sortNarrators());
    if (_narratorsScrollController.hasClients)
      _narratorsScrollController.jumpTo(0);
  }

  void _changeListsSort(LibrarySort newSort) {
    if (newSort == _listsSort) {
      setState(() => _listsSortAsc = !_listsSortAsc);
    } else {
      setState(() {
        _listsSort = newSort;
        // A-Z ascending; date-added and item-count default to descending.
        _listsSortAsc = newSort == LibrarySort.alphabetical;
      });
    }
    PlayerSettings.setListsSort(_listsSort.name);
    PlayerSettings.setListsSortAsc(_listsSortAsc);
    if (_listsScrollController.hasClients) _listsScrollController.jumpTo(0);
  }

  /// All collections and playlists merged into one list, tagged with
  /// `_isPlaylist`, sorted by the current Lists sort.
  List<Map<String, dynamic>> _sortedLists() {
    final entries = <Map<String, dynamic>>[
      for (final c in _collections) {...c, '_isPlaylist': false},
      for (final p in _playlists) {...p, '_isPlaylist': true},
    ];
    int countOf(Map<String, dynamic> e) => e['_isPlaylist'] == true
        ? (e['items'] as List<dynamic>?)?.length ?? 0
        : (e['books'] as List<dynamic>?)?.length ?? 0;
    int asc(Map<String, dynamic> a, Map<String, dynamic> b) {
      switch (_listsSort) {
        case LibrarySort.recentlyAdded:
          final ca = (a['createdAt'] as num?)?.toDouble() ?? 0;
          final cb = (b['createdAt'] as num?)?.toDouble() ?? 0;
          return ca.compareTo(cb);
        case LibrarySort.totalDuration:
          return countOf(a).compareTo(countOf(b));
        default:
          return (a['name'] as String? ?? '').toLowerCase().compareTo(
            (b['name'] as String? ?? '').toLowerCase(),
          );
      }
    }

    entries.sort((a, b) => _listsSortAsc ? asc(a, b) : asc(b, a));
    return entries;
  }

  /// Switch to the Books sub-tab (if needed) and apply a tag filter. Used by
  /// AppShell.openLibraryWithTagFilterGlobal so a tag chip tapped from the
  /// book detail sheet drops the user into the matching library view.
  void applyTagFilter(String tag) {
    if (_currentTab != 0 && _tabController != null) {
      _tabController!.animateTo(0);
    }
    _changeFilter(LibraryFilter.tag, tag: tag);
  }

  /// Switch to the Books sub-tab (if needed) and apply a genre filter.
  /// Mirrors [applyTagFilter] for genre chips tapped from book detail.
  void applyGenreFilter(String genre) {
    if (_currentTab != 0 && _tabController != null) {
      _tabController!.animateTo(0);
    }
    _changeFilter(LibraryFilter.genre, genre: genre);
  }

  /// Change the Series tab's client-side progress filter and reload.
  void _changeSeriesFilter(SeriesFilter newFilter) {
    final effective = newFilter == _seriesFilter
        ? SeriesFilter.none
        : newFilter;
    if (effective == _seriesFilter) return;
    setState(() {
      _seriesFilter = effective;
      _seriesItems.clear();
      _seriesPage = 0;
      _hasMoreSeries = true;
      _isLoadingSeriesPage = false;
    });
    PlayerSettings.setLibrarySeriesFilter(_seriesFilter.name);
    if (_seriesScrollController.hasClients) _seriesScrollController.jumpTo(0);
    _loadSeriesPage();
  }

  // ── Change filter and reload ──
  void _changeFilter(
    LibraryFilter newFilter, {
    String? genre,
    String? tag,
    String? filterValue,
    String? filterValueLabel,
    MissingMetadataField? missingMetadata,
  }) {
    final sameAsCurrent =
        newFilter == _filter &&
        genre == _genreFilter &&
        tag == _tagFilter &&
        filterValue == _filterValue &&
        missingMetadata == _missingMetadataFilter;
    final effective = sameAsCurrent ? LibraryFilter.none : newFilter;
    if (effective == _filter &&
        genre == _genreFilter &&
        tag == _tagFilter &&
        filterValue == _filterValue &&
        missingMetadata == _missingMetadataFilter) {
      return;
    }
    final isPodcast = context.read<LibraryProvider>().isPodcastLibrary;
    final resetSequenceSort =
        !isPodcast &&
        _sort == LibrarySort.sequence &&
        !(effective == LibraryFilter.series &&
            filterValue != null &&
            filterValue != 'no-series');
    _loadGeneration++;
    setState(() {
      _filter = effective;
      _genreFilter = effective == LibraryFilter.genre ? genre : null;
      _tagFilter = effective == LibraryFilter.tag ? tag : null;
      _filterValue = libraryFilterRequiresValue(effective)
          ? filterValue
          : null;
      _filterValueLabel = _filterValue == null
          ? null
          : (filterValueLabel ?? filterValue);
      _missingMetadataFilter = effective == LibraryFilter.missingMetadata
          ? missingMetadata
          : null;
      if (resetSequenceSort) {
        _sort = LibrarySort.alphabetical;
        _sortAsc = true;
      }
      _items.clear();
      _page = 0;
      _hasMore = true;
      _isLoadingPage = false;
      _filterOverriddenByUser = true;
    });
    if (isPodcast) {
      PlayerSettings.setPodcastFilter(_filter.name);
      PlayerSettings.setPodcastGenreFilter(_genreFilter);
      PlayerSettings.setPodcastTagFilter(_tagFilter);
      PlayerSettings.setPodcastFilterValue(_filterValue);
      PlayerSettings.setPodcastFilterValueLabel(_filterValueLabel);
    } else {
      if (resetSequenceSort) {
        PlayerSettings.setLibrarySort(_sort.name);
        PlayerSettings.setLibrarySortAsc(_sortAsc);
      }
      PlayerSettings.setLibraryFilter(_filter.name);
      PlayerSettings.setLibraryGenreFilter(_genreFilter);
      PlayerSettings.setLibraryTagFilter(_tagFilter);
      PlayerSettings.setLibraryFilterValue(_filterValue);
      PlayerSettings.setLibraryFilterValueLabel(_filterValueLabel);
      PlayerSettings.setLibraryMissingMetadataFilter(
        _missingMetadataFilter?.name,
      );
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _loadPage();
  }

  void _applyTagFilter(String tag) {
    clearSearch();
    _tabController?.animateTo(0);
    _changeFilter(LibraryFilter.tag, tag: tag);
  }

  void _applyGenreFilter(String genre) {
    clearSearch();
    _tabController?.animateTo(0);
    _changeFilter(LibraryFilter.genre, genre: genre);
  }

  // ── Collections / Playlists ──

  /// Loads the current library+account's collections/playlists. Returns the
  /// in-flight load so callers (the sort sheet) can await it - that's what
  /// makes the Lists tab show on first open instead of after a reopen.
  Future<void> _loadLists({bool force = false}) async {
    final lib = context.read<LibraryProvider>();
    final api = context.read<AuthProvider>().apiService;
    final libId = lib.selectedLibraryId;
    if (api == null || libId == null) return;
    final key = '${UserAccountService().activeScopeKey}|$libId';
    if (_listsLoadingKey == key && _listsLoadFuture != null) {
      await _listsLoadFuture!;
      return;
    }
    if (_listsLoadedKey == key) return;
    // SWR: paint cached lists first when recent; only fetch when nothing to
    // show (or when the caller explicitly asked for a refresh).
    if (!force && await _restoreListsCache()) {
      _listsLoadedKey = key;
      return;
    }
    _listsLoadingKey = key;
    final f = _fetchLists(key, api, libId);
    _listsLoadFuture = f;
    await f;
  }

  /// Restore collections/playlists from the on-disk cache; true when loaded.
  Future<bool> _restoreListsCache() async {
    final libId = context.read<LibraryProvider>().selectedLibraryId;
    if (libId == null) return false;
    final cached = await JsonFileCache.readMap(
      'library_lists|$libId',
      maxAge: _libraryCacheTtl,
    );
    if (cached == null || !mounted) return false;
    final cols = cached['collections'] as List<dynamic>?;
    final pls = cached['playlists'] as List<dynamic>?;
    if (cols == null && pls == null) return false;
    setState(() {
      _collections = (cols ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      _playlists = (pls ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      _listsFailed = false;
    });
    return true;
  }

  Future<void> _fetchLists(String key, ApiService api, String libId) async {
    if (!mounted || _listsLoadingKey != key) return;
    // New key (library/account changed) or first load: drop the previous lists
    // before fetching the new ones.
    setState(() {
      _collections = [];
      _playlists = [];
      _listsFailed = false;
    });
    try {
      final results = await Future.wait([
        api.getLibraryCollections(libId),
        api.getLibraryPlaylists(libId),
      ]);
      if (!mounted || _listsLoadingKey != key) return;
      // Either call returning null means the server never answered. Saying
      // "no collections or playlists" to that is how #362 went unexplained for
      // a user who had plenty of both.
      final failed = results[0] == null && results[1] == null;
      final cols =
          (results[0] ?? const []).whereType<Map<String, dynamic>>().toList();
      final pls =
          (results[1] ?? const []).whereType<Map<String, dynamic>>().toList();
      setState(() {
        _collections = cols;
        _playlists = pls;
        _listsFailed = failed;
        // A failed load is not a loaded one - let the next visit retry.
        if (!failed) {
          _listsLoadedKey = key;
          unawaited(JsonFileCache.write('library_lists|$libId', {
            'collections': _collections,
            'playlists': _playlists,
          }));
        }
      });
    } finally {
      if (_listsLoadingKey == key) _listsLoadFuture = null;
    }
  }

  Future<void> _refreshLists() async {
    _listsLoadedKey = null;
    await _loadLists(force: true);
  }

  // ── Search ──
  void _openPodcastLookup() {
    final lib = context.read<LibraryProvider>();
    final library = lib.selectedLibrary;
    final libraryId = lib.selectedLibraryId;
    if (library == null || libraryId == null) return;

    final folders = library['folders'];
    final firstFolder = folders is List && folders.isNotEmpty
        ? folders.first
        : null;
    final folderId = firstFolder is Map
        ? firstFolder['id'] as String? ?? ''
        : '';

    _focusNode.unfocus();
    showAddPodcastSheet(
      context,
      libraryId: libraryId,
      folderId: folderId,
      initialQuery: _searchController.text.trim(),
      onAdded: _onPodcastAdded,
    );
  }

  void _onPodcastAdded() {
    unawaited(_refreshAll());
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      unawaited(_performSearch(query));
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    // Always show bars when entering/exiting search
    _revealDriver.resetToShown();
    if (query.trim().isEmpty) {
      _searchGen++;
      _pendingSearch = null;
      setState(() {
        _searchBookResults = [];
        _searchSeriesResults = [];
        _searchAuthorResults = [];
        _searchNarratorResults = [];
        _searchTagResults = [];
        _searchGenreResults = [];
        _searchEpisodeResults = [];
        _hasSearched = false;
        _isSearching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _performSearch(query.trim());
    });
  }

  Future<void> _performSearch(String query) async {
    // On a huge library every server search is several full-table scans, so
    // stacking one per keystroke left the server unable to answer anything
    // else, and a slow early response could land after a later one and
    // overwrite it. Serialize: one in flight, the newest query waits its turn.
    if (_searchInFlight) {
      _pendingSearch = query;
      return;
    }
    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null || lib.selectedLibraryId == null) return;

    final gen = ++_searchGen;
    final isPodcast = lib.isPodcastLibrary;
    final libId = lib.selectedLibraryId!;

    // 30 秒内搜过同一个词：直接复用，连索引都不用碰。
    final cached = _searchCache[query];
    if (cached != null &&
        DateTime.now().difference(cached.at) <= _searchCacheTtl) {
      if (mounted && gen == _searchGen) {
        setState(() {
          _searchBookResults = cached.books;
          _searchSeriesResults = cached.series;
          _searchAuthorResults = cached.authors;
          _isSearching = false;
          _hasSearched = true;
        });
      }
      return;
    }

    // 书籍有本地索引、系列/作者有过滤器列表时，这次搜索没有一项需要服务端：
    // /search 会把这个库的所有条目整包返回（实测 6.2 MB），下载加上 jsonDecode
    // 恰好卡在用户敲字的那一下，而结果里用到的只有名称。
    //
    // 会话内第一次搜索先花一次探针确认索引没落后（limit=1，实测 7.2 KB /
    // 约 250 ms；服务端认 updatedAt 排序时直接跳过）。之后每次搜索都不再发。
    if (!isPodcast) {
      await BookSearchIndex().ensureFresh(api, libId);
      if (!mounted || gen != _searchGen) return;
    }
    if (!isPodcast &&
        _tryLocalSearch(libId: libId, query: query, api: api, gen: gen)) {
      return;
    }

    // 冷启动后的第一次搜索：索引还是空的。先把索引建起来——服务端 /search 在
    // 这种情况下返回的同样是整库，把同样的数据下两遍没有意义——建好就本地作答。
    // 只有超大库（不索引）、分页失败（截断）才继续走下面的服务端路径。
    if (!isPodcast) {
      // 建索引要翻完整个库，这段时间没有结果可显示，得让转圈出现，否则用户
      // 会以为按了没反应。
      setState(() => _isSearching = true);
      await BookSearchIndex().ensureIndex(api, libId);
      if (!mounted || gen != _searchGen) return;
      if (_tryLocalSearch(libId: libId, query: query, api: api, gen: gen)) {
        return;
      }
    }

    setState(() => _isSearching = true);
    final localIndex = BookSearchIndex();
    debugPrint(
      '[Search] server fallback: podcast=$isPodcast '
      'indexReady=${localIndex.isReady(libId)} '
      'truncated=${localIndex.isTruncated(libId)} '
      'filters=${_availableSeriesFilters.length}/'
      '${_availableAuthorFilters.length}',
    );
    Map<String, dynamic>? result;
    final sw = Stopwatch()..start();
    _searchInFlight = true;
    try {
      result = await api.searchLibrary(libId, query);
    } finally {
      _searchInFlight = false;
      final pending = _pendingSearch;
      _pendingSearch = null;
      if (pending != null && pending != query && mounted) {
        unawaited(_performSearch(pending));
      }
    }
    // A newer query took over while this one was out, or the search was
    // cleared: leave whatever is showing alone.
    if (!mounted || gen != _searchGen) return;
    final data = result;
    debugPrint(
      '[Search] source=server ok=${data != null} '
      'books=${((data?[isPodcast ? 'podcast' : 'book']) as List?)?.length ?? 0} '
      'ms=${sw.elapsedMilliseconds}',
    );
    if (data != null) {
      setState(() {
        if (isPodcast) {
          _searchBookResults = (data['podcast'] as List<dynamic>?) ?? [];
        } else {
          _searchBookResults = (data['book'] as List<dynamic>?) ?? [];
          if (_hideEbookOnly) {
            _searchBookResults = _searchBookResults.where((r) {
              final item =
                  r['libraryItem'] as Map<String, dynamic>? ??
                  r as Map<String, dynamic>;
              return !PlayerSettings.isEbookOnly(item);
            }).toList();
          }
        }
        _searchSeriesResults = (data['series'] as List<dynamic>?) ?? [];
        _searchAuthorResults = (data['authors'] as List<dynamic>?) ?? [];
        if (!isPodcast) {
          final q = query.toLowerCase();
          _searchTagResults = _availableTags
              .where((t) => t.toLowerCase().contains(q))
              .toList();
          _searchGenreResults = _availableGenres
              .where((g) => g.toLowerCase().contains(q))
              .toList();
        } else {
          _searchTagResults = [];
          _searchGenreResults = [];
        }
        _isSearching = false;
        _hasSearched = true;
      });

      _cacheSearch(query);

      // Client-side narrator filter (ABS search endpoint doesn't return narrators)
      if (!isPodcast) {
        _searchNarrators(query, lib.selectedLibraryId!, api);
      }

      // For podcast libraries, also search episode titles client-side
      if (isPodcast) {
        _searchEpisodes(query, lib.selectedLibraryId!, api);
      }
    } else if (mounted) {
      setState(() {
        _isSearching = false;
        _hasSearched = true;
      });
    }

    // Upgrade book results to the lenient client-side index (out-of-order
    // words, punctuation, typos). The server results above show instantly;
    // this replaces them once the index is built (instant on later searches).
    // Only override when the index actually built, so a failed fetch keeps the
    // server results instead of blanking them.
    if (!isPodcast) {
      await BookSearchIndex().ensureIndex(api, libId);
      if (mounted &&
          gen == _searchGen &&
          BookSearchIndex().isReady(libId) &&
          _searchController.text.trim() == query) {
        var books = BookSearchIndex()
            .search(libId, query)
            .map(
              (h) => <String, dynamic>{
                'libraryItem': h.item,
                '_titleMatch': h.titleMatch,
              },
            )
            .toList();
        if (_hideEbookOnly) {
          books = books
              .where(
                (r) => !PlayerSettings.isEbookOnly(
                  r['libraryItem'] as Map<String, dynamic>,
                ),
              )
              .toList();
        }
        // A truncated index (item cap) can't see the newest books in a huge
        // library, but the server's SQL search can - keep any server hit the
        // index missed instead of letting the override erase it (GH #349).
        if (BookSearchIndex().isTruncated(libId)) {
          final seen = books
              .map((b) => (b['libraryItem'] as Map<String, dynamic>)['id'])
              .toSet();
          for (final r in (result?['book'] as List<dynamic>? ?? const [])) {
            final m = r as Map<String, dynamic>;
            final item = (m['libraryItem'] as Map<String, dynamic>?) ?? m;
            if (seen.contains(item['id'])) continue;
            if (_hideEbookOnly && PlayerSettings.isEbookOnly(item)) continue;
            books.add({'libraryItem': item, '_titleMatch': true});
          }
        }
        setState(() => _searchBookResults = books);
      }
    }
  }

  /// Books, series, authors, tags and genres answered entirely from memory.
  /// Returns false when the index can't stand in for the server: not built yet,
  /// truncated (a page failed mid-build, so the server sees books it doesn't),
  /// or the filter lists the library uses for its chips aren't loaded yet.
  bool _tryLocalSearch({
    required String libId,
    required String query,
    required dynamic api,
    required int gen,
  }) {
    if (!mounted || gen != _searchGen) return false;
    final index = BookSearchIndex();
    if (!index.isReady(libId) || index.isTruncated(libId)) return false;
    if (_availableSeriesFilters.isEmpty || _availableAuthorFilters.isEmpty) {
      return false;
    }
    var books = index
        .search(libId, query)
        .map(
          (h) => <String, dynamic>{
            'libraryItem': h.item,
            '_titleMatch': h.titleMatch,
          },
        )
        .toList();
    if (_hideEbookOnly) {
      books = books
          .where(
            (r) => !PlayerSettings.isEbookOnly(
              r['libraryItem'] as Map<String, dynamic>,
            ),
          )
          .toList();
    }
    setState(() {
      _searchBookResults = books;
      _applyLocalSeriesAndAuthors(query);
      _applyLocalTagAndGenre(query);
      _isSearching = false;
      _hasSearched = true;
    });
    _cacheSearch(query);
    debugPrint(
      '[Search] source=local books=${books.length} '
      'series=${_searchSeriesResults.length} '
      'authors=${_searchAuthorResults.length} '
      'tags=${_searchTagResults.length} '
      'genres=${_searchGenreResults.length}',
    );
    unawaited(_searchNarrators(query, libId, api));
    return true;
  }

  /// 系列与作者直接来自库里已有的过滤器列表（名称 + id，且已落盘缓存）：
  /// 服务端对名称做的就是包含匹配，本地给出的答案是同一个，只是不用为了
  /// 它去下一份整库的 payload。
  void _applyLocalSeriesAndAuthors(String query) {
    final q = query.toLowerCase();
    _searchSeriesResults = _availableSeriesFilters
        .where((s) => (s['name'] ?? '').toLowerCase().contains(q))
        .map((s) => <String, dynamic>{'id': s['id'], 'name': s['name']})
        .toList();
    _searchAuthorResults = _availableAuthorFilters
        .where((a) => (a['name'] ?? '').toLowerCase().contains(q))
        .map((a) => <String, dynamic>{'id': a['id'], 'name': a['name']})
        .toList();
  }

  void _applyLocalTagAndGenre(String query) {
    final q = query.toLowerCase();
    _searchTagResults =
        _availableTags.where((t) => t.toLowerCase().contains(q)).toList();
    _searchGenreResults =
        _availableGenres.where((g) => g.toLowerCase().contains(q)).toList();
  }

  /// 记住一次成功的服务端搜索，供 30 秒内的重复 query 复用。
  void _cacheSearch(String query) {
    final now = DateTime.now();
    _searchCache.removeWhere((_, e) => now.difference(e.at) > _searchCacheTtl);
    _searchCache[query] = _SearchCacheEntry(
      books: _searchBookResults,
      series: _searchSeriesResults,
      authors: _searchAuthorResults,
      at: now,
    );
  }

  Future<void> _searchNarrators(
    String query,
    String libraryId,
    dynamic api,
  ) async {
    final lowerQuery = query.toLowerCase();
    if (_allNarratorsCache == null ||
        _allNarratorsCacheLibraryId != libraryId) {
      final all = await api.getLibraryNarrators(libraryId);
      _allNarratorsCache = (all as List).cast<String>();
      _allNarratorsCacheLibraryId = libraryId;
    }
    final matches = _allNarratorsCache!
        .where((n) => n.toLowerCase().contains(lowerQuery))
        .toList();
    if (mounted && _searchController.text.trim().toLowerCase() == lowerQuery) {
      setState(() => _searchNarratorResults = matches);
    }
  }

  List<Map<String, dynamic>>? _cachedShowsWithEpisodes;
  String? _cachedShowsLibraryId;

  Future<void> _searchEpisodes(
    String query,
    String libraryId,
    dynamic api,
  ) async {
    final lowerQuery = query.toLowerCase();

    // Cache all shows with episodes so subsequent searches are instant
    if (_cachedShowsWithEpisodes == null ||
        _cachedShowsLibraryId != libraryId) {
      final items = await api.getLibraryItems(libraryId, limit: 100);
      if (items == null || !mounted) return;
      final results = items['results'] as List<dynamic>? ?? [];

      final shows = <Map<String, dynamic>>[];
      final futures = <Future>[];
      for (final r in results) {
        final show = (r['libraryItem'] ?? r) as Map<String, dynamic>;
        final showId = show['id'] as String?;
        if (showId == null) continue;
        futures.add(
          api.getLibraryItem(showId).then((fullItem) {
            if (fullItem != null) shows.add(fullItem);
          }),
        );
      }
      await Future.wait(futures);
      _cachedShowsWithEpisodes = shows;
      _cachedShowsLibraryId = libraryId;
    }

    final episodeMatches = <Map<String, dynamic>>[];
    for (final show in _cachedShowsWithEpisodes!) {
      final media = show['media'] as Map<String, dynamic>? ?? {};
      final episodes = media['episodes'] as List<dynamic>? ?? [];
      for (final ep in episodes) {
        final title = (ep['title'] as String? ?? '').toLowerCase();
        if (title.contains(lowerQuery)) {
          episodeMatches.add({'show': show, 'episode': ep});
        }
      }
    }
    if (mounted && _searchController.text.trim().toLowerCase() == lowerQuery) {
      setState(() => _searchEpisodeResults = episodeMatches);
    }
  }

  String _seriesFilterLabelOf(AppLocalizations l) => switch (_seriesFilter) {
    SeriesFilter.notFinished => l.notFinished,
    SeriesFilter.inProgress => l.inProgress,
    SeriesFilter.finished => l.filterFinished,
    SeriesFilter.notStarted => l.notStarted,
    SeriesFilter.none => '',
  };

  String _filterLabelOf(AppLocalizations l) => switch (_filter) {
    LibraryFilter.notFinished => l.notFinished,
    LibraryFilter.inProgress => l.inProgress,
    LibraryFilter.finished => l.filterFinished,
    LibraryFilter.notStarted => l.notStarted,
    LibraryFilter.downloaded => l.downloaded,
    LibraryFilter.subscribed => l.episodeListSubscribedChip,
    LibraryFilter.following => l.serialFollowing,
    LibraryFilter.inASeries => l.libraryTabSeries,
    LibraryFilter.hasEbook => l.hasEbook,
    LibraryFilter.noEbook => l.noEbook,
    LibraryFilter.hasSupplementaryEbook => l.hasSupplementaryEbook,
    LibraryFilter.noSupplementaryEbook => l.noSupplementaryEbook,
    LibraryFilter.series => _filterValueLabel ?? l.libraryTabSeries,
    LibraryFilter.author => _filterValueLabel ?? l.author,
    LibraryFilter.narrator => _filterValueLabel ?? l.libraryTabNarrators,
    LibraryFilter.language => _filterValueLabel ?? l.languageLabel,
    LibraryFilter.publisher => _filterValueLabel ?? l.publisherLabel,
    LibraryFilter.publishedDecade =>
      _filterValueLabel ?? l.publishedDecade,
    LibraryFilter.noTracks => l.noTracks,
    LibraryFilter.singleTrack => l.singleTrack,
    LibraryFilter.multipleTracks => l.multipleTracks,
    LibraryFilter.abridged => l.abridged,
    LibraryFilter.issues => l.issues,
    LibraryFilter.feedOpen => l.rssFeedOpen,
    LibraryFilter.explicit => l.explicitContent,
    LibraryFilter.missingMetadata => _missingMetadataFilter == null
        ? l.missingMetadata
        : missingMetadataFieldLabel(l, _missingMetadataFilter!),
    LibraryFilter.genre => _genreFilter ?? l.genre,
    LibraryFilter.tag => _tagFilter ?? l.tag,
    LibraryFilter.readStatus => _filterValueLabel ?? l.readStatusTitle,
    LibraryFilter.none => '',
  };

  Future<void> _showSortFilterSheet(
    BuildContext context,
    ColorScheme cs,
    TextTheme tt, {
    int initialTab = 0,
    int? only,
  }) async {
    final LibraryTab tab;
    final LibrarySort currentSort;
    final bool currentSortAsc;
    switch (_currentTab) {
      case 1:
        tab = LibraryTab.series;
        currentSort = _seriesSort;
        currentSortAsc = _seriesSortAsc;
        break;
      case 2:
        tab = LibraryTab.authors;
        currentSort = _authorSort;
        currentSortAsc = _authorSortAsc;
        break;
      case 3:
        tab = LibraryTab.narrators;
        currentSort = _narratorSort;
        currentSortAsc = _narratorSortAsc;
        break;
      case 4:
        tab = LibraryTab.lists;
        currentSort = _listsSort;
        currentSortAsc = _listsSortAsc;
        break;
      default:
        tab = LibraryTab.library;
        currentSort = _sort;
        currentSortAsc = _sortAsc;
        break;
    }
    Widget sheet(BuildContext ctx) => SortFilterSheet(
        currentSort: currentSort,
        sortAsc: currentSortAsc,
        currentFilter: _filter,
        genreFilter: _genreFilter,
        tagFilter: _tagFilter,
        filterValue: _filterValue,
        missingMetadataFilter: _missingMetadataFilter,
        availableGenres: _availableGenres,
        availableTags: _availableTags,
        availableSeries: _availableSeriesFilters,
        availableAuthors: _availableAuthorFilters,
        availableNarrators: _availableNarrators,
        availableLanguages: _availableLanguages,
        availablePublishers: _availablePublishers,
        availablePublishedDecades: _availablePublishedDecades,
        initialTab: initialTab,
        only: only,
        cs: cs,
        tt: tt,
        libraryTab: tab,
        onMatchAllAuthors:
            _currentTab == 2 &&
                !_selectionMode &&
                _authors.isNotEmpty &&
                !_matchingAuthors &&
                context.read<AuthProvider>().canUpdateMetadata &&
                !context.read<LibraryProvider>().isOffline
            ? () {
                Navigator.pop(ctx);
                _quickMatchAllAuthors();
              }
            : null,
        onSortChanged: (sort) {
          Navigator.pop(ctx);
          _changeSort(sort);
        },
        onSortDirectionToggled: () {
          if (_currentTab == 1) {
            setState(() {
              _seriesSortAsc = !_seriesSortAsc;
              _seriesItems.clear();
              _seriesPage = 0;
              _hasMoreSeries = true;
              _isLoadingSeriesPage = false;
            });
            PlayerSettings.setSeriesSortAsc(_seriesSortAsc);
            if (_seriesScrollController.hasClients)
              _seriesScrollController.jumpTo(0);
            _loadSeriesPage();
          } else if (_currentTab == 2) {
            setState(() {
              _authorSortAsc = !_authorSortAsc;
              _sortAuthors();
            });
            PlayerSettings.setAuthorSortAsc(_authorSortAsc);
            if (_authorsScrollController.hasClients)
              _authorsScrollController.jumpTo(0);
          } else if (_currentTab == 3) {
            setState(() {
              _narratorSortAsc = !_narratorSortAsc;
              _sortNarrators();
            });
            PlayerSettings.setNarratorSortAsc(_narratorSortAsc);
            if (_narratorsScrollController.hasClients)
              _narratorsScrollController.jumpTo(0);
          } else if (_currentTab == 4) {
            setState(() => _listsSortAsc = !_listsSortAsc);
            PlayerSettings.setListsSortAsc(_listsSortAsc);
            if (_listsScrollController.hasClients)
              _listsScrollController.jumpTo(0);
          } else {
            setState(() {
              _sortAsc = !_sortAsc;
              _items.clear();
              _page = 0;
              _hasMore = true;
              _isLoadingPage = false;
            });
            final isPodcast = context.read<LibraryProvider>().isPodcastLibrary;
            if (isPodcast) {
              _podcastSortAsc = _sortAsc;
              PlayerSettings.setPodcastSortAsc(_sortAsc);
            } else {
              PlayerSettings.setLibrarySortAsc(_sortAsc);
            }
            if (_scrollController.hasClients) _scrollController.jumpTo(0);
            _loadPage();
          }
          Navigator.pop(ctx);
        },
        onFilterChanged: (
          filter, {
          String? genre,
          String? tag,
          String? filterValue,
          String? filterValueLabel,
          MissingMetadataField? missingMetadata,
        }) {
          Navigator.pop(ctx);
          _changeFilter(
            filter,
            genre: genre,
            tag: tag,
            filterValue: filterValue,
            filterValueLabel: filterValueLabel,
            missingMetadata: missingMetadata,
          );
        },
        onClearFilter: () {
          Navigator.pop(ctx);
          _changeFilter(LibraryFilter.none);
        },
        collapseSeries: _collapseSeries,
        onCollapseSeriesChanged: (value) {
          _loadGeneration++;
          setState(() {
            _collapseSeries = value;
            _items.clear();
            _page = 0;
            _hasMore = true;
            _isLoadingPage = false;
          });
          PlayerSettings.setCollapseSeries(value);
          if (_scrollController.hasClients) _scrollController.jumpTo(0);
          _loadPage();
        },
        isPodcastLibrary: context.read<LibraryProvider>().isPodcastLibrary,
        canAccessExplicitContent:
            context.read<AuthProvider>().canAccessExplicitContent,
        // Browsers block Audible's catalog API (no CORS), so the series scan
        // can't work on web - hide the entry there. The workspace has its
        // own button for it beside Sort.
        onUpcomingReleases: tab == LibraryTab.series && !kIsWeb && !isDesktopWorkspace(context)
            ? () {
                Navigator.pop(ctx);
                _openUpcomingReleases();
              }
            : null,
        // Audiobookshelf only lets users with update permission make
        // collections, and they hold books only; BookOrbit has no playlists.
        onNewCollection: tab == LibraryTab.lists &&
                !context.read<LibraryProvider>().isOffline &&
                !context.read<LibraryProvider>().isPodcastLibrary &&
                (ServerBackend.active.isBookOrbit || context.read<AuthProvider>().canUpdateMetadata)
            ? () {
                Navigator.pop(ctx);
                startNewList(context, playlist: false);
              }
            : null,
        onNewPlaylist: tab == LibraryTab.lists && !context.read<LibraryProvider>().isOffline && !ServerBackend.active.isBookOrbit
            ? () {
                Navigator.pop(ctx);
                startNewList(context, playlist: true);
              }
            : null,
        onNewSmartScope: tab == LibraryTab.lists && !context.read<LibraryProvider>().isOffline && ServerBackend.active.isBookOrbit
            ? () {
                Navigator.pop(ctx);
                SmartScopeEditorScreen.open(context);
              }
            : null,
        currentSeriesFilter: _seriesFilter,
        onSeriesFilterChanged: tab == LibraryTab.series
            ? (sf) {
                Navigator.pop(ctx);
                _changeSeriesFilter(sf);
              }
            : null,
      );
    // On a computer it opens where the mouse clicked, since the next click
    // is a choice inside it. On a phone it is a sheet.
    if (isDesktopWorkspace(context)) {
      showDesktopModalDialog(
        context: context,
        anchor: DesktopPointer.recentPress,
        maxWidth: 380,
        closeButton: false,
        builder: sheet,
      );
      return;
    }
    showAppSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: sheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final desktopWorkspace = isDesktopWorkspace(context);
    final glassPill = _glassPillInUse;
    if (glassPill) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncGlassPill());
    } else if (_glassPillSignature != null && NativeTabBar.sideways) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_glassPillInUse) _dropGlassPill();
      });
    }
    // The pill goes up beside the search box there, as in the workspace.
    final sideways = !desktopWorkspace && NativeTabBar.sideways;
    // The bars the reveal driver hides are the phone's; the desktop
    // workspace pins its header and has no floating pill.
    _revealDriver.setEnabled(!desktopWorkspace);
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    // Watch LibraryProvider so this screen rebuilds when the active library
    // or its data changes; the actual lib object is consumed inside
    // _buildHeaderSliver via context.watch.
    final libWatch = context.watch<LibraryProvider>();
    // Reload the grid when the offline state flips so it swaps between the full
    // library and the downloads-only offline view.
    if (libWatch.isOffline != _wasOffline) {
      _wasOffline = libWatch.isOffline;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _resetSelectionState();
          _items.clear();
          _page = 0;
          _hasMore = true;
          _isLoadingPage = false;
        });
        _resetLoadRetry();
        _loadPage();
      });
    }
    // A bar floating over the page (the Material 3 pill, or the iOS glass
    // bar) hands its slot height down as the body's bottom padding through
    // Scaffold.extendBody; the page runs under it, so anything the page pins
    // to its own bottom edge has to be lifted by that much or it ends up
    // behind the bar. This is the offset upstream's library page uses.
    final barRoom =
        NativeTabBar.overPage ? MediaQuery.paddingOf(context).bottom : 0.0;
    final hasTabs = _tabController != null && !_isInSearchMode;
    final auth = context.watch<AuthProvider>();
    final selectingAuthors = hasTabs && _currentTab == 2;
    final authorSelectionAvailable =
        selectingAuthors &&
        !libWatch.isOffline &&
        auth.canUpdateMetadata &&
        !_matchingAuthors;
    final bookSelectionAvailable =
        !libWatch.isOffline &&
        !_isInSearchMode &&
        (hasTabs ? _currentTab == 0 : _podcastView == 0);
    final selectionAvailable =
        authorSelectionAvailable || bookSelectionAvailable;
    if (!selectionAvailable && _selectionMode) _resetSelectionState();
    final selectableItems = selectionAvailable && _selectionMode
        ? _selectableVisibleItems()
        : const <Map<String, dynamic>>[];
    // Drop ids that scrolled out of the current filter so the count and the
    // select-all state always describe what is on screen.
    if (_selectionMode) {
      _selectedItemIds.retainAll(
        selectableItems.map((item) => item['id'] as String).toSet(),
      );
    }
    final selectableCount = selectableItems.length;

    return Scaffold(
      // 让内层 Scaffold 按键盘 inset 收缩：媒体库的浮动 tab 栏会跟着输入法
      // 上移（外层 AppShell 底栏仍在键盘后面，不会出现黑色底栏）。
      backgroundColor: DesktopWorkspaceScope.pageColorOf(context) ?? scaffoldBg,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: !_selectionMode
          ? null
          : authorSelectionAvailable
          ? _aboveBottomBar(DesktopBatchActionBar(
              selectedCount: _selectedItemIds.length,
              selectableCount: selectableCount,
              busy: _batchActionBusy,
              busyLabel: _authorMatchTotal > 0
                  ? '$_authorMatchPosition/$_authorMatchTotal'
                  : null,
              canQuickMatch: true,
              canMarkProgress: false,
              canDelete: false,
              onSelectAll: _toggleSelectAll,
              onClear: _clearSelection,
              onQuickMatch: () =>
                  _runBatchAction(() => _quickMatchAuthors(_selectedAuthors())),
              onMarkFinished: () {},
              onMarkUnfinished: () {},
              onDelete: () {},
            ))
          : bookSelectionAvailable
          ? _aboveBottomBar(DesktopBatchActionBar(
              selectedCount: _selectedItemIds.length,
              selectableCount: selectableCount,
              busy: _batchActionBusy,
              busyLabel: _bookMatchProgress,
              canQuickMatch: _canQuickMatchBooks(auth, libWatch),
              canMarkProgress: !libWatch.isPodcastLibrary,
              canDelete: auth.canDelete,
              actions: libWatch.selectedLibraryId == ApiService.bookDockLibraryId
                  ? _dockBatchActions()
                  : null,
              canDownload: !AppPlatform.lacksDownloads && !libWatch.isPodcastLibrary,
              onSelectAll: _toggleSelectAll,
              onClear: _clearSelection,
              onDownload: () => _runBatchAction(
                () => DesktopBatchActions.download(
                  context,
                  _selectableVisibleItems()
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
            ))
          : null,
      body: Stack(
        children: [
          if (!flatNotifier.value)
            OverflowBox(
              maxHeight: MediaQuery.sizeOf(context).height,
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height,
                width: double.infinity,
                child: const CoverGlow(),
              ),
            ),
          SafeArea(
            // Lists run on underneath the tabs, the same switch the stats page
            // uses. With the floating pill the Scaffold's extendBody hands the
            // page a bottom padding equal to the pill's whole slot (76dp); a
            // SafeArea that consumed it would lift the whole grid by that much
            // and leave an empty band under the covers that reads as a bar
            // sitting behind the pill. The grid's own bottom padding keeps the
            // last row clear of it instead.
            bottom: !NativeTabBar.overPage,
            // Per-tab CustomScrollView with its own SliverAppBar(floating, snap)
            // for the header. No NestedScrollView coordinator in the scroll
            // path, which makes scrolling noticeably smoother. The reveal
            // driver is fed by a single NotificationListener at this level so
            // the bottom nav stays in sync regardless of which tab is active.
            child: Stack(
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n is ScrollUpdateNotification) {
                      _revealDriver.noteScroll(
                        n.scrollDelta ?? 0,
                        n.metrics.pixels,
                      );
                    } else if (n is ScrollEndNotification) {
                      _revealDriver.settle();
                    }
                    return false;
                  },
                  child: Builder(
                    builder: (ctx) {
                      return _isInSearchMode
                          ? _buildSearchResults(
                              cs,
                              tt,
                              l,
                              _buildHeaderSliver(context, useSharedFocus: true),
                            )
                          : hasTabs
                          ? _buildTabbedContent(cs, tt)
                          : AnimatedBuilder(
                              animation: _tabAnimations,
                              // 内容作为 child 传入，动画帧只重建位移/透明度这一层。
                              child: _podcastView == 1
                                  ? PodcastEpisodeFeed(
                                      key: ValueKey(
                                        'epfeed-${libWatch.selectedLibraryId}',
                                      ),
                                      libraryId:
                                          libWatch.selectedLibraryId ?? '',
                                      headerSliver: _buildHeaderSliver(
                                        context,
                                        useSharedFocus: true,
                                      ),
                                    )
                                  : _buildGrid(
                                      _buildHeaderSliver(
                                        context,
                                        useSharedFocus: true,
                                      ),
                                    ),
                              builder: (context, child) {
                                return Transform.translate(
                                  offset: Offset(_tabDx, 0),
                                  child: Opacity(
                                    opacity: _tabTransition.value,
                                    child: child,
                                  ),
                                );
                              },
                            );
                    },
                  ),
                ),
                if (hasTabs && !_isInSearchMode && !desktopWorkspace && !glassPill && !sideways)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12 + barRoom,
                    child: ValueListenableBuilder<double>(
                      // With the floating pill this row comes and goes with
                      // it, so the two never sit at odds.
                      valueListenable: NativeTabBar.floatingPill
                          ? NativeTabBar.pillReveal
                          : _revealDriver.notifier,
                      // Translate only; skip the Opacity saveLayer that was
                      // forcing a per-frame re-raster of the BackdropFilter
                      // pill. Skip painting entirely once basically hidden.
                      builder: (_, scrolled, child) => _awayWhileSelecting((away) {
                        final reveal = scrolled * away;
                        if (reveal < 0.02) return const SizedBox.shrink();
                        return IgnorePointer(
                          ignoring: reveal < 0.5,
                          child: Transform.translate(
                            offset: Offset(0, (1 - reveal) * 80),
                            child: child,
                          ),
                        );
                      }),
                      child: RepaintBoundary(child: _buildFloatingTabBar(cs)),
                    ),
                  ),
                if (!hasTabs && !_isInSearchMode && !desktopWorkspace && !sideways)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12 + barRoom,
                    child: ValueListenableBuilder<double>(
                      valueListenable: NativeTabBar.floatingPill
                          ? NativeTabBar.pillReveal
                          : _revealDriver.notifier,
                      builder: (_, reveal, child) {
                        if (reveal < 0.02) return const SizedBox.shrink();
                        return IgnorePointer(
                          ignoring: reveal < 0.5,
                          child: Transform.translate(
                            offset: Offset(0, (1 - reveal) * 80),
                            child: child,
                          ),
                        );
                      },
                      child: RepaintBoundary(
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildPodcastViewPill(cs),
                              if (context.read<AuthProvider>().isAdmin) ...[
                                const SizedBox(width: 8),
                                _buildFloatingManageButton(cs),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The row at the bottom gives its place to the selection bar while books
  /// are being picked, sliding away as it does on a scroll.
  Widget _awayWhileSelecting(Widget Function(double shown) builder) =>
      TweenAnimationBuilder<double>(
        tween: Tween(end: _selectionMode ? 0 : 1),
        duration: paced(const Duration(milliseconds: 220)),
        curve: Curves.easeOutCubic,
        builder: (_, shown, __) => builder(shown),
      );

  /// The selection bar floats over the page, and so does a bottom bar that
  /// the page runs under, which the bar has to clear.
  Widget _aboveBottomBar(Widget bar) {
    if (!NativeTabBar.overPage) return bar;
    final media = MediaQuery.of(context);
    final under = media.padding.bottom - media.viewPadding.bottom;
    return under <= 0 ? bar : Padding(padding: EdgeInsets.only(bottom: under), child: bar);
  }

  /// Build the floating SliverAppBar header that goes at the top of each
  /// tab's CustomScrollView. Each tab in the IndexedStack gets its own
  /// instance — when [useSharedFocus] is true, the SearchBar inside binds to
  /// the screen-level [_focusNode] (so the active tab is the one that
  /// receives focus from taps and the Search app shortcut). Inactive tabs
  /// get a fresh internal FocusNode per SearchBar so they don't fight over
  /// the shared one.
  Widget _buildHeaderSliver(
    BuildContext context, {
    required bool useSharedFocus,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final lib = context.watch<LibraryProvider>();
    final allLibraries = lib.libraries;
    final hasMultipleLibraries = allLibraries.length > 1;
    // Batch selection is offered on the books grid and on the authors tab.
    // Authors need metadata permission (quick match writes to the server);
    // books only need to be online and out of search, where the visible list
    // is stable enough for select-all to mean something.
    final canSelectAuthors =
        _tabController != null &&
        _currentTab == 2 &&
        context.read<AuthProvider>().canUpdateMetadata &&
        !_matchingAuthors;
    final canSelectItems =
        !lib.isOffline &&
        !_isInSearchMode &&
        (canSelectAuthors ||
            (_tabController == null ? _podcastView == 0 : _currentTab == 0));
    final libraryName =
        lib.selectedLibrary?['name'] as String? ?? l.libraryFallback;
    final topInset = MediaQuery.paddingOf(context).top;
    final screenH = MediaQuery.sizeOf(context).height;
    // Over a window material the page is clear, so the header that stays
    // put blurs what scrolls under it in place of covering it.
    final clearPage = DesktopWorkspaceScope.pageColorOf(context) != null;
    // The web's frosted look does the same over a solid page, with more of
    // the page color kept since nothing lighter shows through from behind.
    final frostedHeader = clearPage || DesktopWorkspaceScope.frostOf(context);
    final headerBackground = frostedHeader
        ? _FrostedHeaderTint(
            color: scaffoldBg.withValues(alpha: clearPage ? 0.3 : 0.5),
            comesInOnScroll: clearPage,
          )
        : flatNotifier.value
        ? ColoredBox(color: scaffoldBg)
        : ClipRect(
            child: OverflowBox(
              maxHeight: screenH,
              minHeight: 0,
              alignment: Alignment.topCenter,
              child: Transform.translate(
                offset: Offset(0, -topInset),
                child: SizedBox(
                  height: screenH,
                  width: double.infinity,
                  child: ColoredBox(color: scaffoldBg, child: const CoverGlow()),
                ),
              ),
            ),
          );
    final desktop = isDesktopWorkspace(context);
    final sideways = !desktop && NativeTabBar.sideways;
    final statusIcon = OfflineStatusIcon(
      onTapWhenOnline: () {
        lib.setManualOffline(true);
        final dl = DownloadService();
        final player = AudioPlayerService();
        final itemId = player.currentItemId;
        final epId = player.currentEpisodeId;
        final dlKey = epId != null && itemId != null ? '$itemId-$epId' : itemId;
        if (dlKey == null || !dl.isDownloaded(dlKey)) player.stop();
      },
    );
    final actions = <Widget>[
      if (hasMultipleLibraries)
        GestureDetector(
          onTap: () => showLibraryPickerSheet(context, lib),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    lib.isPodcastLibrary
                        ? Icons.podcasts_rounded
                        : Icons.auto_stories_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: !sideways
                        ? 140
                        : MediaQuery.sizeOf(context).width < 740
                        ? 0
                        : 90,
                    ),
                    child: Text(
                      libraryName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      // Holds the row at the select button's height on
      // tabs without it, so the search bar doesn't jump.
      if (!canSelectItems)
        SizedBox(
          height: 48 + Theme.of(context).visualDensity.baseSizeAdjustment.dy,
        ),
      if (canSelectItems)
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
    ];
    return SliverAppBar(
      floating: !desktop,
      snap: !desktop,
      pinned: desktop,
      // primary: false disables Material's automatic status
      // bar padding so the header doesn't get inset twice
      // (we already wrap the whole NestedScrollView in
      // SafeArea above).
      primary: false,
      toolbarHeight: sideways
          ? (_isInSearchMode
                ? 72
                : (_filter != LibraryFilter.none || _seriesFilter != SeriesFilter.none)
                ? 116
                : 104)
          : _isInSearchMode
          ? 112
          : desktop
          ? 176
          : ((_filter != LibraryFilter.none ||
                    _seriesFilter != SeriesFilter.none)
                ? 164
                : 152),
      backgroundColor: frostedHeader ? Colors.transparent : scaffoldBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      // The bar is laid out loosely, so the header fills its full height
      // itself rather than leaving a bare strip under the count row.
      flexibleSpace: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: headerBackground),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!sideways)
                  AbsorbPageHeader(title: l.libraryTitle, trailing: statusIcon, actions: actions),
                Builder(
                  builder: (context) {
                    final searchBar = SearchBar(
                      // Same GlobalKey on whichever SearchBar gets the shared
                      // focus, so when _isInSearchMode toggles and the tree
                      // swaps from tabbed -> search results, Flutter re-parents
                      // the existing Element instead of destroying and
                      // recreating it. Keeps focus + keyboard alive.
                      key: useSharedFocus ? _searchBarKey : null,
                      controller: _searchController,
                      // Only the active tab's SearchBar binds to the screen-
                      // level focus node. Inactive tabs' SearchBars use their
                      // own internal focus so multiple instances in the
                      // IndexedStack don't fight over the same FocusNode (the
                      // bug that left tap-to-focus dead until you switched
                      // libraries to force a state reset).
                      focusNode: useSharedFocus ? _focusNode : null,
                      hintText: lib.isPodcastLibrary
                          ? l.librarySearchShowsHint
                          : l.librarySearchBooksHint,
                      leading: const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.search_rounded),
                      ),
                      trailing: [
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                              _focusNode.unfocus();
                            },
                          ),
                      ],
                      onChanged: _onSearchChanged,
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8),
                      ),
                      side: WidgetStatePropertyAll(
                        BorderSide(color: cs.onSurface.withValues(alpha: 0.08)),
                      ),
                    );
                    if (sideways) {
                      // One line for all of it, with so little height.
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: SizedBox(
                          height: 56,
                          child: CustomMultiChildLayout(
                            delegate: _HeaderLine(),
                            children: [
                              LayoutId(id: _HeaderLine.search, child: Center(child: searchBar)),
                              if (_tabController != null && !_isInSearchMode)
                                LayoutId(id: _HeaderLine.pill, child: _buildFloatingTabBar(cs, floating: false))
                              else if (lib.isPodcastLibrary && !_isInSearchMode)
                                LayoutId(
                                  id: _HeaderLine.pill,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 8,
                                    children: [
                                      Flexible(child: _buildPodcastViewPill(cs, floating: false)),
                                      if (context.read<AuthProvider>().isAdmin) _buildFloatingManageButton(cs),
                                    ],
                                  ),
                                ),
                              LayoutId(
                                id: _HeaderLine.actions,
                                child: Row(mainAxisSize: MainAxisSize.min, children: [statusIcon, ...actions]),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    if (!desktop) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: searchBar,
                      );
                    }
                    // Desktop: the tab pill sits next to the search box.
                    final hasBookTabs =
                        _tabController != null && !_isInSearchMode;
                    final showsPodcastPill =
                        !hasBookTabs &&
                        lib.isPodcastLibrary &&
                        !_isInSearchMode;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Row(
                        children: [
                          Flexible(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: searchBar,
                            ),
                          ),
                          if (hasBookTabs) ...[
                            const SizedBox(width: 12),
                            _buildFloatingTabBar(cs, floating: false),
                          ],
                          if (showsPodcastPill) ...[
                            const SizedBox(width: 12),
                            _buildPodcastViewPill(cs, floating: false),
                            if (context.read<AuthProvider>().isAdmin) ...[
                              const SizedBox(width: 8),
                              _buildFloatingManageButton(cs),
                            ],
                          ],
                        ],
                      ),
                    );
                  },
                ),
                // Item count + filter badge row
                if (!_isInSearchMode)
                  desktop
                      ? _buildDesktopToolRow(cs, tt, l)
                      : _buildInfoRow(cs, tt, l),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Shows | Episodes switcher for podcast libraries, styled like the book
  // libraries' floating tab pills: one shared capsule slides between the two
  // labels instead of each button fading its own background.
  Widget _buildPodcastViewPill(ColorScheme cs, {bool floating = true}) {
    _scheduleMeasurePodcastPill();
    final l = AppLocalizations.of(context)!;
    final labels = [l.appShellShowsTab, l.libraryTabEpisodes];
    // Inline in the desktop header the pill is opaque: nothing scrolls under
    // it, so the blur would only cost a saveLayer.
    if (!floating) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: _podcastViewPillRow(cs, labels),
      );
    }
    return _floatingSurface(cs, child: _podcastViewPillRow(cs, labels));
  }

  /// What the pills floating over the library sit on: frosted glass, or
  /// under E-ink plain paper with a line around it, where a blur only smears.
  Widget _floatingSurface(
    ColorScheme cs, {
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(4),
    bool round = false,
  }) {
    final eink = PlayerSettings.einkMode;
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: eink ? cs.surface : cs.surface.withValues(alpha: 0.6),
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(24),
        border: Border.all(color: eink ? cs.outline : cs.outlineVariant.withValues(alpha: 0.25)),
      ),
      child: child,
    );
    if (eink) return surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: surface,
      ),
    );
  }

  Widget _podcastViewPillRow(ColorScheme cs, List<String> labels) {
    final desktop = isDesktopWorkspace(context);
    return Stack(
      key: _podcastPillBarKey,
      children: [
        if (_podcastPillWidth > 0)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: _podcastPillLeft,
            top: 0,
            bottom: 0,
            child: Container(
              width: _podcastPillWidth,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: Tints.soft),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(labels.length, (i) {
            final active = _podcastView == i;
            return GestureDetector(
              // The whole tab's visible area must be tappable, including padding.
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!active) {
                  _switchPodcastView(i);
                } else if (i == 0 && !desktop) {
                  // Re-tap on the active Shows pill opens the sort sheet,
                  // same as the book libraries' pills.
                  _showSortFilterSheet(
                    context,
                    cs,
                    Theme.of(context).textTheme,
                  );
                }
              },
              child: ExpressivePop(
                active: active,
                child: Container(
                  key: _podcastTabKeys[i],
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        labels[i],
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: active ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                      if (active && i == 0 && !desktop) ...[
                        const SizedBox(width: 4),
                        // 只淡入/缩放图标，不动布局宽度：胶囊是按最终布局测量的，
                        // 宽度动画会让它先量到中间值。
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: 1),
                          duration:
                              PlayerSettings.einkMode ||
                                  snappyTransitionsNotifier.value
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          builder: (context, t, child) => Opacity(
                            opacity: t,
                            child: Transform.scale(
                              scale: 0.85 + 0.15 * t,
                              child: child,
                            ),
                          ),
                          child: Icon(
                            Icons.sort_rounded,
                            size: 14,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _tabPillRow(ColorScheme cs, List<String> labels) {
    final desktop = isDesktopWorkspace(context);
    final pill = NativeTabBar.floatingPill;
    final barTheme = Theme.of(context).navigationBarTheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Stack(
        key: _pillBarKey,
        children: [
          if (_pillWidth > 0)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: _pillLeft,
              top: 0,
              bottom: 0,
              child: Container(
                width: _pillWidth,
                decoration: BoxDecoration(
                  // The same highlight the tab bar gives its selected tab.
                  color: pill
                      ? (barTheme.indicatorColor ?? cs.secondaryContainer)
                      : cs.primary.withValues(alpha: Tints.soft),
                  borderRadius: BorderRadius.circular(pill ? 100 : 20),
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(labels.length, (i) {
              final active = _currentTab == i;
              return GestureDetector(
                // The whole tab's visible area must be tappable, including padding.
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (active) {
                    if (desktop) return;
                    _showSortFilterSheet(
                      context,
                      cs,
                      Theme.of(context).textTheme,
                    );
                  } else {
                    _tabController?.animateTo(i);
                  }
                },
                child: ExpressivePop(
                  active: active,
                  child: Container(
                    key: _tabKeys[i],
                    padding: EdgeInsets.symmetric(
                      horizontal: pill ? 16 : 14,
                      vertical: pill ? 9 : 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          labels[i],
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: active ? cs.primary : cs.onSurfaceVariant,
                          ),
                        ),
                        if (active && !desktop) ...[
                          const SizedBox(width: 4),
                          // 只淡入/缩放图标，不动布局宽度：胶囊是按最终布局测量的，
                          // 宽度动画会让它先量到中间值。
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0, end: 1),
                            duration:
                                PlayerSettings.einkMode ||
                                    snappyTransitionsNotifier.value
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, child) => Opacity(
                              opacity: t,
                              child: Transform.scale(
                                scale: 0.85 + 0.15 * t,
                                child: child,
                              ),
                            ),
                            child: Icon(
                              Icons.sort_rounded,
                              size: 14,
                              color: cs.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _openUpcomingReleases() async {
    final saved = await PlayerSettings.getAudibleRegion();
    if (saved.isEmpty) {
      if (!mounted) return;
      final chosen = await showAudibleRegionPicker(context, currentRegion: '');
      if (chosen == null || !mounted) return;
      await PlayerSettings.setAudibleRegion(chosen);
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UpcomingReleasesScreen()),
    );
  }

  /// Inline tab row for the landscape / desktop header: the upstream look
  /// (each label marks itself), without the floating sliding capsule.
  Widget _tabInlineRow(ColorScheme cs, List<String> labels) {
    final desktop = isDesktopWorkspace(context);
    final barTheme = Theme.of(context).navigationBarTheme;
    final pill = NativeTabBar.floatingPill;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(labels.length, (i) {
          final active = _currentTab == i;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (active) {
                if (desktop) return;
                _showSortFilterSheet(context, cs, Theme.of(context).textTheme);
              } else {
                _tabController?.animateTo(i);
              }
            },
            child: ExpressivePop(
              active: active,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                padding: EdgeInsets.symmetric(
                  horizontal: active ? (pill ? 16 : 14) : 12,
                  vertical: pill ? 9 : 8,
                ),
                decoration: BoxDecoration(
                  color: !active
                      ? Colors.transparent
                      : (pill
                          ? (barTheme.indicatorColor ?? cs.secondaryContainer)
                          : cs.primary.withValues(alpha: Tints.soft)),
                  borderRadius: BorderRadius.circular(pill ? 100 : 20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      labels[i],
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? cs.primary : cs.onSurfaceVariant,
                      ),
                    ),
                    if (active && !desktop) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.sort_rounded, size: 14, color: cs.primary),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildFloatingTabBar(ColorScheme cs, {bool floating = true}) {
    // tab 栏每次构建后都补测一次胶囊：首次挂载、恢复上次的 tab、从播客库
    // 切回书籍库等场景下，_pillLeft/_pillWidth 还是旧值或 0。_measurePill
    // 只在位置/宽度真正变化时才 setState，量准之后不会反复触发重建。
    _scheduleMeasurePill();
    final l = AppLocalizations.of(context)!;
    final labels = [
      l.libraryTabLibrary,
      l.libraryTabSeries,
      l.libraryTabAuthors,
      l.libraryTabNarrators,
      l.libraryTabLists,
    ];
    // Inline in the landscape/desktop header: no outer centre/padding or
    // blur, so the layout allocates only the room the pills really use.
    if (!floating) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: _tabInlineRow(cs, labels),
      );
    }
    return Center(
      child: Padding(
        // Inset from the screen edges; the FittedBox below scales the whole
        // pill row down to fit this width so it never overflows on small or
        // zoomed/large-font screens.
        padding: const EdgeInsets.symmetric(horizontal: 16),
        // Beside the floating tab pill it is drawn as the same kind of pill.
        child: NativeTabBar.floatingPill
            ? Material(
                color: cs.surfaceContainerHigh.withValues(alpha: 0.94),
                elevation: 6,
                shadowColor: Colors.black,
                clipBehavior: Clip.antiAlias,
                shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.35))),
                child: Padding(padding: const EdgeInsets.all(5), child: _tabPillRow(cs, labels)),
              )
            : _floatingSurface(cs, child: _tabPillRow(cs, labels)),
      ),
    );
  }

  Widget _buildFloatingManageButton(ColorScheme cs) {
    return GestureDetector(
      onTap: () {
        final lib = context.read<LibraryProvider>().selectedLibrary;
        if (lib != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AdminPodcastsScreen(library: lib),
            ),
          );
        }
      },
      child: _floatingSurface(
        cs,
        padding: const EdgeInsets.all(8),
        round: true,
        child: Icon(Icons.settings_rounded, size: 16, color: cs.onSurfaceVariant),
      ),
    );
  }

  String _countLabel(AppLocalizations l) {
    String countText;
    switch (_currentTab) {
      case 1:
        countText = l.librarySeriesCount(_totalSeries);
        break;
      case 2:
        countText = l.libraryAuthorsCount(max(_totalAuthors, _authors.length));
        break;
      case 3:
        countText = l.libraryNarratorsCount(_narrators.length);
        break;
      case 4:
        countText = l.libraryListsCount(_collections.length, _playlists.length);
        break;
      default:
        final lib = context.read<LibraryProvider>();
        final visibleCount = _visibleLibraryItems(lib).length;
        final total =
            _filter == LibraryFilter.subscribed || _filter == LibraryFilter.following
                ? visibleCount
                : _totalItems;
        countText = isDesktopWorkspace(context) && visibleCount == total && !lib.isPodcastLibrary
            ? l.seriesBooksBookCount(total)
            : l.libraryBooksCount(visibleCount, total);
        break;
    }
    return countText;
  }

  /// Rows in place of cover tiles, in the workspace layout only. Narrators
  /// have no covers and are always a list.
  bool get _showsRows => _listView && isDesktopWorkspace(context);

  LibraryTab get _libraryTab => switch (_currentTab) {
    1 => LibraryTab.series,
    2 => LibraryTab.authors,
    3 => LibraryTab.narrators,
    4 => LibraryTab.lists,
    _ => LibraryTab.library,
  };

  (LibrarySort, bool) get _currentSort => switch (_currentTab) {
    1 => (_seriesSort, _seriesSortAsc),
    2 => (_authorSort, _authorSortAsc),
    3 => (_narratorSort, _narratorSortAsc),
    4 => (_listsSort, _listsSortAsc),
    _ => (_sort, _sortAsc),
  };

  /// The workspace layout's row under the search box: how many there are,
  /// then Sort, Filter and the grid or list switch.
  Widget _buildDesktopToolRow(ColorScheme cs, TextTheme tt, AppLocalizations l) {
    final podcasts = context.read<LibraryProvider>().isPodcastLibrary;
    final episodes = _tabController == null && podcasts && _podcastView == 1;
    final (sort, ascending) = _currentSort;
    final sortName = librarySortOptions(
      l,
      tab: _libraryTab,
      isPodcastLibrary: podcasts,
      inSeriesFilter: _filter == LibraryFilter.series,
    ).where((o) => o.$1 == sort).map((o) => o.$2).firstOrNull;
    final filterable = _currentTab == 0 || _currentTab == 1;
    final filterName = _currentTab == 1
        ? (_seriesFilter == SeriesFilter.none ? null : _seriesFilterLabelOf(l))
        : (_filter == LibraryFilter.none ? null : _filterLabelOf(l));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            if (!episodes)
              Text(
                _countLabel(l),
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            if (_currentTab == 2 && _matchingAuthors) ...[
              const SizedBox(width: 16),
              Text(
                _authorMatchTotal > 0
                    ? '${l.adminMatching} $_authorMatchPosition/$_authorMatchTotal'
                    : l.adminMatching,
                style: tt.labelMedium?.copyWith(color: cs.primary),
              ),
            ],
            const Spacer(),
            if (_currentTab == 1 && !kIsWeb) ...[
              _toolButton(
                cs,
                icon: Icons.travel_explore_rounded,
                label: l.librarySortFilterUpcomingReleases,
                tooltip: l.librarySortFilterUpcomingReleasesSubtitle,
                onTap: _openUpcomingReleases,
              ),
              const SizedBox(width: 8),
            ],
            if (!episodes) ...[
              _toolButton(
                cs,
                icon: Icons.sort_rounded,
                label: sortName ?? l.sort,
                tooltip: l.sort,
                trailing: sort == LibrarySort.random
                    ? null
                    : ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                onTap: () => _showSortFilterSheet(context, cs, tt, only: 0),
              ),
              if (filterable) ...[
                const SizedBox(width: 8),
                _toolButton(
                  cs,
                  icon: Icons.filter_list_rounded,
                  label: filterName ?? l.filter,
                  tooltip: l.filter,
                  active: filterName != null,
                  onTap: () => _showSortFilterSheet(context, cs, tt, only: 1),
                  onClear: filterName == null
                      ? null
                      : () => _currentTab == 1
                          ? _changeSeriesFilter(SeriesFilter.none)
                          : _changeFilter(LibraryFilter.none),
                ),
              ],
              if (_currentTab != 3) ...[
                const SizedBox(width: 8),
                _viewSwitch(cs, l),
              ],
            ],
            // Stands in for pull to refresh.
            if (!context.read<LibraryProvider>().isOffline) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: l.refreshTooltip,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                onPressed: _refreshingTab
                    ? null
                    : () async {
                        setState(() => _refreshingTab = true);
                        try {
                          await _refreshCurrentTab();
                        } finally {
                          if (mounted) setState(() => _refreshingTab = false);
                        }
                      },
                icon: RefreshSpinIcon(
                  busy: _refreshingTab,
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolButton(
    ColorScheme cs, {
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback onTap,
    IconData? trailing,
    bool active = false,
    VoidCallback? onClear,
  }) {
    final color = active ? cs.primary : cs.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? cs.primary.withValues(alpha: Tints.soft)
            : cs.surfaceContainerLow,
        shape: StadiumBorder(
          side: active
              ? BorderSide.none
              : BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 36,
            padding: EdgeInsets.only(left: 14, right: onClear != null ? 6 : 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: active ? cs.primary : cs.onSurface,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 6),
                  Icon(trailing, size: 15, color: color),
                ],
                if (onClear != null) ...[
                  const SizedBox(width: 2),
                  InkResponse(
                    onTap: onClear,
                    radius: 14,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(Icons.close_rounded, size: 16, color: color),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewSwitch(ColorScheme cs, AppLocalizations l) {
    Widget half(bool list, IconData icon, String tooltip) {
      final active = _listView == list;
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: active
              ? null
              : () {
                  setState(() => _listView = list);
                  PlayerSettings.setLibraryListView(list);
                },
          child: Container(
            width: 42,
            height: 36,
            color: active ? cs.primary.withValues(alpha: Tints.soft) : null,
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: active ? cs.primary : cs.onSurfaceVariant),
          ),
        ),
      );
    }

    return Material(
      color: cs.surfaceContainerLow,
      shape: StadiumBorder(
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          half(false, Icons.grid_view_rounded, l.libraryViewGrid),
          half(true, Icons.view_list_rounded, l.libraryViewList),
        ],
      ),
    );
  }

  Widget _buildInfoRow(ColorScheme cs, TextTheme tt, AppLocalizations l) {
    final countText = _countLabel(l);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          if (_currentTab == 0 && _filter != LibraryFilter.none) ...[
            GestureDetector(
              onTap: () => _changeFilter(LibraryFilter.none),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: Tints.soft),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.filter_list_rounded,
                      size: 14,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _filterLabelOf(l),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.close_rounded, size: 14, color: cs.primary),
                  ],
                ),
              ),
            ),
          ],
          if (_currentTab == 1 && _seriesFilter != SeriesFilter.none) ...[
            GestureDetector(
              onTap: () => _changeSeriesFilter(SeriesFilter.none),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: Tints.soft),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.filter_list_rounded,
                      size: 14,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _seriesFilterLabelOf(l),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.close_rounded, size: 14, color: cs.primary),
                  ],
                ),
              ),
            ),
          ],
          if (_currentTab == 2 && _matchingAuthors)
            Text(
              _authorMatchTotal > 0
                  ? '${l.adminMatching} '
                        '$_authorMatchPosition/$_authorMatchTotal'
                  : l.adminMatching,
              style: tt.labelSmall?.copyWith(color: cs.primary),
            ),
          const Spacer(),
          if (_currentTab == 0) ...[
            Tooltip(
              message: _listView ? l.authorBooksGrid : l.authorBooksList,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _toggleListView,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Icon(
                    _listView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            countText,
            style: tt.labelSmall?.copyWith(
              color: cs.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  /// Switch the books tab between the cover grid and the list layout (cover
  /// on the left, title/details on the right), persisting the choice for the
  /// current library.
  void _toggleListView() {
    final libId = context.read<LibraryProvider>().selectedLibraryId;
    if (libId == null) return;
    final next = !_listView;
    setState(() => _listView = next);
    PlayerSettings.setLibraryListViewOverride(libId, next);
  }

  Widget _buildTabbedContent(ColorScheme cs, TextTheme tt) {
    // IndexedStack preserves each tab's scroll position when switching tabs.
    // Each tab gets its own SliverAppBar instance built fresh by
    // _buildHeaderSliver — only the active tab passes useSharedFocus: true so
    // the SearchBar inside binds to the screen-level _focusNode. Inactive
    // tabs' SearchBars use their own internal focus, avoiding the multi-bind
    // bug that left the search bar unresponsive on first tap.
    final effectiveTab = _currentTab;
    Widget headerFor(int i) =>
        _buildHeaderSliver(context, useSharedFocus: i == effectiveTab);
    // 方向性切换：旧内容向切换方向的反侧轻移并淡出，新内容从目标方向那一侧
    // 轻移回中心并淡入（透明度由 _tabTransition、位移由 _tabSlide 驱动）。
    // 位移只有 24dp，不整页横移，避免露边或掉帧；IndexedStack 的布局和滚动
    // 位置不受影响。浮动 tab 栏在切换层之外，换页时不会跟着闪。
    return AnimatedBuilder(
      animation: _tabAnimations,
      // 内容作为 child 传入，动画帧只重建位移/透明度这一层。
      child: CoverGridScope(
        // Beside a navigation rail the grid gets less than the screen's width.
        child: IndexedStack(
          index: effectiveTab,
          children: [
            _buildGrid(headerFor(0)),
            _buildSeriesGrid(headerFor(1)),
            _buildAuthorsGrid(headerFor(2)),
            _buildNarratorsGrid(headerFor(3)),
            _buildListsGrid(headerFor(4)),
          ],
        ),
      ),
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_tabDx, 0),
          child: Opacity(opacity: _tabTransition.value, child: child),
        );
      },
    );
  }

  Widget _buildListsGrid(Widget headerSliver) {
    final entries = _sortedLists();
    final loading = _listsLoadFuture != null;
    return LibraryListsTab(
      listView: _showsRows,
      entries: entries,
      // Only claim the library has none once a load has actually said so.
      isLoading: entries.isEmpty && loading && !_listsFailed,
      hasError: _listsFailed,
      onRetry: _refreshLists,
      coverAspectRatio: _coverAspectRatio,
      onOpenCollection: (c) {
        final id = c['id'] as String?;
        if (id != null && id.isNotEmpty)
          CollectionDetailSheet.show(context, id);
      },
      onOpenPlaylist: (p) {
        final id = p['id'] as String?;
        if (id != null && id.isNotEmpty) PlaylistDetailSheet.show(context, id);
      },
      onRefresh: _refreshLists,
      headerSliver: headerSliver,
      scrollController: _listsScrollController,
    );
  }

  // ── Pull-to-refresh ──
  Future<void> _refreshAll() async {
    final lib = context.read<LibraryProvider>();
    _resetLoadRetry();
    await lib.refresh();
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      if (_sort == LibrarySort.random) {
        _randomSeed = Random(_randomSeed).nextInt(100000);
      }
    });
    await _loadPage();
    _syncSearchIndex();
  }

  /// 用户主动刷新的时刻，把搜索索引整库重建一遍。
  ///
  /// 下拉表达的是"我现在就要最新的"，而探针只看总数、增量只看最近改动，都看不见
  /// 改名、改标签、删一本又加一本（总数不变）。所以这里走
  /// [BookSearchIndex.refresh] 整库重拉，代价是页数 × 100 条的流量。
  ///
  /// 它只影响下一次搜索的结果，不影响正在刷的这张列表，所以不等它、也不拦
  /// 刷新指示器。
  void _syncSearchIndex() {
    final api = context.read<AuthProvider>().apiService;
    final libId = context.read<LibraryProvider>().selectedLibraryId;
    if (api == null || libId == null) return;
    unawaited(BookSearchIndex().refresh(api, libId));
  }

  Future<void> _refreshCurrentTab() {
    if (_tabController == null) return _refreshAll();
    switch (_currentTab) {
      case 1:
        return _refreshSeries();
      case 2:
        return _refreshAuthors();
      case 3:
        return _refreshNarrators();
      case 4:
        return _refreshLists();
      default:
        return _refreshAll();
    }
  }

  Future<void> _refreshSeries() async {
    setState(() {
      _seriesItems.clear();
      _seriesPage = 0;
      _hasMoreSeries = true;
      _isLoadingSeriesPage = false;
    });
    await _loadSeriesPage();
    _syncSearchIndex();
  }

  Future<void> _refreshAuthors() async {
    _resetAuthors();
    await _loadAuthors();
    _syncSearchIndex();
  }

  // ═══════════════════════════════════════════════════════════════
  // LIBRARY TAB - BROWSE GRID
  // ═══════════════════════════════════════════════════════════════
  Widget _buildGrid(Widget headerSliver) {
    final lib = context.watch<LibraryProvider>();
    return LibraryBooksTab(
      items: _visibleLibraryItems(lib),
      isLoadingPage: _isLoadingPage,
      hasMore: _hasMore,
      loadFailed: _loadFailed,
      filter: _filter,
      genreFilter: _genreFilter,
      tagFilter: _tagFilter,
      isPodcastLibrary: context.read<LibraryProvider>().isPodcastLibrary,
      rectangleCovers: _rectangleCovers,
      showSubtitles: _showSubtitles,
      listView: _listView,
      coverAspectRatio: _coverAspectRatio,
      onRefresh: _refreshAll,
      onClearFilter: () => _changeFilter(LibraryFilter.none),
      headerSliver: headerSliver,
      scrollController: _scrollController,
      onLoadMore: _loadPage,
      selectionMode: _selectionMode && (_tabController == null || _currentTab == 0),
      selectedItemIds: _selectedItemIds,
      onSelectionToggle: _toggleSelection,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // BATCH SELECTION
  // ═══════════════════════════════════════════════════════════════
  void _resetSelectionState() {
    _selectionMode = false;
    _batchActionBusy = false;
    _selectedItemIds.clear();
    _lastSelectedVisibleIndex = null;
  }

  void _clearSelection() {
    if (!_selectionMode && _selectedItemIds.isEmpty) return;
    setState(_resetSelectionState);
  }

  List<Map<String, dynamic>> _selectableVisibleItems() {
    if (_tabController != null && _currentTab == 2) {
      return _authors
          .where((author) => author['id'] is String)
          .toList(growable: false);
    }
    final lib = context.read<LibraryProvider>();
    return _visibleLibraryItems(lib)
        .where(
          (item) =>
              !item.containsKey('collapsedSeries') && item['id'] is String,
        )
        .toList();
  }

  void _toggleSelection(Map<String, dynamic> item, int visibleIndex) {
    final itemId = item['id'] as String?;
    if (itemId == null) return;
    // Shift-click extends the run on a hardware keyboard; plain taps toggle.
    final shiftPressed = HardwareKeyboard.instance.isShiftPressed;
    setState(() {
      _selectionMode = true;
      if (shiftPressed && _lastSelectedVisibleIndex != null) {
        final items = _selectableVisibleItems();
        final start = min(_lastSelectedVisibleIndex!, visibleIndex);
        final end = max(_lastSelectedVisibleIndex!, visibleIndex);
        for (var index = start; index <= end && index < items.length; index++) {
          final rangeItem = items[index];
          if (rangeItem.containsKey('collapsedSeries')) continue;
          final rangeId = rangeItem['id'] as String?;
          if (rangeId != null) _selectedItemIds.add(rangeId);
        }
      } else if (!_selectedItemIds.add(itemId)) {
        _selectedItemIds.remove(itemId);
      }
      _lastSelectedVisibleIndex = visibleIndex;
    });
  }

  void _toggleSelectAll() {
    final ids = _selectableVisibleItems()
        .map((item) => item['id'] as String)
        .toSet();
    setState(() {
      _selectionMode = true;
      if (ids.isNotEmpty && _selectedItemIds.containsAll(ids)) {
        _selectedItemIds.removeAll(ids);
      } else {
        _selectedItemIds.addAll(ids);
      }
      _lastSelectedVisibleIndex = null;
    });
  }

  Future<void> _runBatchAction(Future<bool?> Function() action) async {
    if (_batchActionBusy) return;
    // Anything that scrolled out of the filter since it was ticked is dropped,
    // so an action can never touch an item the user can no longer see.
    final visibleIds = _selectableVisibleItems()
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

  /// Book Dock files aren't books yet: they get filed, matched and removed
  /// the Book Dock's way, not marked finished or downloaded.
  List<BatchBarAction> _dockBatchActions() {
    final l = AppLocalizations.of(context)!;
    VoidCallback run(
      Future<bool?> Function(BuildContext, List<Map<String, dynamic>>,
              {void Function(int done, int total)? onProgress})
          action,
    ) =>
        () => _runBatchAction(() async {
              final ok = await action(
                context,
                _selectableVisibleItems()
                    .where((i) => _selectedItemIds.contains(i['id']))
                    .toList(),
                onProgress: (done, total) {
                  if (mounted) setState(() => _bookMatchProgress = '$done/$total');
                },
              );
              if (mounted) setState(() => _bookMatchProgress = null);
              return ok;
            });
    return [
      BatchBarAction(
          icon: Icons.library_add_rounded,
          tooltip: l.bookDockAddToLibrary,
          onPressed: run(BookDockBatch.addToLibrary)),
      BatchBarAction(
          icon: Icons.auto_fix_high_rounded,
          tooltip: l.bookDockUseFound,
          onPressed: run(BookDockBatch.useFoundDetails)),
      BatchBarAction(
          icon: Icons.travel_explore_rounded,
          tooltip: l.bookDockLookUpAgain,
          onPressed: run(BookDockBatch.lookUpAgain)),
      BatchBarAction(
          icon: Icons.delete_outline_rounded,
          tooltip: l.remove,
          danger: true,
          onPressed: run(BookDockBatch.remove)),
    ];
  }

  /// Audiobookshelf admins, and on BookOrbit anyone who may edit metadata.
  /// Book Dock files aren't books yet, so they can't be matched in bulk.
  bool _canQuickMatchBooks(AuthProvider auth, LibraryProvider lib) {
    if (lib.isPodcastLibrary) return false;
    if (auth.isAdmin) return true;
    return auth.isBookOrbit &&
        auth.canUpdateMetadata &&
        lib.selectedLibraryId != ApiService.bookDockLibraryId;
  }

  List<Map<String, dynamic>> _selectedAuthors() {
    return _authors
        .where((author) => _selectedItemIds.contains(author['id']))
        .toList(growable: false);
  }

  String _authorQuickMatchRegion(LibraryProvider lib) {
    final provider =
        lib.selectedLibrary?['provider']?.toString().toLowerCase() ?? '';
    if (!provider.startsWith('audible.')) return 'us';
    final region = provider.split('.').last.trim();
    return region.isEmpty ? 'us' : region;
  }

  /// Quick-match authors one at a time. There is no batch author endpoint, so
  /// this walks the list and reports a tally at the end; the tile shows a
  /// spinner on whichever author is in flight.
  Future<bool> _quickMatchAuthors(
    List<Map<String, dynamic>> authors, {
    bool allAuthors = false,
  }) async {
    if (authors.isEmpty) return false;
    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    final libraryId = lib.selectedLibraryId;
    if (api == null || libraryId == null || !auth.canUpdateMetadata) {
      return false;
    }

    final l = AppLocalizations.of(context)!;
    setState(() {
      _authorMatchPosition = 0;
      _authorMatchTotal = authors.length;
      _matchingAuthorId = null;
    });
    showOverlayToast(
      context,
      l.adminMatchingStarted(
        allAuthors
            ? l.libraryAuthorsCount(authors.length)
            : l.selectedCount(authors.length),
      ),
      icon: Icons.auto_fix_high_rounded,
    );

    final region = _authorQuickMatchRegion(lib);
    var found = 0;
    var updated = 0;
    var notFound = 0;
    var failed = 0;
    for (var index = 0; index < authors.length; index++) {
      final author = authors[index];
      final id = author['id']?.toString() ?? '';
      final name = author['name']?.toString().trim() ?? '';
      final asin = author['asin']?.toString().trim() ?? '';
      if (mounted) {
        setState(() {
          _matchingAuthorId = id.isEmpty ? null : id;
          _authorMatchPosition = index + 1;
        });
      }
      if (id.isEmpty || (asin.isEmpty && name.isEmpty)) {
        failed++;
        continue;
      }
      final result = await api.quickMatchAuthor(
        id,
        asin: asin.isEmpty ? null : asin,
        q: asin.isEmpty ? name : null,
        region: region,
      );
      if (result.found) {
        found++;
        if (result.updated) updated++;
      } else if (result.statusCode == 404) {
        notFound++;
      } else {
        failed++;
      }
    }

    if (!mounted) return failed < authors.length;
    setState(() => _matchingAuthorId = null);
    if (context.read<LibraryProvider>().selectedLibraryId == libraryId) {
      await _refreshAuthors();
    }
    if (!mounted) return failed < authors.length;

    final unchanged = found - updated;
    final summary = <String>[
      if (updated > 0) '${l.metadataUpdated} ($updated)',
      if (unchanged > 0) '${l.quickMatchNoUpdates} ($unchanged)',
      if (notFound > 0) '${l.authorNoMatchFound} ($notFound)',
      if (failed > 0) '${l.failedToUpdateMetadata} ($failed)',
    ];
    showOverlayToast(
      context,
      summary.join(' - '),
      icon: failed > 0
          ? Icons.error_outline_rounded
          : notFound > 0
          ? Icons.search_off_rounded
          : Icons.check_circle_outline_rounded,
    );
    return failed == 0 && notFound == 0;
  }

  Future<void> _quickMatchAllAuthors() async {
    if (_matchingAuthors || _batchActionBusy || _authors.isEmpty) return;
    final authors = List<Map<String, dynamic>>.from(_authors);
    setState(() => _matchingAuthors = true);
    await _quickMatchAuthors(authors, allAuthors: true);
    if (mounted) {
      setState(() {
        _matchingAuthors = false;
        _authorMatchPosition = 0;
        _authorMatchTotal = 0;
      });
    }
  }

  List<Map<String, dynamic>> _visibleLibraryItems(LibraryProvider lib) {
    if (_filter != LibraryFilter.subscribed) return _items;
    return _items.where((item) {
      final id = item['id'] as String?;
      return id != null && lib.isPodcastSubscribed(id);
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════
  // SERIES TAB - GRID
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSeriesGrid(Widget headerSliver) {
    return LibrarySeriesTab(
      listView: _showsRows,
      seriesItems: _seriesItems,
      isLoadingSeriesPage: _isLoadingSeriesPage,
      hasMoreSeries: _hasMoreSeries,
      rectangleCovers: _rectangleCovers,
      coverAspectRatio: _coverAspectRatio,
      onRefresh: _refreshSeries,
      headerSliver: headerSliver,
      scrollController: _seriesScrollController,
      onLoadMore: _loadSeriesPage,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // AUTHORS TAB - GRID
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAuthorsGrid(Widget headerSliver) {
    return LibraryAuthorsTab(
      listView: _showsRows,
      authors: _authors,
      isLoadingAuthors: _isLoadingAuthors,
      authorsLoaded: _authorsLoaded,
      hasMore: _hasMoreAuthors,
      onLoadMore: _loadAuthors,
      onRefresh: _refreshAuthors,
      headerSliver: headerSliver,
      scrollController: _authorsScrollController,
      selectionMode: _selectionMode && _currentTab == 2,
      selectedAuthorIds: _selectedItemIds,
      matchingAuthorId: _matchingAuthorId,
      onSelectionToggle: _toggleSelection,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // NARRATORS TAB - GRID
  // ═══════════════════════════════════════════════════════════════
  Future<void> _refreshNarrators() async {
    setState(() {
      _narrators.clear();
      _narratorCounts = {};
      _narratorsLoaded = false;
      _isLoadingNarrators = false;
    });
    await _loadNarrators();
  }

  Widget _buildNarratorsGrid(Widget headerSliver) {
    return LibraryNarratorsTab(
      narrators: _narrators,
      narratorCounts: _narratorCounts,
      isLoading: _isLoadingNarrators,
      loaded: _narratorsLoaded,
      onRefresh: _refreshNarrators,
      headerSliver: headerSliver,
      scrollController: _narratorsScrollController,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // SEARCH RESULTS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildSearchResults(
    ColorScheme cs,
    TextTheme tt,
    AppLocalizations l,
    Widget headerSliver,
  ) {
    final injector = headerSliver;
    if (_isSearching) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          injector,
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (!_hasSearched) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          injector,
          const SliverToBoxAdapter(child: SizedBox.shrink()),
        ],
      );
    }
    final auth = context.read<AuthProvider>();
    final libProv = context.read<LibraryProvider>();
    final isPodcast = libProv.isPodcastLibrary;
    final showPodcastLookup = isPodcast && auth.isAdmin;
    if (_searchBookResults.isEmpty &&
        _searchSeriesResults.isEmpty &&
        _searchAuthorResults.isEmpty &&
        _searchNarratorResults.isEmpty &&
        _searchEpisodeResults.isEmpty &&
        _searchTagResults.isEmpty &&
        _searchGenreResults.isEmpty) {
      final showBookRequestCta = _bookRequestsOn && !libProv.isPodcastLibrary;
      final showRmabCta = !showBookRequestCta && _rmabConfigured && !libProv.isPodcastLibrary;
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          injector,
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 48,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l.libraryNoResults,
                    style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  if (showPodcastLookup) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.podcasts_rounded, size: 18),
                      label: Text(
                        l.adminPodcastsSearchItunesFor(
                          _searchController.text.trim(),
                        ),
                      ),
                      onPressed: _openPodcastLookup,
                    ),
                  ] else if (showBookRequestCta) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: Text(l.breqLibraryCta),
                      onPressed: _openBookRequests,
                    ),
                  ] else if (showRmabCta) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: Text(l.rmabRequestCta),
                      onPressed: () {
                        final q = _searchController.text.trim();
                        debugPrint('[RMAB] library CTA tapped (query="$q")');
                        showRmabSearchResultsSheet(context, initialQuery: q);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    final children = <Widget>[
      // ─── BOOKS / SHOWS (only title matches) ───
      if (_searchBookResults.isNotEmpty) ...[
        ...() {
          final query = _searchController.text.trim().toLowerCase();
          final titleMatches = _searchBookResults.where((result) {
            // Fuzzy index results carry their own title-match flag; fall back
            // to a substring check for server/podcast results.
            final tm = result['_titleMatch'];
            if (tm is bool) return tm;
            final item = result['libraryItem'] as Map<String, dynamic>? ?? {};
            final media = item['media'] as Map<String, dynamic>? ?? {};
            final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
            final title = (metadata['title'] as String? ?? '').toLowerCase();
            return title.contains(query);
          }).toList();
          if (titleMatches.isEmpty) return <Widget>[];
          return <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(
                isPodcast ? l.librarySearchShows : l.librarySearchBooks,
                style: tt.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            ...titleMatches.map((result) {
              final item = result['libraryItem'] as Map<String, dynamic>? ?? {};
              return BookResultTile(
                item: item,
                serverUrl: auth.serverUrl,
                token: auth.token,
                onOpen: () => unawaited(_exitSearchAfterOpen()),
              );
            }),
          ];
        }(),
      ],

      // ─── EPISODES ───
      if (_searchEpisodeResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            _searchBookResults.isNotEmpty ? 20 : 8,
            4,
            8,
          ),
          child: Text(
            l.librarySearchEpisodes,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchEpisodeResults.map((result) {
          return EpisodeResultTile(
            show: result['show']!,
            episode: result['episode']!,
            serverUrl: auth.serverUrl,
            token: auth.token,
          );
        }),
      ],

      // ─── SERIES ───
      if (_searchSeriesResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            _searchBookResults.isNotEmpty ? 20 : 8,
            4,
            8,
          ),
          child: Text(
            l.librarySearchSeries,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchSeriesResults.map((result) {
          final seriesData = result['series'] as Map<String, dynamic>? ?? {};
          final books = result['books'] as List<dynamic>? ?? [];
          return SeriesResultCard(
            series: seriesData,
            books: books,
            serverUrl: auth.serverUrl,
            token: auth.token,
          );
        }),
      ],

      // ─── AUTHORS ───
      if (_searchAuthorResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            (_searchBookResults.isNotEmpty || _searchSeriesResults.isNotEmpty)
                ? 20
                : 8,
            4,
            8,
          ),
          child: Text(
            l.librarySearchAuthors,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchAuthorResults.map((result) {
          final authorData =
              result['author'] as Map<String, dynamic>? ??
              result as Map<String, dynamic>;
          return AuthorResultTile(
            author: authorData,
            serverUrl: auth.serverUrl,
            token: auth.token,
          );
        }),
      ],

      // ─── NARRATORS ───
      if (_searchNarratorResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            (_searchBookResults.isNotEmpty ||
                    _searchSeriesResults.isNotEmpty ||
                    _searchAuthorResults.isNotEmpty)
                ? 20
                : 8,
            4,
            8,
          ),
          child: Text(
            l.libraryTabNarrators,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchNarratorResults.map((name) => NarratorResultTile(name: name)),
      ],

      // ─── GENRES ───
      if (_searchGenreResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            (_searchBookResults.isNotEmpty ||
                    _searchSeriesResults.isNotEmpty ||
                    _searchAuthorResults.isNotEmpty ||
                    _searchNarratorResults.isNotEmpty)
                ? 20
                : 8,
            4,
            8,
          ),
          child: Text(
            l.librarySearchGenres,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchGenreResults.map(
          (name) =>
              GenreResultTile(name: name, onTap: () => _applyGenreFilter(name)),
        ),
      ],

      // ─── TAGS ───
      if (_searchTagResults.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            (_searchBookResults.isNotEmpty ||
                    _searchSeriesResults.isNotEmpty ||
                    _searchAuthorResults.isNotEmpty ||
                    _searchNarratorResults.isNotEmpty ||
                    _searchGenreResults.isNotEmpty)
                ? 20
                : 8,
            4,
            8,
          ),
          child: Text(
            l.librarySearchTags,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
        ..._searchTagResults.map(
          (name) =>
              TagResultTile(name: name, onTap: () => _applyTagFilter(name)),
        ),
      ],
      // ─── RMAB FOOTER (when results exist + RMAB configured) ───
      if (showPodcastLookup || ((_bookRequestsOn || _rmabConfigured) && !isPodcast)) ...[
        Padding(
          padding: const EdgeInsets.only(top: 28),
          child: Divider(color: cs.outlineVariant.withValues(alpha: 0.4)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
          child: Text(
            l.rmabSearchFooterPrompt,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: showPodcastLookup
                ? _openPodcastLookup
                : _bookRequestsOn
                ? _openBookRequests
                : () {
                    final q = _searchController.text.trim();
                    debugPrint('[RMAB] library footer CTA tapped (query="$q")');
                    showRmabSearchResultsSheet(context, initialQuery: q);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    showPodcastLookup
                        ? Icons.podcasts_rounded
                        : _bookRequestsOn
                        ? Icons.playlist_add_rounded
                        : Icons.menu_book_rounded,
                    size: 20,
                    color: cs.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      showPodcastLookup
                          ? l.adminPodcastsSearchItunesFor(
                              _searchController.text.trim(),
                            )
                          : _bookRequestsOn
                          ? l.breqFooterCta(_searchController.text.trim())
                          : l.rmabSearchFooterCta(
                              _searchController.text.trim(),
                            ),
                      style: tt.bodyMedium?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: cs.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ];

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        injector,
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          sliver: SliverList(delegate: SliverChildListDelegate(children)),
        ),
      ],
    );
  }
}

/// 一次服务端搜索的结果快照，供 [_LibraryScreenState._searchCache] 复用。
class _SearchCacheEntry {
  const _SearchCacheEntry({
    required this.books,
    required this.series,
    required this.authors,
    required this.at,
  });

  final List<dynamic> books;
  final List<dynamic> series;
  final List<dynamic> authors;
  final DateTime at;
}

/// The Library header on a phone on its side: the search box, the tab pill
/// and the buttons on one line. The box gives way first, then the pill.
/// The tint behind a frosted header. Over a clear page it comes in as the
/// list scrolls under, so a header with nothing beneath it matches the page.
class _FrostedHeaderTint extends StatelessWidget {
  const _FrostedHeaderTint({required this.color, required this.comesInOnScroll});

  final Color color;
  final bool comesInOnScroll;

  Widget _frost(double strength) {
    // At the top of the list the tint is fully transparent, but BackdropFilter
    // still reads and blurs the backdrop every frame (including the first
    // frame after unlock). Skip the whole layer when it would draw nothing.
    if (strength <= 0.01) return const SizedBox.shrink();
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: ColoredBox(color: color.withValues(alpha: color.a * strength)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = comesInOnScroll
        ? Scrollable.maybeOf(context)?.position
        : null;
    if (position == null) return _frost(1);
    return ListenableBuilder(
      listenable: position,
      builder: (context, _) => _frost(
        position.hasPixels ? (position.pixels / 40).clamp(0.0, 1.0) : 0,
      ),
    );
  }
}

class _HeaderLine extends MultiChildLayoutDelegate {
  static const search = 0, pill = 1, actions = 2;
  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final actionsSize = layoutChild(actions, BoxConstraints.loose(size));
    final least = size.width < 600 ? 96.0 : 130.0;
    var left = size.width - actionsSize.width - _gap;
    positionChild(actions, Offset(size.width - actionsSize.width, (size.height - actionsSize.height) / 2));
    if (hasChild(pill)) {
      final pillSize = layoutChild(
        pill,
        BoxConstraints(maxWidth: math.max(0, left - least - _gap), maxHeight: size.height),
      );
      left -= pillSize.width;
      positionChild(pill, Offset(left, (size.height - pillSize.height) / 2));
      left -= _gap;
    }
    layoutChild(search, BoxConstraints.tight(Size(math.max(0, left), size.height)));
    positionChild(search, Offset.zero);
  }

  @override
  bool shouldRelayout(_HeaderLine old) => false;
}
