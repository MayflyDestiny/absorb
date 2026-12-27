import 'dart:async';
import 'glass_look.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../services/cover_blur_cache.dart';
import '../services/cover_palette_cache.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerCallback;
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart'
    show ImageRenderMethodForWeb;
import '../l10n/app_localizations.dart';
import '../utils/screen_corner.dart';
import '../utils/cover_accent.dart';
import '../utils/haptics.dart';
import '../utils/tonal_scheme.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../screens/app_shell.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import '../services/mini_window.dart';
import 'absorbing_shared.dart';
import 'cover_badges.dart';
import 'ebook_router.dart';
import 'overlay_toast.dart';
import '../services/chapter_cache.dart';
import '../services/progress_sync_service.dart';
import '../services/serial_tracking_service.dart';
import '../services/ebook_cache.dart';
import '../services/find_in_ebook.dart';
import '../services/book_words.dart';
import '../services/lyrics_service.dart';
import '../services/transcript_line_store.dart';
import 'card_words.dart';
import 'lyrics_overlay.dart';
import 'fold_away.dart';
import 'reader_frame.dart';
import 'card_edge_progress_bar.dart';
import 'cover_pattern.dart';
import 'card_progress_bar.dart';
import '../services/native_tab_bar.dart';
import 'card_playback_controls.dart';
import 'card_buttons.dart';
import 'expressive.dart';
import 'tonal_book_theme.dart';
import '../services/chromecast_service.dart';
import '../services/jump_undo.dart';
import 'jump_undo_slot.dart';
import '../main.dart'
    show colorSourceNotifier, useColorEverywhereNotifier, manualSeedNotifier, manualColorScheme, trueCoverColorsNotifier, flatNotifier, einkModeNotifier;
import '../utils/app_platform.dart';
import '../utils/desktop_workspace.dart';
import 'stable_cached_network_image.dart';
import 'book_detail_sheet.dart';
import 'book_details_card.dart';
import 'episode_detail_sheet.dart';
import '../services/metadata_override_service.dart';
import '../services/whole_books.dart';
import 'provider_logo.dart';
import '../utils/local_path.dart';
import '../utils/phone_sideways.dart';
import 'reduce_motion.dart';

/// [fullScreen] is a card shown as the full player on its own, for a book
/// with no card on the Absorbing page to grow out of.
enum AbsorbingCardPresentation { card, desktop, fullScreen }

const double kAbsorbingDesktopRowLayoutWidth = 760;

@immutable
class AbsorbingChapterData {
  final String itemKey;
  final String itemId;
  final String? episodeId;
  final List<dynamic> chapters;
  final double totalDuration;
  final double currentPosition;
  final bool isPlaybackActive;
  final bool isCastingThis;
  final double displaySpeed;

  const AbsorbingChapterData({
    required this.itemKey,
    required this.itemId,
    required this.episodeId,
    required this.chapters,
    required this.totalDuration,
    required this.currentPosition,
    required this.isPlaybackActive,
    required this.isCastingThis,
    required this.displaySpeed,
  });
}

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

  /// The chapters this card would list, for a page that shows them in a
  /// panel of its own. Called again whenever they change.
  final ValueChanged<AbsorbingChapterData>? onChapterDataChanged;

  const AbsorbingCard({
    super.key,
    required this.item,
    required this.player,
    this.snapshotKey,
    this.onRemovalSnapshot,
    this.presentation = AbsorbingCardPresentation.card,
    this.preview = false,
    this.onChapterDataChanged,
  });

  @override
  State<AbsorbingCard> createState() => AbsorbingCardState();

  static final Map<String, AbsorbingCardState> _shown = {};
  static final Set<AbsorbingCardState> _all = {};

  /// The player card for this, if one can be seen.
  static AbsorbingCardState? facing(String itemId, String? episodeId) {
    for (final card in _all) {
      if (card._itemId != itemId || card.widget.preview || card._fullScreen) continue;
      if (episodeId != null && card._playsEpisode != episodeId) continue;
      if (card.faceRect != null) return card;
    }
    return null;
  }

  /// The workspace player's cover for this, whether its tab is showing or not.
  static CoverOriginState? workspaceCover(String itemId, String? episodeId) {
    for (final card in _all) {
      if (!card.faceIsBare || card.widget.preview || card._itemId != itemId) continue;
      if (episodeId != null && card._playsEpisode != episodeId) continue;
      final cover = card.coverOrigin;
      if (cover != null) return cover;
    }
    return null;
  }

  /// This book's card grown into the full player, when the card is on
  /// screen. Null otherwise; then [fullScreenRoute] slides it up instead.
  static PageRoute<void>? routeFromCard(String itemId, String? episodeId) {
    final card = _shown[episodeId == null ? itemId : '$itemId-$episodeId'];
    if (card == null || card._visibleRect() == null) return null;
    return card._openLiftRoute();
  }

  /// The card as the full player on its own, sliding up, for a book with no
  /// card on the Absorbing page to grow out of.
  static PageRoute<void> fullScreenRoute(Map<String, dynamic> item, AudioPlayerService player, {bool still = false}) =>
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: still ? Duration.zero : paced(const Duration(milliseconds: 350)),
        reverseTransitionDuration: still ? Duration.zero : paced(const Duration(milliseconds: 300)),
        pageBuilder: (_, __, ___) => Material(
          type: MaterialType.transparency,
          child: AbsorbingCard(
            item: item,
            player: player,
            presentation: AbsorbingCardPresentation.fullScreen,
          ),
        ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
            child: child,
          );
        },
      );
}

