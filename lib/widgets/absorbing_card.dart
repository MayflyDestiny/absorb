import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../l10n/app_localizations.dart';
import '../utils/cover_accent.dart';
import '../utils/series_id.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../screens/app_shell.dart';
import '../services/audio_player_service.dart';
import '../services/chapter_cache.dart';
import '../services/chapter_lookup.dart';
import '../services/cover_blur_cache.dart';
import '../services/cover_palette_cache.dart';
import '../services/download_service.dart';
import 'absorbing_shared.dart';
import 'ebook_router.dart';
import 'overlay_toast.dart';
import '../services/ebook_cache.dart';
import '../services/find_in_ebook.dart';
import '../services/lyrics_service.dart';
import '../services/scoped_prefs.dart';
import 'lyrics_overlay.dart';
import 'card_edge_progress_bar.dart';
import 'card_progress_bar.dart';
import 'card_playback_controls.dart';
import 'card_buttons.dart';
import 'expressive.dart';
import 'glass_look.dart';
import '../services/chromecast_service.dart';
import '../main.dart'
    show
        colorSourceNotifier,
        useColorEverywhereNotifier,
        manualSeedNotifier,
        manualColorScheme,
        snappyTransitionsNotifier,
        trueCoverColorsNotifier;
import '../utils/app_platform.dart';
import 'stable_cached_network_image.dart';

/// Backstop for a play request: the engine's own deadline is 45s, so anything
/// still pending after this is stuck, not slow.
const Duration _startBackstop = Duration(seconds: 60);

/// Where this card is being shown: in the row on the Absorbing page, or as
/// the full player on a route of its own (then it simply lays out at g = 1).
enum AbsorbingCardPresentation { card, fullScreen }

/// At or above this width the card lays its player out as a wide row.
const double kAbsorbingDesktopRowLayoutWidth = 760;

class AbsorbingCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final AudioPlayerService player;
  /// RepaintBoundary owned by the carousel, used to capture this card for the
  /// dismiss cross-fade before its list entry is removed.
  final GlobalKey? snapshotKey;
  /// Hands the captured card to the screen, which starts the cross-fade when
  /// the PageView actually swaps in the next card.
  final void Function(ui.Image image, Rect rect)? onRemovalSnapshot;
  final AbsorbingCardPresentation presentation;
  /// A copy shown in Settings to look at, not the book's card on the
  /// Absorbing page: it never stands in for that one.
  final bool preview;
  const AbsorbingCard({
    super.key,
    required this.item,
    required this.player,
    this.snapshotKey,
    this.onRemovalSnapshot,
    this.presentation = AbsorbingCardPresentation.card,
    this.preview = false,
  });

  /// Cards currently shown in the row, so the shell can grow one into the full
  /// player instead of opening a second copy of it.
  static final Map<String, AbsorbingCardState> _shown =
      <String, AbsorbingCardState>{};

  /// Grow this book's card into the full player when the card is on screen.
  /// Null otherwise; then [fullScreenRoute] slides a full-screen card up.
  static PageRoute<void>? routeFromCard(String itemId, String? episodeId) {
    final card = _shown[episodeId == null ? itemId : '$itemId-$episodeId'];
    if (card == null) return null;
    return card._openLiftRoute();
  }

  /// The card as the full player on its own, sliding up, for a book with no
  /// card on the Absorbing page to grow out of.
  static PageRoute<void> fullScreenRoute(
    Map<String, dynamic> item,
    AudioPlayerService player,
  ) =>
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 350),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => Material(
          type: MaterialType.transparency,
          child: AbsorbingCard(
            item: item,
            player: player,
            presentation: AbsorbingCardPresentation.fullScreen,
          ),
        ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      );

  @override
  State<AbsorbingCard> createState() => AbsorbingCardState();
}