class AbsorbingCardState extends State<AbsorbingCard>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin
    implements MiniStandby, PopupCoverSource, TurnsOver {
  ColorScheme? _rawCoverScheme;
  Brightness? _coverBrightness; // brightness used to generate _coverScheme
  bool? _coverTrue; // the True cover colors setting it was made with
  DynamicSchemeVariant? _coverVariantUsed;

  /// The variant the app builds its cover color with: vibrant in Flat.
  DynamicSchemeVariant get _coverVariant =>
      flatNotifier.value || einkModeNotifier.value ? DynamicSchemeVariant.vibrant : DynamicSchemeVariant.tonalSpot;

  // How big the full player's buttons may be drawn, 1 to 1.25, worked out
  // from the heights the last layout measured.
  double _growCap = 1.0;
  bool _growCapPending = false;

  /// Called by the layout with what it measured: the card's [height], the
  /// height of everything that doesn't grow ([others]), and of the two rows
  /// of buttons as drawn [grownBy] times their normal size. Most of the
  /// spare height goes to making them bigger, the rest stays as breathing
  /// room between the rows.
  void _noteGrowRoom(double height, double others, double buttons, double grownBy) {
    final normal = buttons / grownBy;
    if (normal <= 0) return;
    final spare = height - others - normal;
    final cap = (1 + 0.7 * spare / normal).clamp(1.0, 1.25);
    if (_growCapPending || (cap - _growCap).abs() < 0.004) return;
    _growCapPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _growCapPending = false;
      if (mounted) setState(() => _growCap = cap);
    });
  }

  // The card reads these as it draws, so it has to redraw when one changes.
  static final Listenable _colorSettings = Listenable.merge(
      [colorSourceNotifier, useColorEverywhereNotifier, manualSeedNotifier, trueCoverColorsNotifier]);

  void _onColorSettings() {
    if (mounted) setState(() {});
  }

  /// Cover-derived scheme, unless a manual app color is set to apply everywhere.
  ColorScheme? get _coverScheme {
    if (_pickedColorEverywhere) {
      final theme = Theme.of(context);
      // Under the Tonal style the app's own colors are the picked color
      // already, with the accent moved wherever it would not read.
      if (tonalLook) return theme.colorScheme;
      return manualColorScheme(manualSeedNotifier.value, theme.brightness);
    }
    return _rawCoverScheme;
  }

  bool get _pickedColorEverywhere =>
      colorSourceNotifier.value == 'manual' && useColorEverywhereNotifier.value;
  ImageProvider? _coverProvider; // cached for re-deriving on theme change
  String? _coverProviderIdentity;
  bool _isStarting = false;
  List<dynamic>? _fetchedChapters;
  Map<String, dynamic>? _fetchedEbookFile;
  int? _cachedChaptersUpdatedAt;
  bool _ebookKnownFromCache = false;
  bool _wasPlaybackActive = false;
  bool _pendingServerRefresh = false;
  // Server-change tick last acted on, so a same-id item_updated (e.g. an ebook
  // file added to this book) re-runs the full-item fetch. The card is kept
  // alive with a stable key, so without this it never picks up a server change.
  int? _lastSeenUpdatedAt;
  bool _refetchingItem = false;
  // Deferred refill of the expanded item while playback owns the pipe: the
  // background channel answers null instead of queueing behind audio, and a
  // bounded retry picks it up once the pipe is free again.
  Timer? _itemFetchRetryTimer;
  Timer? _deferredActiveFetchTimer;
  int _itemFetchRetries = 0;
  StreamSubscription<Duration>? _chapterTrackSub;
  int _lastChapterIdx = -1;
  ui.Image? _blurredCover; // Precached blurred background
  // The blur bitmap itself lives in CoverBlurCache (with a disk cache); when
  // this card draws one of its bitmaps it holds the lease here, and releasing
  // it - not disposing the image - is how the bitmap goes back to the cache.
  CoverBlurLease? _blurLease;
  // 上一次会话落盘的模糊图：封面还在加载时铺在占位层，等待期不再显示
  // 标题占位（fork 的冷启动观感修复）。
  CoverBlurLease? _placeholderBlurLease;
  String? _blurredCoverIdentity;
  String? _pendingBlurIdentity;
  ui.Image? _pattern;
  // What the pattern on show, and the one being drawn, were made for: the
  // cover, the theme's brightness and the color settings.
  String? _patternKey;
  String? _pendingPatternKey;
  // Mean brightness of the blurred cover's top strip, which is what the
  // progress row is drawn on. Null until the blur is ready, or when the card
  // isn't using the blurred background at all.
  double? _coverTopLuminance;
  List<String> _buttonOrder = PlayerSettings.defaultButtonOrder;
  int _buttonVisibleCount = PlayerSettings.defaultButtonVisibleCount;
  bool _iconsOnly = false;
  bool _moreInline = false;
  String _buttonShape = '';

  /// Round buttons with their names under them in place of the pill grid:
  /// what the desktop player has unless pills are picked, and what a phone
  /// has once round is picked.
  bool get _roundButtons {
    if (AppPlatform.isTv) return false;
    if (_buttonShape.isEmpty) return widget.presentation == AbsorbingCardPresentation.desktop;
    return _buttonShape == 'round';
  }

  /// One bar of icons in place of the pill grid, once that is picked.
  bool get _barButtons => !AppPlatform.isTv && _buttonShape == 'bar';
  bool _rectangleCovers = false;
  bool _chapterButtonsOnBar = false;
  bool _titleUnderCover = false;
  bool _coverPlayButton = false;
  // TVs get the plain cover color: the blurred cover is too much for their
  // graphics to move smoothly.
  String _cardBackgroundSet = AppPlatform.isTv ? 'solid' : 'blurred';

  /// The Tonal background always has the Tonal card; the others have the one
  /// picked, whatever the button style.
  String get _cardBackground => PlayerSettings.einkMode
      ? 'off'
      : tonalLook && !AppPlatform.isTv ? 'tonal' : _cardBackgroundSet;
  bool _speedAdjustedTime = true;
  double _progressTextScale = 1.0; // elapsed/remaining/percent text size (GH #230)
  double _savedSpeed = 1.0; // per-book or default speed for inactive display
  final ValueNotifier<bool> _edgeBarExpanded = ValueNotifier(false);
  final FocusNode _tvPlayFocus = FocusNode(debugLabel: 'card play');
  String? _lastRenderLogSig;
  int? _lastChapterDataSignature;

  @override
  bool get wantKeepAlive => true;

  String get _itemId => widget.item['id'] as String? ?? '';
  Map<String, dynamic> get _media => widget.item['media'] as Map<String, dynamic>? ?? {};
  Map<String, dynamic> get _metadata => _media['metadata'] as Map<String, dynamic>? ?? {};
  String get _title {
    final t = _metadata['title'] as String?;
    if (t != null && t.isNotEmpty) return t;
    return mounted ? AppLocalizations.of(context)!.unknown : 'Unknown';
  }
  String get _author => _metadata['authorName'] as String? ?? '';
  double get _duration {
    final mediaDuration = (_media['duration'] as num?)?.toDouble() ?? 0;
    if (_isPodcastEpisode) return mediaDuration;
    var chaptersEnd = 0.0;
    for (final ch in _chapters) {
      if (ch is! Map) continue;
      final end = (ch['end'] as num?)?.toDouble() ?? 0;
      if (end > chaptersEnd) chaptersEnd = end;
    }
    final serialEnd =
        SerialTrackingService.instance.infoFor(_itemId)?.contentEnd ?? 0;
    return math.max(mediaDuration, math.max(chaptersEnd, serialEnd));
  }
  Map<String, dynamic>? get _ebookFile =>
      (_media['ebookFile'] as Map<String, dynamic>?) ?? _fetchedEbookFile;
  String? get _ebookExt {
    final ext = ebookExt(_ebookFile);
    if (ext.isNotEmpty) return ext;
    // The shelf item is minified and has no ebookFile, but it still carries
    // the format, which is enough to show the Read actions until tapped.
    final format = (_media['ebookFormat'] as String?)?.trim().toLowerCase();
    if (format == null || format.isEmpty) return null;
    return format.startsWith('.') ? format.substring(1) : format;
  }
  List<dynamic> get _chapters {
    // While loaded, the player holds the freshest chapter list (it adopts
    // server updates live); keep a copy so the card still shows the last
    // chapter after the player clears its state on completion.
    if (_isActive && widget.player.chapters.isNotEmpty) {
      _fetchedChapters = widget.player.chapters;
      return widget.player.chapters;
    }
    // Prefer fetched chapters (from full item or episode), fall back to inline data
    if (_fetchedChapters != null && _fetchedChapters!.isNotEmpty) return _fetchedChapters!;
    final inline = _media['chapters'] as List<dynamic>? ?? [];
    if (inline.isNotEmpty) return inline;
    // For podcast episodes, chapters live on the episode object
    final epChapters = _recentEpisode?['chapters'] as List<dynamic>? ?? [];
    if (epChapters.isNotEmpty) return epChapters;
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
    return cast.holdsCast && cast.castingItemId == _itemId;
  }
  bool get _isPlaybackActive => _isActive || _isCastingThis;
  bool get _isPodcastEpisode => _isActive && widget.player.currentEpisodeId != null;

  /// What the episode on this card is called. Null on a book's card.
  String? get _episodeName {
    if (_episodeId == null && !_isPodcastEpisode) return null;
    final playing = _isActive ? widget.player.currentEpisodeTitle?.trim() ?? '' : '';
    if (playing.isNotEmpty) return playing;
    final own = (_recentEpisode?['title'] as String?)?.trim() ?? '';
    return own.isNotEmpty ? own : null;
  }

  String get _itemKey => _episodeId == null ? _itemId : '$_itemId-${_episodeId!}';

  double _rawProgress(LibraryProvider lib) {
    final episodeId = _episodeId ??
        (_isPodcastEpisode ? widget.player.currentEpisodeId : null);
    return episodeId != null
        ? lib.getEpisodeProgress(_itemId, episodeId)
        : lib.getProgress(_itemId);
  }

  Map<String, dynamic>? _progressData(LibraryProvider lib) {
    final episodeId = _episodeId ??
        (_isPodcastEpisode ? widget.player.currentEpisodeId : null);
    return episodeId != null
        ? lib.getEpisodeProgressData(_itemId, episodeId)
        : lib.getProgressData(_itemId);
  }

  /// Saved absolute position when the shown ratio comes from the server row.
  /// Local overrides (offline listening / locally finished) carry only a ratio
  /// that is ahead of the server snapshot, so their currentTime would be stale.
  double? _savedAbsolutePosition(LibraryProvider lib, double ratio) {
    final pd = _progressData(lib);
    final currentTime = (pd?['currentTime'] as num?)?.toDouble();
    if (currentTime == null || currentTime <= 0) return null;
    final serverProgress = (pd?['progress'] as num?)?.toDouble() ?? 0;
    if ((ratio - serverProgress).abs() > 0.0005) return null;
    return currentTime;
  }

  double _savedPosition(LibraryProvider lib, double ratio, double duration) {
    return _savedAbsolutePosition(lib, ratio) ?? ratio * duration;
  }

  double _savedProgress(LibraryProvider lib, double ratio, double duration) {
    if (duration <= 0) return ratio;
    final pos = _savedAbsolutePosition(lib, ratio);
    if (pos == null) return ratio;
    return (pos / duration).clamp(0.0, 1.0);
  }

  /// The chapters this card would list right now, and where in them it is.
  AbsorbingChapterData _chapterData() {
    final cast = ChromecastService();
    final chapters = _isCastingThis && cast.castingChapters.isNotEmpty
        ? cast.castingChapters
        : _isActive && widget.player.chapters.isNotEmpty
            ? widget.player.chapters
            : _chapters;
    final totalDuration = _isCastingThis && cast.castingDuration > 0
        ? cast.castingDuration
        : _isActive && widget.player.totalDuration > 0
            ? widget.player.totalDuration
            : _effectiveDuration;
    final displaySpeed = !_speedAdjustedTime
        ? 1.0
        : _isCastingThis
            ? cast.castSpeed
            : _isActive
                ? widget.player.speed
                : _savedSpeed;
    final serial = SerialTrackingService.instance;
    final serialCaughtUp = !_isPodcastEpisode &&
        serial.isFollowed(_itemId) &&
        serial.isCaughtUp(_itemId) &&
        !serial.hasPendingUpdate(_itemId);
    final double currentPosition;
    if (_isCastingThis) {
      currentPosition = cast.castPosition.inMilliseconds / 1000.0;
    } else if (_isActive) {
      currentPosition = widget.player.position.inMilliseconds / 1000.0;
    } else if (serialCaughtUp) {
      currentPosition = totalDuration > 1 ? totalDuration - 1 : totalDuration;
    } else {
      final lib = context.read<LibraryProvider>();
      currentPosition = _savedPosition(lib, _rawProgress(lib), totalDuration);
    }
    return AbsorbingChapterData(
      itemKey: _itemKey,
      itemId: _itemId,
      episodeId: _episodeId,
      chapters: List<dynamic>.unmodifiable(chapters),
      totalDuration: totalDuration,
      currentPosition: currentPosition,
      isPlaybackActive: _isPlaybackActive,
      isCastingThis: _isCastingThis,
      displaySpeed: displaySpeed,
    );
  }

  /// Hands the page this card's chapters when they are not the ones it was
  /// last given. While the book plays the list follows the player itself, so
  /// the position only counts for a book that is not playing, and then only
  /// as far as which chapter it is in.
  void _publishChapterData() {
    final callback = widget.onChapterDataChanged;
    if (callback == null) return;
    final data = _chapterData();
    final restingChapter = data.isPlaybackActive
        ? null
        : data.chapters.indexWhere((chapter) =>
            chapter is Map &&
            data.currentPosition >= ((chapter['start'] as num?)?.toDouble() ?? 0) &&
            data.currentPosition < ((chapter['end'] as num?)?.toDouble() ?? 0));
    final signature = Object.hash(
      restingChapter,
      data.itemKey,
      Object.hashAll(data.chapters.map((chapter) => chapter is Map
          ? Object.hash(chapter['title'], chapter['start'], chapter['end'])
          : chapter.hashCode)),
      data.totalDuration,
      data.isPlaybackActive,
      data.isCastingThis,
      data.displaySpeed,
    );
    if (signature == _lastChapterDataSignature) return;
    _lastChapterDataSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _itemKey == data.itemKey) callback(data);
    });
  }

  // For inactive podcast show cards: recentEpisode is embedded in the continue-listening entity
  Map<String, dynamic>? get _recentEpisode => widget.item['recentEpisode'] as Map<String, dynamic>?;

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

  String? get _coverUrl {
    final lib = context.read<LibraryProvider>();
    return lib.getCoverUrl(_itemId, width: 1200);
  }

  int? _coverUpdatedAt(LibraryProvider lib) {
    final key = widget.item['_absorbingKey'] as String? ?? _itemId;
    final cached = lib.absorbingItemCache[key];
    final candidates = <Object?>[
      widget.item['updatedAt'],
      cached?['updatedAt'],
      lib.itemUpdatedAt(_itemId),
    ];

    int? newest;
    for (final candidate in candidates) {
      final timestamp = switch (candidate) {
        num value => value.toInt(),
        String value => int.tryParse(value),
        _ => null,
      };
      if (timestamp != null && (newest == null || timestamp > newest)) {
        newest = timestamp;
      }
    }
    return newest;
  }

  String? _coverIdentity(String? coverUrl, LibraryProvider lib) {
    if (coverUrl == null) return null;
    // 本地封面是原地覆盖的，路径不变；identity 带上 mtime/size 后模糊图和配色
    // 缓存才会跟着封面更新，也与 AbsorbingScreen 预热用的是同一套键。
    if (coverUrl.startsWith('/')) return coverCacheIdentity(coverUrl);
    return stableCoverCacheKey(coverUrl, updatedAt: _coverUpdatedAt(lib));
  }

  String? _currentCoverIdentity() {
    final lib = context.read<LibraryProvider>();
    // ts 显式传进去：与预热的取值（item updatedAt 与本地映射里较新的那个）
    // 对齐，卡片和预热算出的 identity 才是同一个，租约才能命中。
    final coverUrl =
        lib.getCoverUrl(_itemId, width: 1200, updatedAt: _coverUpdatedAt(lib));
    return _coverIdentity(coverUrl, lib);
  }

  @override
  void initState() {
    super.initState();
    AbsorbingCard._all.add(this);
    // Baseline the server-change tick so only a CHANGE after mount re-fetches
    // (the initial fill is handled by _fetchChaptersIfNeeded below).
    _lastSeenUpdatedAt = context.read<LibraryProvider>().itemUpdatedAt(_itemId);
    _wasPlaybackActive = _isPlaybackActive;
    _fetchChaptersIfNeeded();
    _startChapterTracking();
    _offerToMiniPlayer();
    ChromecastService().addListener(_onCastChanged);
    DownloadService().addListener(_onDownloadChanged);
    PlayerSettings.settingsChanged.addListener(_reloadButtonOrder);
    NativeTabBar.active.addListener(_onLookChanged);
    LyricsService.instance.addListener(_onWords);
    if (_wantsWords) {
      _wordsUp = true;
      _wordsTurn.value = 1;
    }
    _wordsTurn.addStatusListener((s) => _moving(_wordsTurn, s.isAnimating));
    _grow.addStatusListener((s) => _moving(_grow, s.isAnimating));
    turning.addListener(_onTurning);
    _colorSettings.addListener(_onColorSettings);
    CoverAccents.changes.addListener(_onCoverAccentsChanged);
    _reloadButtonOrder();
    SerialTrackingService.instance.addListener(_onSerialChanged);
    if (AppPlatform.isTv && _fullScreen) {
      // Opened as the player on its own: the remote starts on play.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tvPlayFocus.requestFocus();
      });
    }
    // AbsorbingScreen 已经把邻近卡片的模糊图预热进 CoverBlurCache（上一次
    // 会话的由 app_shell 记录并预加载）。initState 里同步取一次租约，首帧
    // 就是模糊背景，而不是先占位再等一次异步渲染。
    final lib = context.read<LibraryProvider>();
    final initialUrl =
        lib.getCoverUrl(_itemId, width: 1200, updatedAt: _coverUpdatedAt(lib));
    final initialIdentity = _coverIdentity(initialUrl, lib);
    if (initialIdentity != null) {
      final cached = CoverBlurCache.instance.lease(initialIdentity);
      if (cached != null) {
        _blurLease = cached;
        _blurredCover = cached.image;
        _blurredCoverIdentity = initialIdentity;
      } else if (initialUrl != null && initialUrl.isNotEmpty) {
        // Fresh process: the blurred bitmap may already be on disk from the
        // last session. Read it now instead of waiting for the clear cover
        // to finish decoding first, so the card doesn't sit on a dark/title
        // placeholder.
        _pendingBlurIdentity = initialIdentity;
        final ImageProvider provider = isLocalFilePath(initialUrl)
            ? FileImage(File(initialUrl))
            : CachedNetworkImageProvider(
                imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet,
                initialUrl,
                headers: lib.mediaHeaders,
                cacheKey: initialIdentity,
              );
        unawaited(_precacheBlur(provider, initialIdentity));
      }
    }
    // 占位层：app_shell 已把上次会话的模糊封面记到本 item 名下并预加载进
    // 内存；同步取租约让占位层第一帧就是模糊封面，没有才异步读盘（先按
    // 本卡片自己的 identity 读，未记过也不至于退回标题首字占位）。
    final latestPlaceholder =
        CoverBlurCache.instance.cachedLatestLeaseFor(_lyricsKey);
    if (latestPlaceholder != null) {
      _placeholderBlurLease = latestPlaceholder;
    } else {
      unawaited(_loadPlaceholderBlur(initialIdentity));
    }
    _registerShown();
    if (_fullScreen) {
      // Shown as the full player on its own, it follows playback the same
      // way a grown card does.
      _wasPlayingHere = _playingHere;
      widget.player.addListener(_onPlaybackMoved);
    }
  }

  void _onSpeedMaybeChanged() => _loadSavedSpeed();

  void _onSerialChanged() {
    if (!mounted) return;
    if (_chapters.isEmpty) unawaited(_fetchChaptersIfNeeded());
    unawaited(_catchUpSerialStructure());
    setState(() {});
  }

  bool _serialCatchUpInFlight = false;

  /// A previous build could consume a server revision without recording its
  /// growth (the old 10s serial check timed out while the shared item fetch
  /// took longer), or leave a stale count after a file was removed. The
  /// chapter cache is already fresh in that case, so compare its count with
  /// the tracking baseline once and repair the mismatch by observing a fresh
  /// full item.
  Future<void> _catchUpSerialStructure() async {
    if (_serialCatchUpInFlight ||
        widget.preview ||
        !_isPlaybackActive ||
        _isPodcastEpisode ||
        _itemId.length > 36 ||
        _chapters.isEmpty) {
      return;
    }
    final info = SerialTrackingService.instance.infoFor(_itemId);
    if (info == null ||
        !info.followed ||
        info.chapterCount <= 0 ||
        _chapters.length == info.chapterCount) {
      return;
    }
    _serialCatchUpInFlight = true;
    try {
      await _fetchChaptersIfNeeded(force: true);
    } finally {
      _serialCatchUpInFlight = false;
    }
  }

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
    if (_itemId == widget.player.currentItemId) return widget.player.currentLibraryId;
    return null;
  }

  void _reloadCoverShape() {
    PlayerSettings.getRectangleCoversFor(_resolveLibraryId()).then((v) {
      if (mounted && v != _rectangleCovers) setState(() => _rectangleCovers = v);
    });
  }

  Future<void> _loadSavedSpeed() async {
    final bookSpeed = await PlayerSettings.getBookSpeed(_itemId);
    final speed = bookSpeed ?? await PlayerSettings.defaultSpeedFor(libraryId: _resolveLibraryId());
    if (mounted && speed != _savedSpeed) setState(() => _savedSpeed = speed);
  }

  String _buttonFill = PlayerSettings.cardButtonFill;

  // The iOS glass look was switched on or off: the card draws differently.
  void _onLookChanged() {
    if (mounted) setState(() {});
  }

  void _reloadButtonOrder() {
    // The buttons read the fill themselves; the card only has to redraw them.
    if (mounted && PlayerSettings.cardButtonFill != _buttonFill) {
      setState(() => _buttonFill = PlayerSettings.cardButtonFill);
    }
    PlayerSettings.getCardButtonOrder().then((o) {
      if (mounted && o.join(',') != _buttonOrder.join(',')) setState(() => _buttonOrder = o);
    });
    PlayerSettings.getCardButtonVisibleCount().then((c) {
      if (mounted && c != _buttonVisibleCount) setState(() => _buttonVisibleCount = c);
    });
    PlayerSettings.getCardIconsOnly().then((v) {
      if (mounted && v != _iconsOnly) setState(() => _iconsOnly = v);
    });
    PlayerSettings.getCardButtonShape().then((v) {
      if (mounted && v != _buttonShape) setState(() => _buttonShape = v);
    });
    PlayerSettings.getCardMoreInline().then((v) {
      if (mounted && v != _moreInline) {
        setState(() {
          _moreInline = v;
          if (v && !_buttonOrder.contains('_more')) {
            final insertAt = (_buttonVisibleCount >= 9 ? 8 : _buttonVisibleCount).clamp(0, _buttonOrder.length);
            _buttonOrder.insert(insertAt, '_more');
            _buttonVisibleCount = (_buttonVisibleCount < 9 ? _buttonVisibleCount + 1 : 9);
            PlayerSettings.setCardButtonOrder(_buttonOrder);
            PlayerSettings.setCardButtonVisibleCount(_buttonVisibleCount);
          }
        });
      }
    });
    _reloadCoverShape();
    PlayerSettings.getCoverPlayButton().then((v) {
      if (mounted && v != _coverPlayButton) setState(() => _coverPlayButton = v);
    });
    PlayerSettings.getSpeedAdjustedTime().then((v) {
      if (mounted && v != _speedAdjustedTime) setState(() => _speedAdjustedTime = v);
    });
    PlayerSettings.getProgressTextScale().then((v) {
      if (mounted && v != _progressTextScale) setState(() => _progressTextScale = v);
    });
    PlayerSettings.getCardBackground().then((v) {
      if (AppPlatform.isTv) return;
      if (mounted && v != _cardBackgroundSet) setState(() => _cardBackgroundSet = v);
    });
    PlayerSettings.getChapterButtonsOnBar().then((v) {
      if (mounted && v != _chapterButtonsOnBar) setState(() => _chapterButtonsOnBar = v);
    });
    PlayerSettings.getCardTitleUnderCover().then((v) {
      if (mounted && v != _titleUnderCover) setState(() => _titleUnderCover = v);
    });
    _loadSavedSpeed();
  }

  void _onDownloadChanged() { if (mounted) setState(() {}); }

  void _onCastChanged() {
    _startChapterTracking();
    if (mounted) setState(() {});
  }

  /// Paint the real chapter title and the chapter-scoped bar on the first
  /// frame of a cold start.
  ///
  /// The shelf item is a minified entity and carries no `media.chapters`, so
  /// an inactive card falls back to the book title and the whole-book span:
  /// that is why the continue-listening card showed the book name and total
  /// progress until the multi-MB expanded item came back over the wire.
  /// `ChapterCache` holds just that list (a few KB) from the last fetch or
  /// playback, so reading it back restores the fork's disk-first behaviour
  /// without decoding the full item.
  Future<void> _hydrateChaptersFromDisk() async {
    // Podcast chapters belong to the episode, not the item: the cache holds
    // the item's own list and must never stand in for one of its episodes.
    if (_episodeId != null) return;
    if (_chapters.isNotEmpty && _ebookFile != null) return;
    final api = context.read<AuthProvider>().apiService;
    ChapterCacheMeta? meta;
    try {
      meta = await ChapterCache.readMeta(_itemId);
    } catch (_) {}
    if (!mounted) return;
    if (meta != null) {
      if (_chapters.isEmpty && meta.chapters.isNotEmpty) {
        _applyChapters(meta.chapters);
      }
      _cachedChaptersUpdatedAt = meta.updatedAt;
      if (meta.ebookKnown) {
        _ebookKnownFromCache = true;
        final ef = meta.ebookFile;
        if (ef != null && _ebookFile == null && mounted) {
          setState(() => _fetchedEbookFile = ef);
        }
      }
    }
    if (widget.preview) return;
    if (_chapters.isNotEmpty && _ebookKnownFromCache) return;
    // Cache miss (a copy written before the chapter cache existed, or one
    // invalidated by an item_updated): the full item on disk still has the
    // list. Large payloads decode off the UI isolate.
    Map<String, dynamic>? full;
    try {
      full = await api?.getCachedLibraryItem(_itemId);
    } catch (_) {}
    if (!mounted || full == null) return;
    final media = full['media'] as Map<String, dynamic>? ?? {};
    if (_chapters.isEmpty) {
      final chapters = media['chapters'] as List<dynamic>? ?? const [];
      if (chapters.isNotEmpty) _applyChapters(chapters, item: full);
    }
    if (_ebookFile == null) {
      final ef = resolveEbookFile(full);
      if (ef != null && mounted) setState(() => _fetchedEbookFile = ef);
    }
    _cachedChaptersUpdatedAt ??= (full['updatedAt'] as num?)?.toInt();
    _ebookKnownFromCache = true;
  }

  void _applyChapters(List<dynamic> chapters, {Map<String, dynamic>? item}) {
    setState(() => _fetchedChapters = chapters);
    // The active card's player may have restored paused with no chapter list
    // of its own, or still hold the pre-update list after a server chapter
    // edit; hand the fresh list over through the player's timeline guard so
    // an unmappable file change cannot relabel the playing audio.
    if (_isActive &&
        !widget.player.applyFreshServerChapters(chapters, item: item)) {
      debugPrint(
        '[Card] Kept live chapters for $_itemId: refreshed '
        '${chapters.length} chapter(s) do not match loaded tracks',
      );
    }
  }

  /// The background channel skips (returns null) while audio owns the pipe or
  /// another card's transfer is running, so come back once it settles. Five
  /// seconds apart for up to five minutes - a chapter seek restarts the
  /// settle window, so a longer gap would miss every pause. Chapters already
  /// painted from disk; this only fills the ebook file and any chapter edit
  /// made after the cache was written.
  void _scheduleItemFetchRetry() {
    if (!mounted || _itemFetchRetries >= 60) return;
    _itemFetchRetryTimer?.cancel();
    _itemFetchRetryTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      _itemFetchRetries++;
      unawaited(_fetchChaptersIfNeeded());
    });
  }

  void _scheduleDeferredActiveFetch({bool force = false}) {
    if (_deferredActiveFetchTimer != null) return;
    _deferredActiveFetchTimer = Timer(const Duration(seconds: 2), () {
      _deferredActiveFetchTimer = null;
      if (!mounted || widget.preview || !_isPlaybackActive) return;
      if (!widget.player.backgroundItemFetchAllowed) {
        _scheduleDeferredActiveFetch(force: force);
        return;
      }
      unawaited(_fetchChaptersIfNeeded(force: force));
    });
  }

  Future<void> _fetchChaptersIfNeeded({
    bool prioritize = false,
    bool force = false,
  }) async {
    final inlineEbook = _media['ebookFile'] as Map<String, dynamic>?;
    final complete = _chapters.isNotEmpty && inlineEbook != null;
    // The back of the card wants the rest of the book too, or its details
    // would change shape as they are turned to.
    final wholeKey = _episodeId == null ? _itemId : '$_itemId-$_episodeId';
    if (!force) {
      await _hydrateChaptersFromDisk();
      unawaited(_catchUpSerialStructure());
      // The settings preview is not the live card: read local data if present,
      // but don't start background item transfers or their retry timers.
      if (widget.preview) return;
      // Skip when the inline item already has both chapters and ebookFile
      if (!prioritize && complete) return;
      // Chapters + ebook availability from the on-disk cache cover what the
      // card paints, as long as neither the shelf item nor the provider's
      // revision tick is newer. Pulling the multi-MB full item again every
      // cold start was the stutter source.
      final shelfTs = (widget.item['updatedAt'] as num?)?.toInt();
      final providerTs = context.read<LibraryProvider>().itemUpdatedAt(_itemId);
      int? newestTs;
      for (final t in [shelfTs, providerTs]) {
        if (t != null && (newestTs == null || t > newestTs)) newestTs = t;
      }
      final cachedTs = _cachedChaptersUpdatedAt;
      if (!prioritize &&
          _chapters.isNotEmpty &&
          _ebookKnownFromCache &&
          (newestTs == null || cachedTs == null || cachedTs >= newestTs)) {
        return;
      }
      // Inactive cards stay local-only: pulling the multi-MB expanded item
      // for every visible card can stall the tunnel behind an aborted
      // response when the user switches books. Fill it in when the card
      // becomes active or when an ebook action asks for it.
      if (!prioritize && !_isPlaybackActive) return;
    } else if (widget.preview) {
      return;
    }
    // A playback start owns the tunnel for its first bytes. The forced
    // fetches (serial structure catch-up / server-revision refresh) used to
    // run right when a card became active, and their 2-4 MB body raced the
    // first audio range (start ready delayed 1.2-1.9 s in the 12-27 log).
    // Wait until the player allows low-priority item reads again (steady
    // playback or paused), then fill the card in.
    if (!prioritize &&
        _isPlaybackActive &&
        !widget.player.backgroundItemFetchAllowed) {
      _scheduleDeferredActiveFetch(force: force);
      return;
    }
    // Fetch full item to fill in whatever's missing / whatever changed.
    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    final api = auth.apiService;
    if (api == null) return;
    try {
      // Automatic fills use the low-priority channel rather than
      // getLibraryItem: a card's expanded item is multi-MB, and three cards
      // fetching at once owned the pipe while audio was starting (3.4 + 6.6 +
      // 2.9MB in the field log). That path serializes transfers and yields to
      // playback; a user-initiated Read or a server-change refresh waits for
      // the item instead.
      Map<String, dynamic>? revisionItem;
      if (force) {
        final providerTs =
            context.read<LibraryProvider>().itemUpdatedAt(_itemId);
        revisionItem =
            api.recentLibraryItemForRevision(_itemId, providerTs);
      }
      final expandedItem = _isPodcastEpisode;
      final fullItem = revisionItem ??
          ((prioritize || force)
              ? await api.getLibraryItem(_itemId, expanded: expandedItem)
              : await api.fetchLibraryItemBackground(
                  _itemId,
                  expanded: expandedItem,
                ));
      if (fullItem == null) {
        if (!force) _scheduleItemFetchRetry();
        return;
      }
      _itemFetchRetries = 0;
      _pendingServerRefresh = false;
      if (!_isPodcastEpisode && _itemId.length <= 36) {
        lib.observeSerialItem(_itemId, fullItem, source: 'card');
      }
      ProgressSyncService().updateServerDurationFromItem(_itemId, fullItem);
      if (mounted) {
        final media = fullItem['media'] as Map<String, dynamic>? ?? {};
        if (_episodeId == null) {
          final id = _itemId;
          final edits = MetadataOverrideService();
          unawaited(edits.get(id).then((own) =>
              WholeBooks.keep(auth, id, own == null ? fullItem : edits.applyOverrides(fullItem, own))));
          ProviderLogo.warm(api.baseUrl, api.mediaHeaders, fullItem);
        } else {
          // A show can have thousands of episodes; only this one is kept.
          final id = _episodeId;
          WholeBooks.keep(auth, wholeKey, {
            ...fullItem,
            'media': {
              ...media,
              'episodes': [
                for (final e in media['episodes'] as List<dynamic>? ?? const [])
                  if (e is Map && e['id'] == id) e,
              ],
            },
          });
        }
        if (complete) return;
        // Cache ebookFile if the inline item didn't have it. resolveEbookFile
        // also covers supplementary-only books (audiobooks-only libraries
        // never set media.ebookFile).
        if (inlineEbook == null || force) {
          final ef = resolveEbookFile(fullItem);
          setState(() => _fetchedEbookFile = ef);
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
        _cachedChaptersUpdatedAt = (fullItem['updatedAt'] as num?)?.toInt();
        _ebookKnownFromCache = true;
        if (chapters.isNotEmpty) {
          _applyChapters(chapters, item: fullItem);
        }
      }
    } catch (_) {}
  }

  /// Re-fetch the full item when the server reports this book changed (socket
  /// item_updated bumps the provider's per-item tick). Targets the case where
  /// an ebook file is added while the app is open: the card's minified entity
  /// never carries ebookFile and the one-time initState fetch found none, so
  /// the "Read" action would stay disabled until a restart. Only fires while
  /// the ebook is still missing, so ordinary cover/metadata updates don't
  /// trigger needless fetches.
  void _maybeRefetchOnServerChange(LibraryProvider lib) {
    final ts = lib.itemUpdatedAt(_itemId);
    if (ts == _lastSeenUpdatedAt) return;
    final firstTick = _lastSeenUpdatedAt == null;
    _lastSeenUpdatedAt = ts;
    if (firstTick &&
        (ts == null ||
            (_cachedChaptersUpdatedAt != null &&
                ts <= _cachedChaptersUpdatedAt!))) {
      return;
    }
    // The cover may have changed server-side. Drop the cached provider and
    // accent scheme so they re-derive from the new cache-busted URL (the
    // blurred background already re-derives itself on URL change in build).
    _coverProvider = null;
    _rawCoverScheme = null;
    if (widget.preview || _refetchingItem) return;
    _ebookKnownFromCache = false;
    if (!_isPlaybackActive) {
      _pendingServerRefresh = true;
      return;
    }
    _refetchingItem = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // A newer revision may have added chapters, not just an ebook: always
        // pull the fresh item instead of stopping at the old ebook check.
        await _fetchChaptersIfNeeded(force: true);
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
          if (posS >= start && posS < end) { idx = i; break; }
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
      final chapters = widget.player.chapters.isNotEmpty ? widget.player.chapters : _chapters;
      if (chapters.isEmpty) {
        final sec = pos.inSeconds;
        if (sec != _lastChapterIdx) {
          _lastChapterIdx = sec;
          if (mounted) setState(() {});
        }
        return;
      }
      final svcIdx = widget.player.chapters.isNotEmpty
          ? widget.player.currentChapterIndex
          : null;
      if (svcIdx != null && svcIdx >= 0 && svcIdx < chapters.length) {
        final idx = svcIdx;
        if (idx != _lastChapterIdx) {
          _lastChapterIdx = idx;
          if (mounted) setState(() {});
        }
        return;
      }
      int idx = 0;
      for (int i = 0; i < chapters.length; i++) {
        final ch = chapters[i] as Map<String, dynamic>;
        final start = (ch['start'] as num?)?.toDouble() ?? 0;
        final end = (ch['end'] as num?)?.toDouble() ?? 0;
        if (posS >= start && posS < end) { idx = i; break; }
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
    // Re-derive cover color scheme when theme brightness changes
    _rederiveCoverScheme();
  }

  @override
  void didUpdateWidget(AbsorbingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.item['id'] as String? ?? '';
    final wasPlaybackActive = _wasPlaybackActive;
    if (oldId != _itemId) {
      // Item changed — reset all stale state
      _deferredActiveFetchTimer?.cancel();
      _deferredActiveFetchTimer = null;
      _rawCoverScheme = null;
      _coverBrightness = null;
      _coverProvider = null;
      _coverProviderIdentity = null;
      _discardBlurredCover();
      _fetchedChapters = null;
      _fetchedEbookFile = null;
      _coverPaletteColor = null;
      _paletteFor = null;
      _lastChapterIdx = -1;
      _lastChapterDataSignature = null;
      _pendingServerRefresh = false;
      _lastSeenUpdatedAt = context.read<LibraryProvider>().itemUpdatedAt(_itemId);
      _fetchChaptersIfNeeded();
      // The per-show speed is item state too - without this, a card recycled
      // for a different item shows times computed at the old item's speed.
      _loadSavedSpeed();
    }
    final nowPlaybackActive = _isPlaybackActive;
    _wasPlaybackActive = nowPlaybackActive;
    if (!nowPlaybackActive) {
      _itemFetchRetryTimer?.cancel();
      _itemFetchRetryTimer = null;
      _deferredActiveFetchTimer?.cancel();
      _deferredActiveFetchTimer = null;
    }
    if (oldId == _itemId && nowPlaybackActive && !wasPlaybackActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isPlaybackActive) return;
        if (_pendingServerRefresh) {
          _pendingServerRefresh = false;
          unawaited(_fetchChaptersIfNeeded(force: true));
        } else {
          unawaited(_fetchChaptersIfNeeded());
        }
      });
    }
    // Re-resolve the cover shape: the item (or its libraryId) may have changed,
    // or the player may now know the library for the item that just started.
    _reloadCoverShape();
    if (oldWidget.player != widget.player) _startChapterTracking();
    _registerShown();
    _offerToMiniPlayer();
  }

  void _offerToMiniPlayer() {
    if (widget.presentation == AbsorbingCardPresentation.desktop) {
      MiniWindow.standby = this;
    } else if (identical(MiniWindow.standby, this)) {
      MiniWindow.standby = null;
    }
  }

  /// 占位模糊图不在内存里时从磁盘读（上次会话落盘的那张）。
  Future<void> _loadPlaceholderBlur([String? fallbackIdentity]) async {
    var lease = await CoverBlurCache.instance.latestLeaseFor(_lyricsKey);
    if (lease == null && fallbackIdentity != null) {
      lease = await CoverBlurCache.instance.leaseFromDisk(fallbackIdentity);
    }
    if (!mounted || _blurLease != null || _placeholderBlurLease != null) {
      lease?.release();
      return;
    }
    setState(() => _placeholderBlurLease = lease);
  }

  /// 缺图/加载中的占位：色调渐变 + 标题首字 + 缺图图标；这张封面还留着模糊图
  /// （上次会话的占位租约或本卡的模糊背景）时铺模糊图，等待期与完成后的
  /// 观感一致（fork 的冷启动占位修复）。
  Widget _coverMissingPlaceholder(ColorScheme cs) {
    final current = _blurLease;
    final placeholder = _placeholderBlurLease;
    final initial =
        _title.isNotEmpty ? _title.characters.first.toUpperCase() : '';
    final soft = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primaryContainer, cs.surfaceContainerHighest],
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
            key: ValueKey('blur-ph-${_blurredCoverIdentity ?? current.hashCode}'),
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 220),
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

  /// 释放当前的模糊底图。租约在手时图归缓存所有，只能 release 租约；
  /// 自己离屏渲染的那张才归卡片 dispose。
  void _discardBlurredCover() {
    final lease = _blurLease;
    _blurLease = null;
    final image = _blurredCover;
    _blurredCover = null;
    _blurredCoverIdentity = null;
    _pendingBlurIdentity = null;
    _coverTopLuminance = null;
    if (lease != null) {
      lease.release();
    } else {
      image?.dispose();
    }
    _pattern?.dispose();
    _pattern = null;
    _patternKey = null;
    _pendingPatternKey = null;
  }

  @override
  String get miniItemId => _itemId;

  @override
  String get miniTitle {
    final episode = (_recentEpisode?['title'] as String?)?.trim() ?? '';
    return _episodeId != null && episode.isNotEmpty ? episode : _title;
  }

  @override
  String get miniAuthor => _author;

  @override
  Future<String?> miniStart() => _start();

  @override
  void dispose() {
    final route = _route;
    final nav = route?.navigator;
    if (identical(MiniWindow.standby, this)) MiniWindow.standby = null;
    AbsorbingCard._all.remove(this);
    _unregisterShown();
    _endLift();
    _removeGrowEntry();
    if (route != null && nav != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) nav.pop();
      });
    }
    _tvPlayFocus.dispose();
    _grow.dispose();
    LyricsService.instance.removeListener(_onWords);
    _turn?.removeStatusListener(_onTurnStatus);
    final movers = [_wordsTurn, _grow, turning, _bodyKey];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final m in movers) {
        LyricsService.instance.setCardMoving(m, false);
      }
    });
    _words.dispose();
    _wordsTurn.dispose();
    _liftTick.dispose();
    widget.player.removeListener(_onPlaybackMoved);
    PlayerSettings.settingsChanged.removeListener(_reloadButtonOrder);
    NativeTabBar.active.removeListener(_onLookChanged);
    _colorSettings.removeListener(_onColorSettings);
    CoverAccents.changes.removeListener(_onCoverAccentsChanged);
    ChromecastService().removeListener(_onCastChanged);
    DownloadService().removeListener(_onDownloadChanged);
    SerialTrackingService.instance.removeListener(_onSerialChanged);
    widget.player.removeListener(_onSpeedMaybeChanged);
    _chapterTrackSub?.cancel();
    _itemFetchRetryTimer?.cancel();
    _deferredActiveFetchTimer?.cancel();
    _deferredActiveFetchTimer = null;
    _discardBlurredCover();
    _placeholderBlurLease?.release();
    _edgeBarExpanded.dispose();
    super.dispose();
  }

  /// The cover's own most striking colour, picked the way the home screen
  /// picks it, for the solid and gradient backgrounds. The Material scheme
  /// smooths every cover toward the same soft tones, so dark covers all came
  /// out a similar pink.
  Color? _coverPaletteColor;
  String? _paletteFor;

  /// The color this card's pop-ups are drawn in under the Tonal background,
  /// so the chapters or sleep timer of a book that isn't playing match it.
  @override
  Color? get popupCover => _coverPaletteColor;

  ThemeData? _ownTheme;
  ThemeData? _ownThemeFrom;
  Color? _ownThemeCover;
  String? _ownThemeKind;

  /// The cover color a Tonal card background is made from, when that is the
  /// background: all of the card's colors come from it then.
  Color? get _tonalCardColor => _cardBackground == 'tonal' &&
          widget.presentation != AbsorbingCardPresentation.desktop
      ? _backgroundCoverColor
      : null;

  /// The theme the card's parts read. On the Tonal card background every
  /// color is the card's own cover's. Under the Tonal style it is the card's
  /// own book in Tonal shades, so a card that is not the playing book does
  /// not borrow the playing book's color for its bars and buttons.
  /// Anywhere else the card keeps the app's surfaces but draws its grays in
  /// its own book's ink, so an idle button on another book's card isn't
  /// tinted with the playing book's color.
  ThemeData _cardTheme(ThemeData theme) {
    final tonalCard = _tonalCardColor;
    final cover = tonalCard ?? _coverPaletteColor;
    if (tonalCard == null && (!tonalLook || cover == null)) {
      if (tonalLook || _pickedColorEverywhere || PlayerSettings.einkMode || einkModeNotifier.value) return theme;
      // Until its own pick is in, the playing book's card is already right.
      if (cover == null && _isActive) return theme;
      final variant = _coverVariant;
      final kind = 'ink-${variant.name}';
      final own = _ownTheme;
      if (own != null && identical(theme, _ownThemeFrom) && cover == _ownThemeCover && kind == _ownThemeKind) {
        return own;
      }
      _ownThemeFrom = theme;
      _ownThemeCover = cover;
      _ownThemeKind = kind;
      return _ownTheme = withCardInk(theme, cardInkScheme(cover, theme.brightness, variant));
    }
    if (cover == null || (tonalCard == null && _pickedColorEverywhere)) return theme;
    final kind = tonalCard != null ? 'card' : 'style-${trueCoverColorsNotifier.value}';
    final own = _ownTheme;
    if (own != null && identical(theme, _ownThemeFrom) && cover == _ownThemeCover && kind == _ownThemeKind) {
      return own;
    }
    _ownThemeFrom = theme;
    _ownThemeCover = cover;
    _ownThemeKind = kind;
    if (tonalCard != null) {
      final base = tonalLook ? tonalBookThemeData(theme, cover) : theme;
      return _ownTheme = base.copyWith(
        colorScheme: tonalCardScheme(tonalCard, dark: theme.brightness == Brightness.dark),
      );
    }
    return _ownTheme = tonalBookThemeData(theme, cover);
  }

  Color? get _backgroundCoverColor {
    if (PlayerSettings.einkMode) return null;
    if (colorSourceNotifier.value == 'manual' && useColorEverywhereNotifier.value) return null;
    final c = _coverPaletteColor;
    return c == null ? null : shownCoverColor(c);
  }

  void _pickCoverPaletteColor(ImageProvider provider, String coverIdentity) {
    if (_paletteFor == coverIdentity) return;
    _paletteFor = coverIdentity;
    _coverPaletteColor = CoverAccents.known(coverIdentity) ??
        CoverPaletteCache.instance.accentFor(coverIdentity);
    if (_coverPaletteColor != null) return;
    CoverAccents.seed(coverIdentity, provider).then((color) {
      if (color != null) {
        CoverPaletteCache.instance.storeAccent(coverIdentity, color);
      }
      if (!mounted || _paletteFor != coverIdentity || color == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _paletteFor == coverIdentity) setState(() => _coverPaletteColor = color);
      });
    }).catchError((_) {});
  }

  /// A cover was picked again after it changed: take the new pick, keeping
  /// the colors shown until it is in.
  void _onCoverAccentsChanged() {
    final provider = _coverProvider;
    final identity = _coverProviderIdentity;
    if (!mounted || provider == null || identity == null) return;
    final had = _coverPaletteColor;
    _paletteFor = null;
    _pickCoverPaletteColor(provider, identity);
    _coverPaletteColor ??= had;
    _coverBrightness = null;
    _rederiveCoverScheme();
    setState(() {});
  }

  void _onCoverLoaded(ImageProvider provider, String coverIdentity) {
    if (_currentCoverIdentity() != coverIdentity) return;
    // No logging here on purpose: this runs from the image builder on every
    // build of the card, and a field log showed it producing 5k lines in three
    // minutes (the card row rebuilding per frame) - enough logcat I/O to hold
    // the UI thread by itself.
    _pickCoverPaletteColor(provider, coverIdentity);
    if (_coverProviderIdentity != coverIdentity) {
      _rawCoverScheme = null;
      _coverBrightness = null;
    }
    _coverProvider = provider;
    _coverProviderIdentity = coverIdentity;
    _rederiveCoverScheme();
    // Precache the blurred version of the cover, but only when the blurred
    // background is actually in use (skip the work for gradient / off modes).
    if (widget.presentation != AbsorbingCardPresentation.desktop &&
        _cardBackground == 'blurred' &&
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
    if (isLocalFilePath(coverUrl)) {
      provider = FileImage(File(coverUrl));
    } else {
      provider = CachedNetworkImageProvider(imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet, 
        coverUrl,
        headers: headers,
        cacheKey: coverIdentity,
      );
    }
    _onCoverLoaded(provider, coverIdentity);
  }

  void _rederiveCoverScheme() {
    final provider = _coverProvider;
    final coverIdentity = _coverProviderIdentity;
    if (provider == null || coverIdentity == null) return;
    final brightness = Theme.of(context).brightness;
    final trueColors = trueCoverColorsNotifier.value;
    final variant = _coverVariant;
    if (_rawCoverScheme != null && _coverBrightness == brightness && _coverTrue == trueColors && _coverVariantUsed == variant) {
      return;
    }
    _coverBrightness = brightness;
    _coverTrue = trueColors;
    _coverVariantUsed = variant;
    // Both build from the one pick the app color uses, so the playing book's
    // card and the app agree; the soft one the way the app builds its own.
    final Future<ColorScheme?> scheme = CoverAccents.seed(coverIdentity, provider).then((c) {
      if (c != null) {
        return trueColors
            ? schemeFromCover(c, brightness)
            : ColorScheme.fromSeed(seedColor: c, brightness: brightness, dynamicSchemeVariant: variant);
      }
      if (trueColors) return null;
      return ColorScheme.fromImageProvider(provider: provider, brightness: brightness, dynamicSchemeVariant: variant);
    });
    scheme
        .then((s) {
          if (s == null) return;
          if (!trueColors) {
            CoverPaletteCache.instance.storeScheme(coverIdentity, brightness, s);
          }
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

  /// 把租约挂到卡片上。位图归缓存所有：换图/释放都走租约，不能像自己渲染
  /// 的那样直接 dispose。调用点在 build 的 imageBuilder 里，所以这里只直接
  /// 赋值，重绘与旧图释放推迟到帧末。
  void _adoptBlurLease(CoverBlurLease lease, String coverIdentity) {
    final oldLease = _blurLease;
    final oldImage = _blurLease == null ? _blurredCover : null;
    var luminance = CoverBlurCache.instance.luminanceOf(coverIdentity) ??
        CoverPaletteCache.instance.luminanceFor(coverIdentity);
    if (luminance == null) {
      // 预热没算过亮度的，现算并记回缓存，下一个持有者直接用。
      unawaited(topStripLuminance(lease.image).then((v) {
        if (v != null) {
          CoverBlurCache.instance.rememberLuminance(coverIdentity, v);
          CoverPaletteCache.instance.storeLuminance(coverIdentity, v);
        }
        if (mounted &&
            _blurredCoverIdentity == coverIdentity &&
            identical(_blurLease, lease) &&
            _coverTopLuminance != v) {
          setState(() => _coverTopLuminance = v);
        }
      }).catchError((_) {}));
    }
    final isNewCover = _blurredCoverIdentity != coverIdentity;
    _blurLease = lease;
    _blurredCover = lease.image;
    _blurredCoverIdentity = coverIdentity;
    _pendingBlurIdentity = null;
    _coverTopLuminance = luminance;
    if (isNewCover && !widget.preview) {
      // Remember this card's cover so the next cold start can bring its blur
      // back from disk before the first frame.
      unawaited(CoverBlurCache.instance.rememberLatest(_lyricsKey, coverIdentity));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      oldLease?.release();
      oldImage?.dispose();
      if (mounted && identical(_blurLease, lease)) setState(() {});
    });
  }

  /// Resolve the image, render it blurred to an offscreen canvas, cache the result.
  Future<void> _precacheBlur(
    ImageProvider provider,
    String coverIdentity,
  ) async {
    // 模糊图在 CoverBlurCache 里有落盘缓存：预热、邻近卡片或上一次会话已经
    // 渲染过的，同步取租约（首帧就有背景）；未命中才渲染，acquire 会把结果
    // 落盘供下次复用。渲染参数与上游一致（200px、sigma 30）。
    final held = CoverBlurCache.instance.lease(coverIdentity);
    if (held != null) {
      _adoptBlurLease(held, coverIdentity);
      return;
    }
    final lease = await CoverBlurCache.instance.acquire(provider, coverIdentity);
    if (!mounted || _currentCoverIdentity() != coverIdentity) {
      lease?.release();
      return;
    }
    if (lease == null) {
      // 上游的兜底：没有模糊背景也能画。
      if (_pendingBlurIdentity == coverIdentity) _pendingBlurIdentity = null;
      return;
    }
    _adoptBlurLease(lease, coverIdentity);
  }

  String _patternKeyFor(String coverIdentity, bool dark, int soakStep) {
    final manual = colorSourceNotifier.value == 'manual' && useColorEverywhereNotifier.value;
    return '$_cardBackground|$coverIdentity|$dark|${trueCoverColorsNotifier.value}|'
        '${manual ? manualSeedNotifier.value.toARGB32() : ''}|$soakStep';
  }

  /// Draws the hydro dip or soak background for the cover on
  /// show, once per cover, theme brightness and color setting, and for the
  /// spreading soak once more each time the book gets a step further. Until
  /// it is ready the card shows the one before, or the gradient when there is
  /// none or the cover can't be read or has no colors.
  void _ensurePattern(String? coverIdentity, bool dark, double bookProgress) {
    final provider = _coverProvider;
    if (coverIdentity == null || provider == null || _coverProviderIdentity != coverIdentity) return;
    final soakStep = _cardBackground == coverSoakInKind ? coverSoakStep(bookProgress) : 0;
    final key = _patternKeyFor(coverIdentity, dark, soakStep);
    if (_patternKey == key || _pendingPatternKey == key) return;
    _pendingPatternKey = key;
    _drawPattern(key, _cardBackground, coverIdentity, provider, dark, soakStep / coverSoakSteps);
  }

  Future<void> _drawPattern(
    String key,
    String kind,
    String coverIdentity,
    ImageProvider provider,
    bool dark,
    double progress,
  ) async {
    ui.Image? image;
    try {
      final manual = colorSourceNotifier.value == 'manual' && useColorEverywhereNotifier.value;
      final colors = manual
          ? [manualSeedNotifier.value]
          : await CoverPalettes.dominant(coverIdentity, provider);
      final seed = coverPatternSeed('$_itemId|${_episodeId ?? ''}');
      image = await buildCoverPattern(kind, colors, seed, dark: dark, progress: progress);
    } catch (e) {
      debugPrint('[Card] $kind background failed for $coverIdentity: $e');
    }
    // The card moved on to another cover or setting while this was drawn.
    if (_pendingPatternKey != key || !mounted) {
      image?.dispose();
      return;
    }
    _pendingPatternKey = null;
    final previous = _pattern;
    // A cover that failed or has no colors keeps its key as well, or every
    // rebuild would try it again.
    setState(() {
      _pattern = image;
      _patternKey = key;
    });
    previous?.dispose();
  }


  /// The store key the live transcript runs under for this card.
  String get _lyricsKey =>
      _episodeId != null ? '$_itemId-$_episodeId' : _itemId;

  // With the words up the cover makes way for them, the buttons fold into
  // More and the controls move down: 0 as the cover, 1 as the words.
  late final AnimationController _wordsTurn = AnimationController(
    vsync: const _UnpausedTicks(),
    duration: const Duration(milliseconds: 640),
    reverseDuration: const Duration(milliseconds: 560),
  );
  late final CurvedAnimation _words = CurvedAnimation(
    parent: _wordsTurn,
    curve: Curves.easeInOutCubic,
  );
  bool _wordsUp = false;

  /// Has the words keep still while [what] is moving this card.
  void _moving(Object what, bool on) => LyricsService.instance.setCardMoving(what, on);

  Animation<double>? _turn;
  void _onTurning() {
    _turn?.removeStatusListener(_onTurnStatus);
    _turn = turning.value?.animation?..addStatusListener(_onTurnStatus);
    _moving(turning, _turn?.status.isAnimating ?? false);
  }

  void _onTurnStatus(AnimationStatus s) => _moving(turning, s.isAnimating);

  final FoldedHeight _foldedButtons = FoldedHeight();

  /// Wider than tall, the controls have a side of their own that the words
  /// take nothing from, so the buttons stay where they are.
  bool _sideBySide = false;

  Animation<double> get _buttonsFold => _sideBySide ? kAlwaysDismissedAnimation : _words;

  bool _buttonShown(String id) => _makeActions().showsOnCard(id);

  bool get _wantsWords =>
      LyricsService.instance.coversArtFor(_lyricsKey) &&
      !LyricsService.instance.readerOwns;

  // Whether the words are on for this book, so the workspace player's Read
  // along button shows it.
  bool _wordsLit = false;

  void _onWords() {
    if (!mounted) return;
    if (widget.presentation == AbsorbingCardPresentation.desktop) {
      final svc = LyricsService.instance;
      final lit = svc.isOn && svc.activeKey == _lyricsKey;
      if (lit != _wordsLit) setState(() => _wordsLit = lit);
    }
    if (_wantsWords == _wordsUp) return;
    setState(() => _wordsUp = !_wordsUp);
    if (PlayerSettings.einkMode || MediaQuery.disableAnimationsOf(context)) {
      _wordsTurn.value = _wordsUp ? 1 : 0;
    } else if (_wordsUp) {
      // The words are put together first, so nothing is left to do for them
      // once things start to move.
      _moving(_wordsTurn, true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _wordsUp) _wordsTurn.forward();
      });
    } else {
      _wordsTurn.reverse();
      // Turned off again before anything had moved.
      _moving(_wordsTurn, _wordsTurn.isAnimating);
    }
  }

  Future<List<TranscriptLine>?> _bookWords(Map<String, dynamic> item) =>
      BookWords.forItem(context.read<AuthProvider>().apiService, {...item, 'id': _itemId},
          title: _title, inline: _ebookFile);

  /// The cover, or the words where it was. One leaves before the other comes:
  /// up and down on a tall card, and [across] one that is wider than tall.
  /// [coverShift] is how far the cover may lean out under the camera.
  Widget _coverOrWords(Widget cover, ColorScheme cs, {double? grownBy, bool across = false, double coverShift = 0}) =>
      AnimatedBuilder(
        animation: _words,
        child: cover,
        builder: (context, child) {
          final v = _words.value.clamp(0.0, 1.0);
          final art = (1 - v / 0.45).clamp(0.0, 1.0);
          final words = ((v - 0.45) / 0.55).clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                ignoring: v > 0,
                child: Offstage(
                  offstage: art == 0,
                  child: Opacity(
                    opacity: art,
                    child: Transform.translate(
                      offset: Offset(-coverShift - (across ? 90 * (1 - art) : 0), 0),
                      child: Transform.scale(scale: across ? 0.9 + 0.1 * art : 0.72 + 0.28 * art, child: child),
                    ),
                  ),
                ),
              ),
              if (v > 0 || _wordsUp)
                Opacity(
                  opacity: words,
                  child: Transform.translate(
                    offset: across ? Offset(48 * (1 - words), 0) : Offset(0, 28 * (1 - words)),
                    child: CardWords(
                      forKey: _lyricsKey,
                      ink: cs.onSurface,
                      surface: cs.surface,
                      grownBy: grownBy,
                      onTap: _coverPlayButton
                          ? () {
                              Haptics.light();
                              _isActive ? widget.player.togglePlayPause(fromUi: true) : _startPlayback();
                            }
                          : null,
                    ),
                  ),
                ),
            ],
          );
        },
      );

  Widget _smallPill(IconData icon, String label, ColorScheme cs, VoidCallback onTap, {Color? accent}) {
    final ink = accent ?? cs.onSurface.withValues(alpha: 0.54);
    return Pressable(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: accent?.withValues(alpha: 0.15) ?? cs.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: ink),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: ink)),
        ]),
      ),
    );
  }

  /// The row left under the controls: More, with the way back to the cover
  /// and into the book on either side of it while the words are up and the
  /// buttons for those are folded away.
  Widget _moreRow(BuildContext context, Color accent, TextTheme tt, ColorScheme cs, AppLocalizations l) {
    // Pressing its own button again does this too, where that is in view.
    final coverPill = !_sideBySide || !_buttonShown('lyrics');
    Widget beside(Widget pill, {required bool left}) => FoldAway(
          folded: _words,
          reverse: true,
          axis: Axis.horizontal,
          child: Padding(padding: EdgeInsets.only(left: left ? 0 : 8, right: left ? 8 : 0), child: pill),
        );
    final row = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (coverPill)
            beside(_smallPill(Icons.image_rounded, l.cardShowCover, cs, LyricsService.instance.disable), left: true),
          ListenableBuilder(
            listenable: ChromecastService(),
            builder: (context, _) {
              final casting = ChromecastService().isCasting &&
                  (_wordsUp && !_sideBySide || !_buttonShown('cast'));
              return casting
                  ? _smallPill(Icons.cast_connected_rounded, l.casting, cs, () => _showMoreMenu(context, accent, tt),
                      accent: accent)
                  : _smallPill(Icons.more_horiz_rounded, l.more, cs, () => _showMoreMenu(context, accent, tt));
            },
          ),
          if (!_sideBySide && _ebookExt == 'epub' && _episodeId == null)
            beside(_smallPill(Icons.menu_book_rounded, l.readEbook, cs, _openReadAlong), left: false),
        ],
      ),
    );
    final padded = Padding(padding: const EdgeInsets.only(top: 4), child: Center(heightFactor: 1, child: row));
    // With More among the buttons, or in the bar, this row is only there
    // for the words.
    final moreAbove = _moreInline || _barButtons;
    if (moreAbove && !coverPill) return const SizedBox.shrink();
    return moreAbove ? FoldAway(folded: _words, reverse: true, child: padded) : padded;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // required for AutomaticKeepAliveClientMixin
    if (_lifted) {
      // The card's insides are up in the full-screen layer; this keeps its
      // place in the row. That layer builds from this state too, so it hears
      // about every change here.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_lifted) _liftTick.value++;
      });
      return const SizedBox.expand();
    }
    return KeyedSubtree(key: _bodyKey, child: _CardBody(this));
  }

  /// Everything the card shows, built against wherever it is right now: its
  /// slot on the Absorbing page, or lifted up and growing into the full
  /// player. It is one widget either way, which is what lets it grow and
  /// shrink with nothing swapped in between.
  /// The cover's own tone for the card's buttons on the Tonal background,
  /// under the Button background setting: Solid is the full tone, Subtle a
  /// see-through one, and Clear none. Null leaves the buttons as they are.
  Color? _buttonTone(BuildContext context) {
    if (_cardBackground != 'tonal' || PlayerSettings.einkMode) return null;
    if (widget.presentation == AbsorbingCardPresentation.desktop) return null;
    if (_buttonFill == 'clear') return null;
    final cs = _coverScheme ?? Theme.of(context).colorScheme;
    final tone = tonalButtonFill(
      _backgroundCoverColor ?? cs.primary,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    return _buttonFill == 'solid' ? tone : tone.withValues(alpha: 0.55);
  }

  Widget _buildBody(BuildContext context) {
    // E-ink mode: the cover-derived palette renders as washed-out grey, so
    // the card sticks to the monochrome app theme.
    var cs = (PlayerSettings.einkMode || _tonalCardColor != null ? null : _coverScheme) ??
        Theme.of(context).colorScheme;
    // A color picked by hand is drawn exactly as picked, which washes out on
    // a button filled with a shade of that same color.
    final buttonTone = _pickedColorEverywhere ? _buttonTone(context) : null;
    if (buttonTone != null) cs = readableAccentOn(cs, buttonTone.withValues(alpha: 1));
    final accent = cs.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l = AppLocalizations.of(context)!;

    final lib = widget.preview ? context.read<LibraryProvider>() : context.watch<LibraryProvider>();
    // ts must be stable from the first frame: without it the URL gains its ts
    // only when the library's map registers the shelf (a beat later), and that
    // flip re-resolves the cover - the 1-2s title placeholder on cold start.
    // _coverUpdatedAt leads with widget.item's own updatedAt, present at once.
    final coverUrl =
        lib.getCoverUrl(_itemId, width: 1200, updatedAt: _coverUpdatedAt(lib));
    final coverIdentity = _coverIdentity(coverUrl, lib);
    final isLocalCover = coverUrl != null && isLocalFilePath(coverUrl);
    _maybeRefetchOnServerChange(lib);
    // For podcast episodes, look up progress by compound key (itemId-episodeId)
    final storedProgress = _rawProgress(lib);
    final progress = _savedProgress(lib, storedProgress, _effectiveDuration);
    final chapterIdx = _currentChapterIndex();
    _publishChapterData();
    final cast = ChromecastService();
    final totalChapters = _isCastingThis ? cast.castingChapters.length : (_isActive ? widget.player.chapters.length : _chapters.length);
    final double bookProgress;
    if (_isCastingThis && cast.castingDuration > 0) {
      final castPos = cast.castPosition.inMilliseconds / 1000.0;
      bookProgress = (castPos / cast.castingDuration).clamp(0.0, 1.0);
    } else if (_isActive && widget.player.totalDuration > 0) {
      final playerPos = widget.player.position.inMilliseconds / 1000.0;
      if (playerPos < 1.0 && progress > 0.01) {
        bookProgress = progress;
      } else {
        bookProgress = (playerPos / widget.player.totalDuration).clamp(0.0, 1.0);
      }
    } else {
      bookProgress = progress;
    }

    final serialInfo = _isPodcastEpisode
        ? null
        : SerialTrackingService.instance.infoFor(_itemId);
    final serialHasUpdate =
        SerialTrackingService.instance.shouldShowUpdateNotice(_itemId);
    if (serialHasUpdate &&
        !widget.preview &&
        !_isActive &&
        !SerialTrackingService.instance.isUpdateNoticeMarked(_itemId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        SerialTrackingService.instance.markUpdateNoticeShown(_itemId);
      });
    }

    // Alpha diagnostic: fires only when a state-shape transition happens
    // (not on every position tick), to confirm why a card's progress bar
    // would render empty after an AA cold-start.
    final durBucket = widget.player.totalDuration > 0 ? 'pos' : 'zero';
    final progBucket = progress <= 0.001 ? '0' : (progress >= 0.999 ? '1' : 'mid');
    final bookBucket = bookProgress <= 0.001 ? '0' : (bookProgress >= 0.999 ? '1' : 'mid');
    final sig = 'item=$_itemId ep=$_episodeId active=$_isActive hasBook=${widget.player.hasBook} dur=$durBucket prog=$progBucket bar=$bookBucket playerItem=${widget.player.currentItemId} playerEp=${widget.player.currentEpisodeId}';
    if (sig != _lastRenderLogSig) {
      _lastRenderLogSig = sig;
      debugPrint('[Card] $sig');
    }

  /// Cover-tinted gradient shown while a blurred background is still
  /// decoding, so the card never flashes black.
  Widget backdropPlaceholder(ColorScheme cs) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _backgroundCoverColor == null
                  ? cs.primaryContainer
                  : gradientCoverStart(_backgroundCoverColor!, dark: Theme.of(context).brightness == Brightness.dark),
              cs.surface,
            ],
          ),
        ),
      );

    // In gradient/off mode the cover image isn't painted, so derive its scheme separately.
    if (_cardBackground != 'blurred') {
      _ensureCoverScheme(coverUrl, coverIdentity, lib);
    }
    final patterned = coverPatternKinds.contains(_cardBackground);
    if (patterned) _ensurePattern(coverIdentity, isDark, bookProgress);

    final tt = Theme.of(context).textTheme;
    final mediaHeaders = lib.mediaHeaders;
    // A chapterless book gets the same single-bar look as a chapterless
    // podcast: no top book bar, just the scrubber bar carrying the title.
    final showBookBar = _chapters.isNotEmpty;
    final desktopPresentation = widget.presentation == AbsorbingCardPresentation.desktop;
    // 0 as the card in its slot, rising to 1 as it grows into the full player.
    final g = _growth(context);
    final liftInsets = _liftInsets(context, g);
    return GestureDetector(
      onVerticalDragStart: desktopPresentation ? null : (_) => _dragUp = 0,
      onVerticalDragUpdate: desktopPresentation ? null : (d) => _onDragUpdate(context, d),
      onVerticalDragEnd: desktopPresentation ? null : (d) => _onDragEnd(context, d),
      onVerticalDragCancel: desktopPresentation ? null : _onDragCancel,
      child: Container(
      key: ValueKey(desktopPresentation ? 'desktop-absorbing-player' : 'absorbing-card-shell'),
      decoration: desktopPresentation ? null : BoxDecoration(
        borderRadius: BorderRadius.circular(_corners(context, g)),
        // The outline also holds the card in from its edges, so it thins
        // away as the card grows, or the page behind shows round a full
        // screen card.
        border: g >= 1 ? null : Border.all(color: accent.withValues(alpha: 0.15 * (1 - g)), width: 1 - g),
      ),
      child: ClipRRect(
        borderRadius: desktopPresentation
            ? BorderRadius.zero
            : BorderRadius.circular(math.max(0, _corners(context, g) - (1 - g))),
        child: Stack(
          fit: StackFit.expand,
          children: [
          // Layer 1: Card background — blurred cover, color gradient, or plain surface
          if (!desktopPresentation && _cardBackground == 'off')
            ColoredBox(color: Theme.of(context).colorScheme.surface)
          else if (!desktopPresentation && _cardBackground == 'solid')
            ColoredBox(color: solidCoverBackground(_backgroundCoverColor ?? cs.primary, dark: isDark))
          else if (!desktopPresentation && _cardBackground == 'tonal')
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: tonalCoverBackground(_backgroundCoverColor ?? cs.primary, dark: isDark),
                ),
              ),
            )
          else if (!desktopPresentation && patterned && _pattern != null)
            RepaintBoundary(
              child: RawImage(
                image: _pattern,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                width: double.infinity,
                height: double.infinity,
              ),
            )
          // Also what a pattern shows until it is drawn.
          else if (!desktopPresentation && (_cardBackground == 'gradient' || patterned))
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _backgroundCoverColor == null
                        ? cs.primaryContainer
                        : gradientCoverStart(_backgroundCoverColor!, dark: isDark),
                    cs.surface,
                  ],
                ),
              ),
            )
          // Pre-blurred cover background (cached bitmap — no per-frame blur)
          else if (!desktopPresentation && _blurredCover != null)
            RepaintBoundary(
              child: RawImage(
                image: _blurredCover,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            )
          else if (!desktopPresentation && coverUrl != null && coverIdentity != null)
            // Fallback while blur is being computed: show unblurred cover dimmed
            RepaintBoundary(
              child: isLocalCover
                  ? Builder(builder: (_) {
                      final provider = FileImage(File(coverUrl));
                      _onCoverLoaded(provider, coverIdentity);
                      return Opacity(
                        opacity: 0.3,
                        child: Image.file(File(coverUrl), fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => backdropPlaceholder(cs)),
                      );
                    })
                  : StableCachedNetworkImage(
                      imageUrl: coverUrl,
                      cacheKey: coverIdentity,
                      fit: BoxFit.cover,
                      httpHeaders: mediaHeaders,
                      imageBuilder: (_, provider) {
                        _onCoverLoaded(provider, coverIdentity);
                        return Opacity(
                          opacity: 0.3,
                          child: Image(image: provider, fit: BoxFit.cover),
                        );
                      },
                      placeholder: (_, __) => backdropPlaceholder(cs),
                      errorWidget: (_, __, ___) => backdropPlaceholder(cs),
                    ),
            )
          else if (!desktopPresentation)
            backdropPlaceholder(cs),
          // Layer 2: Scrim
          if (!desktopPresentation)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  // Lighter scrim over the gradient/off backgrounds so the cover
                  // tint reads through; the blurred photo still needs the heavier one.
                  colors: _cardBackground == 'blurred'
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
                    : _cardBackground == 'solid' || _cardBackground == 'tonal'
                    // The solid shade is already as dark as it should be.
                    ? const [Colors.transparent, Colors.transparent, Colors.transparent]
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
          // Layer 3: Content. Grown toward full screen it keeps clear of the
          // status and navigation bars, easing in as it reaches the edges.
          Padding(
          padding: liftInsets,
          child: LayoutBuilder(
          builder: (context, cardConstraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
          // Lifted, it keeps the card's spacing all the way up: switching
          // partway would be a step in the middle of the grow.
          final compact = (_turnedSinceLift ? null : _liftCompact) ?? cardConstraints.maxHeight < 600 * textScale;
          // In landscape the card is wider than tall — switch to a two-pane
          // layout with the cover on the left and everything else on the right.
          final wide = cardConstraints.maxWidth > cardConstraints.maxHeight;
          _sideBySide = wide;
          // The times and the chapter bar sit out at the cover's edges, on the
          // card the same as in the full player.
          final alignG = (wide || desktopPresentation || _rectangleCovers) ? 0.0 : g;
          final edgeG = (wide || desktopPresentation || _rectangleCovers) ? 0.0 : 1.0;
          final grownInset = 4 + (cardConstraints.maxWidth - 8) * 0.025;
          final statsInset = 24 + (grownInset - 24) * edgeG;
          // The playback buttons and the button grid get bigger in the full
          // player, by as much as the spare height allows and no more than a
          // quarter: on a short screen, or one with the display zoomed in,
          // the cover would have to shrink to pay for anything more.
          final growG = (wide || desktopPresentation) ? 0.0 : g * (_growCap - 1) / 0.25;
          final gridScale = 1 + 0.25 * growG;
          final grownBy = !_lifted ? null : wide ? 0.0 : g * (MediaQuery.sizeOf(context).width - _slotWidth);

          final statsRow = ValueListenableBuilder<bool>(
                valueListenable: _edgeBarExpanded,
                builder: (_, expanded, child) => AnimatedOpacity(
                  opacity: expanded ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: child,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(statsInset, compact ? 6 : 10, statsInset, 0),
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
                        pos = _savedPosition(
                            lib, _rawProgress(lib), _effectiveDuration);
                        dur = _effectiveDuration;
                      }
                      final speed = _speedAdjustedTime ? (_isActive ? widget.player.speed : _savedSpeed) : 1.0;
                      final liveBookProgress = dur > 0 ? (pos / dur).clamp(0.0, 1.0) : bookProgress;
                      final elapsed = pos / speed;
                      final remaining = (dur - pos) / speed;
                      // This row sits on the cover, not on the theme surface.
                      // With a blurred background the scrim is at its thinnest
                      // right here (0.3 / 0.4), so a pale cover in dark mode
                      // used to leave white text on a near-white backdrop.
                      // Pick the ink from what is actually behind it; the other
                      // background modes follow the theme as before.
                      final coverLuminance =
                          _cardBackground == 'blurred' ? _coverTopLuminance : null;
                      final ink = coverLuminance == null
                          ? null
                          : inkForLuminance(scrimmedLuminance(
                              coverLuminance,
                              isDark ? Colors.black : Colors.white,
                              isDark ? 0.3 : 0.4,
                            ));
                      final timeStyle = tt.labelSmall?.copyWith(
                        color: ink?.ink ??
                            (isDark ? Colors.white.withValues(alpha: 0.55) : cs.onSurface),
                        fontWeight: FontWeight.w500, fontSize: (compact ? 10 : 11) * _progressTextScale,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        shadows: [Shadow(color: ink?.shadow ?? (isDark ? Colors.black.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.6)), blurRadius: 4)],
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
                                Text('-${fmtTime(remaining)}', style: timeStyle),
                            ],
                          ),
                          Text('${(liveBookProgress * 100).clamp(0, 100).toStringAsFixed(1)}%',
                            style: timeStyle),
                        ],
                      );
                    },
                  ),
                ),
              );

          // The title and author under the cover, when that is switched on.
          // They take their room from the cover, which ends up a little
          // smaller and higher.
          final episodeName = _episodeName;
          // With chapters the bar names the chapter, which leaves an episode's
          // own name nowhere on the card, so it gets a line even when the
          // title is switched off.
          final episodeNameOnly =
              !_titleUnderCover && episodeName != null && (_chapters.isNotEmpty || totalChapters > 0);
          final showTitleBlock = (_titleUnderCover || episodeNameOnly) && !desktopPresentation;
          final titleScale = textScale.clamp(1.0, 1.3).toDouble();
          final titleBlock = showTitleBlock ? (episodeNameOnly ? 30.0 : 50.0) * titleScale : 0.0;
          final underCoverTitle = episodeName ?? _title;
          final underCoverLine = episodeNameOnly
              ? ''
              : (episodeName != null && _title.trim().isNotEmpty ? _title : _author);

          final coverArea = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ListenableBuilder(
                    listenable: Listenable.merge([ChromecastService(), widget.player]),
                    builder: (context, _) => LayoutBuilder(
                    builder: (context, constraints) {
                      final maxW = constraints.maxWidth *
                          (desktopPresentation ? 0.95 : (wide ? 0.85 + 0.1 * g : 0.95));
                      final rawH = constraints.maxHeight.isFinite ? constraints.maxHeight : maxW;
                      final statusLine = math.max(24.0, MediaQuery.textScalerOf(context).scale(14) + 8);
                      final maxH = (rawH - statusLine - titleBlock).clamp(0.0, double.infinity).toDouble();
                      double coverW, coverH;
                      if (_rectangleCovers) {
                        coverW = maxW;
                        coverH = coverW * 1.5;
                        if (coverH > maxH) { coverH = maxH; coverW = coverH / 1.5; }
                      } else {
                        final s = maxW < maxH ? maxW : maxH;
                        coverW = s;
                        coverH = s;
                      }
                      final dlKey = _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
                      final isDownloaded = DownloadService().isDownloaded(dlKey);
                      final castService = ChromecastService();
                      final isCastingThis = castService.isCasting && castService.castingItemId == _itemId;
                      final coverPlaying = isCastingThis ? castService.isReceiverActive : (_isActive && widget.player.isPlaying);
                      final coverLoading = _isStarting || (_isActive && widget.player.isLoadingOrBuffering && !widget.player.isPlaying);
                      return Column(
                        mainAxisSize: MainAxisSize.max,
                        children: [
                          const Spacer(flex: 2),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: () {
                              final showStreaming = !isDownloaded && _isActive;
                              final showSaved = isDownloaded;
                              final visible = showSaved || showStreaming;
                              final streamColor = isDark ? Colors.white.withValues(alpha: 0.5) : cs.onSurface.withValues(alpha: 0.6);
                              final savedColor = isDark ? Colors.greenAccent.withValues(alpha: 0.7) : Colors.green.shade700.withValues(alpha: 0.7);
                              return Opacity(
                                opacity: visible ? 1.0 : 0.0,
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(
                                    showSaved ? Icons.download_done_rounded : Icons.cell_tower_rounded,
                                    size: 11, color: showSaved ? savedColor : streamColor),
                                  const SizedBox(width: 3),
                                  Text(showSaved ? l.saved : l.expandedCardStreaming, style: TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w500,
                                    color: showSaved ? savedColor : streamColor,
                                  )),
                                ]),
                              );
                            }(),
                          ),
                          GestureDetector(
                        onTap: _coverPlayButton ? () {
                          Haptics.light();
                          if (isCastingThis) {
                            castService.togglePlayPause();
                          } else if (_isActive) {
                            widget.player.togglePlayPause(fromUi: true);
                          } else {
                            _startPlayback();
                          }
                        } : null,
                        child: _workspaceCoverOrigin(desktopPresentation, softCardCorners ? 26 : 16, Container(
                          key: desktopPresentation
                              ? const ValueKey('desktop-player-cover')
                              : _coverBoxKey,
                          width: coverW,
                          height: coverH,
                          decoration: OutsideShadowDecoration(
                            borderRadius: BorderRadius.circular(softCardCorners ? 26 : 16),
                            // The Tonal background is flat color, and the cover sits flat on it.
                            shadow: BoxShadow(color: Colors.black.withValues(alpha: _cardBackground == 'tonal' ? 0 : (isDark ? 0.5 : 0.15)), blurRadius: 20, spreadRadius: -2, offset: const Offset(0, 6)),
                          ),
                          child: RepaintBoundary(
                            child: ClipRRect(
                            borderRadius: BorderRadius.circular(softCardCorners ? 26 : 16),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                EinkCoverTone(child: coverUrl != null && coverIdentity != null
                                    ? isLocalCover
                                        ? BlurPaddedCover(blurChild: softCover(coverUrl),
                                            enabled: !_rectangleCovers, child: Image.file(File(coverUrl), fit: _rectangleCovers ? BoxFit.cover : BoxFit.contain,
                                            gaplessPlayback: true,
                                            errorBuilder: (_, __, ___) => _coverMissingPlaceholder(cs)))
                                        : BlurPaddedCover(blurChild: softCover(coverUrl, headers: mediaHeaders, cacheKey: coverIdentity),
                                            enabled: !_rectangleCovers, child: StableCachedNetworkImage(imageUrl: coverUrl, cacheKey: coverIdentity,
                                              fit: _rectangleCovers ? BoxFit.cover : BoxFit.contain,
                                              httpHeaders: mediaHeaders,
                                              imageBuilder: (_, provider) {
                                                _onCoverLoaded(provider, coverIdentity);
                                                return Image(image: provider, fit: _rectangleCovers ? BoxFit.cover : BoxFit.contain);
                                              },
                                              placeholder: (_, __) => _coverMissingPlaceholder(cs),
                                              errorWidget: (_, __, ___) => _coverMissingPlaceholder(cs)))
                                    : _coverMissingPlaceholder(cs)),
                                                // Casting overlay
                                if (isCastingThis) ...[
                                  Positioned.fill(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.cast_connected_rounded, size: 36, color: accent.withValues(alpha: 0.9)),
                                        const SizedBox(height: 8),
                                        Text(l.castingTo, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w500)),
                                        const SizedBox(height: 2),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                          child: Text(
                                            castService.connectedDeviceName ?? l.expandedCardDeviceFallback,
                                            style: TextStyle(color: accent, fontSize: 14, fontWeight: FontWeight.w700),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                // Play/pause overlay - the tap still works
                                // with the transcript up, but the button would
                                // sit on the words.
                                if (_coverPlayButton) Positioned.fill(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    decoration: BoxDecoration(
                                      color: coverPlaying ? Colors.transparent : Colors.black.withValues(alpha: 0.25),
                                    ),
                                    child: Center(
                                      child: coverLoading
                                          ? Container(
                                              width: 65, height: 65,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.black.withValues(alpha: 0.5),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(12),
                                                child: AdaptiveSpinner(strokeWidth: 3, color: accent),
                                              ),
                                            )
                                          : AnimatedOpacity(
                                              opacity: coverPlaying ? 0.2 : 0.9,
                                              duration: const Duration(milliseconds: 200),
                                              child: CoverPlayButton(size: 72, iconSize: 42, playing: coverPlaying, accent: accent),
                                            ),
                                    ),
                                ),
                                  ),
                                // Live transcript (lyrics mode)
                                if (desktopPresentation) LyricsOverlay(
                                    compact: true,
                                    forKey: _lyricsKey,
                                    surface: cs.surface,
                                    onSurface: cs.onSurface),
                                if (!widget.preview && !_isPodcastEpisode)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: CoverFollowingBadge(
                                      itemId: _itemId,
                                      fontSize: 12,
                                      backgroundOpacity: 0.48,
                                      frosted: true,
                                    ),
                                  ),
                                // New-chapter notification: top-left, kept
                                // smaller and quieter than the follow status
                                // badge. Blur + translucent gray stays
                                // frosted, while the plain icon and lighter
                                // text avoid grabbing attention from the art.
                                // Tapping jumps straight to the first new
                                // chapter.
                                if (serialHasUpdate && !widget.preview && !_isActive)
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _resumeSerialUpdate(serialInfo),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(11),
                                        child: BackdropFilter(
                                          filter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                                          child: Container(
                                            constraints: const BoxConstraints(maxWidth: 118),
                                            padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF8A8F94)
                                                  .withValues(alpha: 0.40),
                                              borderRadius: BorderRadius.circular(11),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.new_releases_rounded,
                                                  size: 11,
                                                  color: Colors.white.withValues(alpha: 0.80),
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    _serialBadgeLabel(serialInfo, l),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: Colors.white.withValues(alpha: 0.92),
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      )),
                      ),
                      if (showTitleBlock)
                        SizedBox(
                          width: coverW,
                          height: titleBlock,
                          child: MediaQuery.withNoTextScaling(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                // Each line sits centered when it fits and
                                // scrolls sideways when it is too long.
                                MarqueeText(
                                  text: underCoverTitle,
                                  style: (tt.titleMedium ?? const TextStyle()).copyWith(
                                    color: cs.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17 * titleScale,
                                    height: 1.2,
                                  ),
                                ),
                                if (underCoverLine.isNotEmpty)
                                  MarqueeText(
                                    text: underCoverLine,
                                    style: (tt.bodyMedium ?? const TextStyle()).copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontSize: 13 * titleScale,
                                      height: 1.25,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      const Spacer(flex: 2),
                      ]);
                    },
                  ),
                  ),
              );

          // The cover makes the room for it, so the buttons stay where they
          // are while they are being tapped.
          final coverPane = LayoutBuilder(
            builder: (context, room) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _coverOrWords(coverArea, cs,
                    grownBy: grownBy, across: wide, coverShift: wide ? _cameraRoom(context, g).left / 2 * g : 0)),
                if (room.maxHeight >= 160)
                  JumpUndoSlot(
                    itemId: _itemId,
                    episodeId: _episodeId,
                    colors: cs,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                  ),
              ],
            ),
          );

          // The desktop player only draws a chapter bar for a book that
          // lists its chapters.
          final chapterStepsOnBar = _chapterButtonsOnBar &&
              !AppPlatform.isTv &&
              (_chapters.isNotEmpty ||
                  (!desktopPresentation && _isActive && widget.player.chapters.isNotEmpty));
          final canStepChapter = _isCastingThis || _isActive;
          Widget chapterStep(bool next) => CardChapterStepButton(
                next: next,
                onTap: !canStepChapter
                    ? null
                    : _isCastingThis
                        ? () => JumpUndo.around(next ? cast.skipToNextChapter : cast.skipToPreviousChapter,
                            casting: true)
                        : () => JumpUndo.around(
                            next ? widget.player.skipToNextChapter : widget.player.skipToPreviousChapter),
              );

          final scrubberBar = Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20 * (1 - edgeG)),
                  child: CardDualProgressBar(chapterLeading: chapterStepsOnBar ? chapterStep(false) : null, chapterTrailing: chapterStepsOnBar ? chapterStep(true) : null, grow: alignG, edgeAlign: edgeG, grownInset: grownInset, player: widget.player, accent: accent, isActive: _isActive, staticProgress: (_isPodcastEpisode && _chapters.isEmpty) ? 0.0 : progress, staticDuration: (_isPodcastEpisode && _chapters.isEmpty) ? widget.player.totalDuration : _effectiveDuration, chapters: _chapters, showBookBar: false, showChapterBar: true, chapterName: (_isPodcastEpisode && _chapters.isEmpty) ? (widget.player.currentEpisodeTitle ?? widget.player.currentTitle ?? _title) : (_episodeId != null && !_isActive ? (_recentEpisode?['title'] as String? ?? _title) : (_chapters.isEmpty ? _title : _chapterName(chapterIdx))), chapterIndex: chapterIdx, totalChapters: totalChapters, itemId: _itemId, compact: compact, libraryId: _resolveLibraryId()),
                );

          final controlsRow = Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  // A play button that lives on the cover moves in between
                  // the skips while the cover is away.
                  child: AnimatedBuilder(
                    animation: _words,
                    builder: (context, _) => CardPlaybackControls(
                      player: widget.player,
                      accent: accent,
                      isActive: _isActive,
                      isStarting: _isStarting,
                      onStart: _startPlayback,
                      itemId: _itemId,
                      showPlayButton: !_coverPlayButton || _words.value > 0,
                      playShown: _coverPlayButton ? _words.value.clamp(0.0, 1.0) : 1,
                      libraryId: _resolveLibraryId(),
                      playFocusNode: _tvPlayFocus,
                      grow: growG,
                      showChapterButtons: !chapterStepsOnBar,
                    ),
                  ),
                );

          final buttonGrid = MediaQuery.withNoTextScaling(
                  child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LayoutBuilder(
                    builder: (context, buttonsConstraints) => FittedBox(
                    fit: gridScale > 1.01 ? BoxFit.fitWidth : BoxFit.scaleDown,
                    child: SizedBox(
                      width: gridScale > 1.01 ? buttonsConstraints.maxWidth / gridScale : buttonsConstraints.maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (desktopPresentation)
                            ..._buildButtonGrid(accent, tt)
                          else ...[
                            FoldAway(
                              folded: _buttonsFold,
                              held: _foldedButtons,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: _buildButtonGrid(accent, tt, drawnScale: gridScale > 1.01 ? gridScale : 1),
                              ),
                            ),
                            _moreRow(context, accent, tt, cs, l),
                          ],
                          // The bar has no More under it, so it keeps about
                          // as far off the bottom as it is off the sides.
                          SizedBox(height: _barButtons && !desktopPresentation ? (compact ? 12 : 18) : (compact ? 4 : 8)),
                        ],
                      ),
                    ),
                  ),
                  ),
                ),
                );

          if (desktopPresentation) {
            final primaryTitle = episodeName ?? _title;
            final contextLine = <String>[
              if (_episodeId != null && _title.trim().isNotEmpty) _title,
              if (_author.trim().isNotEmpty) _author,
            ].join('  •  ');
            final bookBar = Semantics(
              label: 'Full book progress',
              child: KeyedSubtree(
                key: const ValueKey('desktop-book-progress'),
                child: CardDualProgressBar(
                  player: widget.player,
                  accent: accent,
                  isActive: _isActive,
                  staticProgress: progress,
                  staticDuration: _effectiveDuration,
                  chapters: _chapters,
                  showBookBar: true,
                  showChapterBar: false,
                  itemId: _itemId,
                  compact: compact,
                  libraryId: _resolveLibraryId(),
                ),
              ),
            );
            final chapterBar = _chapters.isEmpty
                ? null
                : CardDualProgressBar(
                    player: widget.player,
                    accent: accent,
                    isActive: _isActive,
                    staticProgress: progress,
                    staticDuration: _effectiveDuration,
                    chapters: _chapters,
                    showBookBar: false,
                    showChapterBar: true,
                    chapterName: _chapterName(chapterIdx),
                    chapterIndex: chapterIdx,
                    totalChapters: totalChapters,
                    itemId: _itemId,
                    compact: compact,
                    libraryId: _resolveLibraryId(),
                    chapterLeading: chapterStepsOnBar ? chapterStep(false) : null,
                    chapterTrailing: chapterStepsOnBar ? chapterStep(true) : null,
                  );
            final details = Column(
              key: const ValueKey('desktop-player-details'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                if (_titleUnderCover || episodeName != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      primaryTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.12),
                    ),
                  ),
                if (_titleUnderCover && contextLine.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      contextLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: tt.titleSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                _LiveText(
                  key: const ValueKey('desktop-current-percent'),
                  read: () {
                    final data = _chapterData();
                    final done = data.totalDuration > 0
                        ? (data.currentPosition / data.totalDuration).clamp(0.0, 1.0)
                        : 0.0;
                    return l.percentComplete((done * 100).toStringAsFixed(1));
                  },
                  style: tt.labelMedium?.copyWith(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.8),
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 12),
                bookBar,
                if (chapterBar != null) chapterBar,
                SizedBox(height: compact ? 8 : 12),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: PlainControlShapes(child: controlsRow),
                  ),
                ),
                // As far under the play button as the chapter bar is over it.
                // The times under the bar sit inside that upper gap.
                SizedBox(height: (compact ? 8 : 12) + (compact ? 17 : 19) * textScale),
                MediaQuery.withNoTextScaling(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: _roundButtons ? double.infinity : 440),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: _buildButtonGrid(accent, tt),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );

            // One centered column when the window is tall enough for the
            // cover to sit over everything else. A short window puts the
            // cover beside the same column instead. The column grows with a
            // big window, and the cover and what is under it stay together
            // in the middle instead of drifting apart.
            final tall = cardConstraints.maxHeight >= 600 * textScale;
            final Widget layout;
            if (tall) {
              final columnWidth =
                  (cardConstraints.maxHeight - 420).clamp(520.0, 760.0).toDouble();
              layout = Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: columnWidth),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: columnWidth),
                          child: coverPane,
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(0.0, cardConstraints.maxHeight - 150),
                        ),
                        child: SingleChildScrollView(child: details),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              );
            } else if (cardConstraints.maxWidth >= 640) {
              layout = Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: coverPane),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 6,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: details,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            } else {
              layout = Column(
                children: [
                  Expanded(flex: 4, child: coverPane),
                  Expanded(
                    flex: 7,
                    child: Center(child: SingleChildScrollView(child: details)),
                  ),
                ],
              );
            }

            return layout;
          }

          // The thin book progress strip along the top of the times row.
          final edgeBar = showBookBar && !desktopPresentation
              ? CardEdgeProgressBar(
                  player: widget.player,
                  accent: accent,
                  isActive: _isActive,
                  staticProgress: progress,
                  staticDuration: _effectiveDuration,
                  chapters: _chapters,
                  itemId: _itemId,
                  expandedNotifier: _edgeBarExpanded,
                )
              : null;

          if (wide) {
            final camera = _cameraRoom(context, g);
            // The page puts its own buttons over this half of the card and
            // its dots under it, until the card grows over the whole screen.
            final pageRoom = PhoneSideways.of(context) && !_fullScreen && !widget.preview ? 1 - g : 0.0;
            return Stack(
              fit: StackFit.expand,
              children: [
                Padding(padding: camera, child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 11, child: coverPane),
                    // More buttons or bigger text than there is height for
                    // makes all of it a little smaller.
                    Expanded(flex: 9, child: LayoutBuilder(builder: (_, half) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: half.maxWidth, child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: 34 * pageRoom),
                        statsRow,
                        SizedBox(height: compact ? 6 : 10),
                        scrubberBar,
                        SizedBox(height: compact ? 6 : 10),
                        controlsRow,
                        SizedBox(height: compact ? 6 : 12),
                        buttonGrid,
                        SizedBox(height: 14 * pageRoom),
                      ],
                    ))))),
                  ],
                )),
                if (edgeBar != null) Positioned(top: 0, left: 0, right: 0, child: edgeBar),
              ],
            );
          }

          final coverMaxW = (cardConstraints.maxWidth - 8) * 0.95;
          return CustomMultiChildLayout(
            delegate: _CardColumnLayout(
              grow: g,
              words: _words,
              folded: _foldedButtons,
              coverNeed: (_rectangleCovers ? coverMaxW * 1.5 : coverMaxW) + 24 + titleBlock,
              gapAboveScrubber: compact ? 6 : 10,
              // The bar is shorter than the buttons it stands for, so the
              // room it leaves goes between the rows too, not all round
              // the cover.
              gapAboveControls: compact ? 6 : (_barButtons ? 16 : 10),
              gapAboveButtons: compact ? 6 : (_barButtons ? 22 : 12),
              gapBelowStats: 10 * g,
              edgeInset: statsInset * edgeG,
              grownBy: gridScale > 1.01 ? gridScale : 1.0,
              onMeasured: g > 0 ? _noteGrowRoom : null,
            ),
            children: [
              LayoutId(id: _CardSlot.stats, child: statsRow),
              LayoutId(id: _CardSlot.cover, child: coverPane),
              LayoutId(id: _CardSlot.scrubber, child: scrubberBar),
              LayoutId(id: _CardSlot.controls, child: controlsRow),
              LayoutId(id: _CardSlot.buttons, child: buttonGrid),
              if (edgeBar != null) LayoutId(id: _CardSlot.edge, child: edgeBar),
            ],
          );
          })),
        ],
      ),
      ),
    ),
    );
  }

  void _openEbookReader() async {
    var ebookFile = _ebookFile;
    // A downloaded book's ebook may already sit in the reader cache - check
    // that before any network retry, so offline Read opens instantly instead
    // of waiting out a timeout. The reader opens from this same cached file
    // either way.
    ebookFile ??= await cachedEbookFileFor(_itemId);
    if (ebookFile == null) {
      // The initState fetch is one-shot and can fail silently (network blip),
      // so give it another chance before declaring there's no ebook.
      await _fetchChaptersIfNeeded(prioritize: true);
      ebookFile = _ebookFile;
    }
    if (!mounted) return;
    if (ebookFile == null) {
      showOverlayToast(context, AppLocalizations.of(context)!.noEbookFileFound, icon: Icons.menu_book_outlined);
      return;
    }
    openEbookReader(context, itemId: _itemId, title: _title, ebookFile: ebookFile);
  }

  void _openReadAlong() async {
    var ebookFile = _ebookFile;
    ebookFile ??= await cachedEbookFileFor(_itemId);
    if (ebookFile == null) {
      await _fetchChaptersIfNeeded(prioritize: true);
      ebookFile = _ebookFile;
    }
    if (!mounted) return;
    if (ebookFile == null) {
      showOverlayToast(context, AppLocalizations.of(context)!.noEbookFileFound, icon: Icons.menu_book_outlined);
      return;
    }
    openEbookReader(context, itemId: _itemId, title: _title, ebookFile: ebookFile,
        startReadAlong: true);
  }

  void _findInEbook() async {
    var ebookFile = _ebookFile;
    ebookFile ??= await cachedEbookFileFor(_itemId);
    if (ebookFile == null) {
      await _fetchChaptersIfNeeded(prioritize: true);
      ebookFile = _ebookFile;
    }
    if (!mounted) return;
    launchFindInEbook(context, itemId: _itemId, title: _title, ebookFile: ebookFile);
  }

  int _currentChapterIndex() {
    final cast = ChromecastService();
    final chapters = _isCastingThis ? cast.castingChapters : (_isActive ? widget.player.chapters : _chapters);
    if (chapters.isEmpty) return -1;
    if (!_isPodcastEpisode) {
      final serial = SerialTrackingService.instance;
      if (serial.isFollowed(_itemId) &&
          serial.isCaughtUp(_itemId) &&
          !serial.hasPendingUpdate(_itemId)) {
        return chapters.length - 1;
      }
    }
    double pos;
    if (_isCastingThis) {
      pos = cast.castPosition.inMilliseconds / 1000.0;
    } else if (_isActive) {
      final seekTarget = widget.player.activeSeekTarget;
      if (seekTarget != null) {
        pos = seekTarget;
      } else {
        pos = widget.player.position.inMilliseconds / 1000.0;
      }
    } else {
      final lib = context.read<LibraryProvider>();
      pos = _savedPosition(lib, _rawProgress(lib), _effectiveDuration);
    }
    if (_isActive && !_isCastingThis) {
      // Same file-timeline resolver the notification tick uses: metadata
      // containment reports a chapter-start seek as the previous chapter's
      // tail (near-100% chapter bar) on multi-file books.
      final bounds = widget.player.chapterBoundsAt(pos);
      if (bounds != null) return bounds.index;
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
    if (_isActive && widget.player.activeSeekTarget == null && widget.player.currentChapter != null) {
      return widget.player.currentChapter!['title'] as String?;
    }
    if (chapterIdx >= 0 && chapterIdx < _chapters.length) {
      final ch = _chapters[chapterIdx] as Map<String, dynamic>;
      return ch['title'] as String?;
    }
    return null;
  }

  String get _shownKey => _episodeId == null ? _itemId : '$_itemId-$_episodeId';
  String? _registeredKey;

  void _registerShown() {
    final key = _shownKey;
    if (key == _registeredKey) return;
    _unregisterShown();
    if (widget.presentation != AbsorbingCardPresentation.card || widget.preview) return;
    AbsorbingCard._shown[key] = this;
    _registeredKey = key;
  }

  void _unregisterShown() {
    final key = _registeredKey;
    if (key != null && AbsorbingCard._shown[key] == this) AbsorbingCard._shown.remove(key);
    _registeredKey = null;
  }

  @override
  final ValueNotifier<BookDetailsCardRoute<dynamic>?> turning = ValueNotifier(null);

  @override
  bool get faceFillsScreen => _fullScreen || _lifted;

  @override
  bool get faceIsBare => widget.presentation == AbsorbingCardPresentation.desktop;

  @override
  Color get edgeColor {
    final theme = Theme.of(context);
    final identity = _currentCoverIdentity();
    final plain = PlayerSettings.einkMode || (colorSourceNotifier.value == 'manual' && useColorEverywhereNotifier.value);
    final known = plain || identity == null ? null : CoverAccents.known(identity);
    final color = _backgroundCoverColor ?? (known == null ? null : shownCoverColor(known)) ?? (_coverScheme ?? theme.colorScheme).primary;
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.0, 0.5))
        // On a light page a pale side would vanish into it when edge on.
        .withLightness(theme.brightness == Brightness.dark ? 0.42 : 0.36)
        .toColor();
  }

  @override
  ({Widget picture, double aspect})? get backCover {
    final lib = context.read<LibraryProvider>();
    final url = lib.getCoverUrl(_itemId, width: 1200);
    if (url == null) return null;
    Widget image(BoxFit fit) => isLocalFilePath(url)
        ? Image.file(File(url), fit: fit, errorBuilder: (_, __, ___) => CoverPlaceholder(title: _title, author: _author))
        : StableCachedNetworkImage(
            imageUrl: url,
            cacheKey: _coverIdentity(url, lib)!,
            fit: fit,
            httpHeaders: lib.mediaHeaders,
            errorWidget: (_, __, ___) => CoverPlaceholder(title: _title, author: _author),
          );
    return (
      picture: _rectangleCovers
          ? image(BoxFit.cover)
          : BlurPaddedCover(
              blurChild: softCover(url, headers: lib.mediaHeaders, cacheKey: _coverIdentity(url, lib)),
              child: image(BoxFit.contain)),
      aspect: _rectangleCovers ? 2 / 3 : 1.0,
    );
  }

  @override
  double get faceRadius {
    final grown = _fullScreen ? 1.0 : (_lifted ? _route?.grown ?? 1.0 : 0.0);
    return mounted ? _corners(context, grown) : 0;
  }

  /// The card's corners, [grown] of the way into the full player. They grow
  /// to the screen's own on the way, and go square once it is the whole
  /// screen: the screen rounds it then, and the recent apps view rounds it
  /// its own way, which a corner of the card's own would show inside.
  double _corners(BuildContext context, double grown) => grown >= 1
      ? 0
      : ui.lerpDouble(softCardCorners ? 34 : 24, ScreenCorner.of(context), grown)!;

  @override
  Rect? get faceRect {
    if (!mounted) return null;
    final box = _bodyKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return Visibility.of(context) && (Offset.zero & MediaQuery.sizeOf(context)).overlaps(rect) ? rect : null;
  }

  String? get _playsEpisode => _episodeId ?? (_isPodcastEpisode ? widget.player.currentEpisodeId : null);

  /// The episode as fully as it is known without asking the server.
  (Map<String, dynamic>, Map<String, dynamic>) _knownEpisode(String episodeId) {
    final whole = WholeBooks.of(context.read<AuthProvider>(), '$_itemId-$episodeId');
    for (final show in [if (whole != null) whole, widget.item]) {
      final episodes = (show['media'] as Map?)?['episodes'];
      if (episodes is! List) continue;
      for (final e in episodes) {
        if (e is Map<String, dynamic> && e['id'] == episodeId) return (show, e);
      }
    }
    final recent = _recentEpisode;
    return (
      widget.item,
      recent != null && recent['id'] == episodeId
          ? recent
          : {'id': episodeId, 'title': _episodeName, 'duration': _duration, 'chapters': _chapters},
    );
  }

  /// Turns the card over to its book's details. False when this card isn't
  /// the one being looked at, for the details to open some other way.
  bool turnToDetails() {
    if (widget.preview || turning.value != null || faceRect == null) return false;
    // The workspace player is no card to turn over: its details grow out of
    // its cover instead, and go back into it.
    final cover = faceIsBare ? _coverOrigin.currentState : null;
    if (faceIsBare && cover == null) return false;
    final front = faceIsBare ? null : this;
    final episodeId = _playsEpisode;
    if (episodeId != null) {
      final (show, episode) = _knownEpisode(episodeId);
      EpisodeDetailSheet.show(context, show, episode, front: front, grownFrom: cover);
      return true;
    }
    showBookDetailSheet(context, _itemId, front: front, grownFrom: cover, item: widget.item);
    return true;
  }

  final GlobalKey<CoverOriginState> _coverOrigin = GlobalKey();

  /// The cover details grow out of on the workspace, when it is showing.
  CoverOriginState? get coverOrigin => _coverOrigin.currentState;

  /// On the workspace the cover is where the details grow from.
  Widget _workspaceCoverOrigin(bool workspace, double radius, Widget cover) {
    if (!workspace) return cover;
    // A book with no cover still grows out of and back into its placeholder.
    final picture = backCover?.picture ?? CoverPlaceholder(title: _title, author: _author);
    return CoverOrigin(key: _coverOrigin, item: widget.item, radius: radius, cover: picture, child: cover);
  }

  /// Where this card is on screen, or null when it can't be seen: on another
  /// tab, under a sheet, or swiped off to the side. On close the player is
  /// the route above this card, so [onTop] is only checked when opening.
  Rect? _visibleRect({bool onTop = true}) {
    if (!mounted) return null;
    // While the player covers the screen, Flutter hides what is under it,
    // which reads as this card being on a hidden tab. Its place is still
    // known, so on close only the opening checks apply.
    if (onTop && (!TickerMode.of(context) || !(ModalRoute.isCurrentOf(context) ?? true))) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (rect.isEmpty || !(Offset.zero & MediaQuery.sizeOf(context)).contains(rect.center)) {
      return null;
    }
    return rect;
  }

  final GlobalKey _coverBoxKey = GlobalKey();

  // The card grows into the full player by lifting its insides out of its
  // slot into a full-screen layer, the same widget the whole way, and putting
  // them back when it shrinks. A drag grows it in an overlay first, since
  // pushing a route cancels the finger that is dragging; on release it moves
  // into the route.
  final GlobalKey _bodyKey = GlobalKey();
  final ValueNotifier<int> _liftTick = ValueNotifier(0);
  bool _lifted = false;
  bool? _liftCompact;
  Rect? _liftFrom;
  _CardLiftRoute? _route;
  Completer<void>? _liftClosed;
  late final AnimationController _grow = AnimationController(vsync: this);
  OverlayEntry? _growEntry;
  bool _growSettling = false;
  double _dragUp = 0;
  double _dragDown = 0;

  bool get _fullScreen => widget.presentation == AbsorbingCardPresentation.fullScreen;

  double _growth(BuildContext context) =>
      _fullScreen ? 1 : (_lifted ? (_CardLift.maybeOf(context) ?? 0) : 0);

  EdgeInsets _liftInsets(BuildContext context, double g) {
    if (g <= 0) return EdgeInsets.zero;
    final p = MediaQuery.paddingOf(context) * g;
    return PhoneSideways.of(context) ? EdgeInsets.only(top: p.top, bottom: p.bottom) : p;
  }

  /// On a phone on its side, how far in from the card's edges the camera
  /// reaches. The card's background runs on under it.
  EdgeInsets _cameraRoom(BuildContext context, double g) {
    if (!PhoneSideways.of(context)) return EdgeInsets.zero;
    final EdgeInsets room;
    if (_fullScreen) {
      room = PhoneSideways.covered(MediaQuery.paddingOf(context));
    } else if (_lifted) {
      final screen = MediaQuery.sizeOf(context);
      final at = Rect.lerp(_slotRect(), Offset.zero & screen, g)!;
      room = PhoneSideways.into(PhoneSideways.covered(MediaQuery.paddingOf(context)), at, screen);
    } else {
      room = MediaQuery.paddingOf(context);
    }
    return EdgeInsets.only(left: room.left, right: room.right);
  }

  /// Where the card's slot is, which the lifted card grows out of and
  /// shrinks back into.
  Rect _slotRect() => _visibleRect(onTop: false) ?? _liftFrom ?? Rect.zero;

  /// The page under the full player isn't laid out while it is covered, so
  /// its slot is still the one from before the phone was turned.
  bool get _turnedSinceLift {
    final from = _liftFrom;
    if (!_lifted || from == null) return false;
    final screen = MediaQuery.sizeOf(context);
    return (from.width > from.height) != (screen.width > screen.height);
  }

  double get _slotWidth {
    final slot = _slotRect(), screen = MediaQuery.sizeOf(context);
    // About what the card is upright, until the page is back to say.
    if (slot.width > slot.height != screen.width > screen.height) return screen.width * 0.92 - 8;
    return slot.width;
  }

  Widget _liftedBody() => ValueListenableBuilder<int>(
        valueListenable: _liftTick,
        builder: (_, __, ___) => KeyedSubtree(key: _bodyKey, child: _CardBody(this)),
      );

  bool _beginLift({bool onTop = true}) {
    if (_lifted) return true;
    final from = _visibleRect(onTop: onTop);
    if (from == null) return false;
    _liftFrom = from;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    _liftCompact = from.height < 600 * textScale;
    setState(() => _lifted = true);
    AppShell.setExpandedOpen(true);
    _wasPlayingHere = _playingHere;
    widget.player.addListener(_onPlaybackMoved);
    return true;
  }

  // While grown, the card follows playback: when the book it shows stops or
  // gives way to another (a pick in the car, on the watch, Siri, or the next
  // book in a series starting on its own), it shrinks back into its slot.
  bool _wasPlayingHere = false;

  bool get _playingHere {
    final p = widget.player;
    if (!p.hasBook || p.currentItemId != _itemId) return false;
    return _episodeId == null || p.currentEpisodeId == null || p.currentEpisodeId == _episodeId;
  }

  void _onPlaybackMoved() {
    final here = _playingHere;
    final left = _wasPlayingHere && !here;
    _wasPlayingHere = here;
    if (!left) return;
    final route = _fullScreen ? ModalRoute.of(context) : _route;
    final nav = route?.navigator;
    if (route == null || nav == null || !route.isActive) return;
    // Anything opened on top of it (a sheet, a menu) goes with it.
    nav.popUntil((r) => r == route);
    if (route.isCurrent) nav.pop();
  }

  void _endLift() {
    _route = null;
    widget.player.removeListener(_onPlaybackMoved);
    final wasLifted = _lifted;
    // Always release the shell's expanded-player flag even when the card has
    // already been removed from the list: a route closing after disposal used
    // to return early here and leave the shell thinking the player was open.
    if (wasLifted) AppShell.setExpandedOpen(false);
    if (mounted && wasLifted) {
      setState(() {
        _lifted = false;
        _liftCompact = null;
      });
    }
    final closed = _liftClosed;
    _liftClosed = null;
    if (closed != null && !closed.isCompleted) closed.complete();
  }

  /// Collapse any in-flight full-screen lift before this card is removed. The
  /// lift route renders from this State; disposing the State while the route
  /// is still animating left a half-grown card stuck over the list.
  Future<void> _closeLiftForRemoval() async {
    if (!_lifted) return;
    final done = _liftClosed ??= Completer<void>();
    final route = _route;
    if (route != null && route.isActive) {
      route.navigator?.pop();
    } else if (_growEntry != null) {
      _grow.stop();
      _removeGrowEntry();
      _growSettling = false;
      _endLift();
    } else {
      _endLift();
    }
    await done.future.timeout(const Duration(milliseconds: 600), onTimeout: () {});
  }

  _CardLiftRoute? _openLiftRoute({bool openedByDrag = false}) {
    if (!_beginLift()) return null;
    return _route = _CardLiftRoute(card: this, openedByDrag: openedByDrag);
  }

  /// Opens into the full player while the details are still turning over into
  /// this card.
  void growAsItTurns() {
    // The details have only just been told to go, so this card doesn't read
    // as the one on top yet.
    if (faceIsBare || _fullScreen || _route != null || !_beginLift(onTop: false)) return;
    final route = _route = _CardLiftRoute(card: this, openedByDrag: false, turning: true);
    Navigator.of(context, rootNavigator: true).push(route);
  }

  void expandCard(BuildContext context) {
    // The desktop workspace has no full-screen player; the Absorbing tab is
    // the now-playing surface itself.
    if (isDesktopWorkspace(context) || _fullScreen || _route != null) return;
    final route = _openLiftRoute();
    if (route == null) return;
    Navigator.of(this.context, rootNavigator: true).push(route);
    if (AppPlatform.isTv) {
      // The remote starts on play once the card has grown.
      void focusPlay(AnimationStatus status) {
        if (status != AnimationStatus.completed) return;
        route.animation?.removeStatusListener(focusPlay);
        if (mounted) _tvPlayFocus.requestFocus();
      }
      route.animation?.addStatusListener(focusPlay);
    }
  }

  bool _startGrow() {
    final overlay = Navigator.of(context, rootNavigator: true).overlay;
    if (overlay == null || !_beginLift()) return false;
    _grow.value = 0;
    final entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _CardLiftHost(
          progress: _grow,
          shownAt: (v) => v,
          from: _slotRect,
          child: _liftedBody(),
        ),
      ),
    );
    _growEntry = entry;
    overlay.insert(entry);
    return true;
  }

  void _onDragUpdate(BuildContext context, DragUpdateDetails d) {
    final route = _route;
    if (_fullScreen || route != null) {
      // Grown: dragging down shrinks it back toward the card.
      _dragDown += d.delta.dy;
      if (route == null || !route.isCurrent) return;
      if (!route.closeDragging) {
        if (_dragDown < 12) return;
        route.startCloseDrag();
      }
      route.dragCloseTo(_dragDown / (MediaQuery.sizeOf(context).height * 0.5));
      return;
    }
    _dragUp -= d.delta.dy;
    if (_growSettling) return;
    if (_growEntry == null) {
      // A small push first, so a downward or shaky drag opens nothing.
      if (_dragUp < 12 || isDesktopWorkspace(context)) return;
      if (!_startGrow()) return;
    }
    // Fully open once the finger has gone about half the screen; it grows in
    // step with the finger until then, both ways.
    _grow.value = (_dragUp / (MediaQuery.sizeOf(context).height * 0.5)).clamp(0.0, 1.0);
  }

  void _onDragEnd(BuildContext context, DragEndDetails d) {
    final vy = d.primaryVelocity ?? 0;
    final down = _dragDown;
    _dragUp = 0;
    _dragDown = 0;
    if (_fullScreen) {
      if (vy > 300 || down > 120) Navigator.of(context).maybePop();
      return;
    }
    final route = _route;
    if (route != null) {
      if (route.closeDragging) {
        final close = vy > 300 || (vy > -300 && route.openAmount < 0.65);
        route.endCloseDrag(close: close).then((_) {
          if (close && route.isCurrent) route.navigator?.pop();
        });
      } else if (vy > 300 && route.isCurrent) {
        route.navigator?.pop();
      }
      return;
    }
    if (_growSettling) return;
    if (_growEntry == null) {
      if (vy < -300) expandCard(context);
      return;
    }
    _settleGrow(open: vy < -300 || (vy < 300 && _grow.value > 0.35));
  }

  void _onDragCancel() {
    _dragUp = 0;
    _dragDown = 0;
    final route = _route;
    if (route != null && route.closeDragging) {
      route.endCloseDrag(close: false);
      return;
    }
    if (_growEntry != null && !_growSettling) _settleGrow(open: false);
  }

  void _settleGrow({required bool open}) {
    _growSettling = true;
    final v = _grow.value;
    final settle = open
        ? _grow.animateTo(1, duration: const Duration(milliseconds: 300) * (1 - v), curve: Curves.easeOutCubic)
        // Settles back into the card, slowing as it lands.
        : _grow.animateBack(0, duration: const Duration(milliseconds: 300) * v, curve: Curves.easeOutCubic);
    settle.whenCompleteOrCancel(() {
      if (open && mounted) {
        _handOffGrow();
      } else {
        _removeGrowEntry();
        _growSettling = false;
        _endLift();
      }
    });
  }

  /// Moves the grown card from the overlay into its route. Removing the one
  /// and pushing the other in the same frame keeps the very same widget.
  void _handOffGrow() {
    _removeGrowEntry();
    _growSettling = false;
    final route = _route = _CardLiftRoute(card: this, openedByDrag: true);
    Navigator.of(context, rootNavigator: true).push(route);
  }

  void _removeGrowEntry() {
    final entry = _growEntry;
    _growEntry = null;
    if (entry == null) return;
    entry.remove();
    WidgetsBinding.instance.addPostFrameCallback((_) => entry.dispose());
  }

  Future<void> _startPlayback() async {
    final error = await _start();
    if (error != null && mounted) showErrorToast(context, error);
  }

  double _lastChapterStartReplay() {
    final fromTrack =
        SerialTrackingService.instance.lastChapterStartFor(_itemId);
    if (fromTrack != null) return fromTrack;
    var best = 0.0;
    for (final ch in _chapters) {
      if (ch is! Map) continue;
      final start = (ch['start'] as num?)?.toDouble() ?? 0;
      if (start > best) best = start;
    }
    return best;
  }

  String _serialBadgeLabel(SerialTrack? info, AppLocalizations l) {
    if (info == null) return l.serialHasUpdate;
    if (info.wasFinished) return l.serialUpdateContinue;
    if (info.pendingChapters > 0) return l.serialNewChapters(info.pendingChapters);
    return l.serialHasUpdate;
  }

  Future<void> _resumeSerialUpdate(SerialTrack? info) async {
    final serial = SerialTrackingService.instance;
    final lib = context.read<LibraryProvider>();
    final saved = lib.getSavedAudioPosition(_itemId);
    final fromLast = PlayerSettings.serialResumeMode == 'lastOldChapter';
    final selected = serial.pendingStartFor(_itemId,
        fromLastOldChapter: fromLast);
    final start = (info != null &&
            serial.hasPendingUpdate(_itemId) &&
            saved > info.resumeAt + 2)
        ? saved
        : selected;
    final startAt = start > 0 ? start : null;
    final error = await _start(
      startTime: startAt,
      forceStartTime: startAt != null,
    );
    if (error != null && mounted) showErrorToast(context, error);
  }

  /// Starts this book and gives back what went wrong, if anything did.
  Future<String?> _start({
    double? startTime,
    bool forceStartTime = false,
  }) async {
    if (_isStarting) return null;
    // If we're casting this book, don't start local playback
    final cast = ChromecastService();
    if (cast.isCasting && cast.castingItemId == _itemId) return null;
    if (!_isPodcastEpisode) {
      final serial = SerialTrackingService.instance;
      final info = serial.infoFor(_itemId);
      if (info != null &&
          serial.isFollowed(_itemId) &&
          info.caughtUp &&
          !serial.hasPendingUpdate(_itemId) &&
          PlayerSettings.serialCaughtUpAction == 'showHint') {
        if (mounted) {
          final l = AppLocalizations.of(context)!;
          showOverlayToast(context, l.serialCaughtUpToast,
              icon: Icons.notifications_active_rounded);
        }
        return null;
      }
    }
    setState(() => _isStarting = true);
    final auth = context.read<AuthProvider>();
    final api = auth.apiService;
    if (api == null) {
      setState(() => _isStarting = false);
      return null;
    }
    var playStart = startTime;
    var playForce = forceStartTime;
    var playDuration = _effectiveDuration;
    if (!_isPodcastEpisode) {
      final serial = SerialTrackingService.instance;
      final info = serial.infoFor(_itemId);
      if (info != null) {
        if (info.contentEnd > playDuration) playDuration = info.contentEnd;
        final caughtUp = serial.isFollowed(_itemId) &&
            info.caughtUp &&
            !serial.hasPendingUpdate(_itemId);
        if (!playForce && caughtUp) {
          playStart = _lastChapterStartReplay();
          playForce = true;
        } else if (!playForce &&
            serial.hasPendingUpdate(_itemId) &&
            info.resumeAt > 0) {
          final lib = context.read<LibraryProvider>();
          final saved = lib.getSavedAudioPosition(_itemId);
          final nearEnd = saved > 0 && saved >= info.resumeAt - 60;
          final alreadyInNew = saved > info.resumeAt + 2;
          if (nearEnd && !alreadyInNew) {
            final fromLast =
                PlayerSettings.serialResumeMode == 'lastOldChapter';
            final start = info.pendingStart(fromLastOldChapter: fromLast);
            playStart = start > 0 ? start : info.resumeAt;
            playForce = true;
          }
        }
      }
    }
    // The spinner means "ready when you hear it", not "the start call has
    // returned". A start can spend seconds on bookkeeping after the first
    // second of audio (a session refresh, an item fetch), and the button used
    // to keep spinning over audible playback for exactly that long.
    unawaited(_clearStartingWhenAudible());
    final error = await widget.player.playItem(
      api: api, itemId: _itemId, title: _title, author: _author,
      coverUrl: _coverUrl, totalDuration: playDuration, chapters: _chapters,
      episodeId: _episodeId,
      episodeTitle: _recentEpisode?['title'] as String?,
      libraryId: _resolveLibraryId(),
      startTime: playStart ?? 0,
      forceStartTime: playForce,
      fromUi: true,
    );
    if (mounted) setState(() => _isStarting = false);
    return error;
  }

  /// Drop the start spinner as soon as the book is actually playing. The
  /// `playItem` await below still clears it (including on error); this only
  /// stops the spinner from outliving the audio.
  Future<void> _clearStartingWhenAudible() async {
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted || !_isStarting) return;
      if (_isActive && widget.player.isPlaying) {
        setState(() => _isStarting = false);
        return;
      }
    }
  }

  Future<void> _removeFromAbsorbing() async {
    final sw = Stopwatch()..start();
    debugPrint(
      '[RemoveTrace] card tap item=$_itemId current=${widget.player.currentItemId}',
    );
    // If the full-screen player is opening/open for this card, collapse it
    // first: its route renders from this State, and removing the list entry
    // underneath it left a half-grown card frozen over the Absorbing page.
    await _closeLiftForRemoval();
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    // Use compound key for podcast episodes
    final key = _episodeId != null ? '$_itemId-$_episodeId' : _itemId;
    // Put the card on its way first. Stop handles local silence itself; calling
    // pause() here as well used to run a second server sync that raced stop's
    // close (404 -> a stray recovery /play during the next removal animation).
    await _playRemovalSnapshot();
    Future<void>? stopFuture;
    if (widget.player.currentItemId == _itemId) {
      context.read<AuthProvider>().apiService?.cancelBackgroundItemTransfers();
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
    libraryId: _resolveLibraryId(),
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
    preview: widget.preview,
    showChaptersAction: widget.presentation != AbsorbingCardPresentation.desktop,
    desktopRow: widget.presentation == AbsorbingCardPresentation.desktop,
    roundButtons: _roundButtons,
    barButtons: _barButtons,
    removeFromAbsorbing: _removeFromAbsorbing,
    onReorder: (newOrder, newCount) {
      setState(() { _buttonOrder = newOrder; _buttonVisibleCount = newCount; });
      PlayerSettings.setCardButtonOrder(newOrder);
      PlayerSettings.setCardButtonVisibleCount(newCount);
    },
    isEbookPdf: _ebookExt == 'pdf',
    isEbookEpub: _ebookExt == 'epub',
    onEbookTap: _openEbookReader,
    onFindInEbookTap: _findInEbook,
    onReadAlongTap: _openReadAlong,
    bookWords: _bookWords,
    allInMore: _wordsUp && !_sideBySide && widget.presentation != AbsorbingCardPresentation.desktop,
  );

  List<Widget> _buildButtonGrid(
    Color accent,
    TextTheme tt, {
    bool showAll = false,
    double drawnScale = 1,
  }) => _makeActions().buildButtonGrid(accent, tt, showAll: showAll, drawnScale: drawnScale);

  void _showMoreMenu(BuildContext context, Color accent, TextTheme tt) => _makeActions().showMoreMenu(accent, tt);

}

/// The card's insides, built from its state against whichever place they are
/// in right now.
class _CardBody extends StatelessWidget {
  final AbsorbingCardState state;
  const _CardBody(this.state);

  @override
  Widget build(BuildContext context) =>
      CardFace(
        turning: state.turning,
        child: PopupCover(
          cover: state.popupCover,
          child: Theme(
            data: state._cardTheme(Theme.of(context)),
            child: Builder(
              builder: (context) =>
                  CardTones(
                    fill: state._buttonTone(context),
                    tonal: state._tonalCardColor != null,
                    child: state._buildBody(context),
                  ),
            ),
          ),
        ),
      );
}

/// How far the lifted card has grown, 0 at its slot to 1 at full screen.
enum _CardSlot { stats, cover, scrubber, controls, buttons, edge }

/// The card's column. As the card it is the times row on top, the cover in
/// the middle of whatever height is left, and the controls at the bottom.
/// Grown into the full player on a tall phone that left the cover floating
/// between two empty gaps, so there the spare height is shared out instead:
/// the times sit right on top of the cover and the gap above them and the
/// three gaps under the cover each take an equal part.
class _CardColumnLayout extends MultiChildLayoutDelegate {
  final double grow;

  /// 0 with the cover up, 1 with the words, which take all the room there is.
  final Animation<double> words;