class AbsorbingCardState extends State<AbsorbingCard>
    with AutomaticKeepAliveClientMixin {
  ColorScheme? _rawCoverScheme;
  Brightness? _coverBrightness; // brightness used to generate _coverScheme
  bool? _coverTrue; // the True cover colors setting it was made with

  /// Cover-derived scheme, unless a manual app color is set to apply everywhere.
  ColorScheme? get _coverScheme {
    if (colorSourceNotifier.value == 'manual' &&
        useColorEverywhereNotifier.value) {
      return manualColorScheme(
        manualSeedNotifier.value,
        Theme.of(context).brightness,
      );
    }
    return _rawCoverScheme;
  }

  ImageProvider? _coverProvider; // cached for re-deriving on theme change
  String? _coverProviderIdentity;
  bool _isStarting = false;
  List<dynamic>? _fetchedChapters;
  Map<String, dynamic>? _fetchedEbookFile;
  /// Full item payload once fetched. Handed to playItem as its snapshot so a
  /// first play can start from per-file URLs without a /play round-trip.
  Map<String, dynamic>? _fullItem;
  bool _refetchRetryScheduled = false;
  int _refetchIdleRetries = 0;
  // Server-change tick last acted on, so a same-id item_updated (e.g. an ebook
  // file added to this book) re-runs the full-item fetch. The card is kept
  // alive with a stable key, so without this it never picks up a server change.
  int? _lastSeenUpdatedAt;
  // The shelf item's updatedAt is usually present before the library registers
  // it. If both are absent at mount, the first later registration is a baseline,
  // not a server change; treating it as one used to reset the cover colours on
  // cold start.
  bool _updatedAtBaselineKnown = false;
  bool _refetchingItem = false;
  // Set when a server change lands mid-fetch, so the in-flight pass is followed
  // by one more instead of swallowing the update.
  bool _refetchQueued = false;
  // When this card last paid for a cache-bypassing full-item read. That read is
  // several MB on a thousand-file book, and the server's tick also moves on the
  // progress writes this app pushes itself (one real capture: the same 2.87 MB
  // item fetched twice back to back, then again on every tap). The floor keeps
  // a progress bump from buying a whole new copy; a genuine chapter edit is
  // still picked up by the next pass once it expires.
  DateTime? _lastForcedRefetchAt;
  static const _forcedRefetchCooldown = Duration(minutes: 3);
  // Automatic full-item refreshes are a fallback, not a startup cost: the
  // first pass is deferred this long so a cold start / unlock never pulls the
  // multi-MB item just because the server tick moved. While this book is the
  // one playing, the fallback comes sooner (the listener is actively using
  // it), but the persisted interval below still caps how often it is paid.
  Timer? _deferredItemRefresh;
  DateTime? _deferredRefreshAt;
  bool _deferredRefreshIntervalLimited = false;
  int _deferredRefreshGeneration = 0;
  bool _deferredRefreshScheduling = false;
  // Ten minutes is a freshness/payload balance: a chapter edit on the server
  // reaches the card without opening the detail sheet, while the persisted
  // interval keeps a tick that moves on every progress write from paying the
  // multi-MB item more than once per ten minutes.
  static const _deferredRefreshIdle = Duration(minutes: 10);
  static const _deferredRefreshPlaying = Duration(minutes: 1);
  static const _autoRefreshMinInterval = Duration(minutes: 10);
  String get _autoRefreshKey => 'bg_item_refresh_$_itemId';
  // How long a scheduled multi-MB read waits for a tap to claim the pipe. A
  // start fired mid-download has to share the tunnel with the item, which is
  // how one start ended up taking 4.3s the moment the item finished.
  static const _startQuietWindow = Duration(milliseconds: 1200);
  StreamSubscription<Duration>? _chapterTrackSub;
  int _lastChapterIdx = -1;
  CoverBlurLease? _blurLease; // Cached blurred background (owned by the cache)
  // 上一次落盘的模糊封面：当前 identity 还没稳定/模糊图还没好时先当首帧底图，
  // 让首帧直接是模糊封面，而不是主题色或提取色。
  CoverBlurLease? _placeholderBlurLease;
  String? _blurredCoverIdentity;
  String? _pendingBlurIdentity;
  // Mean brightness of the blurred cover's top strip, which is what the
  // progress row is drawn on. Null until the blur is ready, or when the card
  // isn't using the blurred background at all.
  double? _coverTopLuminance;
  // 封面平均色（落盘的 palette 缓存）。现在主要用于 gradient 背景模式；
  // 首帧占位色只在捕获时参考它，之后不再跟着它更新。
  Color? _coverAverageColor;
  /// 加载占位的固定底色。首帧捕获后不再随封面平均色/scheme 更新，
  /// 避免“淡黄占位 → 平均色变深/变棕 → 封面”这种中途换色。
  Color? _placeholderColor;
  List<String> _buttonOrder = PlayerSettings.defaultButtonOrder;
  int _buttonVisibleCount = PlayerSettings.defaultButtonVisibleCount;
  bool _iconsOnly = false;
  bool _moreInline = false;
  bool _rectangleCovers = false;
  bool _coverPlayButton = false;
  // TVs get the plain cover color: the blurred cover is too much for their
  // graphics to move smoothly.
  String _cardBackground = AppPlatform.isTv ? 'solid' : 'blurred';
  // 背景模式是异步读取的；读出之前先按默认的 blurred 预热模糊图，保证冷启动
  // 第一帧的封面占位/背景尽快拿到落盘的模糊图。
  bool _cardBackgroundReady = false;
  bool _speedAdjustedTime = false;
  double _progressTextScale =
      1.0; // elapsed/remaining/percent text size (GH #230)
  double _savedSpeed = 1.0; // per-book or default speed for inactive display
  final ValueNotifier<bool> _edgeBarExpanded = ValueNotifier(false);
  final FocusNode _tvPlayFocus = FocusNode(debugLabel: 'card play');

  @override
  bool get wantKeepAlive => true;

  String get _itemId => widget.item['id'] as String? ?? '';
  Map<String, dynamic> get _media =>
      widget.item['media'] as Map<String, dynamic>? ?? {};
  Map<String, dynamic> get _metadata =>
      _media['metadata'] as Map<String, dynamic>? ?? {};
  String get _title {
    final t = _metadata['title'] as String?;
    if (t != null && t.isNotEmpty) return t;
    return mounted ? AppLocalizations.of(context)!.unknown : 'Unknown';
  }

  String get _author => _metadata['authorName'] as String? ?? '';
  double get _duration => (_media['duration'] as num?)?.toDouble() ?? 0;
  // The freshest resolved version wins: the minified shelf item's inline
  // media.ebookFile is stale after a server-side default change (or an ebook
  // added/removed while the app is open), but _fetchedEbookFile was re-resolved
  // from the full item by the socket-triggered refetch. Preferring the inline
  // copy here is what kept Read/Read-along on the previous default.
  Map<String, dynamic>? get _ebookFile =>
      _fetchedEbookFile ?? (_media['ebookFile'] as Map<String, dynamic>?);
  String? get _ebookExt {
    final ext = ebookExt(_ebookFile);
    return ext.isEmpty ? null : ext;
  }

  List<dynamic> get _chapters {
    // Prefer fetched chapters (from full item or episode), fall back to inline data
    if (_fetchedChapters != null && _fetchedChapters!.isNotEmpty)
      return _fetchedChapters!;
    final inline = _media['chapters'] as List<dynamic>? ?? [];
    if (inline.isNotEmpty) return inline;
    // For podcast episodes, chapters live on the episode object
    final epChapters = _recentEpisode?['chapters'] as List<dynamic>? ?? [];
    if (epChapters.isNotEmpty) return epChapters;
    // For active podcast episodes, chapters come from the playback session
    if (_isActive && widget.player.chapters.isNotEmpty)
      return widget.player.chapters;
    return [];
  }

  bool get _isActive {
    if (widget.player.currentItemId != _itemId) return false;
    // For podcast episode cards, only active if the same episode is playing
    if (_episodeId != null && widget.player.currentEpisodeId != null) {
      return _episodeId == widget.player.currentEpisodeId;
    }
    return true;
  }

  bool get _isCastingThis {
    final cast = ChromecastService();
    return cast.isCasting && cast.castingItemId == _itemId;
  }

  bool get _isPlaybackActive => _isActive || _isCastingThis;
  bool get _isPodcastEpisode =>
      _isActive && widget.player.currentEpisodeId != null;

  // For inactive podcast show cards: recentEpisode is embedded in the continue-listening entity
  Map<String, dynamic>? get _recentEpisode =>
      widget.item['recentEpisode'] as Map<String, dynamic>?;

  /// Resolve full episode data for the current episode.
  // Episode ID: prefer recentEpisode, fall back to compound absorbing key
  String? get _episodeId {
    final re = _recentEpisode;
    if (re != null) return re['id'] as String?;
    // Compound absorbing keys are "showUUID-episodeId" (>36 chars)
    final absKey = widget.item['_absorbingKey'] as String?;
    if (absKey != null && absKey.length > 36) return absKey.substring(37);
    return null;
  }

  // Use episode duration for inactive podcast show cards (show duration is aggregate/incorrect)
  double get _effectiveDuration {
    if (!_isActive && _recentEpisode != null) {
      // Try top-level duration first, then audioFile.duration
      final epDur = (_recentEpisode!['duration'] as num?)?.toDouble();
      if (epDur != null && epDur > 0) return epDur;
      final audioFile = _recentEpisode!['audioFile'] as Map<String, dynamic>?;
      final afDur = (audioFile?['duration'] as num?)?.toDouble();
      if (afDur != null && afDur > 0) return afDur;
    }
    return _duration;
  }

  String? get _coverUrl => _resolveCoverUrl();

  String? _resolveCoverUrl() {
    final lib = context.read<LibraryProvider>();

    // Podcast episodes carry their own artwork - honour the player's resolved
    // URL so the cover matches the episode actually playing.
    if (_isPodcastEpisode) {
      final playingCover = widget.player.currentCoverUrl;
      if (playingCover != null && playingCover.isNotEmpty) {
        return playingCover;
      }
      final episodeLocal = _usableLocalCover(
        DownloadService().getInfo('$_itemId-$_episodeId').localCoverPath,
      );
      if (episodeLocal != null) return episodeLocal;
    }

    // A downloaded book's cover.jpg is rendered by the homescreen widget /
    // lockscreen, so it is guaranteed present and bytes if the record is marked
    // downloaded. However, DownloadService restores its records after the first
    // frame; preferring the local file made the card start on the shelf URL and
    // then switch to the local path, resetting the blur/palette and visibly
    // reloading the cover. While online, keep the shelf URL (it is prewarmed and
    // cached); use the local copy only when offline.
    final dl = DownloadService().getInfo(_itemId);
    final itemUpdatedAt = (widget.item['updatedAt'] as num?)?.toInt();
    final mapUpdatedAt = lib.itemUpdatedAt(_itemId);
    // Use the shelf item's ts from the first frame when possible: the library's
    // map can register it a frame later, and that URL/ts flip was resetting the
    // cover blur/palette on every cold start.
    final coverUpdatedAt =
        itemUpdatedAt != null &&
            (mapUpdatedAt == null || itemUpdatedAt >= mapUpdatedAt)
        ? itemUpdatedAt
        : mapUpdatedAt;
    final shelfUrl = lib.getCoverUrl(
      _itemId,
      width: 1200,
      updatedAt: coverUpdatedAt,
    );
    if (!lib.isOffline && shelfUrl != null && shelfUrl.isNotEmpty) {
      return shelfUrl;
    }
    if (dl.status == DownloadStatus.downloaded) {
      final local =
          _usableLocalCover(dl.localCoverPath) ??
          DownloadService().syncLocalCoverProbe(_itemId);
      if (local != null) return local;
    }
    if (shelfUrl != null && shelfUrl.isNotEmpty) return shelfUrl;

    final bookLocal = _usableLocalCover(
      DownloadService().getInfo(_itemId).localCoverPath,
    );
    if (bookLocal != null) return bookLocal;

    final playingCover = widget.player.currentCoverUrl;
    return (playingCover != null && playingCover.isNotEmpty)
        ? playingCover
        : null;
  }

  String? _usableLocalCover(String? path) {
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    if (file.lengthSync() == 0) return null;
    return path;
  }

  String? _coverIdentity(String? coverUrl, LibraryProvider lib) {
    if (coverUrl == null) return null;
    // 本地封面原地覆盖时路径不变，identity 里带上 mtime/size 才能让模糊背景
    // 和配色缓存跟着封面一起更新。
    return coverCacheIdentity(coverUrl);
  }

  String? _currentCoverIdentity() {
    final lib = context.read<LibraryProvider>();
    final coverUrl = _resolveCoverUrl();
    return _coverIdentity(coverUrl, lib);
  }

  /// 背景/封面占位共用的淡入时长：冷启动读盘时用 220ms 的交叉淡入，
  /// 避免纯色占位瞬间跳成图片。电子墨水/快速模式不做动画。
  Duration get _bgFadeDuration =>
      (PlayerSettings.einkMode || snappyTransitionsNotifier.value)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  /// 封面从模糊/渐变占位淡入的时长；电子墨水/快速模式直接切换，避免残影。
  Duration get _coverFadeDuration =>
      (PlayerSettings.einkMode || snappyTransitionsNotifier.value)
      ? Duration.zero
      : const Duration(milliseconds: 180);

  /// Keep the outgoing blurred bitmap as the crossfade base when the cover
  /// identity changes, instead of releasing it before the new blur is ready.
  void _parkCurrentBlurForCrossfade() {
    final old = _blurLease;
    if (old == null) return;
    _placeholderBlurLease?.release();
    _placeholderBlurLease = old;
    _blurLease = null;
    _blurredCoverIdentity = null;
  }

  /// 缺图/错误时的占位：固定占位色 + 缺图图标；如果这张封面还留着模糊图，
  /// 则把模糊图一起铺上（错误时也不至于变成空块）。
  Widget _coverMissingPlaceholder(ColorScheme cs) {
    final current = _blurLease;
    final placeholder = _placeholderBlurLease;
    // 无封面书的占位：标题色渐变 + 标题首字（头像风格），一眼能认出是哪本书。
    final initial = _title.isNotEmpty
        ? _title.characters.first.toUpperCase()
        : '';
    final soft = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_placeholderStart, _placeholderEnd],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (initial.isNotEmpty)
              Text(
                initial,
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
            const SizedBox(height: 6),
            Icon(
              Icons.auto_stories_rounded,
              size: 22,
              color: cs.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
    if (current == null && placeholder == null) return soft;
    return Stack(
      fit: StackFit.expand,
      children: [
        soft,
        if (placeholder != null)
          RawImage(
            image: placeholder.image,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        if (current != null)
          TweenAnimationBuilder<double>(
            key: ValueKey(
              'blur-ph-${_blurredCoverIdentity ?? current.hashCode}',
            ),
            tween: Tween<double>(begin: 0, end: 1),
            duration: _bgFadeDuration,
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(opacity: t, child: child),
            child: RawImage(
              image: current.image,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
      ],
    );
  }

  /// Upstream's placeholder pair: Material tonal container over the raised
  /// surface tone. On a card whose cover palette is known this follows that
  /// cover's own scheme, so the placeholder reads as the book's colour instead
  /// of an unrelated hue.
  List<Color> _tonalPlaceholderPair() {
    final cs = (PlayerSettings.einkMode ? null : _coverScheme) ??
        Theme.of(context).colorScheme;
    return [cs.primaryContainer, cs.surfaceContainerHighest];
  }

  /// A book with genuinely no cover (no blur lease, no cached blur, no URL):
  /// both the card background and the cover placeholder then show the tonal
  /// container pair instead of near-black grey.
  bool get _placeholderIsCoverless {
    return _blurLease == null &&
        _placeholderBlurLease == null &&
        _resolveCoverUrl() == null;
  }

  Color get _placeholderStart {
    if (_placeholderIsCoverless) return _tonalPlaceholderPair()[0];
    // With no cached average colour (a card beyond the prewarm window) use
    // the cover-derived tonal container, which stays lighter than the scrim.
    return _placeholderColor ?? _tonalPlaceholderPair()[0];
  }

  Color get _placeholderEnd {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_placeholderIsCoverless || _placeholderColor == null) {
      return _tonalPlaceholderPair()[1];
    }
    return Color.lerp(
      _placeholderStart,
      dark ? Colors.black : Colors.white,
      0.06,
    )!;
  }

  /// 封面区域的模糊底图：直接复用背景那张模糊封面，再慢慢淡入清晰封面。
  /// 没有模糊图时保持透明，让卡片背景占位透出来。
  Widget _buildCoverBlurBase() {
    final blur = _blurLease ?? _placeholderBlurLease;
    if (blur == null) return const SizedBox.expand();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        RawImage(
          image: blur.image,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        ),
        // 和背景模糊图一样压暗一点，清晰封面浮上来时不会显得突兀。
        ColoredBox(
          color: Colors.black.withValues(alpha: dark ? 0.16 : 0.06),
        ),
      ],
    );
  }

  /// 封面图片自身淡入：缓存命中/本地文件也能渐显，避免在某些情况下直接
  /// 弹出来（网络缓存命中时 CachedNetworkImage 的 fadeInDuration 不一定会生效，
  /// 本地 Image.file 则完全没有淡入）。
  Widget _fadeInCover(Widget child, String identity) {
    final duration = _coverFadeDuration;
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('cover-fade-$identity'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: child,
    );
  }

  @override
  void initState() {
    super.initState();
    // Baseline the server-change tick so only a CHANGE after mount re-fetches
    // (the initial fill is handled by _fetchChaptersIfNeeded below). Prefer the
    // shelf item's own updatedAt: the library may register it only a frame
    // later, and that first write must not look like a server cover change.
    final lib = context.read<LibraryProvider>();
    _lastSeenUpdatedAt = lib.itemUpdatedAt(_itemId) ??
        (widget.item['updatedAt'] as num?)?.toInt();
    _updatedAtBaselineKnown = _lastSeenUpdatedAt != null;
    _fetchChaptersIfNeeded();
    _startChapterTracking();
    ChromecastService().addListener(_onCastChanged);
    DownloadService().addListener(_onDownloadChanged);
    PlayerSettings.settingsChanged.addListener(_reloadButtonOrder);
    expressiveNotifier.addListener(_onExpressiveChanged);
    // The card reads the color-source settings as it draws (and keeps itself
    // alive), so a change to any of them has to repaint it right away.
    _colorSettings.addListener(_onColorSettings);
    _reloadButtonOrder();
    // AbsorbingScreen prewarms the first two cards' blurs before building them;
    // take a synchronous lease here so the very first frame is that blurred
    // cover instead of waiting for an async acquire.
    final coverUrl = _resolveCoverUrl();
    final identity = _coverIdentity(coverUrl, lib);
    if (identity != null) {
      final cached = CoverBlurCache.instance.lease(identity);
      if (cached != null) {
        _blurLease = cached;
        _blurredCoverIdentity = identity;
      }
    }
    // Cards beyond the prewarm window (±1/2) usually have no lease and are
    // already evicted from the 6-entry LRU, so they would paint with no
    // background at all. Generate this card's own copy instead of waiting for
    // a prewarm that will never come; acquire() de-duplicates against one.
    if (identity != null &&
        _blurLease == null &&
        coverUrl != null &&
        coverUrl.isNotEmpty) {
      unawaited(_loadBlurOnDemand(identity, coverUrl));
    }
    // 首帧底图：main() 已把上一次的模糊封面预加载到内存，这里同步取 lease，
    // 卡片第一帧就是模糊封面/背景；只有冷启动首次安装等没有缓存时才走异步。
    final cachedLatest = CoverBlurCache.instance.cachedLatestLeaseFor(
      _lyricsKey,
    );
    if (cachedLatest != null) {
      _placeholderBlurLease = cachedLatest;
    } else {
      unawaited(_loadPlaceholderBlur());

    if (AppPlatform.isTv && _fullScreen) {
      // Opened as the player on its own: the remote starts on play.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tvPlayFocus.requestFocus();
      });
    }
    }
    _registerShown();
    if (_fullScreen) {
      _wasPlayingHere = _isActive && widget.player.hasBook;
      widget.player.addListener(_onPlaybackMoved);
    }
  }

  /// Generates this card's blurred background when no prewarm reached it.
  Future<void> _loadBlurOnDemand(String identity, String coverUrl) async {
    final lib = context.read<LibraryProvider>();
    final ImageProvider provider = coverUrl.startsWith('/')
        ? FileImage(File(coverUrl))
        : CachedNetworkImageProvider(
            coverUrl,
            headers: lib.mediaHeaders,
            cacheKey: identity,
          );
    final lease = await CoverBlurCache.instance.acquire(provider, identity);
    if (!mounted || _blurLease != null) {
      lease?.release();
      return;
    }
    setState(() {
      _blurLease = lease;
      _blurredCoverIdentity = identity;
    });
  }

  Future<void> _loadPlaceholderBlur() async {
    final lease = await CoverBlurCache.instance.latestLeaseFor(_lyricsKey);
    if (!mounted || _blurLease != null) {
      lease?.release();
      return;
    }
    setState(() => _placeholderBlurLease = lease);
  }

  void _onSpeedMaybeChanged() => _loadSavedSpeed();

  /// Which library this card's item belongs to, for the per-library cover
  /// shape. The absorbing shelf item can be a lean/synthetic map without a
  /// libraryId (especially with merge on, where podcast items are pulled from
  /// other libraries), so fall back to the cached absorbing entry and then to
  /// the player when this is the item currently playing.
  String? _resolveLibraryId() {
    final direct = widget.item['libraryId'] as String?;
    if (direct != null && direct.isNotEmpty) return direct;
    final lib = context.read<LibraryProvider>();
    final epId = _episodeId;
    final key = epId != null ? '$_itemId-$epId' : _itemId;
    final cached = lib.absorbingItemCache[key]?['libraryId'] as String?;
    if (cached != null && cached.isNotEmpty) return cached;
    if (_itemId == widget.player.currentItemId)
      return widget.player.currentLibraryId;
    return null;
  }

  void _reloadCoverShape() {
    PlayerSettings.getRectangleCoversFor(_resolveLibraryId()).then((v) {
      if (mounted && v != _rectangleCovers)
        setState(() => _rectangleCovers = v);
    });
  }

  Future<void> _loadSavedSpeed() async {
    final bookSpeed = await PlayerSettings.getBookSpeed(_itemId);
    final speed = bookSpeed ?? await PlayerSettings.getDefaultSpeed();
    if (mounted && speed != _savedSpeed) setState(() => _savedSpeed = speed);
  }

  void _onExpressiveChanged() {
    if (mounted) setState(() {});
  }

  // The color settings the card reads while drawing, merged so one listener
  // covers them all.
  static final Listenable _colorSettings = Listenable.merge([
    colorSourceNotifier,
    useColorEverywhereNotifier,
    manualSeedNotifier,
    trueCoverColorsNotifier,
  ]);

  void _onColorSettings() {
    if (mounted) setState(() {});
  }

  String _buttonFill = PlayerSettings.cardButtonFill;

  void _reloadButtonOrder() {
    // The buttons read the fill themselves; the card only has to redraw them.
    if (mounted && PlayerSettings.cardButtonFill != _buttonFill) {
      setState(() => _buttonFill = PlayerSettings.cardButtonFill);
    }
    PlayerSettings.getCardButtonOrder().then((o) {
      if (mounted && o.join(',') != _buttonOrder.join(','))
        setState(() => _buttonOrder = o);
    });
    PlayerSettings.getCardButtonVisibleCount().then((c) {
      if (mounted && c != _buttonVisibleCount)
        setState(() => _buttonVisibleCount = c);
    });
    PlayerSettings.getCardIconsOnly().then((v) {
      if (mounted && v != _iconsOnly) setState(() => _iconsOnly = v);
    });
    PlayerSettings.getCardMoreInline().then((v) {
      if (mounted && v != _moreInline) {
        setState(() {
          _moreInline = v;
          if (v && !_buttonOrder.contains('_more')) {
            final insertAt =
                (_buttonVisibleCount >= 9 ? 8 : _buttonVisibleCount).clamp(
                  0,
                  _buttonOrder.length,
                );
            _buttonOrder.insert(insertAt, '_more');
            _buttonVisibleCount = (_buttonVisibleCount < 9
                ? _buttonVisibleCount + 1
                : 9);
            PlayerSettings.setCardButtonOrder(_buttonOrder);
            PlayerSettings.setCardButtonVisibleCount(_buttonVisibleCount);
          }
        });
      }
    });
    _reloadCoverShape();
    PlayerSettings.getCoverPlayButton().then((v) {
      if (mounted && v != _coverPlayButton)
        setState(() => _coverPlayButton = v);
    });
    PlayerSettings.getSpeedAdjustedTime().then((v) {
      if (mounted && v != _speedAdjustedTime)
        setState(() => _speedAdjustedTime = v);
    });
    PlayerSettings.getProgressTextScale().then((v) {
      if (mounted && v != _progressTextScale)
        setState(() => _progressTextScale = v);
    });
    PlayerSettings.getCardBackground().then((v) {
      if (AppPlatform.isTv) return;
      if (!mounted) return;
      if (v != _cardBackground) setState(() => _cardBackground = v);
      _cardBackgroundReady = true;
      if (v == 'blurred') _primeBlurFromCache();
    });
    _loadSavedSpeed();
  }

  void _onDownloadChanged() {
    if (!mounted) return;
    // 已下载封面的文件可能被原地替换（重新下载/清晰度升级）：路径不变，
    // 只有带 mtime/size 的 identity 会变。身份一变就丢掉旧的 blur/scheme，
    // 让 build 里的 fallback 重新走 _onCoverLoaded，按新身份重建背景。
    final lib = context.read<LibraryProvider>();
    final identity = _coverIdentity(_resolveCoverUrl(), lib);
    final previous = _blurredCoverIdentity ?? _coverProviderIdentity;
    if (identity != null && previous != null && identity != previous) {
      final brightness = Theme.of(context).brightness;
      final cachedScheme = CoverPaletteCache.instance.schemeFor(
        identity,
        brightness,
      );
      _parkCurrentBlurForCrossfade();
      _pendingBlurIdentity = null;
      _rawCoverScheme = cachedScheme;
      _coverBrightness = cachedScheme != null ? brightness : null;
      _coverTopLuminance = CoverPaletteCache.instance.luminanceFor(identity);
      _coverAverageColor = CoverPaletteCache.instance.averageColorFor(identity);
      _coverProvider = null;
      _coverProviderIdentity = null;
      // 新封面的模糊图可能已经在磁盘缓存里，立即起加载，不用等封面解码。
      _primeBlurFromCache();
    }
    setState(() {});
  }

  void _onCastChanged() {
    _startChapterTracking();
    if (mounted) setState(() {});
  }

  Future<void> _fetchChaptersIfNeeded() async {
    // Skip when the inline item already has both chapters and ebookFile
    final inlineEbook = _media['ebookFile'] as Map<String, dynamic>?;
    if (_chapters.isNotEmpty && inlineEbook != null) return;
    await _refetchItem();
  }

  /// Re-fetches the full item and applies whatever the card was missing.
  ///
  /// Split out of [_fetchChaptersIfNeeded] so a server-side change can force a
  /// re-read even when the card already has chapters: that "only fill the gaps"
  /// early-out is what kept a chapter list edited on the ABS web UI stale until
  /// the next cold start.
  Future<void> _refetchItem({
    bool forceChapters = false,
    int? serverUpdatedAt,
    bool allowBackgroundFetch = false,
  }) async {
    final auth = context.read<AuthProvider>();
    final api = auth.apiService;
    if (api == null) return;
    final refetchKey = _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
    if (!context.read<LibraryProvider>().isInAbsorbing(refetchKey)) {
      debugPrint(
        '[BgTrace] card refetch skip (not in absorbing) $refetchKey',
      );
      return;
    }
    // No entry log: this runs on every card rebuild for every absorbing item,
    // and only the outcome (cache hit / deferred / fetched) is worth a line.
    try {
      // Freshness gate for a forced read: when the copy we already hold is not
      // older than the server's change tick, there is nothing to fetch.
      // Checked in memory first - the tick also advances on progress writes,
      // and decoding the multi-MB disk copy on every such tick would jank the
      // card for nothing.
      if (forceChapters) {
        if (serverUpdatedAt != null) {
          final memoryTs = (_fullItem?['updatedAt'] as num?)?.toInt();
          if (memoryTs != null && memoryTs >= serverUpdatedAt) {
            debugPrint(
              '[BgTrace] card refetch skip (item current) item=$_itemId',
            );
            return;
          }
          // Another screen (the detail sheet) may have just fetched a newer
          // copy; its payload is still in memory, so adopting it is free.
          final recent = api.recentLibraryItem(_itemId);
          final recentTs = (recent?['updatedAt'] as num?)?.toInt();
          if (recent != null &&
              recentTs != null &&
              recentTs >= serverUpdatedAt) {
            debugPrint(
              '[BgTrace] card refetch adopted (recent item) item=$_itemId',
            );
            _applyFullItem(recent, forceEbook: true);
            return;
          }
          if (memoryTs == null) {
            final cached = await api.getCachedLibraryItem(_itemId);
            final diskTs = (cached?['updatedAt'] as num?)?.toInt();
            if (cached != null && diskTs != null && diskTs >= serverUpdatedAt) {
              debugPrint(
                '[BgTrace] card refetch skip (disk item current) '
                'item=$_itemId',
              );
              _applyFullItem(cached, forceEbook: true);
              return;
            }
          }
        }
        // Automatic refresh is a fallback, not a startup cost: defer it - a
        // tick that is not even known yet (the shelf data registers a moment
        // after mount) is no reason to pull the multi-MB copy either. The
        // detail sheet (immediate fetch) and the playing shortcut cover the
        // moments a listener actually needs fresh chapters.
        if (!allowBackgroundFetch) {
          _scheduleDeferredItemRefresh();
          debugPrint(
            '[BgTrace] card refetch deferred (low-frequency) item=$_itemId',
          );
          return;
        }
        // A background pass pays for the multi-MB copy at most this often, so
        // the server tick moving on progress writes can't re-download it.
        final lastAuto = await ScopedPrefs.getInt(_autoRefreshKey) ?? 0;
        final autoAgeMs =
            DateTime.now().millisecondsSinceEpoch - lastAuto;
        if (lastAuto > 0 &&
            autoAgeMs >= 0 &&
            autoAgeMs < _autoRefreshMinInterval.inMilliseconds) {
          debugPrint(
            '[BgTrace] card refetch skip (auto refresh recent) item=$_itemId',
          );
          // Keep a pass on the calendar for when the interval expires; the
          // tick that brought us here may be the only one for this change.
          _scheduleDeferredItemRefresh();
          return;
        }
      }
      // Disk copy first: it unlocks chapters immediately and is also where a
      // just-finished playback start wrote its item.
      if (!forceChapters) {
        final cached = await api.getCachedLibraryItem(_itemId);
        if (cached != null) {
          debugPrint('[BgTrace] card refetch cache hit item=$_itemId');
          _applyFullItem(cached, forceEbook: false);
          return;
        }
      }
      // Never start a multi-MB network read while playback owns the pipe
      // (start, buffer, seek, or the short settle window after them); retry
      // once audio is stable or paused.
      if (!widget.player.backgroundItemFetchAllowed) {
        debugPrint('[BgTrace] card refetch wait (audio busy) item=$_itemId');
        _scheduleRefetchWhenIdle(
          forceChapters: forceChapters,
          serverUpdatedAt: serverUpdatedAt,
          allowBackgroundFetch: allowBackgroundFetch,
        );
        return;
      }
      if (forceChapters) {
        // The server clock (updatedAt) advances on progress writes too, so a
        // bare tick comparison would buy a fresh multi-MB copy every few
        // seconds while listening. Cap how often that copy is paid for. The
        // window is stamped only after a successful read, so a canceled or
        // failed attempt can retry instead of sitting out ten minutes.
        final last = _lastForcedRefetchAt;
        if (last != null &&
            DateTime.now().difference(last) < _forcedRefetchCooldown) {
          debugPrint(
            '[BgTrace] card refetch skip (forced read '
            '${DateTime.now().difference(last).inSeconds}s ago) item=$_itemId',
          );
          return;
        }
      }
      // This refetch is scheduled by the same foreground (and by the progress
      // bumps of the previous tap) that puts a finger back on the play button,
      // so a tap often lands while the item is still downloading. On a
      // thousand-file book that download owns the tunnel and the first audio
      // bytes queue behind it. Give the tap the first claim; if a start does
      // begin, hand the pipe over and retry when it goes idle.
      await Future<void>.delayed(_startQuietWindow);
      if (!mounted) return;
      if (!widget.player.backgroundItemFetchAllowed) {
        debugPrint('[BgTrace] card refetch defer (audio busy) item=$_itemId');
        _scheduleRefetchWhenIdle(
          forceChapters: forceChapters,
          serverUpdatedAt: serverUpdatedAt,
          allowBackgroundFetch: allowBackgroundFetch,
        );
        return;
      }
      final fullItem = await api.fetchLibraryItemBackground(_itemId);
      if (fullItem == null) {
        // Another background transfer was in flight, or a playback start/stop
        // canceled this one. Try again when the pipe is free.
        debugPrint('[BgTrace] card refetch null/retry item=$_itemId');
        _scheduleRefetchWhenIdle(
          forceChapters: forceChapters,
          serverUpdatedAt: serverUpdatedAt,
          allowBackgroundFetch: allowBackgroundFetch,
        );
        return;
      }
      if (forceChapters) {
        _lastForcedRefetchAt = DateTime.now();
        if (allowBackgroundFetch) {
          await ScopedPrefs.setInt(
            _autoRefreshKey,
            DateTime.now().millisecondsSinceEpoch,
          );
        }
      }
      debugPrint('[BgTrace] card refetch applied item=$_itemId');
      _applyFullItem(fullItem, forceEbook: forceChapters);
    } catch (_) {}
  }

  /// Defers an automatic full-item refresh. A cold start, unlock or ordinary
  /// server tick only schedules this; the multi-MB body is paid for later, and
  /// only while the book is still on screen. While this book is playing the
  /// wait is short (the listener is actively using it), otherwise long.
  void _scheduleDeferredItemRefresh() {
    if (_deferredItemRefresh != null || _deferredRefreshScheduling) return;
    _deferredRefreshScheduling = true;
    unawaited(_scheduleDeferredItemRefreshAsync());
  }

  /// If an idle card begins playing after its deferred pass was already
  /// parked, shorten that wait to the playing interval so a chapter edit does
  /// not sit out the ten-minute idle window.
  void _shortenDeferredRefreshForPlaying() {
    if (!widget.player.isPlaying || widget.player.currentItemId != _itemId) {
      return;
    }
    final timer = _deferredItemRefresh;
    final at = _deferredRefreshAt;
    if (timer == null || at == null) return;
    // The wait is already capped by the automatic-refresh interval; shortening
    // to the playing delay would just be skipped and rescheduled on the next
    // build, churning a timer and a prefs read every position tick.
    if (_deferredRefreshIntervalLimited) return;
    if (!at.isAfter(DateTime.now().add(_deferredRefreshPlaying))) return;
    timer.cancel();
    _deferredItemRefresh = null;
    _deferredRefreshAt = null;
    _scheduleDeferredItemRefresh();
  }

  Future<void> _scheduleDeferredItemRefreshAsync() async {
    final generation = _deferredRefreshGeneration;
    try {
      var wait = (widget.player.currentItemId == _itemId &&
              widget.player.isPlaying)
          ? _deferredRefreshPlaying
          : _deferredRefreshIdle;
      // If an automatic pass already ran recently, wait out the remainder of
      // its interval. A skipped pass is not a dropped pass: without this a
      // one-off chapter edit arriving just after a pass could wait for the
      // next unrelated server tick.
      final lastAuto = await ScopedPrefs.getInt(_autoRefreshKey) ?? 0;
      var intervalLimited = false;
      if (lastAuto > 0) {
        final elapsedMs =
            DateTime.now().millisecondsSinceEpoch - lastAuto;
        // A clock moved backwards must not park the retry hours in the
        // future; in that case fall back to the normal deferral.
        if (elapsedMs >= 0) {
          final remaining = _autoRefreshMinInterval -
              Duration(milliseconds: elapsedMs);
          if (remaining > wait) {
            wait = remaining;
            intervalLimited = true;
          }
        }
      }
      if (!mounted ||
          generation != _deferredRefreshGeneration ||
          _deferredItemRefresh != null) {
        return;
      }
      _deferredItemRefresh = Timer(
        wait,
        () {
          _deferredItemRefresh = null;
          _deferredRefreshAt = null;
          _deferredRefreshIntervalLimited = false;
          if (!mounted) return;
          // A timer parked through a background stay must not fire the moment
          // the app comes back - that is exactly the foreground burst this
          // deferral exists to avoid. Wait another interval in the foreground.
          if (widget.player.isBackgrounded) {
            _scheduleDeferredItemRefresh();
            return;
          }
          final lib = context.read<LibraryProvider>();
          final key = _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
          if (!lib.isInAbsorbing(key)) return;
          final ts = lib.itemUpdatedAt(_itemId) ??
              (_fullItem?['updatedAt'] as num?)?.toInt();
          unawaited(
            _refetchItem(
              forceChapters: true,
              serverUpdatedAt: ts,
              allowBackgroundFetch: true,
            ),
          );
        },
      );
      _deferredRefreshAt = DateTime.now().add(wait);
      _deferredRefreshIntervalLimited = intervalLimited;
    } finally {
      if (generation == _deferredRefreshGeneration) {
        _deferredRefreshScheduling = false;
      }
    }
  }

  void _applyFullItem(
    Map<String, dynamic> fullItem, {
    required bool forceEbook,
  }) {
    if (!mounted) return;
    _fullItem = fullItem;
    final media = fullItem['media'] as Map<String, dynamic>? ?? {};
    // Cache ebookFile if the inline item didn't have it. resolveEbookFile
    // also covers supplementary-only books (audiobooks-only libraries
    // never set media.ebookFile).
    if (forceEbook || _fetchedEbookFile == null) {
      final ef = resolveEbookFile(fullItem);
      if (ef != null) setState(() => _fetchedEbookFile = ef);
    }
    // Books: chapters at media level
    var chapters = media['chapters'] as List<dynamic>? ?? [];
    // Podcasts: chapters on the specific episode
    if (chapters.isEmpty && _episodeId != null) {
      final episodes = media['episodes'] as List<dynamic>? ?? [];
      for (final ep in episodes) {
        if (ep is Map<String, dynamic> && ep['id'] == _episodeId) {
          chapters = ep['chapters'] as List<dynamic>? ?? [];
          break;
        }
      }
    }
    if (chapters.isNotEmpty) {
      unawaited(ChapterCache.write(
        _itemId,
        (fullItem['updatedAt'] as num?)?.toInt(),
        chapters,
      ));
      // Adopt only a genuine change. Most server updates are cover or
      // progress metadata; rebuilding the list (and re-deriving the player's
      // current-chapter latch) for those would be needless churn.
      if (ChapterLookup.equivalent(_chapters, chapters)) return;
      setState(() => _fetchedChapters = chapters);
      // Keep the live player in step so the chapter list the sheet reads
      // from player.chapters matches what the server now reports.
      if (_isActive) widget.player.adoptServerChapters(chapters);
    }
  }

  void _scheduleRefetchWhenIdle({
    bool forceChapters = false,
    int? serverUpdatedAt,
    bool allowBackgroundFetch = false,
  }) {
    // A chapter seek restarts the settle window, so keep retrying well past
    // the old one-minute cap; the card may stay audio-busy for a while.
    if (_refetchRetryScheduled || _refetchIdleRetries >= 60) return;
    _refetchRetryScheduled = true;
    Future<void>.delayed(const Duration(seconds: 5), () {
      _refetchRetryScheduled = false;
      if (!mounted) return;
      if (!widget.player.backgroundItemFetchAllowed) {
        _refetchIdleRetries++;
        _scheduleRefetchWhenIdle(
          forceChapters: forceChapters,
          serverUpdatedAt: serverUpdatedAt,
          allowBackgroundFetch: allowBackgroundFetch,
        );
        return;
      }
      _refetchIdleRetries = 0;
      unawaited(
        _refetchItem(
          forceChapters: forceChapters,
          serverUpdatedAt: serverUpdatedAt,
          allowBackgroundFetch: allowBackgroundFetch,
        ),
      );
    });
  }

  /// Re-fetch the full item when the server reports this book changed (socket
  /// item_updated bumps the provider's per-item tick). Targets two cases where
  /// the card's minified entity is stale for the whole app session:
  ///
  ///  - an ebook file is added while the app is open, so the "Read" action would
  ///    otherwise stay disabled until a restart;
  ///  - chapters are edited on the ABS web UI (the usual way for a Docker
  ///    deployment), which the inline entity never picks up.
  ///
  /// Gated on the timestamp so ordinary cover/metadata updates are seen once
  /// and the re-read decides for itself whether anything the card cares about
  /// actually moved. [_refetchingItem] keeps a burst of updates from stacking
  /// duplicate requests.
  void _maybeRefetchOnServerChange(LibraryProvider lib) {
    // The provider tick is the freshest signal; until the shelf data registers
    // it, the card's own shelf entity still carries one. A null tick means
    // "not known yet", NOT "changed" - acting on it forced a multi-MB read on
    // every cold start (the gate then deferred the fetch, but only after the
    // old code had already started it).
    final ts = lib.itemUpdatedAt(_itemId) ??
        (widget.item['updatedAt'] as num?)?.toInt();
    if (ts == null) return;
    // The first ts registration after a cold start is the baseline, not an
    // item_updated event; resetting here made the cover colours flip on every
    // start before the ts was known.
    if (!_updatedAtBaselineKnown) {
      _lastSeenUpdatedAt = ts;
      _updatedAtBaselineKnown = true;
      return;
    }
    if (ts == _lastSeenUpdatedAt) return;
    _lastSeenUpdatedAt = ts;
    // The cover may have changed server-side. Drop the cached provider and
    // accent scheme so they re-derive from the new cache-busted URL (the
    // blurred background already re-derives itself on URL change in build).
    _coverProvider = null;
    _rawCoverScheme = null;
    _coverAverageColor = null;
    if (_refetchingItem) {
      // A request is already in flight. It was issued for an older item state,
      // so arrange one more pass rather than letting this update be dropped -
      // otherwise the change that arrived mid-flight never gets picked up.
      _refetchQueued = true;
      return;
    }
    _refetchingItem = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // A forced read is a fallback, not a startup cost: it adopts a copy we
        // already hold (memory / the detail sheet's fresh payload) and
        // otherwise defers the multi-MB refresh to a low-frequency timer. A
        // cold start or unlock must not pay for it (see _refetchItem /
        // _scheduleDeferredItemRefresh).
        do {
          _refetchQueued = false;
          await _refetchItem(forceChapters: true, serverUpdatedAt: ts);
        } while (_refetchQueued && mounted);
      } finally {
        _refetchingItem = false;
      }
    });
  }

  void _startChapterTracking() {
    _chapterTrackSub?.cancel();

    if (_isCastingThis) {
      final stream = ChromecastService().castPositionStream;
      if (stream == null) return;
      _chapterTrackSub = stream.listen((_) {
        if (!_isCastingThis) return;
        // Use translated book-level position from ChromecastService, not the raw
        // stream value (which is track-local in multi-track fallback mode).
        final cast = ChromecastService();
        final posS = cast.castPosition.inMilliseconds / 1000.0;
        final chapters = cast.castingChapters;
        if (chapters.isEmpty) {
          final sec = cast.castPosition.inSeconds;
          if (sec != _lastChapterIdx) {
            _lastChapterIdx = sec;
            if (mounted) setState(() {});
          }
          return;
        }
        int idx = 0;
        for (int i = 0; i < chapters.length; i++) {
          final ch = chapters[i] as Map<String, dynamic>;
          final start = (ch['start'] as num?)?.toDouble() ?? 0;
          final end = (ch['end'] as num?)?.toDouble() ?? 0;
          if (posS >= start && posS < end) {
            idx = i;
            break;
          }
        }
        if (idx != _lastChapterIdx) {
          _lastChapterIdx = idx;
          if (mounted) setState(() {});
        }
      });
      return;
    }

    _chapterTrackSub = widget.player.absolutePositionStream.listen((pos) {
      if (!_isActive) return;
      final posS = pos.inMilliseconds / 1000.0;
      final chapters = widget.player.chapters.isNotEmpty
          ? widget.player.chapters
          : _chapters;
      if (chapters.isEmpty) {
        final sec = pos.inSeconds;
        if (sec != _lastChapterIdx) {
          _lastChapterIdx = sec;
          if (mounted) setState(() {});
        }
        return;
      }
      int idx = 0;
      for (int i = 0; i < chapters.length; i++) {
        final ch = chapters[i] as Map<String, dynamic>;
        final start = (ch['start'] as num?)?.toDouble() ?? 0;
        final end = (ch['end'] as num?)?.toDouble() ?? 0;
        if (posS >= start && posS < end) {
          idx = i;
          break;
        }
      }
      if (idx != _lastChapterIdx) {
        _lastChapterIdx = idx;
        if (mounted) setState(() {});
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 冷启动先用落盘的封面配色，避免第一帧主题色再跳成封面色调。
    _adoptCachedCoverPalette();
    // 占位优先用 palette 里已缓存的封面平均色；没有（首次使用、封面
    // 缺失、缓存失效、尚未预热到的后段卡片）就用按书名生成的柔和双色，避免
    // 深色主题下出现近黑色占位。这里固定一次，后续模糊图重算平均色不会再改
    // 占位色，避免“淡黄占位 → 棕色平均色 → 封面”的二次闪动。
    _placeholderColor ??= _coverAverageColor;
    // 封面 URL 一确定就先起模糊图加载；磁盘缓存通常已有，不必等 1200px
    // 封面解码完成，冷启动时背景/占位能更早从模糊图开始。
    _primeBlurFromCache();
    // Re-derive cover color scheme when theme brightness changes
    _rederiveCoverScheme();
  }

  @override
  void didUpdateWidget(AbsorbingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.item['id'] as String? ?? '';
    if (oldId != _itemId) {
      _unregisterShown();
      // Item changed — reset all stale state
      _rawCoverScheme = null;
      _coverBrightness = null;
      _coverProvider = null;
      _coverProviderIdentity = null;
      _blurLease?.release();
      _blurLease = null;
      _blurredCoverIdentity = null;
      _pendingBlurIdentity = null;
      _coverTopLuminance = null;
      _coverAverageColor = null;
      _placeholderColor = null;
      _fetchedChapters = null;
      _fetchedEbookFile = null;
      _fullItem = null;
      _refetchIdleRetries = 0;
      // A recycled card must not keep the previous item's deferred refresh.
      _deferredRefreshGeneration++;
      _deferredItemRefresh?.cancel();
      _deferredItemRefresh = null;
      _deferredRefreshAt = null;
      _deferredRefreshIntervalLimited = false;
      _deferredRefreshScheduling = false;
      _lastChapterIdx = -1;
      _lastSeenUpdatedAt =
          context.read<LibraryProvider>().itemUpdatedAt(_itemId) ??
          (widget.item['updatedAt'] as num?)?.toInt();
      _updatedAtBaselineKnown = _lastSeenUpdatedAt != null;
      _fetchChaptersIfNeeded();
      // The per-show speed is item state too - without this, a card recycled
      // for a different item shows times computed at the old item's speed.
      _loadSavedSpeed();
    }
    // Re-resolve the cover shape: the item (or its libraryId) may have changed,
    // or the player may now know the library for the item that just started.
    _reloadCoverShape();
    if (oldWidget.player != widget.player) _startChapterTracking();
  }

  @override
  void dispose() {
    _unregisterShown();
    _tvPlayFocus.dispose();
    widget.player.removeListener(_onPlaybackMoved);
    PlayerSettings.settingsChanged.removeListener(_reloadButtonOrder);
    expressiveNotifier.removeListener(_onExpressiveChanged);
    _colorSettings.removeListener(_onColorSettings);
    ChromecastService().removeListener(_onCastChanged);
    DownloadService().removeListener(_onDownloadChanged);
    widget.player.removeListener(_onSpeedMaybeChanged);
    _chapterTrackSub?.cancel();
    _deferredRefreshGeneration++;
    _deferredItemRefresh?.cancel();
    _deferredItemRefresh = null;
    _deferredRefreshAt = null;
    _deferredRefreshIntervalLimited = false;
    _blurLease?.release();
    _placeholderBlurLease?.release();
    _edgeBarExpanded.dispose();
    _liftTick.dispose();
    _warmShot?.dispose();
    _warmShot = null;
    super.dispose();
  }

  void _onCoverLoaded(ImageProvider provider, String coverIdentity) {
    if (_currentCoverIdentity() != coverIdentity) return;
    if (_coverProviderIdentity != coverIdentity) {
      final brightness = Theme.of(context).brightness;
      final cachedScheme = CoverPaletteCache.instance.schemeFor(
        coverIdentity,
        brightness,
      );
      // Only a real replacement (we had a previous provider) needs the
      // outgoing blur parked for the crossfade; the first cover assignment is
      // not a change.
      if (_coverProviderIdentity != null) {
        _parkCurrentBlurForCrossfade();
      }
      _rawCoverScheme = cachedScheme;
      _coverBrightness = cachedScheme != null ? brightness : null;
      _coverAverageColor = CoverPaletteCache.instance.averageColorFor(
        coverIdentity,
      );
      _coverTopLuminance ??= CoverPaletteCache.instance.luminanceFor(
        coverIdentity,
      );
    }
    _coverProvider = provider;
    _coverProviderIdentity = coverIdentity;
    _rederiveCoverScheme();
    // Precache the blurred version of the cover, but only when the blurred
    // background is actually in use (skip the work for gradient / off modes).
    if (_cardBackground == 'blurred' &&
        _blurredCoverIdentity != coverIdentity &&
        _pendingBlurIdentity != coverIdentity) {
      _pendingBlurIdentity = coverIdentity;
      _precacheBlur(provider, coverIdentity);
    }
  }

  /// In gradient/off mode the cover image isn't painted, so resolve it directly
  /// to keep the extracted [_coverScheme] (accent + gradient colors) available.
  void _ensureCoverScheme(
    String? coverUrl,
    String? coverIdentity,
    LibraryProvider lib,
  ) {
    if (coverUrl == null || coverIdentity == null) return;
    if (_coverProvider != null && _coverProviderIdentity == coverIdentity) {
      return;
    }
    final headers = lib.mediaHeaders;
    final ImageProvider provider;
    if (coverUrl.startsWith('/')) {
      provider = FileImage(File(coverUrl));
    } else {
      provider = CachedNetworkImageProvider(
        coverUrl,
        headers: headers,
        cacheKey: coverIdentity,
      );
    }
    _onCoverLoaded(provider, coverIdentity);
  }

  /// 冷启动时先把上次落盘的配色和顶部亮度铺上，卡片第一帧就是正确色调。
  void _adoptCachedCoverPalette() {
    final lib = context.read<LibraryProvider>();
    final coverUrl = _resolveCoverUrl();
    final identity = _coverIdentity(coverUrl, lib);
    if (identity == null) return;
    final brightness = Theme.of(context).brightness;
    if (_rawCoverScheme == null) {
      final scheme = CoverPaletteCache.instance.schemeFor(identity, brightness);
      if (scheme != null) {
        _rawCoverScheme = scheme;
        _coverBrightness = brightness;
      }
    }
    _coverTopLuminance ??= CoverPaletteCache.instance.luminanceFor(identity);
    _coverAverageColor ??= CoverPaletteCache.instance.averageColorFor(identity);
  }

  /// 封面 URL 一确定就先起模糊图加载（磁盘缓存通常已有），不必等 1200px
  /// 封面解码完成；冷启动时背景和封面占位能更早用上模糊图。
  void _primeBlurFromCache() {
    // 背景设置是异步读的；设置还没回来时先按默认的 blurred 起加载，别让
    // 模糊图排在异步设置后面。如果最终是 gradient/off，模糊图仍会作为封面
    // 占位使用；设置确认后不再继续生成新的。
    if (_cardBackgroundReady && _cardBackground != 'blurred') return;
    final lib = context.read<LibraryProvider>();
    final coverUrl = _resolveCoverUrl();
    final identity = _coverIdentity(coverUrl, lib);
    if (coverUrl == null || identity == null) return;
    if (_blurredCoverIdentity == identity ||
        _pendingBlurIdentity == identity) {
      return;
    }
    _pendingBlurIdentity = identity;
    // 显式标注 ImageProvider：条件表达式的两个分支是不同实现类，直接让
    // 编译器推断会退化成 Object，导致参数类型不匹配。
    final ImageProvider provider = coverUrl.startsWith('/')
        ? FileImage(File(coverUrl))
        : CachedNetworkImageProvider(
            coverUrl,
            headers: lib.mediaHeaders,
            cacheKey: identity,
          );
    _precacheBlur(provider, identity);
  }

  void _rederiveCoverScheme() {
    final provider = _coverProvider;
    final coverIdentity = _coverProviderIdentity;
    if (provider == null || coverIdentity == null) return;
    final brightness = Theme.of(context).brightness;
    final trueColors = trueCoverColorsNotifier.value;
    if (_rawCoverScheme != null && _coverBrightness == brightness && _coverTrue == trueColors) return;
    _coverBrightness = brightness;
    _coverTrue = trueColors;
    // True cover colors builds from the cover's own accent; the softer default
    // keeps Material's read of the whole image.
    if (trueColors) {
      CoverAccents.seed(coverIdentity, provider)
          .then((c) => c == null ? null : schemeFromCover(c, brightness))
          .then((s) {
            if (s == null) return;
            if (mounted &&
                _coverProviderIdentity == coverIdentity &&
                _coverBrightness == brightness) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    _coverProviderIdentity == coverIdentity &&
                    _coverBrightness == brightness) {
                  setState(() => _rawCoverScheme = s);
                }
              });
            }
          })
          .catchError((_) {});
      return;
    }
    final cached = CoverPaletteCache.instance.schemeFor(
      coverIdentity,
      brightness,
    );
    if (cached != null) {
      // 缓存命中：跳过 ColorScheme.fromImageProvider 的解码 + 量化。
      _rawCoverScheme = cached;
      _coverTopLuminance ??= CoverPaletteCache.instance.luminanceFor(
        coverIdentity,
      );
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _coverProviderIdentity == coverIdentity) setState(() {});
        });
      }
      return;
    }
    ColorScheme.fromImageProvider(provider: provider, brightness: brightness)
        .then((s) {
          CoverPaletteCache.instance.storeScheme(coverIdentity, brightness, s);
          if (mounted &&
              _coverProviderIdentity == coverIdentity &&
              _coverBrightness == brightness) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  _coverProviderIdentity == coverIdentity &&
                  _coverBrightness == brightness) {
                setState(() => _rawCoverScheme = s);
              }
            });
          }
        })
        .catchError((_) {});
  }

  /// Take the blurred background from the shared cache, generating it only if
  /// nobody has built this cover's blur yet.
  Future<void> _precacheBlur(
    ImageProvider provider,
    String coverIdentity,
  ) async {
    try {
      final lease = await CoverBlurCache.instance.acquire(
        provider,
        coverIdentity,
      );
      if (lease == null) return;
      if (!mounted || _currentCoverIdentity() != coverIdentity) {
        lease.release();
        return;
      }

      // The blurred bitmap is what the card paints, so put it up first. The
      // top-strip brightness only tunes the scrim gradient, and reading it back
      // is another image round-trip - it used to sit in front of the swap,
      // which is what read as a beat of lag before the blur appeared.
      final known = CoverBlurCache.instance.luminanceOf(coverIdentity) ??
          CoverPaletteCache.instance.luminanceFor(coverIdentity);
      final cachedAverage = CoverPaletteCache.instance.averageColorFor(
        coverIdentity,
      );
      final previous = _blurLease;
      setState(() {
        _blurLease = lease;
        _blurredCoverIdentity = coverIdentity;
        _coverTopLuminance = known;
        if (cachedAverage != null) _coverAverageColor = cachedAverage;
      });
      // Remember which item this blur belongs to, so the next cold start only
      // uses it as the first-frame base for the same card.
      unawaited(
        CoverBlurCache.instance.rememberLatest(_lyricsKey, coverIdentity),
      );
      previous?.release();
      // 平均色主要给 gradient 背景用，同时落盘作为下次首帧的占位参考；
      // blurred 模式的占位色已经固定，不需要为了它重建整张卡。
      if (cachedAverage == null) {
        final average = await averageCoverColor(lease.image);
        if (average != null) {
          CoverPaletteCache.instance.storeAverageColor(coverIdentity, average);
          if (mounted && _currentCoverIdentity() == coverIdentity) {
            if (_cardBackground == 'gradient') {
              setState(() => _coverAverageColor = average);
            } else {
              _coverAverageColor = average;
            }
          }
        }
      }
      if (known != null) return;

      final luminance = await topStripLuminance(lease.image);
      if (luminance == null) return;
      CoverBlurCache.instance.rememberLuminance(coverIdentity, luminance);
      CoverPaletteCache.instance.storeLuminance(coverIdentity, luminance);
      if (mounted && _currentCoverIdentity() == coverIdentity) {
        setState(() => _coverTopLuminance = luminance);
      }
    } catch (_) {
      // Fallback: card will show without blurred background, which is fine
    } finally {
      if (_pendingBlurIdentity == coverIdentity) {
        _pendingBlurIdentity = null;
      }
    }
  }

  /// The store key the live transcript runs under for this card.
  String get _lyricsKey =>
      _episodeId != null ? '$_itemId-$_episodeId' : _itemId;

  @override
  Widget build(BuildContext context) {
    super.build(context); // required for AutomaticKeepAliveClientMixin
    // While lifted, the body is being laid out in the overlay at the growing
    // size; the slot keeps its place in the row, empty.
    if (_lifted) {
      // Rebuild the body over there on our behalf, after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lifted) _liftTick.value++;
      });
      return const SizedBox.shrink();
    }
    // Keyed with [_bodyKey] so the lift can move this element into the overlay
    // rather than rebuild it there: its state, image streams and scroll
    // positions all come along.
    return KeyedSubtree(key: _bodyKey, child: Builder(builder: _buildBody));
  }

  Widget _buildBody(BuildContext context) {
    // E-ink mode: the cover-derived palette renders as washed-out grey, so
    // the card sticks to the monochrome app theme.
    final cs =
        (PlayerSettings.einkMode ? null : _coverScheme) ??
        Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 背景/占位用封面的平均色，而不是 Material tonal scheme 的
    // primaryContainer（淡黄封面常被映射成偏棕的容器色）。终点只混入少量
    // 主题 surface，避免渐变下半段又回到棕色。
    final coverBg = _coverAverageColor ?? cs.primaryContainer;
    final coverBgEnd = _coverAverageColor != null
        ? Color.lerp(
            _coverAverageColor!,
            isDark ? Colors.black : Colors.white,
            0.12,
          )!
        : cs.surface;
    final accent = cs.primary;
    final l = AppLocalizations.of(context)!;
    // 0 in its slot, 1 grown to the whole screen (see _CardLift).
    final g = _growth(context);
    final liftInsets = _liftInsets(context, g);

    final lib = context.watch<LibraryProvider>();
    final coverUrl = _resolveCoverUrl();
    final coverIdentity = _coverIdentity(coverUrl, lib);
    final isLocalCover = coverUrl?.startsWith('/') ?? false;
    // 有模糊图/封面时，完整 scrim、边线和封面阴影才出现；加载占位阶段
    // 只保留一层基础压暗。
    final hasCoverVisual = _blurLease != null ||
        _placeholderBlurLease != null ||
        _coverProvider != null;
    // The heavy scrim belongs over a cover-derived photo. Until the blurred
    // background exists, keep the lighter one so the tinted placeholder reads
    // as a colour instead of near-black.
    final hasBackgroundVisual = _cardBackground == 'blurred'
        ? (_blurLease != null || _placeholderBlurLease != null)
        : hasCoverVisual;
    _maybeRefetchOnServerChange(lib);
    _shortenDeferredRefreshForPlaying();
    // For podcast episodes, look up progress by compound key (itemId-episodeId)
    final progress = (_episodeId != null)
        ? lib.getEpisodeProgress(_itemId, _episodeId!)
        : (_isPodcastEpisode
              ? lib.getEpisodeProgress(_itemId, widget.player.currentEpisodeId!)
              : lib.getProgress(_itemId));
    final chapterIdx = _currentChapterIndex();
    final cast = ChromecastService();
    final totalChapters = _isCastingThis
        ? cast.castingChapters.length
        : (_isActive ? widget.player.chapters.length : _chapters.length);
    final double bookProgress;
    if (widget.player.isParkedFinished) {
      // Finished book held on the card: engine stopped, freeze the bar at 100%.
      bookProgress = 1.0;
    } else if (_isCastingThis && cast.castingDuration > 0) {
      final castPos = cast.castPosition.inMilliseconds / 1000.0;
      bookProgress = (castPos / cast.castingDuration).clamp(0.0, 1.0);
    } else if (_isActive && widget.player.totalDuration > 0) {
      final playerPos = widget.player.position.inMilliseconds / 1000.0;
      if (playerPos < 1.0 && progress > 0.01) {
        bookProgress = progress;
      } else {
        bookProgress = (playerPos / widget.player.totalDuration).clamp(
          0.0,
          1.0,
        );
      }
    } else {
      bookProgress = progress;
    }

    // In gradient/off mode the cover image isn't painted, so derive its scheme separately.
    if (_cardBackground != 'blurred') {
      _ensureCoverScheme(coverUrl, coverIdentity, lib);
    }

    final tt = Theme.of(context).textTheme;
    final mediaHeaders = lib.mediaHeaders;
    // A chapterless book gets the same single-bar look as a chapterless
    // podcast: no top book bar, just the scrubber bar carrying the title.
    final showBookBar = _chapters.isNotEmpty;
    // 按钮/进度/文字是已知内容，直接显示；只让封面/背景做加载过渡，
    // 不把整张卡片淡入，避免控件跟着“重新出现”。
    return GestureDetector(
      onVerticalDragEnd: (details) {
        final vy = details.primaryVelocity ?? 0;
        if (_fullScreen) {
          // The full player on its own: a drag down dismisses it.
          if (vy > 300) _closeLift();
          return;
        }
        // Grown, a drag down puts the card back in its slot.
        if (_lifted) {
          if (vy > 300) _closeLift();
          return;
        }
        if (vy < -300) expandCard(); // swipe up to expand
      },
      child: AnimatedContainer(
        // While lifting, the corners are driven by the growth itself, so the
        // radius has to follow every frame instead of easing toward it.
        duration: g > 0 ? Duration.zero : _coverFadeDuration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          // Grown, the card's corners square off until it is the page itself.
          borderRadius: BorderRadius.circular(
            (softCardCorners ? 34 : 24) * (1 - g),
          ),
          // 恢复原版：没有模糊图/封面时不画边线，避免占位阶段边线显得过亮；
          // 有了图片再淡入这条强调色边线。
          border: Border.all(
            color: hasCoverVisual
                ? accent.withValues(alpha: 0.15 * (1 - g))
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            (softCardCorners ? 33 : 23) * (1 - g),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 模糊背景读盘/生成期间先铺一层固定柔和底色；模糊图或清晰封面
              // 到了再淡入，不会先淡黄再变棕，也不会出现纯透明/空白卡片。
              if (_cardBackground == 'blurred')
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_placeholderStart, _placeholderEnd],
                    ),
                  ),
                ),
              // Layer 1: Card background — blurred cover, color gradient, or plain surface
              if (_cardBackground == 'off')
                ColoredBox(color: Theme.of(context).colorScheme.surface)
              else if (_cardBackground == 'solid')
                // 封面主色压暗/提亮后的单一表面色，不铺图。
                ColoredBox(color: solidCoverBackground(accent, dark: isDark))
              else if (_cardBackground == 'gradient')
                AnimatedContainer(
                  duration: _bgFadeDuration,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [coverBg, coverBgEnd],
                    ),
                  ),
                )
              else if (_cardBackground == 'blurred') ...[
                // 上一次落盘的模糊封面先顶上；当前封面的模糊图就绪后淡入
                // 覆盖它。首帧因此是模糊封面/背景，而不是纯色或提取色。
                if (_placeholderBlurLease != null)
                  RepaintBoundary(
                    child: RawImage(
                      image: _placeholderBlurLease!.image,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                if (_blurLease != null)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(
                      'blur-bg-${_blurredCoverIdentity ?? _blurLease!.hashCode}',
                    ),
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: _bgFadeDuration,
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) =>
                        Opacity(opacity: t, child: child),
                    child: RepaintBoundary(
                      child: RawImage(
                        image: _blurLease!.image,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                  ),
              ],
              // Layer 2: Scrim。模糊底图出现前用更浅的一层，让占位色透出来；
              // 模糊图就绪后再升到 100%，避免平均色在深色主题里偏亮。
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: hasBackgroundVisual ? 1 : (isDark ? 0.40 : 0.25),
                  duration: _bgFadeDuration,
                  curve: Curves.easeOutCubic,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      // Lighter scrim over the gradient/off backgrounds so the cover
                      // tint reads through; the blurred photo still needs the heavier one.
                      // The solid shade is already as dark as it should be.
                      colors: _cardBackground == 'solid'
                          ? const [
                              Colors.transparent,
                              Colors.transparent,
                              Colors.transparent,
                            ]
                          : _cardBackground == 'blurred'
                          ? (isDark
                                ? [
                                    Colors.black.withValues(alpha: 0.3),
                                    Colors.black.withValues(alpha: 0.6),
                                    Colors.black.withValues(alpha: 0.85),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.4),
                                    Colors.white.withValues(alpha: 0.7),
                                    Colors.white.withValues(alpha: 0.9),
                                  ])
                          : (isDark
                                ? [
                                    Colors.black.withValues(alpha: 0.15),
                                    Colors.black.withValues(alpha: 0.4),
                                    Colors.black.withValues(alpha: 0.68),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.25),
                                    Colors.white.withValues(alpha: 0.55),
                                    Colors.white.withValues(alpha: 0.8),
                                  ]),
                    ),
                  ),
                ),
              ),
              ),
              // Layer 3: Content. Grown toward the whole screen it keeps clear
              // of the status and navigation bars, easing in as it reaches the
              // edges.
              Padding(
                padding: liftInsets,
                child: LayoutBuilder(
                builder: (context, cardConstraints) {
                  final textScale = MediaQuery.textScalerOf(
                    context,
                  ).scale(1.0).clamp(1.0, 1.5);
                  final compact = cardConstraints.maxHeight < 600 * textScale;
                  // In landscape the card is wider than tall — switch to a two-pane
                  // layout with the cover on the left and everything else on the right.
                  final wide =
                      cardConstraints.maxWidth > cardConstraints.maxHeight;

                  final statsRow = ValueListenableBuilder<bool>(
                    valueListenable: _edgeBarExpanded,
                    builder: (_, expanded, child) => AnimatedOpacity(
                      opacity: expanded ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      child: child,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, compact ? 6 : 10, 24, 0),
                      child: StreamBuilder<Duration>(
                        stream: _isCastingThis
                            ? cast.castPositionStream
                            : widget.player.absolutePositionStream,
                        builder: (_, snap) {
                          final double pos;
                          final double dur;
                          if (_isCastingThis) {
                            pos = cast.castPosition.inMilliseconds / 1000.0;
                            dur = cast.castingDuration;
                          } else if (_isActive) {
                            pos = (snap.data?.inMilliseconds ?? 0) / 1000.0;
                            dur = _effectiveDuration;
                          } else {
                            // Use exact currentTime from server progress if available,
                            // otherwise fall back to progress ratio * duration.
                            final pd = _episodeId != null
                                ? lib.getEpisodeProgressData(
                                    _itemId,
                                    _episodeId!,
                                  )
                                : lib.getProgressData(_itemId);
                            final ct = (pd?['currentTime'] as num?)?.toDouble();
                            pos = (ct != null && ct > 0)
                                ? ct
                                : bookProgress * _effectiveDuration;
                            dur = _effectiveDuration;
                          }
                          final speed = _speedAdjustedTime
                              ? (_isActive ? widget.player.speed : _savedSpeed)
                              : 1.0;
                          final liveBookProgress = dur > 0
                              ? (pos / dur).clamp(0.0, 1.0)
                              : bookProgress;
                          final elapsed = pos / speed;
                          final remaining = (dur - pos) / speed;
                          // This row sits on the cover, not on the theme surface.
                          // With a blurred background the scrim is at its thinnest
                          // right here (0.3 / 0.4), so a pale cover in dark mode
                          // used to leave white text on a near-white backdrop.
                          // Pick the ink from what is actually behind it; the other
                          // background modes follow the theme as before.
                          final coverLuminance = _cardBackground == 'blurred'
                              ? _coverTopLuminance
                              : null;
                          final ink = coverLuminance == null
                              ? null
                              : inkForLuminance(
                                  scrimmedLuminance(
                                    coverLuminance,
                                    isDark ? Colors.black : Colors.white,
                                    isDark ? 0.3 : 0.4,
                                  ),
                                );
                          final timeStyle = tt.labelSmall?.copyWith(
                            color:
                                ink?.ink ??
                                (isDark
                                    ? Colors.white.withValues(alpha: 0.55)
                                    : cs.onSurface),
                            fontWeight: FontWeight.w500,
                            fontSize: (compact ? 10 : 11) * _progressTextScale,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            shadows: [
                              Shadow(
                                color:
                                    ink?.shadow ??
                                    (isDark
                                        ? Colors.black.withValues(alpha: 0.6)
                                        : Colors.white.withValues(alpha: 0.6)),
                                blurRadius: 4,
                              ),
                            ],
                          );
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Row(
                                children: [
                                  if (_effectiveDuration > 0 && showBookBar)
                                    Text(fmtTime(elapsed), style: timeStyle),
                                  const Spacer(),
                                  if (_effectiveDuration > 0 && showBookBar)
                                    Text(
                                      '-${fmtTime(remaining)}',
                                      style: timeStyle,
                                    ),
                                ],
                              ),
                              Text(
                                '${(liveBookProgress * 100).clamp(0, 100).toStringAsFixed(1)}%',
                                style: timeStyle,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  );

                  final coverArea = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        ChromecastService(),
                        widget.player,
                      ]),
                      builder: (context, _) => LayoutBuilder(
                        builder: (context, constraints) {
                          final maxW = constraints.maxWidth * 0.85;
                          final rawH = constraints.maxHeight.isFinite
                              ? constraints.maxHeight
                              : maxW;
                          final maxH = rawH - 24;
                          double coverW, coverH;
                          if (_rectangleCovers) {
                            coverW = maxW;
                            coverH = coverW * 1.5;
                            if (coverH > maxH) {
                              coverH = maxH;
                              coverW = coverH / 1.5;
                            }
                          } else {
                            final s = maxW < maxH ? maxW : maxH;
                            coverW = s;
                            coverH = s;
                          }
                          final downloads = DownloadService();
                          final isDownloaded = downloads.isCurrentChapterSaved(
                            episodeId: _episodeId,
                            itemId: _itemId,
                            chapters: _chapters,
                            chapterIndex: chapterIdx,
                          );
                          final castService = ChromecastService();
                          final isCastingThis =
                              castService.isCasting &&
                              castService.castingItemId == _itemId;
                          final coverPlaying = isCastingThis
                              ? castService.isPlaying
                              : (_isActive && widget.player.isPlaying);
                          final coverLoading =
                              _isStarting ||
                              (_isActive &&
                                  widget.player.isLoadingOrBuffering);
                          return Column(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              const Spacer(flex: 2),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: () {
                                  final showStreaming =
                                      !isDownloaded && _isActive;
                                  final showSaved = isDownloaded;
                                  final visible = showSaved || showStreaming;
                                  final streamColor = isDark
                                      ? Colors.white.withValues(alpha: 0.5)
                                      : cs.onSurface.withValues(alpha: 0.6);
                                  final savedColor = isDark
                                      ? Colors.greenAccent.withValues(
                                          alpha: 0.7,
                                        )
                                      : Colors.green.shade700.withValues(
                                          alpha: 0.7,
                                        );
                                  return Opacity(
                                    opacity: visible ? 1.0 : 0.0,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          showSaved
                                              ? Icons.download_done_rounded
                                              : Icons.cell_tower_rounded,
                                          size: 11,
                                          color: showSaved
                                              ? savedColor
                                              : streamColor,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          showSaved
                                              ? l.saved
                                              : l.expandedCardStreaming,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: showSaved
                                                ? savedColor
                                                : streamColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }(),
                              ),
                              GestureDetector(
                                onTap: _coverPlayButton
                                    ? () {
                                        if (isCastingThis) {
                                          castService.togglePlayPause();
                                        } else if (_isActive) {
                                          widget.player.togglePlayPause(
                                            fromUi: true,
                                          );
                                        } else {
                                          _startPlayback();
                                        }
                                      }
                                    : null,
                                child: AnimatedContainer(
                                  width: coverW,
                                  height: coverH,
                                  duration: _coverFadeDuration,
                                  curve: Curves.easeOutCubic,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: hasCoverVisual
                                            ? Colors.black.withValues(
                                                alpha: isDark ? 0.5 : 0.15,
                                              )
                                            : Colors.transparent,
                                        blurRadius: 20,
                                        spreadRadius: -2,
                                        offset: const Offset(0, 6),
                                      ),
                                      BoxShadow(
                                        color: hasCoverVisual
                                            ? accent.withValues(alpha: 0.15)
                                            : Colors.transparent,
                                        blurRadius: 30,
                                        spreadRadius: -5,
                                      ),
                                    ],
                                  ),
                                  child: RepaintBoundary(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          // Cover image - hidden while the transcript
                                          // has the cover.
                                          AnimatedBuilder(
                                            animation: LyricsService.instance,
                                            builder: (context, child) =>
                                                LyricsService.instance
                                                    .coversArtFor(_lyricsKey)
                                                ? Offstage(child: child)
                                                : child!,
                                            child: EinkCoverTone(
                                              // 本地封面文件被原地替换时路径没变，只有
                                              // identity（含 mtime/size）会变；用 key 逼
                                              // Image.file 重新解析，否则会继续显示旧图。
                                              // 网络封面由 StableCachedNetworkImage 自己
                                              // 处理 URL 变化，所以不重挂。
                                              key:
                                                  isLocalCover &&
                                                      coverIdentity != null
                                                  ? ValueKey(
                                                      'local-cover-$coverIdentity',
                                                    )
                                                  : null,
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  // 封面先用同一张模糊背景图做底，清晰封面
                                                  // 在原位淡入；没有模糊图才透出卡片背景。
                                                  _buildCoverBlurBase(),
                                                  (coverUrl != null &&
                                                          coverIdentity != null)
                                                      ? isLocalCover
                                                          ? BlurPaddedCover(
                                                            blurChild: Image.file(
                                                              File(coverUrl),
                                                              fit: BoxFit.cover,
                                                              gaplessPlayback:
                                                                  true,
                                                              errorBuilder:
                                                                  (
                                                                    _,
                                                                    __,
                                                                    ___,
                                                                  ) =>
                                                                      const SizedBox.shrink(),
                                                            ),
                                                            enabled:
                                                                !_rectangleCovers,
                                                            child: Image.file(
                                                              File(coverUrl),
                                                              fit:
                                                                  _rectangleCovers
                                                                  ? BoxFit.cover
                                                                  : BoxFit
                                                                        .contain,
                                                              gaplessPlayback:
                                                                  true,
                                                              frameBuilder:
                                                                  (
                                                                    _,
                                                                    child,
                                                                    frame,
                                                                    __,
                                                                  ) {
                                                                    if (frame ==
                                                                        null) {
                                                                      return const SizedBox.shrink();
                                                                    }
                                                                    // 本地封面没有 CachedNetworkImage 的
                                                                    // fadeInDuration，这里手动在首帧解码后淡入。
                                                                    return _fadeInCover(
                                                                      child,
                                                                      coverIdentity,
                                                                    );
                                                                  },
                                                              errorBuilder:
                                                                  (
                                                                    _,
                                                                    __,
                                                                    ___,
                                                                  ) =>
                                                                      _coverMissingPlaceholder(
                                                                        cs,
                                                                      ),
                                                            ),
                                                          )
                                                        : BlurPaddedCover(
                                                            blurChild: StableCachedNetworkImage(
                                                              imageUrl:
                                                                  coverUrl,
                                                              cacheKey:
                                                                  coverIdentity,
                                                              fit: BoxFit.cover,
                                                              httpHeaders:
                                                                  mediaHeaders,
                                                              fadeInDuration:
                                                                  _coverFadeDuration,
                                                              errorWidget:
                                                                  (
                                                                    _,
                                                                    __,
                                                                    ___,
                                                                  ) =>
                                                                      const SizedBox.shrink(),
                                                            ),
                                                            enabled:
                                                                !_rectangleCovers,
                                                            child: StableCachedNetworkImage(
                                                              imageUrl:
                                                                  coverUrl,
                                                              cacheKey:
                                                                  coverIdentity,
                                                              fit:
                                                                  _rectangleCovers
                                                                  ? BoxFit.cover
                                                                  : BoxFit
                                                                        .contain,
                                                              httpHeaders:
                                                                  mediaHeaders,
                                                              // 淡入交给下面的 _fadeInCover，
                                                              // 这样网络缓存命中时也能渐显。
                                                              fadeInDuration:
                                                                  Duration.zero,
                                                              imageBuilder: (_, provider) {
                                                                _onCoverLoaded(
                                                                  provider,
                                                                  coverIdentity,
                                                                );
                                                                return _fadeInCover(
                                                                  Image(
                                                                    image:
                                                                        provider,
                                                                    fit:
                                                                        _rectangleCovers
                                                                        ? BoxFit
                                                                              .cover
                                                                        : BoxFit
                                                                              .contain,
                                                                  ),
                                                                  coverIdentity,
                                                                );
                                                              },
                                                              placeholder: (_, __) =>
                                                                  const SizedBox.shrink(),
                                                              errorWidget:
                                                                  (
                                                                    _,
                                                                    __,
                                                                    ___,
                                                                  ) =>
                                                                      _coverMissingPlaceholder(
                                                                        cs,
                                                                      ),
                                                            ),
                                                          )
                                                      // 无封面：没有可提取的平均色，固定中性占位 + 缺图图标；
                                                      // 有封面但首次使用/缓存失效时，同样先走中性占位，封面解码后再算模糊/平均。
                                                      : _coverMissingPlaceholder(
                                                          cs,
                                                        ),
                                                    ],
                                                  ),
                                            ),
                                          ),
                                          // Casting overlay
                                          if (isCastingThis) ...[
                                            Positioned.fill(
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.45),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                              ),
                                            ),
                                            Positioned.fill(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .cast_connected_rounded,
                                                    size: 36,
                                                    color: accent.withValues(
                                                      alpha: 0.9,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    l.castingTo,
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.6,
                                                          ),
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 16,
                                                        ),
                                                    child: Text(
                                                      castService
                                                              .connectedDeviceName ??
                                                          l.expandedCardDeviceFallback,
                                                      style: TextStyle(
                                                        color: accent,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                          // Play/pause overlay - the tap still works
                                          // with the transcript up, but the button would
                                          // sit on the words.
                                          if (_coverPlayButton)
                                            Positioned.fill(
                                              child: AnimatedBuilder(
                                                animation:
                                                    LyricsService.instance,
                                                builder: (context, child) =>
                                                    LyricsService.instance
                                                        .coversArtFor(
                                                          _lyricsKey,
                                                        )
                                                    ? Offstage(child: child)
                                                    : child!,
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 200,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: coverPlaying
                                                        ? Colors.transparent
                                                        : Colors.black
                                                              .withValues(
                                                                alpha: 0.25,
                                                              ),
                                                  ),
                                                  child: Center(
                                                    child: coverLoading
                                                        ? Container(
                                                            width: 65,
                                                            height: 65,
                                                            decoration:
                                                                BoxDecoration(
                                                                  shape: BoxShape
                                                                      .circle,
                                                                  color: Colors
                                                                      .black
                                                                      .withValues(
                                                                        alpha:
                                                                            0.5,
                                                                      ),
                                                                ),
                                                            child: Padding(
                                                              padding:
                                                                  const EdgeInsets.all(
                                                                    12,
                                                                  ),
                                                              child:
                                                                  CircularProgressIndicator(
                                                                    strokeWidth:
                                                                        3,
                                                                    color:
                                                                        accent,
                                                                  ),
                                                            ),
                                                          )
                                                        : AnimatedOpacity(
                                                            opacity:
                                                                coverPlaying
                                                                ? 0.2
                                                                : 0.9,
                                                            duration:
                                                                const Duration(
                                                                  milliseconds:
                                                                      200,
                                                                ),
                                                            child: Container(
                                                              width: 72,
                                                              height: 72,
                                                              decoration: BoxDecoration(
                                                                shape: BoxShape
                                                                    .circle,
                                                                color: Colors
                                                                    .black
                                                                    .withValues(
                                                                      alpha:
                                                                          0.45,
                                                                    ),
                                                              ),
                                                              child: Icon(
                                                                coverPlaying
                                                                    ? Icons
                                                                          .pause_rounded
                                                                    : Icons
                                                                          .play_arrow_rounded,
                                                                size: 42,
                                                                color: accent,
                                                              ),
                                                            ),
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Live transcript (lyrics mode)
                                          LyricsOverlay(
                                            compact: true,
                                            forKey: _lyricsKey,
                                            surface: cs.surface,
                                            onSurface: cs.onSurface,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(flex: 2),
                            ],
                          );
                        },
                      ),
                    ),
                  );

                  final scrubberBar = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: CardDualProgressBar(
                      player: widget.player,
                      accent: accent,
                      isActive: _isActive,
                      staticProgress: (_isPodcastEpisode && _chapters.isEmpty)
                          ? 0.0
                          : progress,
                      staticDuration: (_isPodcastEpisode && _chapters.isEmpty)
                          ? widget.player.totalDuration
                          : _effectiveDuration,
                      chapters: _chapters,
                      showBookBar: false,
                      showChapterBar: true,
                      chapterName: (_isPodcastEpisode && _chapters.isEmpty)
                          ? (widget.player.currentEpisodeTitle ??
                                widget.player.currentTitle ??
                                _title)
                          : (_episodeId != null && !_isActive
                                ? (_recentEpisode?['title'] as String? ??
                                      _title)
                                : (_chapters.isEmpty
                                      ? _title
                                      : _chapterName(chapterIdx))),
                      chapterIndex: chapterIdx,
                      totalChapters: totalChapters,
                      itemId: _itemId,
                      compact: compact,
                    ),
                  );

                  final controlsRow = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: CardPlaybackControls(
                      player: widget.player,
                      accent: accent,
                      isActive: _isActive,
                      isStarting: _isStarting,
                      onStart: _startPlayback,
                      itemId: _itemId,
                      showPlayButton: !_coverPlayButton,
                      libraryId: _resolveLibraryId(),
                    ),
                  );

                  final buttonGrid = MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.noScaling),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: LayoutBuilder(
                        builder: (context, buttonsConstraints) => FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: buttonsConstraints.maxWidth - 40,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ..._buildButtonGrid(accent, tt),
                                if (!_moreInline) ...[
                                  const SizedBox(height: 6),
                                  Center(
                                    child: ListenableBuilder(
                                      listenable: ChromecastService(),
                                      builder: (context, _) {
                                        final castActive =
                                            ChromecastService().isCasting &&
                                            !_buttonOrder
                                                .take(_visibleButtonCount)
                                                .contains('cast');
                                        return Pressable(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _showMoreMenu(
                                            context,
                                            accent,
                                            tt,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: castActive
                                                  ? accent.withValues(
                                                      alpha: 0.15,
                                                    )
                                                  : cs.onSurface.withValues(
                                                      alpha: 0.08,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: castActive
                                                  ? [
                                                      Icon(
                                                        Icons
                                                            .cast_connected_rounded,
                                                        size: 18,
                                                        color: accent,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        l.casting,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: accent,
                                                        ),
                                                      ),
                                                    ]
                                                  : [
                                                      Icon(
                                                        Icons
                                                            .more_horiz_rounded,
                                                        size: 18,
                                                        color: cs.onSurface
                                                            .withValues(
                                                              alpha: 0.54,
                                                            ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        l.more,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: cs.onSurface
                                                              .withValues(
                                                                alpha: 0.54,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                                SizedBox(height: compact ? 4 : 8),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: coverArea),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              statsRow,
                              SizedBox(height: compact ? 6 : 10),
                              scrubberBar,
                              SizedBox(height: compact ? 6 : 10),
                              controlsRow,
                              SizedBox(height: compact ? 6 : 12),
                              buttonGrid,
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      statsRow,
                      Expanded(child: coverArea),
                      SizedBox(height: compact ? 6 : 10),
                      scrubberBar,
                      SizedBox(height: compact ? 6 : 10),
                      controlsRow,
                      SizedBox(height: compact ? 6 : 12),
                      buttonGrid,
                    ],
                  );
                },
                ),
              ),
              // Edge progress bar (thin strip at top of card)
              if (showBookBar)
                Positioned(
                  top: liftInsets.top,
                  left: 0,
                  right: 0,
                  child: CardEdgeProgressBar(
                    player: widget.player,                    accent: accent,
                    isActive: _isActive,
                    staticProgress: progress,
                    staticDuration: _effectiveDuration,
                    chapters: _chapters,
                    itemId: _itemId,
                    expandedNotifier: _edgeBarExpanded,
                  ),
                ),
              // Grown, a chevron puts the card back in its slot; swiping down
              // or the system back button do the same.
              if (g > 0.02)
                Positioned(
                  // Below the edge progress bar's 28px touch target, so the
                  // chevron neither covers it nor steals its drags.
                  top: liftInsets.top + 34,
                  right: 10,
                  child: Opacity(
                    opacity: g.clamp(0.0, 1.0),
                    child: Pressable(
                      behavior: HitTestBehavior.opaque,
                      onTap: _closeLift,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.28),
                        ),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The freshest local version of this item's ebook for a read action.
  ///
  /// The minified shelf item's inline `media.ebookFile` goes stale when the
  /// server's default version is changed in the detail sheet, but that sheet
  /// writes the fresh full item to the disk cache as it reloads, so the cached
  /// copy is preferred here. Falls back to the inline / locally cached file
  /// when nothing has been fetched yet or offline.
  Future<Map<String, dynamic>?> _resolveEbookForAction() async {
    final auth = context.read<AuthProvider>();
    final api = auth.apiService;
    if (api != null) {
      try {
        final fresh = await api.getCachedLibraryItem(_itemId);
        final ef = resolveEbookFile(fresh);
        if (ef != null) {
          if (mounted) setState(() => _fetchedEbookFile = ef);
          return ef;
        }
      } catch (_) {}
    }
    var ebookFile = _ebookFile;
    // A downloaded book's ebook may already sit in the reader cache - check
    // that before any network retry, so offline Read opens instantly instead
    // of waiting out a timeout. The reader opens from this same cached file
    // either way.
    ebookFile ??= await cachedEbookFileFor(_itemId);
    if (ebookFile == null) {
      // The initState fetch is one-shot and can fail silently (network blip),
      // so give it another chance before declaring there's no ebook.
      await _fetchChaptersIfNeeded();
      ebookFile = _ebookFile;
    }
    return ebookFile;
  }

  void _openEbookReader() async {
    final ebookFile = await _resolveEbookForAction();
    if (!mounted) return;
    if (ebookFile == null) {
      showOverlayToast(
        context,
        AppLocalizations.of(context)!.noEbookFileFound,
        icon: Icons.menu_book_outlined,
      );
      return;
    }
    openEbookReader(
      context,
      itemId: _itemId,
      title: _title,
      ebookFile: ebookFile,
    );
  }

  void _openReadAlong() async {
    final ebookFile = await _resolveEbookForAction();
    if (!mounted) return;
    if (ebookFile == null) {
      showOverlayToast(
        context,
        AppLocalizations.of(context)!.noEbookFileFound,
        icon: Icons.menu_book_outlined,
      );
      return;
    }
    openEbookReader(
      context,
      itemId: _itemId,
      title: _title,
      ebookFile: ebookFile,
      startReadAlong: true,
    );
  }

  void _findInEbook() async {
    final ebookFile = await _resolveEbookForAction();
    if (!mounted) return;
    if (ebookFile == null) {
      showOverlayToast(
        context,
        AppLocalizations.of(context)!.noEbookFileFound,
        icon: Icons.menu_book_outlined,
      );
      return;
    }
    launchFindInEbook(
      context,
      itemId: _itemId,
      title: _title,
      ebookFile: ebookFile,
    );
  }

  int _currentChapterIndex() {
    final cast = ChromecastService();
    final chapters = _isCastingThis
        ? cast.castingChapters
        : (_isActive ? widget.player.chapters : _chapters);
    if (chapters.isEmpty) return -1;
    double pos;
    if (_isCastingThis) {
      pos = cast.castPosition.inMilliseconds / 1000.0;
    } else if (_isActive) {
      // Latch-aware index (same source as the lock screen): while a jump is
      // settling the raw position sits in the previous chapter's tail (~0.3s
      // metadata-vs-boundary drift), so a plain containment lookup would flash
      // the PREVIOUS chapter at ~100%. Prefer the service's resolution of the
      // jumped-to chapter; fall back to its load-aware position only when the
      // service has no chapters of its own.
      final idx = widget.player.currentChapterIndex;
      if (idx != null && idx < chapters.length) return idx;
      // Use the player's load-aware chapter position so a slow next-episode
      // load resolves against the pending start instead of the stale
      // previous-book position (which map to the last chapter).
      pos = widget.player.chapterResolvePosSec;
    } else {
      // Use stored progress to calculate position when not actively playing
      final lib = context.read<LibraryProvider>();
      final progress = (_episodeId != null)
          ? lib.getEpisodeProgress(_itemId, _episodeId!)
          : lib.getProgress(_itemId);
      pos = progress * _effectiveDuration;
    }
    for (int i = 0; i < chapters.length; i++) {
      final ch = chapters[i] as Map<String, dynamic>;
      final start = (ch['start'] as num?)?.toDouble() ?? 0;
      final end = (ch['end'] as num?)?.toDouble() ?? 0;
      if (pos >= start && pos < end) return i;
    }
    // If past the last chapter end, return last chapter
    if (pos > 0 && chapters.isNotEmpty) return chapters.length - 1;
    return 0;
  }

  String? _chapterName(int chapterIdx) {
    if (_isCastingThis) {
      final ch = ChromecastService().currentChapter;
      return ch?['title'] as String?;
    }
    // currentChapter resolves through chapterResolvePosSec, which uses the
    // active seek target while a slow seek is still buffering - so the label
    // shows the chapter a jump is heading to immediately instead of staying on
    // the pre-seek chapter until the position catches up.
    if (_isActive && widget.player.currentChapter != null) {
      return widget.player.currentChapter!['title'] as String?;
    }
    if (chapterIdx >= 0 && chapterIdx < _chapters.length) {
      final ch = _chapters[chapterIdx] as Map<String, dynamic>;
      return ch['title'] as String?;
    }
    return null;
  }

  // ─── Lift to the full screen ───────────────────────────────
  // The full player is this card laid out at the whole screen: same widgets,
  // same state, no second page to cross-fade into. That is what makes it grow
  // without a step - the card is really laid out at whatever size it has
  // reached, so the cover enlarges, the rows spread apart and the buttons
  // travel down instead of being scaled up as a picture.

  bool _lifted = false;
  // The slot keeps the card on the frame the route is pushed, and hands the
  // body over on the next one. One frame of overlap is invisible (both copies
  // sit in the same rect at t=0) and it means there is never a frame where the
  // card is nowhere, whatever order the overlay and the slot rebuild in.
  bool _liftReady = false;
  Rect? _liftFrom;
  _CardLiftRoute? _liftRoute;
  /// Identifies the body so the overlay can take this very element when the
  /// card grows, instead of building a second copy of it.
  final GlobalKey _bodyKey = GlobalKey(debugLabel: 'absorbing-card-body');
  // Ticks so the body in the overlay rebuilds when the card would have: while
  // lifted, our own build only returns an empty box.
  final ValueNotifier<int> _liftTick = ValueNotifier<int>(0);

  bool get _fullScreen =>
      widget.presentation == AbsorbingCardPresentation.fullScreen;

  /// 0 in its slot, 1 grown to the whole screen. Only the body inside the
  /// lift host is ever under [_CardLift], so this needs no other gate.
  double _growth(BuildContext context) =>
      _fullScreen ? 1 : (_CardLift.maybeOf(context) ?? 0);

  /// Grown, the content keeps clear of the status and navigation bars, easing
  /// in as the card reaches the edges. Only the content is inset; the card's
  /// own background still runs to the edges.
  EdgeInsets _liftInsets(BuildContext context, double g) {
    if (g <= 0) return EdgeInsets.zero;
    final p = MediaQuery.paddingOf(context);
    return EdgeInsets.fromLTRB(0, p.top * g, 0, p.bottom * g);
  }

  /// The registry key this card is filed under.
  String get _shownKey =>
      _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
  String? _registeredShownKey;

  void _registerShown() {
    if (_fullScreen || widget.preview) return;
    final key = _shownKey;
    if (key == _registeredShownKey) return;
    _unregisterShown();
    AbsorbingCard._shown[key] = this;
    _registeredShownKey = key;
  }

  void _unregisterShown() {
    final key = _registeredShownKey;
    if (key != null && AbsorbingCard._shown[key] == this) {
      AbsorbingCard._shown.remove(key);
    }
    _registeredShownKey = null;
  }

  // Shown as the full player on its own, it follows playback the way a grown
  // card does: the book leaving the player takes the full player with it.
  bool _wasPlayingHere = false;

  void _onPlaybackMoved() {
    if (!_fullScreen) return;
    final here = _isActive && widget.player.hasBook;
    final left = _wasPlayingHere && !here;
    _wasPlayingHere = here;
    if (!left || !mounted) return;
    final route = ModalRoute.of(context);
    final nav = route?.navigator;
    if (route == null || nav == null || !route.isActive) return;
    nav.popUntil((r) => r == route);
    if (route.isCurrent) nav.pop();
  }

  /// Where the card sits on screen, which it grows out of and shrinks back
  /// into.
  Rect? _slotRect() {
    final boundary = widget.snapshotKey?.currentContext?.findRenderObject();
    if (boundary is! RenderBox || !boundary.attached) return null;
    // Measure both painted corners: the stack and carousel styles scale and
    // shift their cards with ancestor transforms, and `size` alone would give
    // the player a start rect a few percent too big.
    final rect = Rect.fromPoints(
      boundary.localToGlobal(Offset.zero),
      boundary.localToGlobal(boundary.size.bottomRight(Offset.zero)),
    );
    return rect.isEmpty ? null : rect;
  }

  /// The route that grows this card into the full player, or null when the
  /// card has no slot to grow out of.
  PageRoute<void>? _openLiftRoute() {
    if (_fullScreen || _lifted || _liftRoute != null) return null;
    final from = _slotRect();
    if (from == null) return null;
    _liftFrom = from;
    final route = _CardLiftRoute(card: this);
    _liftRoute = route;
    AppShell.setExpandedOpen(true);
    // The route paints its first frame with the card still in its slot, then
    // the slot empties and the overlay takes the body element over in the same
    // frame. That way the hand-off can never leave a card-sized hole, and the
    // card is still moved rather than rebuilt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _liftRoute != route) return;
      setState(() {
        _lifted = true;
        _liftReady = true;
      });
    });
    return route;
  }

  void expandCard() {
    if (_fullScreen) return;
    final route = _openLiftRoute();
    if (route == null) return;
    Navigator.of(context, rootNavigator: true).push(route);
  }

  /// Back in its slot the moment the shrink ends, in the same frame the route
  /// goes, so the card is never nowhere.
  void _endLift() {
    _liftRoute = null;
    if (!mounted || !_lifted) return;
    setState(() {
      _lifted = false;
      _liftReady = false;
    });
    AppShell.setExpandedOpen(false);
  }

  void _closeLift() {
    if (_fullScreen) {
      Navigator.of(context, rootNavigator: true).maybePop();
      return;
    }
    final route = _liftRoute;
    if (route == null || !route.isCurrent) return;
    Navigator.of(context, rootNavigator: true).pop();
  }

  Future<void> _startPlayback() async {
    if (_isStarting) return;
    // If we're casting this book, don't start local playback
    final cast = ChromecastService();
    if (cast.isCasting && cast.castingItemId == _itemId) return;
    setState(() => _isStarting = true);
    final auth = context.read<AuthProvider>();
    final api = auth.apiService;
    if (api == null) {
      setState(() => _isStarting = false);
      return;
    }
    final connectError = AppLocalizations.of(context)?.playerErrorConnect;
    String? error;
    try {
      error = await widget.player.playItem(
        api: api,
        itemId: _itemId,
        title: _title,
        author: _author,
        coverUrl: _coverUrl,
        totalDuration: _effectiveDuration,
        chapters: _chapters,
        itemSnapshot: _fullItem,
        episodeId: _episodeId,
        episodeTitle: _recentEpisode?['title'] as String?,
        libraryId: _resolveLibraryId(),
        seriesId: seriesIdFromItem(widget.item),
        fromUi: true,
      ).timeout(_startBackstop);
    } catch (e) {
      // A start that throws - or never comes back - must not leave the play
      // button spinning for good. That is what kept it loading after a failed
      // resume until the card was rebuilt.
      debugPrint('[Player] Card playback start failed: $e');
      error = connectError;
    }
    if (!mounted) return;
    if (error != null) showErrorToast(context, error);
    setState(() => _isStarting = false);
  }

  Future<void> _removeFromAbsorbing() async {
    final sw = Stopwatch()..start();
    debugPrint(
      '[RemoveTrace] card tap item=$_itemId current=${widget.player.currentItemId}',
    );
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    // Use compound key for podcast episodes
    final key = _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
    // Put the card on its way first. Pausing and stopping the engine costs a
    // beat, and the dismissal used to wait behind it, which is what read as
    // the card hanging before it moved.
    await _playRemovalSnapshot();
    Future<void>? stopFuture;
    if (widget.player.currentItemId == _itemId) {
      context.read<AuthProvider>().apiService?.cancelBackgroundItemTransfers();
      unawaited(widget.player.pause());
      // Server progress sync/close still runs inside stop(), but the removal
      // is a local decision; don't make the list wait for the network. The
      // notification is retargeted to the first remaining book once stop()
      // finishes (below), not cleared while another book is still queued.
      stopFuture = widget.player.stop();
      unawaited(
        stopFuture.catchError((e) {
          debugPrint('[RemoveTrace] stop failed: $e');
        }),
      );
    }
    await lib.removeFromAbsorbing(key);
    debugPrint(
      '[RemoveTrace] card local removal done ${sw.elapsedMilliseconds}ms',
    );
    final afterStop = stopFuture ?? Future<void>.value();
    unawaited(
      afterStop.then(
        (_) => _showIdleNotificationForRemaining(lib),
        onError: (e) {
          debugPrint('[RemoveTrace] stop/notification failed: $e');
        },
      ),
    );
  }

  // The card's own pixels, captured while it sits still, so a dismissal can
  // start on the frame it is asked for instead of waiting on a GPU read-back
  // (that wait is what made the card hang for a beat before it moved).
  ui.Image? _warmShot;
  Rect? _warmShotRect;
  bool _warmShotBusy = false;

  /// Captures this card's pixels ahead of a removal. Cheap to call often: it
  /// captures once per layout and only again when the card has moved or
  /// resized since.
  Future<void> warmRemovalShot() async {
    if (_warmShotBusy) return;
    final boundary = widget.snapshotKey?.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.attached) return;
    final rect = boundary.localToGlobal(Offset.zero) & boundary.size;
    if (rect.isEmpty) return;
    final warmed = _warmShotRect;
    if (_warmShot != null &&
        warmed != null &&
        (warmed.topLeft - rect.topLeft).distance < 1.5 &&
        (warmed.width - rect.width).abs() < 1.5 &&
        (warmed.height - rect.height).abs() < 1.5) {
      return;
    }
    _warmShotBusy = true;
    try {
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      final image = await boundary.toImage(pixelRatio: dpr.toDouble());
      if (!mounted) {
        image.dispose();
        return;
      }
      _warmShot?.dispose();
      _warmShot = image;
      _warmShotRect = rect;
    } catch (e) {
      debugPrint('[RemoveTrace] warm snapshot failed: $e');
    } finally {
      _warmShotBusy = false;
    }
  }

  /// Freeze the card into an overlay so it can drop out of the stack while
  /// the next card takes its place underneath. The list entry is removed
  /// immediately after this; the overlay covers the swap.
  Future<void> _playRemovalSnapshot() async {
    final key = widget.snapshotKey;
    if (key == null) return;
    final boundary = key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.attached) return;
    final topLeft = boundary.localToGlobal(Offset.zero);
    final bottomRight = boundary.localToGlobal(
      boundary.size.bottomRight(Offset.zero),
    );
    final rect = Rect.fromPoints(topLeft, bottomRight);
    final screen = MediaQuery.sizeOf(context);
    // Only the card actually on screen needs the overlay; a neighbour's
    // off-screen rect would flash at the viewport edge.
    if (rect.center.dx < 0 || rect.center.dx > screen.width) return;
    final sink = widget.onRemovalSnapshot;
    final warm = _warmShot;
    final warmed = _warmShotRect;
    if (sink != null &&
        warm != null &&
        warmed != null &&
        (warmed.topLeft - rect.topLeft).distance < 1.5 &&
        (warmed.width - rect.width).abs() < 1.5 &&
        (warmed.height - rect.height).abs() < 1.5) {
      // Already captured: hand it over without touching the GPU, so the
      // dismissal starts now instead of after a stall.
      _warmShot = null;
      _warmShotRect = null;
      sink(warm, rect);
      return;
    }
    ui.Image image;
    try {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      image = await boundary.toImage(
        pixelRatio: dpr.clamp(1.0, 2.0).toDouble(),
      );
    } catch (e) {
      debugPrint('[RemoveTrace] removal snapshot failed: $e');
      return;
    }
    if (!mounted || sink == null) {
      image.dispose();
      return;
    }
    sink(image, rect);
  }

  /// After a removal the notification should describe the first book still
  /// in Absorbing (paused, no progress bar). When nothing remains, clear it.
  void _showIdleNotificationForRemaining(LibraryProvider lib) {
    for (final key in lib.absorbingBookIds) {
      if (!lib.isInAbsorbing(key)) continue;
      final item = lib.absorbingItemCache[key];
      if (item == null) continue;
      final media = item['media'] as Map<String, dynamic>? ?? {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
      final id = item['id'] as String? ?? key;
      final recent = item['recentEpisode'] as Map<String, dynamic>?;
      final episodeId = recent?['id'] as String?;
      final showTitle = (metadata['title'] as String?) ?? '';
      final episodeTitle = recent?['title'] as String?;
      final displayTitle = episodeId != null
          ? (episodeTitle ?? showTitle)
          : showTitle;
      if (displayTitle.isEmpty) continue;
      final duration =
          (recent?['duration'] as num?)?.toDouble() ??
          (media['duration'] as num?)?.toDouble() ??
          0;
      double startTime = lib.getSavedAudioPosition(key);
      if (startTime <= 0 && duration > 0) {
        startTime = lib.getProgress(key) * duration;
      }
      unawaited(widget.player.showIdleNowPlaying(
        itemId: id,
        title: showTitle.isEmpty ? displayTitle : showTitle,
        author: (metadata['authorName'] as String?) ?? '',
        coverUrl: lib.getCoverUrl(id),
        totalDuration: duration,
        startTime: startTime,
        episodeId: episodeId,
        episodeTitle: episodeId != null ? displayTitle : null,
        itemSnapshot: item,
        chapters: (media['chapters'] as List<dynamic>?) ?? const [],
        libraryId: item['libraryId'] as String?,
      ));
      return;
    }
    unawaited(widget.player.clearNowPlayingIfIdle());
  }

  // ── Dynamic button builders (delegated) ─────────────────────

  CardActionDelegate _makeActions() => CardActionDelegate(
    context: context,
    player: widget.player,
    item: widget.item,
    itemId: _itemId,
    episodeId: _episodeId,
    isPodcastEpisode: _isPodcastEpisode,
    title: _title,
    author: _author,
    coverUrl: _coverUrl,
    duration: _duration,
    effectiveDuration: _effectiveDuration,
    chapters: _chapters,
    recentEpisode: _recentEpisode,
    isActive: _isActive,
    isPlaybackActive: _isPlaybackActive,
    isCastingThis: _isCastingThis,
    speedAdjustedTime: _speedAdjustedTime,
    savedSpeed: _savedSpeed,
    visibleCount: _buttonVisibleCount,
    iconsOnly: _iconsOnly,
    moreInline: _moreInline,
    buttonOrder: _buttonOrder,
    removeFromAbsorbing: _removeFromAbsorbing,
    onReorder: (newOrder, newCount) {
      setState(() {
        _buttonOrder = newOrder;
        _buttonVisibleCount = newCount;
      });
      PlayerSettings.setCardButtonOrder(newOrder);
      PlayerSettings.setCardButtonVisibleCount(newCount);
    },
    isEbookPdf: _ebookExt == 'pdf',
    isEbookEpub: _ebookExt == 'epub',
    onEbookTap: _openEbookReader,
    onFindInEbookTap: _findInEbook,
    onReadAlongTap: _openReadAlong,
  );

  int get _visibleButtonCount => _buttonVisibleCount;

  List<Widget> _buildButtonGrid(Color accent, TextTheme tt) =>
      _makeActions().buildButtonGrid(accent, tt);

  void _showMoreMenu(BuildContext context, Color accent, TextTheme tt) =>
      _makeActions().showMoreMenu(accent, tt);
}

/// A snapshot of the removed card. It drops out of the stack (slide, tilt,
/// fade) once [start] completes, while the replacement card scales up
/// underneath, so the list change reads as a native dismissal rather than a
/// pop. The overlay is inserted before the list swap; [start] is fired after.
class CardDismissSnapshot extends StatefulWidget {
  final ui.Image image;
  final Rect rect;
  final Future<void> start;
  final VoidCallback onDone;

  /// 'classic', 'carousel' or 'stack': each swipe style throws the card away
  /// its own way, matching how its cards move.
  final String style;

  const CardDismissSnapshot({
    super.key,
    required this.image,
    required this.rect,
    required this.start,
    required this.onDone,
    this.style = 'classic',
  });

  @override
  State<CardDismissSnapshot> createState() => _CardDismissSnapshotState();
}

class _CardDismissSnapshotState extends State<CardDismissSnapshot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    widget.start.then((_) {
      if (!mounted) return;
      _controller.forward().whenComplete(() {
        if (mounted) widget.onDone();
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    widget.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: widget.rect,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            // Each style leaves the way its cards move. Classic throws the
            // card off the shelf, carousel pinches it into a sliver and takes
            // it away, stack pushes it back under the card that takes over.
            switch (widget.style) {
              case 'carousel':
                // One motion: the card is pulled out to the left, narrows from
                // its right edge and fades a little as it goes, so it reads as
                // being drawn into the slot beside it and is gone before the
                // width reaches nothing.
                final ease = Curves.easeInCubic.transform(t);
                return Transform.translate(
                  offset: Offset(-widget.rect.width * 0.28 * ease, 0),
                  child: Opacity(
                    // Fades on the same clock as the pull: the last sliver of
                    // card dissolves instead of being cut off at zero width.
                    opacity: (1 - 0.85 * ease).clamp(0.0, 1.0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: (widget.rect.width * (1 - ease))
                            .clamp(0.0, widget.rect.width),
                        height: widget.rect.height,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: widget.rect.width,
                            maxWidth: widget.rect.width,
                            minHeight: widget.rect.height,
                            maxHeight: widget.rect.height,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              case 'stack':
                final ease = Curves.easeOutCubic.transform(t);
                return Opacity(
                  opacity: (1 - 0.5 * t).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, widget.rect.height * 0.32 * ease),
                    child: Transform.scale(
                      scale: 1 - 0.14 * ease,
                      child: child,
                    ),
                  ),
                );
              default:
                // Classic: flung off to the left, accelerating, with a little
                // spin that follows the direction of travel.
                final ease = Curves.easeInCubic.transform(t);
                return Opacity(
                  opacity: (1 - 0.3 * t).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(
                      -widget.rect.width * 0.62 * ease,
                      widget.rect.height * 0.85 * ease,
                    ),
                    child: Transform.rotate(
                      angle: -0.09 * ease,
                      alignment: Alignment.center,
                      child: child,
                    ),
                  ),
                );
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              (softCardCorners ? 34 : 24) * (1 - _controller.value),
            ),
            child: RawImage(image: widget.image, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }
}

/// How far the lifted card has grown: 0 in its slot, 1 at the whole screen.
class _CardLift extends InheritedWidget {
  final double t;
  const _CardLift({required this.t, required super.child});

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardLift>()?.t;

  @override
  bool updateShouldNotify(_CardLift old) => old.t != t;
}

/// Lays the lifted card out at the size it has reached between its slot and
/// the whole screen. It is really laid out at that size, so it is the card at
/// the start and the full player at the end, with no step in between - the
/// cover gets bigger, the rows spread out and the buttons travel down.
class _CardLiftHost extends StatelessWidget {
  final Animation<double> progress;
  final AbsorbingCardState card;

  const _CardLiftHost({required this.progress, required this.card});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      // The tick carries whatever would have rebuilt the card in its slot.
      animation: Listenable.merge([progress, card._liftTick]),
      builder: (context, _) {
        final v = progress.value.clamp(0.0, 1.0);
        // Growing eases in and out; shrinking moves quickly at first and
        // slows as it sits down in the slot.
        final t = progress.status == AnimationStatus.reverse
            ? Curves.easeInCubic.transform(v)
            : Curves.easeInOutCubicEmphasized.transform(v);
        final full = Offset.zero & MediaQuery.sizeOf(context);
        final from = card._liftFrom ?? full;
        final shape = Rect.lerp(from, full, t)!;
        if (shape.width <= 0 || shape.height <= 0) {
          return const SizedBox.shrink();
        }
        return Stack(
          children: [
            Positioned.fromRect(
              rect: shape,
              // Lifted out of its page it needs a Material of its own, or text
              // falls back to Flutter's yellow double-underlined warning look.
              child: Material(
                type: MaterialType.transparency,
                child: _CardLift(
                  t: t,
                  // Nothing on the first frame: the card is still in its
                  // slot then, and taking the element while the slot also
                  // builds it is the one thing a GlobalKey cannot do. From the
                  // second frame this is the slot's own body, moved over.
                  child: card._liftReady
                      ? KeyedSubtree(
                          key: card._bodyKey,
                          child: Builder(builder: card._buildBody),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The full player: the card, lifted and grown to fill the screen. Back, or a
/// drag down, shrinks it back into its slot.
class _CardLiftRoute extends PageRoute<void> {
  final AbsorbingCardState card;

  _CardLiftRoute({required this.card});

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  bool get opaque => false;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  void install() {
    super.install();
    animation!.addStatusListener((status) {
      // Back in its slot at the end of the shrink, in the same frame the route
      // goes: the body element returns to the slot, so the close never leaves
      // an empty card behind.
      if (status == AnimationStatus.dismissed) card._endLift();
    });
  }

  @override
  void dispose() {
    // Safety net for a route taken away without the dismiss animation (the
    // page being popped while grown, say): the slot takes the body back on the
    // next frame instead of staying empty for good.
    WidgetsBinding.instance.addPostFrameCallback((_) => card._endLift());
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _CardLiftHost(progress: animation, card: card);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