  /// What the buttons would add to the column if they weren't folded away.
  final FoldedHeight folded;
  /// The height the cover's area wants when the cover is as wide as it goes.
  final double coverNeed;
  final double gapAboveScrubber;
  final double gapAboveControls;
  final double gapAboveButtons;
  /// Room between the times row and the cover's status line, which sat
  /// right against each other in the full player.
  final double gapBelowStats;
  final double edgeInset;

  /// How much bigger the buttons were drawn this time, and where to report
  /// the heights that came out, so the card can work out how much bigger
  /// they are allowed to be.
  final double grownBy;
  final void Function(double height, double others, double buttons, double grownBy)? onMeasured;

  _CardColumnLayout({
    required this.grow,
    required this.words,
    required this.folded,
    required this.coverNeed,
    required this.gapAboveScrubber,
    required this.gapAboveControls,
    required this.gapAboveButtons,
    required this.gapBelowStats,
    required this.edgeInset,
    this.grownBy = 1,
    this.onMeasured,
  }) : super(relayout: words);

  @override
  void performLayout(Size size) {
    final row = BoxConstraints.tightFor(width: size.width);
    final stats = layoutChild(_CardSlot.stats, row).height;
    final scrubber = layoutChild(_CardSlot.scrubber, row).height;
    final controls = layoutChild(_CardSlot.controls, row).height;
    final buttons = layoutChild(_CardSlot.buttons, row).height;
    final room = math.max(
      0.0,
      size.height -
          stats -
          scrubber -
          controls -
          buttons -
          gapBelowStats -
          gapAboveScrubber -
          gapAboveControls -
          gapAboveButtons,
    );
    final spare = math.max(0.0, room - coverNeed) * grow * (1 - words.value.clamp(0.0, 1.0));
    final share = spare / 4;
    final cover = room - spare;
    layoutChild(_CardSlot.cover, BoxConstraints.tightFor(width: size.width, height: cover));

    var y = share;
    positionChild(_CardSlot.stats, Offset(0, y));
    if (hasChild(_CardSlot.edge)) {
      layoutChild(_CardSlot.edge, BoxConstraints.tightFor(width: math.max(0.0, size.width - edgeInset * 2)));
      positionChild(_CardSlot.edge, Offset(edgeInset, y));
    }
    y += stats + gapBelowStats;
    positionChild(_CardSlot.cover, Offset(0, y));
    y += cover + gapAboveScrubber + share;
    positionChild(_CardSlot.scrubber, Offset(0, y));
    y += scrubber + gapAboveControls + share;
    positionChild(_CardSlot.controls, Offset(0, y));
    y += controls + gapAboveButtons + share;
    positionChild(_CardSlot.buttons, Offset(0, y));

    onMeasured?.call(
      size.height,
      stats + scrubber + coverNeed + gapBelowStats + gapAboveScrubber + gapAboveControls + gapAboveButtons,
      controls + buttons + folded.value * grownBy,
      grownBy,
    );
  }

  @override
  bool shouldRelayout(_CardColumnLayout old) =>
      old.grow != grow ||
      old.coverNeed != coverNeed ||
      old.gapAboveScrubber != gapAboveScrubber ||
      old.gapAboveControls != gapAboveControls ||
      old.gapAboveButtons != gapAboveButtons ||
      old.gapBelowStats != gapBelowStats ||
      old.grownBy != grownBy ||
      old.edgeInset != edgeInset;
}

/// Keeps going while the card is up in the full player, which covers the
/// slot this state lives in and would pause anything timed by it.
class _UnpausedTicks implements TickerProvider {
  const _UnpausedTicks();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

class _CardLift extends InheritedWidget {
  final double t;
  const _CardLift({required this.t, required super.child});

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardLift>()?.t;

  @override
  bool updateShouldNotify(_CardLift old) => old.t != t;
}

/// Lays the lifted card out at its size [shownAt] of the way between its
/// slot and the whole screen. It is really laid out at that size, so it is
/// the card at the start and the full player at the end, with no step.
class _CardLiftHost extends StatelessWidget {
  final Animation<double> progress;
  final double Function(double value) shownAt;
  final Rect Function() from;
  final Widget child;

  const _CardLiftHost({
    required this.progress,
    required this.shownAt,
    required this.from,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final t = shownAt(progress.value.clamp(0.0, 1.0));
        final shape = Rect.lerp(from(), Offset.zero & MediaQuery.sizeOf(context), t)!;
        if (shape.width <= 0 || shape.height <= 0) return const SizedBox.shrink();
        return Stack(children: [
          Positioned.fromRect(
            rect: shape,
            // Lifted out of its page, it needs a Material of its own, or text
            // falls back to Flutter's yellow double-underlined warning look.
            child: Material(type: MaterialType.transparency, child: _CardLift(t: t, child: child!)),
          ),
        ]);
      },
    );
  }
}

/// The full player: the card, lifted and grown to fill the screen. Back or a
/// drag down shrinks it into its slot again.
class _CardLiftRoute extends PageRoute<void> {
  final AbsorbingCardState card;

  /// Already fully grown when pushed, by a drag in the overlay.
  final bool openedByDrag;

  /// Opening while the details turn over into it. It is full size from the
  /// start, since the details already fill the screen, and only counts as
  /// open once they are gone, so they are seen under it till then.
  final bool turning;

  _CardLiftRoute({required this.card, required this.openedByDrag, this.turning = false});

  double get grown => _shownAt((animation?.value ?? 1).clamp(0.0, 1.0));

  bool _dragging = false;
  // Follows the finger one to one while it drags and through the settle that
  // follows, so letting go never changes the size it was at.
  bool _linear = false;
  bool _closed = false;

  @override Color? get barrierColor => null;
  @override String? get barrierLabel => null;
  @override bool get maintainState => true;
  @override bool get opaque => true;

  /// E-ink screens and reduced motion get the full player at once.
  bool get _still => PlayerSettings.einkMode || (card.mounted && MediaQuery.disableAnimationsOf(card.context));

  @override
  Duration get transitionDuration =>
      openedByDrag || _still ? Duration.zero : paced(Duration(milliseconds: turning ? 640 : 420));
  @override
  Duration get reverseTransitionDuration => _still ? Duration.zero : paced(const Duration(milliseconds: 300));

  bool get closeDragging => _dragging;
  double get openAmount => controller?.value ?? 1;

  @override
  void install() {
    super.install();
    // Back in its slot the moment the shrink ends, in the same frame the
    // route goes, so it is never nowhere.
    animation!.addStatusListener((status) {
      card._moving(card._bodyKey, status.isAnimating);
      if (status == AnimationStatus.dismissed) _close();
    });
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    card._endLift();
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  void startCloseDrag() {
    if (_dragging || !isCurrent || controller == null) return;
    _dragging = true;
    _linear = true;
    navigator?.didStartUserGesture();
  }

  void dragCloseTo(double closed) {
    if (!_dragging) return;
    // Exactly 0 would count as closed and take the route away mid-drag.
    controller!.value = (1 - closed).clamp(0.001, 1.0);
  }

  /// The finger let go. Closing, it glides the rest of the way and slows as
  /// it reaches the slot; the caller then pops the route, with nothing left
  /// to move.
  Future<void> endCloseDrag({required bool close}) async {
    if (!_dragging) return;
    _dragging = false;
    navigator?.didStopUserGesture();
    final c = controller!;
    if (close) {
      await c
          .animateBack(0.0005, duration: const Duration(milliseconds: 300) * c.value, curve: Curves.easeOutCubic)
          .orCancel
          .catchError((_) {});
      return;
    }
    c.animateTo(1.0, duration: const Duration(milliseconds: 280) * (1 - c.value), curve: Curves.easeOutCubic);
  }

  double _shownAt(double v) {
    if (turning && animation?.status != AnimationStatus.reverse) return 1;
    if (_linear) {
      if (animation?.isCompleted ?? false) _linear = _dragging;
      return v;
    }
    // Growing eases in and out; shrinking goes quickly at first and slows as
    // it reaches the slot, so it sits down in place.
    return animation?.status == AnimationStatus.reverse
        ? Curves.easeInCubic.transform(v)
        : (turning ? Curves.easeInOutCubic : Curves.easeInOutCubicEmphasized).transform(v);
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    // A removal can dispose the card while this route is still reversing;
    // never render from a disposed State (its notifiers are already gone).
    if (!card.mounted) return const SizedBox.shrink();
    return KeepInsets(
      child: _CardLiftHost(
        progress: animation,
        shownAt: _shownAt,
        from: card._slotRect,
        child: card._liftedBody(),
      ),
    );
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      child;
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

/// A line of text that is read again every second, for a figure that moves
/// with playback.
class _LiveText extends StatefulWidget {
  const _LiveText({super.key, required this.read, this.style});

  final String Function() read;
  final TextStyle? style;

  @override
  State<_LiveText> createState() => _LiveTextState();
}

class _LiveTextState extends State<_LiveText> {
  Timer? _timer;
  String _shown = '';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.read() != _shown) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _shown = widget.read();
    return Text(_shown, maxLines: 1, textAlign: TextAlign.center, style: widget.style);
  }
}

