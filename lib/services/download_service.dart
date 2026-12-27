import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../l10n/app_localizations.dart';
import '../main.dart' show rootNavigatorKey;
import '../widgets/overlay_toast.dart';
import '../widgets/stable_cached_network_image.dart' show coverCacheIdentity;
import '../utils/percent_escapes.dart';
import '../utils/app_platform.dart';
import 'api_service.dart';
import 'audio_player_service.dart';
import 'cover_blur_cache.dart';
import 'ebook_cache.dart';
import 'ebook_stream_cache.dart';
import 'http_range_book_source.dart';
import 'metadata_override_service.dart';
import 'narrated_books.dart';
import 'narration_service.dart';
import 'offline_source.dart';
import 'scoped_prefs.dart';
import 'server_backend.dart';
import 'user_account_service.dart';

enum DownloadStatus { none, downloading, downloaded, error, paused }

class DownloadInfo {
  final String itemId;
  final DownloadStatus status;
  final double progress;
  final List<String> localPaths;
  final String? sessionData;
  // Metadata for offline display
  final String? title;
  final String? author;
  final String? coverUrl;
  final String? localCoverPath;
  final String? localDirPath;
  final String? libraryId;

  DownloadInfo({
    required this.itemId,
    this.status = DownloadStatus.none,
    this.progress = 0,
    this.localPaths = const [],
    this.sessionData,
    this.title,
    this.author,
    this.coverUrl,
    this.localCoverPath,
    this.localDirPath,
    this.libraryId,
  });

  DownloadInfo copyWith({
    String? coverUrl,
    String? localCoverPath,
  }) =>
      DownloadInfo(
        itemId: itemId,
        status: status,
        progress: progress,
        localPaths: localPaths,
        sessionData: sessionData,
        title: title,
        author: author,
        coverUrl: coverUrl ?? this.coverUrl,
        localCoverPath: localCoverPath ?? this.localCoverPath,
        localDirPath: localDirPath,
        libraryId: libraryId,
      );

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'status': status.index,
    'localPaths': localPaths,
    'sessionData': sessionData,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'localCoverPath': localCoverPath,
    if (localDirPath != null) 'localDirPath': localDirPath,
    if (libraryId != null) 'libraryId': libraryId,
  };

  factory DownloadInfo.fromJson(Map<String, dynamic> json) {
    String? title = json['title'] as String?;
    String? author = json['author'] as String?;
    String? coverUrl = json['coverUrl'] as String?;

    // Fallback: extract metadata from cached sessionData for old downloads
    if ((title == null || title.isEmpty) && json['sessionData'] != null) {
      try {
        final session =
            jsonDecode(json['sessionData'] as String) as Map<String, dynamic>;
        // Try session-level metadata first
        final sessionMeta = session['mediaMetadata'] as Map<String, dynamic>?;
        if (sessionMeta != null) {
          title ??= sessionMeta['title'] as String?;
          author ??= sessionMeta['authorName'] as String?;
        }
        // Try libraryItem path
        if (title == null || title.isEmpty) {
          final libItem = session['libraryItem'] as Map<String, dynamic>? ?? {};
          final media = libItem['media'] as Map<String, dynamic>? ?? {};
          final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
          title ??= metadata['title'] as String?;
          author ??= metadata['authorName'] as String?;
        }
        // Try direct displayTitle/displayAuthor
        title ??= session['displayTitle'] as String?;
        author ??= session['displayAuthor'] as String?;
      } catch (_) {}
    }

    return DownloadInfo(
      itemId: json['itemId'] as String,
      status: DownloadStatus.values[json['status'] as int? ?? 0],
      localPaths:
          (json['localPaths'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      sessionData: _stripLibraryItem(json['sessionData'] as String?),
      title: title,
      author: author,
      coverUrl: coverUrl,
      localCoverPath: json['localCoverPath'] as String?,
      localDirPath: json['localDirPath'] as String?,
      libraryId: json['libraryId'] as String?,
    );
  }
}

class _QueuedDownload {
  final ApiService api;
  final String itemId;
  final String title;
  final String? author;
  final String? coverUrl;
  final String? episodeId;
  final String? libraryId;

  /// Chapter indices the user picked, or null for the whole item.
  final List<int>? selectedChapters;

  _QueuedDownload({
    required this.api,
    required this.itemId,
    required this.title,
    this.author,
    this.coverUrl,
    this.episodeId,
    this.libraryId,
    this.selectedChapters,
  });
}

/// An in-flight multi-file download. The static fields (persisted to
/// SharedPreferences) carry everything needed to finalize the book even if the
/// app is killed and relaunched while the OS finishes the transfer. The runtime
/// maps are rebuilt from the background_downloader task database on relaunch.
class _PendingBook {
  final String itemId; // composite key used in _downloads
  final String apiItemId; // real library item id for API calls
  final String? episodeId;
  final String title;
  final String? author;
  final String? coverUrl;
  final String? localCoverPath;
  final String? libraryId;
  final String bookDir;
  final int trackCount;
  final List<String> expectedPaths; // index-aligned final file paths
  final String? slimSessionJson;

  /// When set, this book downloads to internal storage first, then its files
  /// are moved into the user's SAF folder ([safTreeUri]) under [safSubfolder]
  /// (e.g. "Author/Title") on completion. Null for internal / iOS downloads.
  final String? safTreeUri;
  final String? safSubfolder;
  /// An EPUB that reads itself aloud: the one task downloads the whole EPUB,
  /// and its audio is taken out when it lands.
  final bool narration;
  /// The narration keeps the server's own timings (BookOrbit's), saved on
  /// this phone when the download started, rather than the file's.
  final bool serverTimings;

  /// Chapter indices the user picked when this download started, or null for
  /// the whole item. Kept so a resume that has to restart from scratch keeps
  /// the original (partial) selection.
  final List<int>? selectedChapters;

  /// True once the user cancels, so terminal handling cleans up instead of
  /// surfacing an error.
  bool cancelled = false;

  /// True when the user pauses this download. Track tasks get cancelled but
  /// their partial files are kept, the slot is released, and the item is
  /// surfaced in the Downloads screen's paused section until resumed.
  bool paused = false;

  /// Set synchronously the moment a terminal handler (success/fail/cancel) is
  /// chosen, so a burst of terminal updates can't finalize the book twice.
  bool finalizing = false;

  /// Times a narrated EPUB went on with a fresh sign-in after the server
  /// turned it away.
  int signInRenewals = 0;

  /// A hard track failure aborts the whole book; remember why for the message.
  bool failing = false;
  TaskException? failException;
  int? failCode;

  final Map<int, double> trackProgress = {};
  final Map<int, TaskStatus> trackStatus = {};
  DateTime lastUi = DateTime.fromMillisecondsSinceEpoch(0);

  /// Throttle state for the byte-accurate notification overlay.
  int notifPct = -1;
  int notifDone = -1;
  DateTime notifPost = DateTime.fromMillisecondsSinceEpoch(0);

  /// Last time any track update arrived, so the slot-leak reconciler can spot a
  /// book whose terminal updates were missed.
  DateTime lastUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  /// True when this book's files get moved into a SAF folder on completion.
  bool get isSaf => safTreeUri != null;

  _PendingBook({
    required this.itemId,
    required this.apiItemId,
    required this.title,
    required this.bookDir,
    required this.trackCount,
    required this.expectedPaths,
    this.episodeId,
    this.author,
    this.coverUrl,
    this.localCoverPath,
    this.libraryId,
    this.slimSessionJson,
    this.safTreeUri,
    this.safSubfolder,
    this.selectedChapters,
    this.narration = false,
    this.serverTimings = false,
  }) {
    // Start the no-progress watchdog clock at creation (fresh or restored).
    lastUpdate = DateTime.now();
  }

  double get overallProgress {
    if (trackCount == 0) return 0;
    var sum = 0.0;
    for (int i = 0; i < trackCount; i++) {
      sum += trackProgress[i] ?? 0.0;
    }
    return (sum / trackCount).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'apiItemId': apiItemId,
    'episodeId': episodeId,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'localCoverPath': localCoverPath,
    'libraryId': libraryId,
    'bookDir': bookDir,
    'trackCount': trackCount,
    'expectedPaths': expectedPaths,
    'slimSessionJson': slimSessionJson,
    if (safTreeUri != null) 'safTreeUri': safTreeUri,
    if (safSubfolder != null) 'safSubfolder': safSubfolder,
    if (selectedChapters != null) 'selectedChapters': selectedChapters,
    if (narration) 'narration': true,
    if (serverTimings) 'serverTimings': true,
    'paused': paused,
  };

  factory _PendingBook.fromJson(Map<String, dynamic> j) => _PendingBook(
    itemId: j['itemId'] as String,
    apiItemId: j['apiItemId'] as String,
    episodeId: j['episodeId'] as String?,
    title: j['title'] as String? ?? '',
    author: j['author'] as String?,
    coverUrl: j['coverUrl'] as String?,
    localCoverPath: j['localCoverPath'] as String?,
    libraryId: j['libraryId'] as String?,
    bookDir: j['bookDir'] as String,
    trackCount: j['trackCount'] as int? ?? 0,
    expectedPaths:
        (j['expectedPaths'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList() ??
        const [],
    slimSessionJson: j['slimSessionJson'] as String?,
    safTreeUri: j['safTreeUri'] as String?,
    safSubfolder: j['safSubfolder'] as String?,
    selectedChapters: (j['selectedChapters'] as List<dynamic>?)
        ?.map((e) => (e as num).toInt())
        .toList(),
    narration: j['narration'] == true,
    serverTimings: j['serverTimings'] == true,
  )..paused = j['paused'] as bool? ?? false;
}

/// One audio file belonging to a downloaded item, surfaced by
/// [DownloadService.getLocalTracks] for per-track management (view size,
/// delete individual episodes).
class LocalTrackInfo {
  const LocalTrackInfo({
    required this.index,
    required this.path,
    required this.title,
    required this.sizeBytes,
    required this.exists,
    this.durationSeconds = 0,
    this.absoluteStart = 0,
    this.downloadedAt,
  });

  /// Aligned with [DownloadInfo.localPaths], `audioTracks`, and the encoded
  /// track order used for offline playback.
  final int index;
  final String path;
  final String title;
  final int sizeBytes;
  final bool exists;

  /// Length of this file, or 0 when the metadata isn't available.
  final double durationSeconds;

  /// Where this file starts on the full-book timeline. Equals the cumulative
  /// length of the preceding files for contiguous downloads, and the stored
  /// `trackStartOffsets` value for partial ones (so gaps are preserved).
  final double absoluteStart;

  /// File's last-modified time, used as a stand-in for when it was downloaded.
  /// Null for SAF (content URI) files, whose timestamp isn't readable.
  final DateTime? downloadedAt;

  bool get isSaf => isContentUri(path);
}

/// Trim the bulky parts of the persisted `libraryItem` while keeping the bits
/// offline features need. Drops `media.episodes` (a podcast's full episode list
/// is hundreds of KB) and `media.audioFiles` (the server file list, unused for
/// local playback), but KEEPS `media.metadata` (so offline series auto-advance
/// still knows the book's series + sequence), `duration`, and `chapters` (so the
/// now-playing UI is correct).
String? _stripLibraryItem(String? sessionJson) {
  if (sessionJson == null) return null;
  try {
    final session = jsonDecode(sessionJson) as Map<String, dynamic>;
    final libItem = session['libraryItem'] as Map<String, dynamic>?;
    if (libItem == null) return sessionJson;
    final media = libItem['media'] as Map<String, dynamic>?;
    if (media != null) {
      final own = ownEpisodeRecord(media, session['episodeId'] as String?);
      media.remove('episodes');
      media.remove('audioFiles');
      if (own != null) media['episodes'] = [own];
    }
    return jsonEncode(session);
  } catch (_) {}
  return sessionJson;
}

/// Compact a persisted session down to the fields offline playback actually
/// reads, so the `.absorb` marker stays tiny: per track only index/duration/
/// title/mimeType and the original filename survive; server-only URL fields and
/// the bulky track objects are dropped.
String? _compactMarkerSession(String? sessionJson) {
  if (sessionJson == null) return null;
  try {
    final session = jsonDecode(sessionJson) as Map<String, dynamic>;
    final tracks =
        (session['audioTracks'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    if (tracks.isEmpty) return sessionJson;
    session['audioTracks'] = [
      for (final t in tracks)
        () {
          final trimmed = <String, dynamic>{
            'index': t['index'],
            'duration': t['duration'],
            'title': t['title'],
          };
          if (t['mimeType'] != null) trimmed['mimeType'] = t['mimeType'];
          final trackMeta = t['metadata'];
          if (trackMeta is Map && trackMeta['filename'] != null) {
            trimmed['metadata'] = {'filename': trackMeta['filename']};
          }
          return trimmed;
        }(),
    ];
    return jsonEncode(session);
  } catch (_) {
    return sessionJson;
  }
}

/// Encode a marker payload so it stays small and ASCII-safe on disk:
/// gzip + base64 with a `gz1:` prefix (old plain-JSON markers remain parseable).
String _encodeMarker(String json) =>
    'gz1:${base64Encode(gzip.encode(utf8.encode(json)))}';

/// Decode a marker written by [_encodeMarker], falling back to plain JSON for
/// legacy markers. Returns null when a gzipped marker fails to decode.
String? _decodeMarker(String content) {
  if (content.startsWith('gz1:')) {
    try {
      return utf8.decode(gzip.decode(base64Decode(content.substring(4))));
    } catch (_) {
      return null;
    }
  }
  return content;
}

/// The small part of a podcast episode's record worth keeping with its
/// download: enough to order the show's downloads by publish date offline,
/// where the server's episode list is out of reach.
Map<String, dynamic>? ownEpisodeRecord(Map<String, dynamic> media, String? episodeId) {
  if (episodeId == null) return null;
  for (final e in media['episodes'] as List<dynamic>? ?? const []) {
    if (e is! Map<String, dynamic> || e['id'] != episodeId) continue;
    return {
      for (final k in const ['id', 'title', 'publishedAt', 'pubDate', 'duration', 'season', 'episode', 'index'])
        if (e[k] != null) k: e[k],
    };
  }
  return null;
}

/// Sanitize a string for use as a filesystem directory/file name.
String _sanitizePath(String name) {
  // Replace filesystem-illegal characters with underscore
  var s = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  // Collapse multiple underscores/spaces
  s = s.replaceAll(RegExp(r'[_\s]+'), ' ').trim();
  // Fallback for empty result
  if (s.isEmpty) s = 'Unknown';
  // Limit length to avoid filesystem issues
  if (s.length > 100) s = s.substring(0, 100).trim();
  // Windows drops dots and spaces from the end of a name, and the folder
  // made would then not be the one the files are looked for in.
  if (AppPlatform.isWindows) {
    s = s.replaceAll(RegExp(r'[. ]+$'), '');
    if (s.isEmpty) s = 'Unknown';
  }
  return s;
}

/// Sub-folder every audiobook download nests into (sibling of [ebooksSubdir]),
/// so the download root stays tidy: `root/audiobooks/<Author>/<Title>` for
/// books and `root/ebooks/<file>` for exported ebook copies.
const String audiobooksSubdir = 'audiobooks';

/// Sub-folder where "export ebook" copies land under the same download root.
const String ebooksSubdir = 'ebooks';

/// Hidden folder every Absorb marker lives in, one per storage area, so the
/// metadata is gathered in a single obvious place: `<root>/audiobooks/.absorb/`
/// mirrors the real book tree and `<root>/ebooks/.absorb/` mirrors the copies.
const String absorbMetaDir = '.absorb';

/// Pref flag that the one-time relocation of pre-`audiobooks/` downloads ran.
const String _downloadLayoutV2Key = 'download_layout_v2';

/// Build the nested destination for an audiobook download / migration:
/// `audiobooks/<Author>/<Title>` (or `audiobooks/<Title>` without an author),
/// matching how download roots / SAF trees organize books.
String _nestedAudioDir(String? author, String title) {
  final inner = (author != null && author.isNotEmpty)
      ? '${_sanitizePath(author)}/${_sanitizePath(title)}'
      : _sanitizePath(title);
  return '$audiobooksSubdir/$inner';
}

/// Check whether [dirUri] (a SAF document URI for a nested folder) lies inside
/// the tree granted by [treeUri]. Both share the same authority and the
/// decoded document id either equals the tree id or starts with it plus a
/// separator (the id encodes `/` as `%2F`, so compare after decoding).
bool _sameSafTree(String treeUri, String dirUri) {
  if (dirUri.isEmpty) return false;
  Uri? tree;
  Uri? dir;
  try {
    tree = Uri.parse(treeUri);
    dir = Uri.parse(dirUri);
  } catch (_) {
    return false;
  }
  if (tree.authority != dir.authority) return false;
  String? treeId;
  String? docId;
  final tSegs = tree.pathSegments;
  final dSegs = dir.pathSegments;
  for (var i = 0; i < tSegs.length - 1; i++) {
    if (tSegs[i] == 'tree') {
      treeId = Uri.decodeComponent(tSegs[i + 1]);
      break;
    }
  }
  for (var i = 0; i < dSegs.length - 1; i++) {
    if (dSegs[i] == 'document') {
      docId = Uri.decodeComponent(dSegs[i + 1]);
      break;
    }
  }
  if (treeId == null || docId == null) return false;
  return docId == treeId || docId.startsWith('$treeId/');
}

class DownloadService extends ChangeNotifier {
  static final DownloadService _instance = DownloadService._();
  factory DownloadService() => _instance;
  DownloadService._()
    : _initializeOverride = null,
      _cancelTasksOverride = null,
      _deleteTaskRecordOverride = null;

  @visibleForTesting
  DownloadService.forTesting({
    required Future<void> Function() initialize,
    Future<void> Function(List<String>)? cancelTasks,
    Future<void> Function(String)? deleteTaskRecord,
  }) : _initializeOverride = initialize,
       _cancelTasksOverride = cancelTasks,
       _deleteTaskRecordOverride = deleteTaskRecord;

  final Future<void> Function()? _initializeOverride;
  final Future<void> Function(List<String>)? _cancelTasksOverride;
  final Future<void> Function(String)? _deleteTaskRecordOverride;
  Future<void>? _initFuture;
  Future<void>? _iosAudioMigrationFuture;
  bool _initialized = false;

  /// Set to true (before init) by short-lived background isolates like the
  /// episode-notification job. Downloads then run as plain background tasks
  /// instead of in the foreground service: Android 15+ kills a dataSync
  /// foreground service started while the app is in the background almost
  /// immediately ("FGS (dataSync) timed out"), leaving the task stuck at 0%.
  static bool backgroundIsolateMode = false;

  final Map<String, DownloadInfo> _downloads = {};
  // Downloads are shared on the device across accounts. Which account each
  // one came from, so a book from another server is read here without its
  // position going to the server you are signed in to, where the same id can
  // be a different book.
  final Map<String, String> _origins = {};

  void _noteOrigin(String itemId) {
    final scope = UserAccountService().activeScopeKey;
    if (scope.isNotEmpty) _origins[itemId] = scope;
  }

  /// Whether [itemId] is a download made on a different account than the one
  /// signed in now. Downloads from before origins were kept give themselves
  /// away by their id: a BookOrbit book's is a number and an Audiobookshelf
  /// one's never is.
  bool isFromOtherAccount(String itemId) {
    final accounts = UserAccountService();
    final current = accounts.activeScopeKey;
    if (current.isEmpty) return false;
    final origin = _origins[itemId];
    if (origin == current) return false;
    final bookOrbitId = int.tryParse(itemId) != null;
    // Audiobookshelf ids are unique everywhere: a server either has this very
    // book or turns the id down. The address it was downloaded from says
    // nothing, since one server is often saved under several (GH #376).
    if (!bookOrbitId && !ServerBackend.active.isBookOrbit) return false;
    if (origin == null) return bookOrbitId != ServerBackend.active.isBookOrbit;
    final me = accounts.accounts.where((a) => a.scopeKey == current).firstOrNull;
    if (me == null) return true;
    // Another user on the same server has the same books under the same
    // ids, so their download is this account's to read and sync too.
    if (origin.startsWith('${_serverOf(me)}_')) return false;
    final from = accounts.accounts.where((a) => a.scopeKey == origin).firstOrNull ??
        _movedAccount(origin, accounts.accounts, bookOrbit: bookOrbitId);
    return from == null || _serverOf(from) != _serverOf(me);
  }

  /// Whether the account signed in now made this download. One with no record
  /// of who made it only counts while there is a single account.
  bool isOwnDownload(String itemId) {
    final accounts = UserAccountService();
    final origin = _origins[itemId];
    if (origin == null) return accounts.accounts.length <= 1 && !isFromOtherAccount(itemId);
    return origin == accounts.activeScopeKey;
  }

  static String _serverOf(SavedAccount a) =>
      a.scopeKey.substring(0, a.scopeKey.length - a.username.length - 1);

  /// The saved account an origin no account has any more stands for: its
  /// address was changed before origins followed it, so it is the one
  /// account with that user on the same kind of server.
  static SavedAccount? _movedAccount(String origin, List<SavedAccount> accounts, {required bool bookOrbit}) {
    final candidates = accounts
        .where((a) => origin.endsWith('_${a.username}') && a.backend.isBookOrbit == bookOrbit)
        .toList();
    return candidates.length == 1 ? candidates.single : null;
  }

  @visibleForTesting
  void debugSetOrigin(String itemId, String scope) => _origins[itemId] = scope;

  static const _otherAccountSpotsKey = 'other_account_reading';

  /// Where reading stopped in another account's download, kept on the device.
  Future<({String location, double progress})?> otherAccountReadingSpot(String itemId) async {
    final origin = _origins[itemId];
    if (origin == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = jsonDecode(prefs.getString(_otherAccountSpotsKey) ?? '{}') as Map<String, dynamic>;
      final spot = map['$origin|$itemId'];
      if (spot is! Map) return null;
      final loc = spot['loc'];
      if (loc is! String || loc.isEmpty) return null;
      return (location: loc, progress: (spot['prog'] as num?)?.toDouble() ?? 0);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveOtherAccountReadingSpot(String itemId, String location, double progress) async {
    final origin = _origins[itemId];
    if (origin == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = jsonDecode(prefs.getString(_otherAccountSpotsKey) ?? '{}') as Map<String, dynamic>;
      map['$origin|$itemId'] = {'loc': location, 'prog': progress};
      await prefs.setString(_otherAccountSpotsKey, jsonEncode(map));
    } catch (e) {
      debugPrint('[Download] saving the reading spot for $itemId failed: $e');
    }
  }

  // Cached saved/total chapter counts per downloaded item, keyed by the source
  // session string so a re-download (new session) recomputes. Avoids JSON
  // parsing + file I/O on every library grid build.
  final Map<String, ({String? src, String paths, int saved, int total})>
  _chapterCountCache = {};

  // Cached downloaded-chapter index sets per item, keyed the same way (source
  // session string). The overlap scan is O(chapters × tracks) over a full
  // session JSON decode — far too heavy to re-run on every hot card/menu build
  // while a multi-hundred-chapter book is loaded, so memoize it.
  final Map<String, ({String? src, String paths, Set<int> indices})>
  _chapterIndicesCache = {};

  // Items whose stored cover was already checked (and upgraded if it was an
  // old 400px thumbnail) this session - see enrichMetadata.
  final Set<String> _coverUpgradeChecked = {};
  final Set<String> _activeDownloadIds = {};
  final Set<String> _cancelledIds = {};

  /// SAF tree URI (content://) for the Android custom download folder, or null
  /// to use internal storage. This is the only custom-location mechanism now;
  /// the old raw-path approach (MANAGE_EXTERNAL_STORAGE) is gone.
  String? _customDownloadUri;

  /// Downloaded items still pointing at raw external paths from before the SAF
  /// switch. Unreadable without the dropped storage permission, so they're kept
  /// listed for the user to re-download rather than silently deleted.
  final Set<String> _legacyExternalIds = {};

  /// All `background_downloader` tasks share this group for update routing.
  /// Notifications are configured per task at enqueue time (one notification
  /// per book); the group-level config is only a fallback.
  static const String _dlGroup = 'absorb_downloads';

  /// In-flight books keyed by itemId. Holds everything needed to aggregate
  /// per-track progress and finalize the book, including after an app relaunch.
  final Map<String, _PendingBook> _pending = {};

  /// Play sessions kept open for downloads that use their temporary links.
  final Map<String, ({ApiService api, String sessionId})> _linkSessions = {};

  /// The API each narrated EPUB download started with, so one the server
  /// turns away for a lapsed sign-in can go on with a fresh one. Empty after
  /// a restart, when such a download fails the way it always did.
  final Map<String, ApiService> _narrationApis = {};

  StreamSubscription<TaskUpdate>? _updatesSub;
  bool _downloaderConfigured = false;

  /// Periodically reconverges in-flight books with the package task DB so a
  /// missed terminal update can't leave a slot leaked and wedge the queue.
  Timer? _reconcileTimer;

  /// Queue of pending download requests.
  final List<_QueuedDownload> _queue = [];

  // Items the user deleted by hand. Every auto-download planner (rolling
  // series and show, queue window, playlist and collection, new subscribed
  // episodes) funnels through [downloadItem] with automatic: true and skips
  // these, so a half-finished book that was deleted stops coming back on the
  // next launch. Global like the downloads themselves, not per account.
  final Set<String> _autoDownloadBlocked = {};

  /// True when the user deleted this download, so an automatic download of it
  /// would be skipped. Callers that count or announce downloads need to know
  /// before they call, or they announce work that never happens.
  bool isAutoDownloadBlocked(String itemId) =>
      _autoDownloadBlocked.contains(itemId);

  /// False while downloads are held to Wi-Fi and this is not Wi-Fi, when an
  /// automatic download asked for now is turned away without a word.
  Future<bool> autoDownloadsCanStart() async {
    if (!await PlayerSettings.getWifiOnlyDownloads()) return true;
    return (await Connectivity().checkConnectivity()).contains(ConnectivityResult.wifi);
  }

  /// The queue's next-up books are wanted whatever happened to an earlier
  /// download of them, so the planner lifts the block before it downloads.
  Future<void> liftAutoDownloadBlock(String itemId) async {
    if (!_autoDownloadBlocked.remove(itemId)) return;
    debugPrint('[Download] $itemId is next in the queue - auto-download may fetch it again');
    await _saveAutoDownloadBlocks();
  }
  static const _autoDownloadBlockedKey = 'auto_download_blocked';

  /// The current Android SAF folder URI (content://), or null if using default.
  String? get customDownloadUri => _customDownloadUri;

  /// Items left pointing at unreadable raw external paths from before SAF.
  List<DownloadInfo> get legacyExternalDownloads => _legacyExternalIds
      .map((id) => _downloads[id])
      .whereType<DownloadInfo>()
      .toList();

  /// Get the effective default (non-custom) download base directory.
  ///
  /// Android custom folders still go through SAF ([_customDownloadUri]) in the
  /// task builder. This getter only resolves the built-in location:
  ///   - iOS: the app group container (so the widget extension and native
  ///     player core can read it), falling back to Documents/ if the lookup
  ///     fails.
  ///   - Android: the app-specific external files dir
  ///     (/storage/emulated/0/Android/data/<pkg>/files/downloads), which needs
  ///     no permission and is visible to the user via file managers. Falls back
  ///     to internal storage if the external dir is unavailable (rare: e.g.
  ///     adopted storage unmounted).
  Future<String> get downloadBasePath async {
    if (AppPlatform.isIOS) {
      final groupPath = await _iosAppGroupAudioBase();
      if (groupPath != null) return groupPath;
    } else if (Platform.isAndroid) {
      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) return '${extDir.path}/downloads';
      } catch (_) {
        // Fall through to internal storage below.
      }
    }
    if (AppPlatform.isWindows) return _windowsFolder ?? await defaultDownloadFolder;
    final appDir = await getApplicationDocumentsDirectory();
    return '${appDir.path}/downloads';
  }

  /// Cached internal cover base so synchronous callers (now-playing card etc.)
  /// can probe a download's cover.jpg during a build without awaiting the app
  /// documents dir round-trip.
  String? _cachedInternalBasePath;

  /// The internal cover base if it has been resolved at least once, else null.
  String? get internalBasePathCached => _cachedInternalBasePath;

  /// Resolve and cache the internal cover base early so later synchronous
  /// probes hit immediately.
  Future<void> warmInternalBasePath() async {
    _cachedInternalBasePath ??= await _internalBasePath;
  }

  /// Synchronous probe for a local cover: the persisted path first, then the
  /// internal cover dir (the file the homescreen widget and lockscreen render).
  /// Mirrors [getLocalCoverPath] without awaiting, and only accepts a file that
  /// actually exists and carries bytes.
  ///
  /// Deliberately not gated on a download record existing: the cover cache
  /// outlives the audio it was cached for (deleting a download keeps it), so a
  /// missing record must not take the artwork out of circulation.
  String? syncLocalCoverProbe(String itemId) {
    final persisted = _downloads[itemId]?.localCoverPath;
    if (persisted != null && persisted.isNotEmpty) {
      final f = File(persisted);
      if (f.existsSync() && f.lengthSync() > 0) return persisted;
    }
    final base = _cachedInternalBasePath;
    if (base != null) {
      final internal = File('$base/$itemId/cover.jpg');
      if (internal.existsSync() && internal.lengthSync() > 0) {
        return internal.path;
      }
    }
    return null;
  }

  /// Always returns the internal app directory for cover caching.
  /// Covers are stored here even when audio uses a custom external path,
  /// because external storage may have permission restrictions.
  Future<String> get _internalBasePath async {
    // On Windows the documents directory is the user's own Documents folder.
    if (AppPlatform.isWindows) {
      return '${_slashed((await getApplicationSupportDirectory()).path)}/downloads';
    }
    final appDir = await getApplicationDocumentsDirectory();
    _cachedInternalBasePath ??= '${appDir.path}/downloads';
    return _cachedInternalBasePath!;
  }

  /// Where a download's files are plain files under one folder that is given
  /// as a full path: the iPhone's shared container, and a folder on Windows
  /// the user can open and choose.
  static bool get _fullPathDownloads =>
      AppPlatform.isAndroid || AppPlatform.isIOS || AppPlatform.isWindows;

  static const _windowsFolderKey = 'windows_download_folder';
  String? _windowsFolder;

  /// Paths are kept with forward slashes, which Windows takes as well, so
  /// the rest of this file can split and join them one way.
  static String _slashed(String path) => path.replaceAll(r'\', '/');

  /// The folder picked on Windows, or null while the default is in use.
  String? get customDownloadFolder => _windowsFolder;

  /// Music is the one personal folder Windows does not sync to OneDrive by
  /// default; books in Documents would go up to the cloud.
  Future<String> get defaultDownloadFolder async {
    final home = Platform.environment['USERPROFILE'];
    // A dev build beside the released app keeps its downloads apart.
    const folder = bool.fromEnvironment('DEV_BUILD') ? 'Absorb Dev' : 'Absorb';
    if (home != null && home.isNotEmpty) return '${_slashed(home)}/Music/$folder';
    return '${_slashed((await getApplicationDocumentsDirectory()).path)}/$folder';
  }

  /// Sets the Windows download folder for downloads from now on; the ones
  /// already made stay where they are and keep playing. Null is the default.
  Future<void> setCustomDownloadFolder(String? folder) async {
    final cleaned = folder == null ? null : _slashed(folder).replaceAll(RegExp(r'/+$'), '');
    _windowsFolder = (cleaned == null || cleaned.isEmpty) ? null : cleaned;
    final prefs = await SharedPreferences.getInstance();
    if (_windowsFolder != null) {
      await prefs.setString(_windowsFolderKey, _windowsFolder!);
    } else {
      await prefs.remove(_windowsFolderKey);
    }
    notifyListeners();
  }

  /// Shows the download folder in File Explorer.
  Future<void> openDownloadFolder() async {
    final folder = await downloadBasePath;
    try {
      final dir = Directory(folder);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      await Process.start('explorer.exe', [folder.replaceAll('/', r'\')]);
    } catch (e) {
      debugPrint('[Download] open folder failed: $e');
    }
  }

  /// Whether [folder] can be written to, tried with a small file.
  static Future<bool> canWriteTo(String folder) async {
    try {
      final dir = Directory(folder);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final probe = File('${dir.path}/.absorb_write_test');
      await probe.writeAsString('');
      await probe.delete();
      return true;
    } catch (e) {
      debugPrint('[Download] cannot write to $folder: $e');
      return false;
    }
  }

  /// Set the Android SAF custom download folder. Pass null to revert to default.
  Future<void> setCustomDownloadUri(Uri? uri) async {
    _customDownloadUri = uri?.toString();
    final prefs = await SharedPreferences.getInstance();
    if (_customDownloadUri != null && _customDownloadUri!.isNotEmpty) {
      await prefs.setString('custom_download_uri', _customDownloadUri!);
    } else {
      await prefs.remove('custom_download_uri');
    }
    notifyListeners();
  }

  /// Whether the one-time "pick a public download folder" first-run prompt
  /// should show: Android only, never set a custom folder, and not dismissed
  /// before. The prompt guides new users out of the app-private storage where
  /// clearing app data deletes their downloads.
  static const _locationPromptSeenKey = 'download_location_prompt_seen';

  Future<bool> shouldShowFirstRunLocationPrompt() async {
    if (!Platform.isAndroid) return false;
    if (_customDownloadUri != null && _customDownloadUri!.isNotEmpty) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_locationPromptSeenKey) != true;
  }

  /// Persist that the first-run location prompt was shown/dismissed.
  Future<void> markFirstRunLocationPromptSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_locationPromptSeenKey, true);
  }

  /// Move every completed download to a new location.
  ///
  /// [treeUri] non-null: files move into that SAF folder under
  /// "Author/Title" (matching where new downloads land). [treeUri] null: files
  /// move back to the internal default storage. Sources may be internal file
  /// paths or existing content:// URIs, so internal→SAF, SAF→SAF and SAF→
  /// internal migrations all work. Returns how many downloads were moved.
  Future<int> migrateAllDownloads({String? treeUri}) async {
    if (!Platform.isAndroid) return 0;
    var migrated = 0;
    final items = _downloads.values
        .where((d) => d.status == DownloadStatus.downloaded)
        .toList();
    for (final info in items) {
      if (info.localPaths.isEmpty) continue;
      if (await _migrateOneDownload(info, treeUri)) migrated++;
    }
    if (migrated > 0) notifyListeners();
    return migrated;
  }

  /// Scan a SAF download folder for previously downloaded books and register
  /// those the app recognizes (via the `.absorb` marker written at download /
  /// migrate time) back into the downloads registry, so they show as downloaded
  /// and stay playable offline. Folders with audio files but no marker are only
  /// counted, never registered. A one-off, dependency-free walk: the native side
  /// reads only the small marker files, never the audio bytes, and it only runs
  /// when the user picks a folder. Returns how many books were recognized and
  /// how many audio-bearing folders had no marker.
  Future<({int recognized, int unknown})> scanAndRegisterExistingDownloads(
    String treeUri, {
    ApiService? api,
  }) async {
    if (!Platform.isAndroid) return (recognized: 0, unknown: 0);
    final sw = Stopwatch()..start();
    Map? res;
    try {
      res = await _storageChannel.invokeMethod<Map>('scanSafDirectory', {
        'treeUri': treeUri,
      });
    } catch (e) {
      debugPrint('[Download] scanSafDirectory failed: $e');
      return (recognized: 0, unknown: 0);
    }
    final scanMs = sw.elapsedMilliseconds;
    final known = (res?['known'] as List<dynamic>?) ?? const <dynamic>[];
    var recognized = 0;
    final alreadySeen = <String>{};
    for (final entry in known.cast<Map>()) {
      final dirUri = entry['dirUri'] as String?;
      final marker = entry['marker'] as String?;
      final fileUris =
          (entry['fileUris'] as List<dynamic>?)?.cast<String>() ?? const [];
      if (dirUri == null ||
          marker == null ||
          marker.isEmpty ||
          fileUris.isEmpty) {
        continue;
      }
      try {
        final decoded = _decodeMarker(marker);
        if (decoded == null) continue;
        final m = jsonDecode(decoded) as Map<String, dynamic>;
        final itemId = m['itemId'] as String?;
        if (itemId == null || itemId.isEmpty) continue;
        // Prefer the marker's title/author/session; use the current registry
        // entry when this book is already known (fresh download metadata).
        final existing = _downloads[itemId];
        final session = (m['session'] as String?) ?? existing?.sessionData;
        final title = (m['title'] as String?) ?? existing?.title;
        final author = (m['author'] as String?) ?? existing?.author;
        if (alreadySeen.contains(itemId)) continue;
        alreadySeen.add(itemId);
        _downloads[itemId] = DownloadInfo(
          itemId: itemId,
          status: DownloadStatus.downloaded,
          localPaths: fileUris,
          sessionData: session,
          title: title,
          author: author,
          coverUrl: m['coverUrl'] as String? ?? existing?.coverUrl,
          localCoverPath: existing?.localCoverPath,
          localDirPath: dirUri,
          libraryId: m['libraryId'] as String? ?? existing?.libraryId,
        );
        recognized++;
      } catch (e) {
        debugPrint('[Download] scan entry failed: $e');
      }
    }
    // Restore ebook exports: metadata written at export time (`ebooks/` sibling
    // of the audiobooks) lets a scan after reinstall bring back the "exported"
    // state and the delete entry, even though the audio scan ignores ebooks.
    final ebookSw = Stopwatch()..start();
    final ebookCount = await _restoreEbookExports(res?['ebooks']);
    final ebookMs = ebookSw.elapsedMilliseconds;
    final unknown = (res?['unknownCount'] as num?)?.toInt() ?? 0;
    // Notify once after both audio and ebook records are registered. A scan
    // that only restores ebooks previously sent no notification at all, and
    // even for audio the screen's cached ebook/size state stayed stale until
    // the next full load (i.e. an app restart).
    var saveMs = 0;
    if (recognized > 0 || ebookCount > 0) {
      final saveSw = Stopwatch()..start();
      await _save();
      saveMs = saveSw.elapsedMilliseconds;
      _externalRegistryVersion++;
      notifyListeners();
    }
    _lastScanAt = DateTime.now();
    debugPrint(
      '[DownloadTrace] scanAndRegister scan=${scanMs}ms '
      'ebooks=${ebookMs}ms save=${saveMs}ms recognized=$recognized '
      'ebookCount=$ebookCount unknown=$unknown total=${sw.elapsedMilliseconds}ms',
    );
    // Cover bytes only ever lived in app-private storage (a data wipe deletes
    // them) and the marker holds a server URL, not the image, so re-fetch the
    // artwork for the restored records in the background.
    if (api != null) unawaited(_refreshMissingCovers(api));
    return (recognized: recognized + ebookCount, unknown: unknown);
  }

  /// Rebuild `saved_ebooks` + `saved_ebook_refs` from scanned `ebooks/` entries
  /// (each item: `fileUri`, `metaUri`, `meta` JSON containing the itemId).
  /// Returns how many copies were (re)registered.
  Future<int> _restoreEbookExports(dynamic rawEbooks) async {
    final entries = (rawEbooks as List<dynamic>?) ?? const <dynamic>[];
    final rows =
        <({String itemId, String fileUri, String? metaUri, String? version})>[];
    for (final entry in entries.cast<Map>()) {
      final meta = entry['meta'] as String?;
      final fileUri = entry['fileUri'] as String?;
      final metaUri = entry['metaUri'] as String?;
      if (meta == null || meta.isEmpty || fileUri == null || fileUri.isEmpty) {
        continue;
      }
      try {
        final m = jsonDecode(meta) as Map<String, dynamic>;
        final itemId = m['itemId'] as String?;
        if (itemId == null || itemId.isEmpty) continue;
        rows.add((
          itemId: itemId,
          fileUri: fileUri,
          metaUri: metaUri,
          version: m['ino'] as String?,
        ));
      } catch (e) {
        debugPrint('[Download] ebook scan entry failed: $e');
      }
    }
    if (rows.isEmpty) return 0;
    await _recordSavedEbooksBatch(rows);
    return rows.length;
  }

  /// One read-modify-write for every exported ebook found by a folder scan;
  /// calling recordSavedEbook per file rewrote the prefs map N times.
  Future<void> _recordSavedEbooksBatch(
    List<({String itemId, String fileUri, String? metaUri, String? version})>
        rows,
  ) async {
    final saved = await ScopedPrefs.getStringList('saved_ebooks');
    var changed = false;
    for (final r in rows) {
      if (!saved.contains(r.itemId)) {
        saved.add(r.itemId);
        changed = true;
      }
    }
    if (changed) await ScopedPrefs.setStringList('saved_ebooks', saved);
    await _writeEbookRefs((refs) {
      for (final r in rows) {
        final versions = _toVersionMap(refs[r.itemId]);
        versions[r.version ?? ''] = {
          'uri': r.fileUri,
          if (r.metaUri != null && r.metaUri!.isNotEmpty) 'meta': r.metaUri,
        };
        refs[r.itemId] = versions;
      }
    });
  }

  /// Re-fetch covers for restored downloads whose local cover is gone (e.g.
  /// after clearing app data and re-adding the download folder). Cover bytes
  /// only ever lived in app-private storage, and the marker stores a server URL
  /// rather than the image, so the artwork can only come back from the server.
  /// Runs fire-and-forget after a short idle delay; covers are fetched in
  /// bounded batches with one `_save()` + `notifyListeners()` per batch instead
  /// of one full SharedPreferences write and rebuild per book. Covers missing
  /// from a marker-identified download are skipped.
  Future<void> _refreshMissingCovers(ApiService api) async {
    final generation = ++_coverRefreshGeneration;
    final sw = Stopwatch()..start();
    // Give the route/scan IO a head start: a fresh download-location setup
    // already has SAF stat calls and item GETs in flight, and this backfill
    // used to compete with them for bandwidth and the main isolate.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (generation != _coverRefreshGeneration) return;
    final ids = _downloads.entries
        .where((e) => e.value.status == DownloadStatus.downloaded)
        .map((e) => e.key)
        .toList();
    const batchSize = 4;
    var landedCount = 0;
    var dirty = false;
    for (var start = 0; start < ids.length; start += batchSize) {
      if (generation != _coverRefreshGeneration) {
        // A newer scan owns _downloads now; leave persistence to it so a stale
        // backfill cannot write old-directory cover paths into the new registry.
        return;
      }
      final batch = ids.skip(start).take(batchSize).toList();
      final results = await Future.wait(
        batch.map((itemId) async {
          if (syncLocalCoverProbe(itemId) != null) return null;
          final info = _downloads[itemId];
          if (info == null) return null;
          // Podcast episodes are keyed `<itemId>-<episodeId>`; the cover
          // endpoint wants the base 36-char item id (same rule as
          // LibraryProvider).
          final apiItemId =
              itemId.length > 36 ? itemId.substring(0, 36) : itemId;
          // Reuse the `ts` cache-buster from the stored URL when present so
          // ABS sends `Cache-Control: private, max-age=86400` for the cover.
          final ts = Uri.tryParse(info.coverUrl ?? '')?.queryParameters['ts'];
          final updatedAt = ts != null ? int.tryParse(ts) : null;
          try {
            final path = await _cacheCover(
              api,
              itemId,
              api.getCoverUrl(apiItemId, width: 800, updatedAt: updatedAt),
            );
            if (path == null) return null;
            return MapEntry(itemId, info.copyWith(localCoverPath: path));
          } catch (e) {
            debugPrint('[Download] cover refresh failed for $itemId: $e');
            return null;
          }
        }),
      );
      final landed = results.whereType<MapEntry<String, DownloadInfo>>();
      if (landed.isEmpty) continue;
      for (final entry in landed) {
        _downloads[entry.key] = entry.value;
        landedCount++;
      }
      dirty = true;
      // Paint each batch as it lands, but pay the full-registry _save() once.
      notifyListeners();
    }
    if (dirty && generation == _coverRefreshGeneration) await _save();
    debugPrint(
      '[DownloadTrace] coverBackfill covers=$landedCount/${ids.length} '
      'total=${sw.elapsedMilliseconds}ms',
    );
  }

  Future<bool> _migrateOneDownload(DownloadInfo info, String? treeUri) async {
    final sources = info.localPaths;

    // Skip items that already live at the destination: internal downloads when
    // reverting to default, and SAF downloads already inside the target tree
    // (moving a folder onto itself would delete the files).
    if (treeUri == null) {
      if (sources.every((s) => !isContentUri(s))) return true;
    } else if (sources.every(isContentUri) &&
        _sameSafTree(treeUri, info.localDirPath ?? '')) {
      return true;
    }

    // Nested target folder, using the same layout the downloader produces.
    final title = info.title ?? info.itemId;
    final nestedName = _nestedAudioDir(info.author, title);

    // Filename fallbacks. Internal paths keep their basename; the native side
    // prefers the real display name from content URIs, so these only matter if
    // that lookup fails.
    final filenames = <String>[];
    for (var i = 0; i < sources.length; i++) {
      if (!isContentUri(sources[i])) {
        filenames.add(sources[i].split(RegExp(r'[\\/]')).last);
      } else {
        filenames.add(_migrationFallbackName(info, i));
      }
    }

    final String? targetDir;
    if (treeUri == null) {
      final base = await downloadBasePath;
      targetDir = '$base/$nestedName';
    } else {
      targetDir = null;
    }

    try {
      // Carry a marker into a SAF destination so a later scan still recognizes
      // the moved book; internal destinations don't need one. The marker
      // includes the persisted session so a scan can restore the book offline.
      final marker = treeUri != null
          ? _encodeMarker(
              jsonEncode({
                'itemId': info.itemId,
                'title': info.title ?? info.itemId,
                'author': info.author,
                'libraryId': info.libraryId,
                'coverUrl': info.coverUrl,
                'session': _compactMarkerSession(info.sessionData),
              }),
            )
          : null;
      final res = await _storageChannel.invokeMethod<Map>('migrateBook', {
        'sources': sources,
        'filenames': filenames,
        'subfolder': nestedName,
        'treeUri': treeUri,
        'targetDir': targetDir,
        if (marker != null) 'marker': marker,
        if (marker != null)
          'markerSubfolder': nestedName.replaceFirst(
            '$audiobooksSubdir/',
            '$audiobooksSubdir/$absorbMetaDir/',
          ),
      });
      final newPaths = treeUri != null
          ? (res?['fileUris'] as List?)?.map((e) => e as String).toList()
          : (res?['filePaths'] as List?)?.map((e) => e as String).toList();
      final newDir = treeUri != null
          ? (res?['dirUri'] as String?)
          : (res?['dirPath'] as String?);
      if (newPaths == null ||
          newPaths.length != sources.length ||
          newDir == null) {
        debugPrint(
          '[Download] migrate "$title": result missing files, keeping source',
        );
        return false;
      }

      _downloads[info.itemId] = DownloadInfo(
        itemId: info.itemId,
        status: DownloadStatus.downloaded,
        localPaths: newPaths,
        sessionData: info.sessionData,
        title: info.title,
        author: info.author,
        coverUrl: info.coverUrl,
        localCoverPath: info.localCoverPath,
        localDirPath: newDir,
        libraryId: info.libraryId,
      );
      await _save();
      debugPrint('[Download] migrated (${sources.length} files)');
      return true;
    } catch (e) {
      debugPrint('[Download] migrate failed: $e');
      return false;
    }
  }

  /// Background maintenance after startup: run before [validateDownloads] so
  /// a relocation can never be mistaken for a missing-file cleanup.
  Future<void> _postInitMaintenance() async {
    await relayoutExistingBooks();
    await validateDownloads();
  }

  /// One-time housekeeping after the `audiobooks/` layout landed: relocate
  /// books still sitting in the flat layout (download root/<Author>/<Title>,
  /// for both SAF trees and internal storage) into
  /// `root/audiobooks/<Author>/<Title>`. Runs in the background once per
  /// install; a book that is playing right now is left where it is (still fully
  /// usable) because moving its files live would break playback.
  Future<void> relayoutExistingBooks() async {
    if (_downloads.isEmpty) {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_downloadLayoutV2Key, true);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_downloadLayoutV2Key) ?? false) return;
    final playingId = AudioPlayerService().currentItemId;
    var moved = 0;
    final items = _downloads.values
        .where((d) => d.status == DownloadStatus.downloaded)
        .toList();
    for (final info in items) {
      final dir = info.localDirPath;
      if (dir == null || dir.isEmpty) continue;
      if (dir.contains('/$audiobooksSubdir/')) continue;
      if (info.itemId == playingId) continue;
      try {
        final ok = isContentUri(dir)
            ? await _relayoutSafBook(info)
            : await _relayoutInternalBook(info);
        if (ok) moved++;
      } catch (e) {
        debugPrint('[Download] relayout failed: $e');
      }
    }
    await prefs.setBool(_downloadLayoutV2Key, true);

    // One-time: move markers still sitting inside book folders (produced by the
    // old layout) into the hidden `audiobooks/.absorb/...` mirror so every
    // marker shares the same place as the ebook metadata.
    final safUri = _customDownloadUri;
    if (safUri != null && safUri.isNotEmpty) {
      try {
        await _storageChannel.invokeMethod<num>('migrateMarkers', {
          'treeUri': safUri,
        });
      } catch (e) {
        debugPrint('[Download] legacy marker migration failed: $e');
      }
    }

    if (moved > 0) {
      await _save();
      notifyListeners();
    }
  }

  /// Move an internal-storage book from `<base>/<Author>/<Title>` (the flat
  /// layout) into `<base>/audiobooks/<Author>/<Title>` and update its registry
  /// entry. Returns false when the source isn't under the standard root.
  Future<bool> _relayoutInternalBook(DownloadInfo info) async {
    final base = await downloadBasePath;
    final src = info.localDirPath!;
    if (!src.startsWith(base)) return false;
    final dstPath =
        '$base/${_nestedAudioDir(info.author, info.title ?? info.itemId)}';
    if (src == dstPath) return true;
    final srcDir = Directory(src);
    if (!srcDir.existsSync()) return false;
    final dstDir = Directory(dstPath);
    if (dstDir.existsSync()) dstDir.deleteSync(recursive: true);
    await dstDir.parent.create(recursive: true);
    srcDir.rename(dstPath);
    final newPaths = <String>[];
    for (final p in info.localPaths) {
      newPaths.add(
        p.startsWith(base) ? '$dstPath/${p.split(RegExp(r'[\\/]')).last}' : p,
      );
    }
    _downloads[info.itemId] = DownloadInfo(
      itemId: info.itemId,
      status: DownloadStatus.downloaded,
      localPaths: newPaths,
      sessionData: info.sessionData,
      title: info.title,
      author: info.author,
      coverUrl: info.coverUrl,
      localCoverPath: info.localCoverPath,
      localDirPath: dstPath,
      libraryId: info.libraryId,
    );
    return true;
  }

  /// Move a SAF-stored book from `<tree>/<Author>/<Title>` into
  /// `<tree>/audiobooks/<Author>/<Title>` via the native migrate helper (copy
  /// to the nested folder, then delete the old files), carrying the marker so
  /// a later folder scan still recognizes it.
  Future<bool> _relayoutSafBook(DownloadInfo info) async {
    final uri = _customDownloadUri;
    if (uri == null || uri.isEmpty) return false;
    final sources = info.localPaths;
    if (sources.isEmpty) return false;
    final nested = _nestedAudioDir(info.author, info.title ?? info.itemId);
    final filenames = <String>[];
    for (var i = 0; i < sources.length; i++) {
      filenames.add(_migrationFallbackName(info, i));
    }
    final marker = _encodeMarker(
      jsonEncode({
        'itemId': info.itemId,
        'title': info.title ?? info.itemId,
        'author': info.author,
        'libraryId': info.libraryId,
        'coverUrl': info.coverUrl,
        'session': _compactMarkerSession(info.sessionData),
      }),
    );
    try {
      final res = await _storageChannel.invokeMethod<Map>('migrateBook', {
        'sources': sources,
        'filenames': filenames,
        'subfolder': nested,
        'treeUri': uri,
        'marker': marker,
        'markerSubfolder': nested.replaceFirst(
          '$audiobooksSubdir/',
          '$audiobooksSubdir/$absorbMetaDir/',
        ),
      });
      final newPaths = (res?['fileUris'] as List?)
          ?.map((e) => e as String)
          .toList();
      final newDir = res?['dirUri'] as String?;
      if (newPaths == null ||
          newPaths.length != sources.length ||
          newDir == null) {
        return false;
      }
      _downloads[info.itemId] = DownloadInfo(
        itemId: info.itemId,
        status: DownloadStatus.downloaded,
        localPaths: newPaths,
        sessionData: info.sessionData,
        title: info.title,
        author: info.author,
        coverUrl: info.coverUrl,
        localCoverPath: info.localCoverPath,
        localDirPath: newDir,
        libraryId: info.libraryId,
      );
      return true;
    } catch (e) {
      debugPrint('[Download] relayout SAF failed: $e');
      return false;
    }
  }

  /// Best-effort filename for a content:// source when the native display-name
  /// lookup fails. Uses the track's original filename when stored, else a
  /// generic per-track name.
  String _migrationFallbackName(DownloadInfo info, int i) {
    if (info.sessionData != null) {
      try {
        final s = jsonDecode(info.sessionData!) as Map<String, dynamic>;
        final tracks = (s['audioTracks'] as List<dynamic>?) ?? const [];
        if (i < tracks.length && tracks[i] is Map<String, dynamic>) {
          return _trackFileName(tracks[i] as Map<String, dynamic>, i);
        }
      } catch (_) {}
    }
    return 'track_${i.toString().padLeft(3, '0')}.mp3';
  }

  /// Get a human-readable label for the current download location.
  Future<String> get downloadLocationLabel async {
    if (AppPlatform.isWindows) return (await downloadBasePath).replaceAll('/', r'\');
    final uri = _customDownloadUri;
    if (uri != null && uri.isNotEmpty) return _friendlySafLabel(uri);
    return 'App Data (Default)';
  }

  /// Turn a SAF tree URI into a friendly folder name. Tree URIs encode the
  /// location in their last path segment, e.g.
  /// `.../tree/primary%3ADownload%2FAudiobooks` -> `Download/Audiobooks`.
  String _friendlySafLabel(String uriString) {
    try {
      final uri = Uri.parse(uriString);
      var docId =
          uri.pathSegments.isNotEmpty ? uri.pathSegments.last : uriString;
      docId = undoPercentEscapes(docId);
      final colon = docId.indexOf(':');
      final rel = colon >= 0 ? docId.substring(colon + 1) : docId;
      return rel.isEmpty ? docId : rel;
    } catch (_) {
      return uriString;
    }
  }

  /// Calculate total size of all downloaded audio files. Companion ebooks are
  /// left out: they live in the ebook cache, which 设置→清除缓存 already reports
  /// and clears separately — counting them here would overstate the download
  /// (audio-only) footprint the Manage Downloads screen shows.
  Future<int> get totalDownloadSize async {
    int total = 0;
    for (final info in _downloads.values) {
      if (info.status == DownloadStatus.downloaded) {
        for (final path in info.localPaths) {
          if (isContentUri(path))
            continue; // SAF audio not counted in the tally
          try {
            final file = File(path);
            if (file.existsSync()) {
              total += file.lengthSync();
            }
          } catch (_) {}
        }
      }
    }
    return total;
  }

  /// Calculate total file size for a single download item.
  int getItemFileSize(String itemId) {
    final info = _downloads[itemId];
    if (info == null || info.status != DownloadStatus.downloaded) return 0;
    int total = 0;
    for (final path in info.localPaths) {
      if (isContentUri(path)) continue; // SAF audio not counted in the tally
      try {
        final file = File(path);
        if (file.existsSync()) {
          total += file.lengthSync();
        }
      } catch (_) {}
    }
    return total;
  }

  /// Total bytes of downloaded audio on the device, SAF (content://) files
  /// included. [totalDownloadSize] skips content:// paths because Dart can't
  /// stat them, which made the settings "storage used" row disagree with the
  /// manage-downloads screen; this reuses the sizes from the last existence
  /// probe and falls back to a size-only probe for any URI it missed.
  Future<int> get totalDownloadSizeOnDevice async {
    int total = 0;
    final missing = <String>[];
    for (final info in _downloads.values) {
      if (info.status != DownloadStatus.downloaded) continue;
      for (final path in info.localPaths) {
        if (isContentUri(path)) {
          final known = _lastProbedSafSizes[path];
          if (known != null) {
            total += known;
          } else {
            missing.add(path);
          }
          continue;
        }
        try {
          final file = File(path);
          if (file.existsSync()) total += file.lengthSync();
        } catch (_) {}
      }
    }
    if (missing.isNotEmpty) {
      final extra = await getSafFileSizes(missing);
      for (final size in extra.values) {
        total += size;
      }
    }
    return total;
  }

  /// Byte sizes of SAF (content://) files, which Dart can't stat. Mirrors the
  /// chunked probe in [_validateDownloadsNow] so a huge registry stays within a
  /// comfortable channel-batch size. Unknown/failed files report 0.
  Future<Map<String, int>> getSafFileSizes(List<String> uris) async {
    final out = <String, int>{};
    const chunkSize = 400;
    for (var start = 0; start < uris.length; start += chunkSize) {
      final end = (start + chunkSize).clamp(0, uris.length);
      final chunk = uris.sublist(start, end);
      try {
        final res = await _storageChannel
            .invokeMethod<Map>('getSafFileSizes', {'uris': chunk})
            .timeout(const Duration(seconds: 8));
        if (res != null) {
          for (final e in res.entries) {
            out[e.key as String] = (e.value as num).toInt();
          }
        }
      } catch (e) {
        debugPrint('[Download] SAF size probe incomplete: $e');
      }
    }
    return out;
  }

  // Sizes observed by the most recent [validateDownloads] SAF existence probe;
  // empty when no probe ran (e.g. nothing to validate). Lets the downloads UI
  // tally SAF space without a second native walk of the same content:// URIs.
  Map<String, int> _lastProbedSafSizes = const {};
  Map<String, int> get probedSafSizes => _lastProbedSafSizes;

  /// Bumped when a folder scan/migration registers downloads from outside the
  /// normal enqueue/finalize flow. Regular progress ticks also call
  /// [notifyListeners], so the Manage Downloads screen uses this version to
  /// tell "new records appeared" from "a byte counter moved" and re-run its
  /// full metadata/size/ebook refresh only when needed.
  int _externalRegistryVersion = 0;
  int get externalRegistryVersion => _externalRegistryVersion;
  // Bumped whenever a new folder scan starts a cover backfill so a stale
  // backfill from the previous directory cannot keep writing into _downloads.
  int _coverRefreshGeneration = 0;
  DateTime? _lastScanAt;

  /// When the user last picked/scanned a download folder. The downloads
  /// screen uses this to skip an immediate full file-validation walk: the
  /// scan just read the same tree.
  DateTime? get lastScanAt => _lastScanAt;

  static const _storageChannel = MethodChannel('com.absorb.storage');
  static const _widgetChannel = MethodChannel('com.absorb.widget');

  /// Cached iOS app group container path. Populated lazily by
  /// [_iosAppGroupAudioBase] and cleared if the lookup fails so we retry
  /// (the app group entitlement may roll in mid-session).
  String? _iosAppGroupContainerPath;

  /// Stops iCloud from backing up an audio file. Audiobooks are large and
  /// re-downloadable from the user's ABS server, so eating their iCloud
  /// quota would only cause problems (system backup breaks once quota is
  /// hit). iOS-only no-op elsewhere.
  Future<void> _excludeFromBackup(String path) async {
    if (!AppPlatform.isIOS) return;
    try {
      await _widgetChannel.invokeMethod<bool>('excludeFromBackup', {
        'path': path,
      });
    } catch (e) {
      debugPrint('[Download] excludeFromBackup failed for $path: $e');
    }
  }

  /// Returns the iOS app group's audio directory (`<group>/audio/downloads`),
  /// or null on Android / when the app group entitlement isn't available.
  /// Audio downloads live here so the native player core can read them
  /// from the widget extension (the widget can't reach Documents/).
  Future<String?> _iosAppGroupAudioBase() async {
    if (!AppPlatform.isIOS) return null;
    var groupPath = _iosAppGroupContainerPath;
    if (groupPath == null) {
      try {
        groupPath = await _widgetChannel.invokeMethod<String>(
          'getGroupContainerPath',
        );
      } catch (e) {
        debugPrint('[Download] getGroupContainerPath failed: $e');
        return null;
      }
      if (groupPath == null || groupPath.isEmpty) return null;
      _iosAppGroupContainerPath = groupPath;
    }
    final dir = Directory('$groupPath/audio/downloads');
    if (!dir.existsSync()) {
      try {
        dir.createSync(recursive: true);
      } catch (e) {
        debugPrint('[Download] create app group audio dir failed: $e');
        return null;
      }
    }
    return dir.path;
  }

  /// Get device storage info: {totalBytes, availableBytes}. Returns null on failure.
  static Future<Map<String, int>?> getDeviceStorage() async {
    if (AppPlatform.lacksPhonePlugins) return null;
    try {
      final result = await _storageChannel.invokeMethod('getDeviceStorage');
      if (result is Map) {
        return {
          'totalBytes': (result['totalBytes'] as num).toInt(),
          'availableBytes': (result['availableBytes'] as num).toInt(),
        };
      }
    } catch (e) {
      debugPrint('[Download] getDeviceStorage error: $e');
    }
    return null;
  }

  /// System storage stats for this app, matching Android's Settings → Apps →
  /// Storage figures: {cacheBytes, dataBytes, codeCacheBytes}. codeCacheBytes
  /// is the ART/JIT code_cache directory the OS folds into its cacheBytes but
  /// Dart can't measure directly; the settings panel uses it to reconcile the
  /// gap between the categorized tiles and the system total. Returns null on
  /// failure or platforms without a native handler.
  static Future<Map<String, int>?> getStorageStats() async {
    try {
      final result = await _storageChannel.invokeMethod('getStorageStats');
      if (result is Map) {
        return {
          'cacheBytes': (result['cacheBytes'] as num).toInt(),
          'dataBytes': (result['dataBytes'] as num).toInt(),
          'codeCacheBytes': (result['codeCacheBytes'] as num?)?.toInt() ?? 0,
        };
      }
    } catch (e) {
      debugPrint('[Download] getStorageStats error: $e');
    }
    return null;
  }

  DownloadInfo getInfo(String itemId) =>
      _downloads[itemId] ?? DownloadInfo(itemId: itemId);

  // Books whose ebook was opened in the reader. The cached copy stays listed
  // and kept when there is no audio download to carry it. Never a download
  // record: the player must not think the audio is on the phone.
  final Map<String, DownloadInfo> _keptEbooks = {};

  /// Ebooks the user deleted from this device on purpose (the file manager's
  /// delete). Kept so the startup catch-up does not fetch those copies back.
  final Set<String> _ebookRemovedIds = {};

  List<DownloadInfo> get keptEbooks => _keptEbooks.values.toList();

  DownloadInfo? keptEbook(String itemId) => _keptEbooks[itemId];

  Future<void> keepEbook({
    required ApiService api,
    required String itemId,
    Map<String, dynamic>? item,
  }) async {
    if (_keptEbooks.containsKey(itemId)) return;
    // As with registerEbookDownload, prefer the caller's expanded item so we
    // don't fire the multi-MB request a second time just to keep the record.
    Map<String, dynamic>? full =
        (item != null && item.containsKey('media')) ? item : null;
    if (full == null) {
      try {
        full = await api.getLibraryItem(itemId);
      } catch (_) {}
    }
    final stored = full ?? item;
    if (stored == null) return;
    final media = stored['media'] as Map<String, dynamic>?;
    final metadata = media?['metadata'] as Map<String, dynamic>?;
    String? coverPath;
    try {
      final resp = await http
          .get(Uri.parse(_hiResCoverUrl(api.getCoverUrl(itemId, width: 800))),
              headers: api.mediaHeaders)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        final f = await ebookCoverCacheFile(itemId);
        await f.writeAsBytes(resp.bodyBytes);
        coverPath = f.path;
      }
    } catch (_) {}
    _noteOrigin(itemId);
    _keptEbooks[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloaded,
      sessionData: jsonEncode({
        'libraryItem': stored,
        'mediaMetadata': metadata,
        'duration': 0,
        'chapters': const <dynamic>[],
      }),
      title: metadata?['title'] as String?,
      author: metadata?['authorName'] as String?,
      localCoverPath: coverPath,
      libraryId: stored['libraryId'] as String?,
    );
    // The copy is on the phone again, so the catch-up may keep it fresh.
    _ebookRemovedIds.remove(itemId);
    await _save();
    notifyListeners();
      debugPrint('[Download] ebook kept for offline: $itemId');
  }

  /// What a downloaded book has on the phone, for choosing what to remove:
  /// whether its audio is here and how big it is (null when that can't be
  /// told, as in a custom folder), the ebook copy's size, or null when there
  /// is no copy, and whether the audio was taken out of that ebook (a
  /// narrated EPUB, one file on the server and one book to remove).
  Future<({bool audio, int? audioBytes, int? ebookBytes, bool fromEbook})> onPhone(String itemId) async {
    final info = _downloads[itemId];
    final audio = info != null && info.localPaths.isNotEmpty;
    var fromEbook = false;
    if (audio) {
      try {
        final media = ((jsonDecode(info.sessionData ?? '') as Map)['libraryItem'] as Map?)?['media'] as Map?;
        final audioFiles = (media?['audioFiles'] as List?) ?? const [];
        fromEbook = audioFiles.isEmpty && (media?['narration'] != null || NarratedBooks.contains(itemId));
      } catch (_) {}
    }
    int? audioBytes;
    if (audio) {
      var total = 0;
      var known = true;
      for (final path in info.localPaths) {
        if (isContentUri(path)) {
          known = false;
          continue;
        }
        try {
          final f = File(path);
          if (f.existsSync()) total += f.lengthSync();
        } catch (_) {}
      }
      // Files in a custom folder can't be measured here; the server's sizes
      // for the book's audio stand in.
      audioBytes = known ? total : _serverAudioBytes(info.sessionData);
    }
    int? ebookBytes;
    try {
      final entry = await cachedEbookFileFor(itemId);
      if (entry != null) {
        final f = await ebookCacheFileFor(itemId, entry);
        if (f.existsSync()) ebookBytes = f.lengthSync();
      }
    } catch (_) {}
    return (audio: audio, audioBytes: audioBytes, ebookBytes: ebookBytes, fromEbook: fromEbook);
  }

  static int? _serverAudioBytes(String? sessionData) {
    try {
      final session = jsonDecode(sessionData ?? '') as Map<String, dynamic>;
      final media = (session['libraryItem'] as Map?)?['media'] as Map?;
      final files = (media?['audioFiles'] as List?) ?? (session['audioTracks'] as List?) ?? const [];
      var total = 0;
      for (final f in files.whereType<Map>()) {
        total += ((f['metadata'] as Map?)?['size'] as num?)?.toInt() ?? 0;
      }
      return total > 0 ? total : null;
    } catch (_) {
      return null;
    }
  }

  /// Takes a downloaded book's audio off the phone and keeps its ebook copy,
  /// listed on its own the way one the reader kept is.
  Future<void> deleteAudioKeepEbook(String itemId) async {
    final info = _downloads[itemId];
    if (info != null && !_keptEbooks.containsKey(itemId)) {
      Map<String, dynamic>? stored;
      try {
        stored = (jsonDecode(info.sessionData ?? '') as Map<String, dynamic>)['libraryItem'] as Map<String, dynamic>?;
      } catch (_) {}
      String? cover;
      try {
        final from = info.localCoverPath == null ? null : File(info.localCoverPath!);
        if (from != null && from.existsSync()) {
          final to = await ebookCoverCacheFile(itemId);
          await from.copy(to.path);
          cover = to.path;
        }
      } catch (_) {}
      _keptEbooks[itemId] = DownloadInfo(
        itemId: itemId,
        status: DownloadStatus.downloaded,
        sessionData: stored == null
            ? null
            : jsonEncode({
                'libraryItem': stored,
                'mediaMetadata': (stored['media'] as Map?)?['metadata'],
                'duration': 0,
                'chapters': const <dynamic>[],
              }),
        title: info.title,
        author: info.author,
        coverUrl: info.coverUrl,
        localCoverPath: cover,
        libraryId: info.libraryId,
      );
    }
    await deleteDownload(itemId, byUser: true);
  }

  Future<void> deleteKeptEbook(String itemId) async {
    if (_keptEbooks.remove(itemId) == null) return;
    if (!_downloads.containsKey(itemId)) _origins.remove(itemId);
    // A downloaded audiobook still reads from the same cached file.
    if (_downloads.containsKey(itemId)) {
      await deleteCachedEbookCover(itemId);
    } else {
      await deleteCachedEbook(itemId);
    }
    await _save();
    notifyListeners();
  }

  /// Drops the ebook copy kept for [itemId] at the user's request, leaving any
  /// downloaded audio alone: the kept record goes, the cached files go, and a
  /// download record stops advertising the ebook so offline reading stops
  /// offering it. The id is remembered so the startup catch-up does not fetch
  /// the copy straight back.
  Future<void> deleteEbookCopy(String itemId) async {
    _keptEbooks.remove(itemId);
    final info = _downloads[itemId];
    if (info != null) {
      if (info.localPaths.isEmpty) {
        // An ebook-only record is the copy: nothing is left to keep.
        _downloads.remove(itemId);
      } else if (info.sessionData != null) {
        final stripped = _sessionWithoutEbook(info.sessionData!);
        if (stripped != null) {
          _downloads[itemId] = DownloadInfo(
            itemId: info.itemId,
            status: info.status,
            progress: info.progress,
            localPaths: info.localPaths,
            sessionData: stripped,
            title: info.title,
            author: info.author,
            coverUrl: info.coverUrl,
            localCoverPath: info.localCoverPath,
            localDirPath: info.localDirPath,
            libraryId: info.libraryId,
          );
        }
      }
    }
    _ebookRemovedIds.add(itemId);
    // deleteCachedEbook sweeps the book's files and the kept cover for the id.
    await deleteCachedEbook(itemId);
    if (!_downloads.containsKey(itemId)) _origins.remove(itemId);
    await _save();
    notifyListeners();
  }

  /// [sessionJson] with the ebook taken out of the stored library item, so a
  /// book whose copy the user deleted stops offering it offline. Null when
  /// there was no ebook in it.
  String? _sessionWithoutEbook(String sessionJson) {
    try {
      final session = jsonDecode(sessionJson) as Map<String, dynamic>;
      final item = session['libraryItem'] as Map<String, dynamic>?;
      if (item == null) return null;
      var touched = false;
      final media = item['media'] as Map<String, dynamic>?;
      if (media != null && media.remove('ebookFile') != null) touched = true;
      final files = item['libraryFiles'];
      if (files is List) {
        final kept = files.where((f) => !_isEbookLibraryFile(f)).toList();
        if (kept.length != files.length) {
          item['libraryFiles'] = kept;
          touched = true;
        }
      }
      if (!touched) return null;
      session['libraryItem'] = item;
      return jsonEncode(session);
    } catch (_) {
      return null;
    }
  }

  /// True when a `libraryFiles` entry is the book's ebook rather than one of its
  /// audio files.
  bool _isEbookLibraryFile(Object? file) {
    if (file is! Map) return false;
    final ext = ebookExtFromFile(Map<String, dynamic>.from(file));
    return allEbookFormats.contains(ext.replaceFirst('.', '').toLowerCase());
  }

  /// Drops every kept-ebook record without touching any files, for when the
  /// cached ebooks are removed wholesale (Settings > clear cache wipes the
  /// whole ebook_cache directory, covers included). Without this the records
  /// outlive the files they point at: the offline shelves keep offering books
  /// whose ebook is no longer on the phone, and the record cannot be removed
  /// one by one because the reader's keep is the only writer of it.
  Future<void> forgetKeptEbooks() async {
    if (_keptEbooks.isEmpty) return;
    _keptEbooks.clear();
    await _save();
    notifyListeners();
  }

  /// A narrated EPUB on Audiobookshelf counts as downloaded only once its
  /// audio is: its ebook alone (kept by the reader in earlier builds) would
  /// otherwise block the narration's download and play from nothing.
  bool isDownloaded(String itemId) {
    final d = _downloads[itemId];
    if (d?.status != DownloadStatus.downloaded) return false;
    return d!.localPaths.isNotEmpty || !NarratedBooks.contains(itemId);
  }

  /// Registers an ebook-only book as a completed download so it shows in the
  /// offline library and its detail sheet loads offline. There's no audio, so
  /// localPaths is empty - the book opens in the reader, never the player. The
  /// ebook bytes live in the reader's persistent cache (fetchEbookToCache).
  /// Fetches a full copy of the item so the offline sheet has the cover,
  /// description, and ebookFile - not just the title.
  /// With [onlyIfNoAudio], a book that has audio is left alone: opening the
  /// companion ebook of an audiobook must not mark the audiobook downloaded.
  /// Returns whether a record was written.
  Future<bool> registerEbookDownload({
    required ApiService api,
    required String itemId,
    Map<String, dynamic>? item,
    String? libraryId,
    bool onlyIfNoAudio = false,
    Map<String, dynamic>? ebookFile,
  }) async {
    // A narrated EPUB's download is its audio; the reader keeps the ebook
    // apart (keepEbook) so the two don't get mixed up.
    if (onlyIfNoAudio && NarratedBooks.contains(itemId)) return false;
    // Never demote a real download: this call writes a record with
    // localPaths: [] over whatever is stored for the id, which would orphan the
    // downloaded audio files on disk.
    final existing = _downloads[itemId];
    if (existing != null && existing.localPaths.isNotEmpty) return false;
    // Reuse the caller's already-loaded item when it carries `media` (the
    // expanded form): the reader makes the same multi-MB request, so re-fetching
    // it just to write the offline record is pure duplicate traffic.
    Map<String, dynamic>? fullItem =
        (item != null && item.containsKey('media')) ? item : null;
    if (fullItem == null) {
      try {
        fullItem = await api.getLibraryItem(itemId);
      } catch (_) {}
    }
    // Remember the exact ebook version the user picked (a plain EPUB vs the
    // image-packed one). Overriding the stored media's primary with the
    // chosen file means offline open later resolves the SAME file from the
    // reader cache instead of silently falling back to the server's default.
    final baseStored = fullItem ?? item ?? <String, dynamic>{'id': itemId};
    final stored = <String, dynamic>{
      ...baseStored,
      if (ebookFile != null)
        'media': <String, dynamic>{
          ...(baseStored['media'] as Map<String, dynamic>? ?? const <String, dynamic>{}),
          'ebookFile': ebookFile,
        },
    };
    final media = stored['media'] as Map<String, dynamic>?;
    if (onlyIfNoAudio) {
      final tracks = media?['numTracks'];
      final audioFiles = media?['audioFiles'];
      final duration = media?['duration'];
      final hasAudio = (tracks is num && tracks > 0) ||
          (audioFiles is List && audioFiles.isNotEmpty) ||
          (duration is num && duration > 0);
      if (fullItem == null || hasAudio) return false;
    }
    final metadata = media?['metadata'] as Map<String, dynamic>?;
    final title = metadata?['title'] as String?;
    final author = metadata?['authorName'] as String?;

    final localCoverPath = await _cacheCover(
      api,
      itemId,
      api.getCoverUrl(itemId, width: 800),
    );
    _noteOrigin(itemId);
    final sessionJson = jsonEncode({
      'libraryItem': stored,
      'mediaMetadata': metadata,
      'duration': 0,
      'chapters': const <dynamic>[],
    });
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloaded,
      localPaths: const [],
      sessionData: sessionJson,
      title: title,
      author: author,
      localCoverPath: localCoverPath,
      libraryId: libraryId ?? stored['libraryId'] as String?,
    );
    _ebookRemovedIds.remove(itemId);
    await _save();
    notifyListeners();
        debugPrint('[Download] ebook-only book kept for offline: $itemId');
    return true;
  }

  /// A narrated EPUB's audio, taken out of the book file, kept as the book's
  /// download so it plays like any downloaded audiobook. Replaces an
  /// ebook-only record for the same book.
  Future<void> registerNarration({
    ApiService? api,
    String? localCoverPath,
    required String itemId,
    required Map<String, dynamic> item,
    required String dirPath,
    required List<String> paths,
    required double duration,
    required List<Map<String, dynamic>> chapters,
    required List<Map<String, dynamic>> audioTracks,
  }) async {
    final media = Map<String, dynamic>.from(item['media'] as Map? ?? const {});
    final metadata = media['metadata'] as Map<String, dynamic>?;
    media['duration'] = duration;
    media['chapters'] = chapters;
    media['tracks'] = audioTracks;
    media['narration'] = {...?(media['narration'] as Map?), 'duration': duration, 'local': true};
    final stored = {...item, 'media': media};
    final cover = localCoverPath ??
        (api == null ? null : await _cacheCover(api, itemId, api.getCoverUrl(itemId, width: 800)));
    var finalPaths = paths;
    var finalDir = dirPath;
    // A custom download folder gets the narration too, moved in under
    // "Author/Title" the way a finished download is. If the move fails the
    // book stays usable from its internal copy.
    final tree = AppPlatform.isAndroid ? _customDownloadUri : null;
    if (tree != null && tree.isNotEmpty) {
      final author = metadata?['authorName'] as String?;
      final title = metadata?['title'] as String? ?? itemId;
      var nested = (author != null && author.isNotEmpty)
          ? '${_sanitizePath(author)}/${_sanitizePath(title)}'
          : _sanitizePath(title);
      if (_folderTakenByOther(nested, itemId)) {
        nested = '$nested (${itemId.substring(itemId.length - 8)})';
      }
      final moved = await _moveBookToSaf(tree, nested, [for (final p in paths) p.split('/').last], paths);
      if (moved != null) {
        finalPaths = moved.fileUris;
        finalDir = moved.dirUri;
        await _cleanupBookDir(dirPath, itemId);
        debugPrint('[Download] narration for $itemId moved into the custom folder under "$nested"');
      } else {
        debugPrint('[Download] narration for $itemId kept in app storage: the move into the custom folder failed');
      }
    } else {
      for (final p in paths) {
        await _excludeFromBackup(p);
      }
    }
    _noteOrigin(itemId);
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloaded,
      localPaths: finalPaths,
      sessionData: jsonEncode({
        'libraryItem': stored,
        'mediaMetadata': metadata,
        'displayTitle': metadata?['title'],
        'displayAuthor': metadata?['authorName'],
        'duration': duration,
        'chapters': chapters,
        'audioTracks': audioTracks,
      }),
      title: metadata?['title'] as String?,
      author: metadata?['authorName'] as String?,
      localCoverPath: cover,
      localDirPath: finalDir,
      libraryId: item['libraryId'] as String?,
    );
    await _save();
    notifyListeners();
    debugPrint('[Download] narration kept as audio for $itemId: ${paths.length} files, ${duration.toStringAsFixed(0)}s');
  }

  /// A kept narration's chapters and track lengths, read again.
  Future<void> updateNarrationTimeline(
    String itemId, {
    required double duration,
    required List<Map<String, dynamic>> chapters,
    required List<Map<String, dynamic>> audioTracks,
  }) async {
    final info = _downloads[itemId];
    final raw = info?.sessionData;
    if (info == null || raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      data['duration'] = duration;
      data['chapters'] = chapters;
      data['audioTracks'] = audioTracks;
      final item = data['libraryItem'];
      if (item is Map<String, dynamic> && item['media'] is Map<String, dynamic>) {
        final media = item['media'] as Map<String, dynamic>;
        media['duration'] = duration;
        media['chapters'] = chapters;
        media['tracks'] = audioTracks;
        media['narration'] = {...?(media['narration'] as Map?), 'duration': duration, 'local': true};
      }
      _downloads[itemId] = DownloadInfo(
        itemId: itemId,
        status: info.status,
        progress: info.progress,
        localPaths: info.localPaths,
        sessionData: jsonEncode(data),
        title: info.title,
        author: info.author,
        coverUrl: info.coverUrl,
        localCoverPath: info.localCoverPath,
        localDirPath: info.localDirPath,
        libraryId: info.libraryId,
      );
      await _save();
      notifyListeners();
      debugPrint('[Download] narration timeline for $itemId: ${chapters.length} chapters, ${duration.toStringAsFixed(0)}s');
    } catch (e) {
      debugPrint('[Download] narration timeline for $itemId not updated: $e');
    }
  }

  bool isDownloading(String itemId) =>
      _downloads[itemId]?.status == DownloadStatus.downloading;

  bool isPaused(String itemId) =>
      _downloads[itemId]?.status == DownloadStatus.paused;

  /// Whether [itemId] has a download actively running, paused, being prepared,
  /// or waiting in the queue. Repair tools that would rewrite or remove the
  /// server item refuse to touch it until the local download finishes or is
  /// cancelled, so a half-written offline copy never outlives the change.
  bool isDownloadInProgress(String itemId) {
    if (_pending.containsKey(itemId)) return true;
    if (_queue.any((q) => q.itemId == itemId)) return true;
    final info = _downloads[itemId];
    if (info == null) return false;
    return info.status == DownloadStatus.downloading ||
        info.status == DownloadStatus.paused;
  }

  double downloadProgress(String itemId) => _downloads[itemId]?.progress ?? 0;

  /// Get all downloaded items (for home screen display).
  List<DownloadInfo> get downloadedItems => _downloads.values
      .where((d) => d.status == DownloadStatus.downloaded)
      .toList();

  /// Ids of the completed downloads, without materializing the
  /// [DownloadInfo] list. Listeners fire ~4x/s while anything is in flight, so
  /// callers that only need to detect a change in the completed set should use
  /// this instead of allocating [downloadedItems] on every notification.
  Set<String> get downloadedItemIds => {
    for (final d in _downloads.values)
      if (d.status == DownloadStatus.downloaded) d.itemId,
  };

  /// Get actively downloading items (in progress right now).
  List<DownloadInfo> get activeDownloads => _downloads.values
      .where(
        (d) =>
            d.status == DownloadStatus.downloading &&
            _activeDownloadIds.contains(d.itemId),
      )
      .toList();

  /// Get queued items (waiting for a download slot).
  List<DownloadInfo> get queuedDownloads => _queue
      .map((q) => _downloads[q.itemId])
      .whereType<DownloadInfo>()
      .toList();

  Future<void> init() {
    if (AppPlatform.lacksDownloads) {
      _initialized = true;
      return Future.value();
    }
    if (_initialized) return Future.value();
    final inFlight = _initFuture;
    if (inFlight != null) return inFlight;

    final completer = Completer<void>();
    _initFuture = completer.future;
    final initialize = _initializeOverride ?? _initialize;
    Future.sync(initialize).then<void>(
      (_) {
        _initialized = true;
        completer.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        _initFuture = null;
        completer.completeError(error, stackTrace);
      },
    );
    return completer.future;
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _customDownloadUri = prefs.getString('custom_download_uri');
    _cachedInternalBasePath ??= await _internalBasePath;
    if (AppPlatform.isWindows) _windowsFolder = prefs.getString(_windowsFolderKey);
    // Legacy raw-path custom folders can't be converted to a SAF content URI
    // without a fresh user pick, and we no longer hold the storage permission
    // to write them. Drop the old setting so new downloads use SAF or internal.
    if (prefs.getString('custom_download_path') != null) {
      await prefs.remove('custom_download_path');
    }
    try {
      final origins = jsonDecode(prefs.getString('download_origins') ?? '{}') as Map<String, dynamic>;
      for (final e in origins.entries) {
        if (e.value is String) _origins[e.key] = e.value as String;
      }
    } catch (e) {
      debugPrint('[Download] download origins init error: $e');
    }
    final keptJson = prefs.getString('kept_ebooks');
    if (keptJson != null) {
      try {
        final map = jsonDecode(keptJson) as Map<String, dynamic>;
        for (final entry in map.entries) {
          _keptEbooks[entry.key] =
              DownloadInfo.fromJson(entry.value as Map<String, dynamic>);
        }
      } catch (e) {
        debugPrint('[Download] kept ebooks init error: $e');
      }
    }
    final json = prefs.getString('downloads');
    _ebookRemovedIds.addAll(prefs.getStringList('removed_ebooks') ?? const []);
    if (json != null) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        for (final entry in map.entries) {
          final info = DownloadInfo.fromJson(
            entry.value as Map<String, dynamic>,
          );
          debugPrint(
            '[Download] Loaded: ${entry.key} '
            'title="${info.title}" author="${info.author}" '
            'cover=${info.coverUrl != null ? "yes" : "null"} '
            'sessionData=${info.sessionData != null ? "${info.sessionData!.length} chars" : "null"}',
          );
          if (info.status == DownloadStatus.downloaded) {
            _downloads[entry.key] = info;
          } else {
            debugPrint(
              '[Download] Skipping stale ${info.status} entry: ${entry.key}',
            );
          }
        }
      } catch (e) {
        debugPrint('[Download] Init error: $e');
      }
    }
    // On iOS, remap paths when the app container UUID changes after updates
    await _migrateIOSPaths();

    // On Android, flag downloads still pointing at raw external paths from
    // before the SAF switch so the UI can offer a re-download.
    await _detectLegacyExternal();

    // On iOS, move existing audio downloads from Documents/ into the app
    // group container so the widget / native player core can read them.
    // Runs in background so it doesn't block init() if the user has many
    // gigabytes of downloaded books to relocate.
    if (AppPlatform.isIOS) {
      _iosAudioMigrationFuture ??= _runIOSAudioMigration();
      unawaited(_iosAudioMigrationFuture!);
    }

    // Re-save to persist any metadata extracted from sessionData
    if (_downloads.isNotEmpty) await _save();

    // Wire up native background downloads: configure the grouped notification,
    // start tracking tasks (so they persist across launches), listen for
    // updates, then rehydrate any download that was in flight when we were last
    // killed and ask the OS to redeliver completions that landed while dead.
    await _configureDownloader();
    _updatesSub ??= FileDownloader().updates.listen(_onTaskUpdate);
    await FileDownloader().trackTasks();
    await _loadPending();
    await _loadAutoDownloadBlocks();
    await _rehydratePending();
    await FileDownloader().resumeFromBackground();
    _startReconciler();

    notifyListeners();

    // Background maintenance after startup: relocate pre-`audiobooks/`
    // downloads first (so validation never races a live file move), then
    // validate files and clean up orphans.
    unawaited(_postInitMaintenance());
  }

  void _startReconciler() {
    _reconcileTimer?.cancel();
    _reconcileTimer = Timer.periodic(
      const Duration(minutes: 2),
      (_) => unawaited(_reconcilePending()),
    );
  }

  /// Reconcile in-flight books against the package task DB. Two jobs:
  /// 1. If a book's terminal updates were missed (e.g. an OEM ROM killed our
  ///    callback), finalize / fail it from the DB so its slot frees.
  /// 2. If a book has made no progress and gone silent for a while, it's a dead
  ///    or zombie record (e.g. left over after an app update) holding a slot -
  ///    fail it so the queue can move on. Healthy or wifi-waiting downloads keep
  ///    emitting updates, so their lastUpdate stays fresh and they're left be.
  Future<void> _reconcilePending() async {
    if (_pending.isEmpty) return;
    List<TaskRecord> records;
    try {
      records = await FileDownloader().database.allRecords();
    } catch (_) {
      return;
    }
    final byItem = <String, Map<int, TaskStatus>>{};
    for (final r in records) {
      final meta = _decodeMeta(r.task.metaData);
      if (meta == null) continue;
      if (!_pending.containsKey(meta.$1)) continue;
      (byItem[meta.$1] ??= {})[meta.$2] = r.status;
    }
    for (final itemId in _pending.keys.toList()) {
      final p = _pending[itemId];
      if (p == null || p.finalizing) continue;
      final statuses = byItem[itemId];
      if (statuses != null && statuses.length >= p.trackCount) {
        statuses.forEach((i, s) => p.trackStatus[i] = s);
        bool allComplete = p.trackCount > 0;
        bool allTerminal = true;
        for (int i = 0; i < p.trackCount; i++) {
          final s = p.trackStatus[i];
          if (s != TaskStatus.complete) allComplete = false;
          if (s == null || !_terminal.contains(s)) allTerminal = false;
        }
        if (allComplete) {
          debugPrint(
            '[Download] Reconciler finalizing missed-complete $itemId',
          );
          p.finalizing = true;
          await _finalizeSuccess(itemId);
          continue;
        }
        if (allTerminal) {
          debugPrint('[Download] Reconciler failing stalled $itemId');
          // Don't pre-set p.finalizing: _failBook bails when it's already
          // true, which turned this whole cleanup into a no-op AND made the
          // zombie immortal (reconciler and cancel both skip finalizing
          // items, and the pending entry stays persisted across restarts).
          await _failBook(itemId, cause: 'Interrupted download');
          continue;
        }
      }
      // No updates for a while: a dead/zombie slot. Zero-progress books get a
      // short leash; ones with partial progress get a longer one - they can be
      // zombies too (rehydrated from DB records whose WorkManager jobs are
      // gone, so they hold a slot with e.g. 40% forever). A healthy transfer
      // emits updates constantly, so real downloads never sit silent this long
      // while the app is running.
      // A book waiting in the downloader's queue behind another one's files
      // hears nothing while the other book moves, and isn't stuck.
      var heardAt = p.lastUpdate;
      for (final other in _pending.values) {
        if (other.lastUpdate.isAfter(heardAt)) heardAt = other.lastUpdate;
      }
      final silence = DateTime.now().difference(heardAt);
      if ((p.overallProgress == 0 && silence > const Duration(minutes: 3)) ||
          silence > const Duration(minutes: 10)) {
        debugPrint(
          '[Download] Reconciler failing stale $itemId '
          '(progress=${p.overallProgress}, silent ${silence.inMinutes}m)',
        );
        await _failBook(itemId, cause: 'Interrupted download');
      }
    }
  }

  /// Configure the downloader transport plus a fallback notification config
  /// for the shared group. The real notifications are configured per task in
  /// [_executeDownload] (one per book); this fallback only catches a task that
  /// somehow missed its per-task config. The package runs a background
  /// URLSession on iOS and a foreground service on Android, so downloads
  /// continue when backgrounded, locked, or killed.
  Future<void> _configureDownloader() async {
    if (_downloaderConfigured) return;
    // Run downloads in the Android foreground service. Without this, smaller
    // books can run as background WorkManager jobs that some OEM ROMs throttle
    // or kill, leaving downloads stuck. Exception: background isolates must NOT
    // use the foreground service (see backgroundIsolateMode) - the app's next
    // real start reconfigures back to always.
    if (AppPlatform.isWindows) {
      try {
        await FileDownloader().configure(globalConfig: [(Config.holdingQueue, (6, 4, null))]);
      } catch (e) {
        debugPrint('[Download] download queue config failed: $e');
      }
    }
    if (AppPlatform.isAndroid) {
      try {
        await FileDownloader().configure(
          // A book in 93 files started all 93 at once, which swamped the
          // server and the connection until Absorb's own requests timed out
          // and it went offline. The queue is native, so it keeps feeding
          // files with the app in the background.
          globalConfig: [(Config.holdingQueue, (6, 4, null))],
          androidConfig: [
            (
              Config.runInForeground,
              backgroundIsolateMode ? Config.never : Config.always,
            ),
          ],
        );
        debugPrint('[Download] at most 4 files at a time per server, 6 in all');
      } catch (e) {
        debugPrint('[Download] androidConfig failed: $e');
      }
    }
    final l = _l();
    // NOTE: for group notifications, the count tokens ({numFinished}/{numTotal})
    // only substitute in the TITLE - in the body they print literally. {progress}
    // is valid anywhere. We keep it simple: "Downloading" + a progress bar/%.
    FileDownloader().configureNotificationForGroup(
      _dlGroup,
      running: TaskNotification(
        l?.downloadNotifDownloadingTitle ?? 'Downloading',
        '{progress}',
      ),
      complete: TaskNotification(
        l?.downloadNotifCompleteTitle ?? 'Downloads complete',
        '',
      ),
      error: TaskNotification(
        l?.downloadNotifFailedTitle ?? 'Download failed',
        '',
      ),
      progressBar: true,
    );
    _downloaderConfigured = true;
  }

  AppLocalizations? _l() {
    final ctx = rootNavigatorKey.currentContext;
    return ctx != null ? AppLocalizations.of(ctx) : null;
  }

  /// On iOS, the app container UUID changes on every update, which breaks
  /// stored absolute paths. Detect stale prefixes and remap to the current
  /// container path so downloads survive TestFlight / App Store updates.
  Future<void> _migrateIOSPaths() async {
    if (!AppPlatform.isIOS || _downloads.isEmpty) return;

    final appDir = await getApplicationDocumentsDirectory();
    final currentPrefix = appDir.path; // .../Documents
    // Audio lives in the App Group container - stable across updates in practice
    // (unlike Documents), but resolve it so we can remap audio paths too if the
    // container ever shifts. Belt and suspenders so downloads survive an update.
    final groupAudioBase = await _iosAppGroupAudioBase();

    bool changed = false;
    final entries = Map<String, DownloadInfo>.from(_downloads);

    for (final entry in entries.entries) {
      final info = entry.value;
      bool needsUpdate = false;

      // Remap localPaths (audio sits under the App Group; legacy audio under
      // Documents). Apply both: each is a no-op for paths it doesn't own.
      final newPaths = <String>[];
      for (final path in info.localPaths) {
        final remapped = _remapAppGroupPath(
          _remapIOSPath(path, currentPrefix),
          groupAudioBase,
        );
        newPaths.add(remapped);
        if (remapped != path) needsUpdate = true;
      }

      // Covers always live in Documents, so only that prefix can go stale.
      final newCoverPath = info.localCoverPath != null
          ? _remapIOSPath(info.localCoverPath!, currentPrefix)
          : null;
      if (newCoverPath != info.localCoverPath) needsUpdate = true;

      final newDirPath = info.localDirPath != null
          ? _remapAppGroupPath(
              _remapIOSPath(info.localDirPath!, currentPrefix),
              groupAudioBase,
            )
          : null;
      if (newDirPath != info.localDirPath) needsUpdate = true;

      if (needsUpdate) {
        _downloads[entry.key] = DownloadInfo(
          itemId: info.itemId,
          status: info.status,
          localPaths: newPaths,
          sessionData: info.sessionData,
          title: info.title,
          author: info.author,
          coverUrl: info.coverUrl,
          localCoverPath: newCoverPath,
          localDirPath: newDirPath,
          libraryId: info.libraryId,
        );
        changed = true;
      }
    }

    if (changed) {
      debugPrint('[Download] Migrated iOS paths to current container');
      await _save();
    }
  }

  /// Move existing audio files from Documents/ to the iOS app group container
  /// so the widget extension / native player core can read them. Files that
  /// fail to move stay in Documents/ where they continue to play through
  /// Flutter; we'll retry on the next launch. Atomic per-file via
  /// `File.rename()` (works because both directories are on APFS).
  Future<void> _migrateIOSAudioToAppGroup() async {
    if (!AppPlatform.isIOS || _downloads.isEmpty) return;

    final groupBase = await _iosAppGroupAudioBase();
    if (groupBase == null) {
      debugPrint(
        '[Download] App group not available, skipping audio migration',
      );
      return;
    }
    final appDir = await getApplicationDocumentsDirectory();
    final docsBase = '${appDir.path}/downloads';

    int moved = 0;
    int failed = 0;
    bool changed = false;
    final entries = Map<String, DownloadInfo>.from(_downloads);

    for (final entry in entries.entries) {
      final info = entry.value;
      if (info.status != DownloadStatus.downloaded) continue;

      final newPaths = <String>[];
      bool needsUpdate = false;
      for (final oldPath in info.localPaths) {
        // Already in app group? Keep as-is.
        if (oldPath.startsWith(groupBase)) {
          newPaths.add(oldPath);
          continue;
        }
        // Not under Documents/downloads/? Leave alone (custom path or odd).
        if (!oldPath.startsWith(docsBase)) {
          newPaths.add(oldPath);
          continue;
        }
        // Build the parallel path under the app group.
        final relative = oldPath.substring(docsBase.length);
        final newPath = '$groupBase$relative';
        try {
          final oldFile = File(oldPath);
          if (!oldFile.existsSync()) {
            // Old file gone; leave the path untouched and let the validator
            // mark it broken later.
            newPaths.add(oldPath);
            continue;
          }
          // Make sure parent dirs exist on the destination side.
          final parent = Directory(
            newPath.substring(0, newPath.lastIndexOf('/')),
          );
          if (!parent.existsSync()) parent.createSync(recursive: true);
          // If dest exists already (partial prior run), remove it first.
          final newFile = File(newPath);
          if (newFile.existsSync()) {
            try {
              newFile.deleteSync();
            } catch (_) {}
          }
          await oldFile.rename(newPath);
          await _excludeFromBackup(newPath);
          newPaths.add(newPath);
          needsUpdate = true;
          moved++;
        } catch (e) {
          debugPrint('[Download] Audio migration failed for $oldPath: $e');
          newPaths.add(oldPath);
          failed++;
        }
      }

      if (needsUpdate) {
        _downloads[entry.key] = DownloadInfo(
          itemId: info.itemId,
          status: info.status,
          progress: info.progress,
          localPaths: newPaths,
          sessionData: info.sessionData,
          title: info.title,
          author: info.author,
          coverUrl: info.coverUrl,
          localCoverPath: info.localCoverPath,
          localDirPath: info.localDirPath,
          libraryId: info.libraryId,
        );
        changed = true;
      }
    }

    if (changed) {
      debugPrint(
        '[Download] App group audio migration: moved=$moved failed=$failed',
      );
      await _save();
      notifyListeners();
    }
  }

  Future<void> _runIOSAudioMigration() async {
    try {
      await _migrateIOSAudioToAppGroup();
    } catch (e) {
      debugPrint('[Download] App group audio migration failed: $e');
    }
  }

  /// Replace a stale iOS container prefix with the current one.
  /// Paths contain `.../Documents/...` and we split on `/Documents/` then
  /// rejoin with the current prefix.
  String _remapIOSPath(String path, String currentPrefix) {
    if (path.startsWith(currentPrefix)) return path;
    final marker = '/Documents/';
    final idx = path.indexOf(marker);
    if (idx < 0) return path;
    return '$currentPrefix/${path.substring(idx + marker.length)}';
  }

  /// Replace a stale App Group container prefix with the current one. Audio is
  /// stored at `<group>/audio/downloads/...`; if the container path ever shifts
  /// across an update, rejoin the stable `/audio/downloads` tail onto the freshly
  /// resolved base so previously-downloaded books keep playing. No-op when the
  /// path is already current (the usual case) or for non-audio paths.
  String _remapAppGroupPath(String path, String? groupAudioBase) {
    if (groupAudioBase == null || path.startsWith(groupAudioBase)) return path;
    const marker = '/audio/downloads';
    final idx = path.indexOf(marker);
    if (idx < 0) return path;
    return '$groupAudioBase${path.substring(idx + marker.length)}';
  }

  /// Flag downloaded items whose files sit at a raw external path from before
  /// the SAF switch (not a content URI, not under internal storage). Without
  /// the dropped storage permission these can't be read, so they're kept listed
  /// for re-download instead of being silently dropped by the validator.
  Future<void> _detectLegacyExternal() async {
    if (!AppPlatform.isAndroid || _downloads.isEmpty) return;
    final appDir = await getApplicationDocumentsDirectory();
    final internalPrefix = appDir.path;
    for (final entry in _downloads.entries) {
      final info = entry.value;
      if (info.status != DownloadStatus.downloaded || info.localPaths.isEmpty) {
        continue;
      }
      final first = info.localPaths.first;
      if (isContentUri(first) || first.startsWith(internalPrefix)) continue;
      _legacyExternalIds.add(entry.key);
    }
    if (_legacyExternalIds.isNotEmpty) {
      debugPrint(
        '[Download] ${_legacyExternalIds.length} legacy external download(s) need re-download',
      );
    }
  }

  /// Drop a legacy external entry (its files are orphaned on storage we can no
  /// longer reach) and re-enqueue it from stored metadata so it lands in the
  /// current location (SAF folder or internal).
  Future<void> redownloadLegacy(ApiService api, String itemId) async {
    final info = _downloads[itemId];
    if (info == null) return;
    _downloads.remove(itemId);
    _legacyExternalIds.remove(itemId);
    await _save();
    notifyListeners();
    final episodeId = itemId.length > 36 ? itemId.substring(37) : null;
    await downloadItem(
      api: api,
      itemId: itemId,
      title: info.title ?? '',
      author: info.author,
      coverUrl: info.coverUrl,
      episodeId: episodeId,
      libraryId: info.libraryId,
    );
  }

  /// Re-download every flagged legacy external item.
  Future<void> redownloadAllLegacy(ApiService api) async {
    for (final id in _legacyExternalIds.toList()) {
      await redownloadLegacy(api, id);
    }
  }

  /// Forget the legacy external entries without re-downloading (user dismissed).
  Future<void> dismissLegacyDownloads() async {
    if (_legacyExternalIds.isEmpty) return;
    for (final id in _legacyExternalIds) {
      _downloads.remove(id);
    }
    _legacyExternalIds.clear();
    await _save();
    notifyListeners();
  }

  /// Whether any tracked download task is still alive (queued, running, paused
  /// or waiting to retry). A temp-dir cache sweep consults this: while a task is
  /// alive its `com.bbflight.background_downloader*` chunk file must be kept
  /// (it holds the partial download for resume), so the sweep skips all chunk
  /// files; otherwise nothing alive references them and they're fair game.
  Future<bool> hasActiveDownloaderTasks() async {
    try {
      final records = await FileDownloader().database.allRecords();
      return records.any((r) => !_terminal.contains(r.status));
    } catch (_) {
      return true; // Conservative: if we can't read the DB, protect the chunks.
    }
  }

  static bool _driveThere(String path) {
    if (path.length < 3 || path[1] != ':') return true;
    try {
      return Directory(path.substring(0, 3)).existsSync();
    } catch (_) {
      return true;
    }
  }

  /// Validate that downloaded files still exist on disk and clean up orphans.
  /// Runs in background so it doesn't block app startup. Also probes SAF
  /// content:// URIs through the native side (Dart can't stat them) in batched
  /// calls, so files deleted externally disappear from the downloads registry.
  /// Re-entrant calls coalesce onto the in-flight run instead of duplicating it.
  Future<void>? _runningValidate;
  Future<void> validateDownloads() {
    return _runningValidate ??= _validateDownloadsNow().whenComplete(() {
      _runningValidate = null;
    });
  }

  Future<void> _validateDownloadsNow() async {
    try {
      final entries = Map<String, DownloadInfo>.from(_downloads);
      // Collect every content:// URI across all entries so the native probe
      // is a single channel call instead of one per file/track.
      final safByItem = <String, List<String>>{};
      for (final entry in entries.entries) {
        if (entry.value.status != DownloadStatus.downloaded) continue;
        if (_legacyExternalIds.contains(entry.key)) continue;
        final uris = entry.value.localPaths.where(isContentUri).toList();
        if (uris.isNotEmpty) safByItem[entry.key] = uris;
      }
      final safExists = <String, bool>{};
      // Sizes collected by the same probe that checks existence, so callers
      // (the manage-downloads screen) don't have to walk the same content://
      // URIs a second time to tally space.
      final safSizes = <String, int>{};
      if (safByItem.isNotEmpty) {
        final all = {for (final uris in safByItem.values) ...uris}.toList();
        // Probe in chunks so a huge registry (many books x tracks) stays within
        // a comfortable channel-batch size instead of one giant call; the native
        // side walks each chunk serially anyway. Failures fall back to keeping
        // every entry scanned in that chunk, never wiping the registry.
        const chunkSize = 400;
        var ok = true;
        for (var start = 0; start < all.length && ok; start += chunkSize) {
          final end = (start + chunkSize).clamp(0, all.length);
          final chunk = all.sublist(start, end);
          try {
            final res = await _storageChannel
                .invokeMethod<Map>('checkSafFiles', {'uris': chunk})
                .timeout(const Duration(seconds: 8));
            if (res != null) {
              for (final e in res.entries) {
                final key = e.key as String;
                final v = e.value;
                if (v is Map) {
                  safExists[key] = v['exists'] == true;
                  final s = v['size'];
                  if (s is num) safSizes[key] = s.toInt();
                } else if (v is bool) {
                  // Old-style native reply: existence only.
                  safExists[key] = v;
                }
              }
            }
          } catch (e) {
            // SAF probe failed (permission revoked etc.) - be conservative and
            // keep everything rather than wiping the registry.
            ok = false;
            debugPrint('[Download] SAF existence probe incomplete: $e');
          }
        }
        _lastProbedSafSizes = safSizes;
      }

      final orphanIds = <String>[];
      for (final entry in entries.entries) {
        if (entry.value.status != DownloadStatus.downloaded) continue;
        // Legacy external entries are kept for re-download, not validated away.
        if (_legacyExternalIds.contains(entry.key)) continue;
        bool allExist = true;
        for (final path in entry.value.localPaths) {
          if (isContentUri(path)) {
            // Existence decided by the native probe above. If it has no answer
            // (scan was skipped/failed) treat as present and move on.
            final exists = safExists[path];
            if (exists == false) {
              allExist = false;
              break;
            }
          } else if (AppPlatform.isWindows && !_driveThere(path)) {
            continue;
          } else {
            try {
              final exists = await File(
                path,
              ).exists().timeout(const Duration(seconds: 3));
              if (!exists) {
                allExist = false;
                break;
              }
            } catch (_) {
              // Timeout or permission error — treat as missing
              allExist = false;
              break;
            }
          }
        }
        if (!allExist) {
          debugPrint('[Download] Files missing for ${entry.key}, removing');
          _downloads.remove(entry.key);
          orphanIds.add(entry.key);
        }
      }
      if (orphanIds.isNotEmpty) {
        await _save();
        notifyListeners();
        // Clean up partial/orphaned files on disk
        final basePath = await downloadBasePath;
        final internalBase = await _internalBasePath;
        for (final id in orphanIds) {
          debugPrint('[Download] Cleaning up orphaned entry: $id');
          // A folder with this name in a folder the user picked is not ours.
          if (!AppPlatform.isWindows) {
            try {
              final dir = Directory('$basePath/$id');
              if (await dir.exists()) await dir.delete(recursive: true);
            } catch (_) {}
          }
          try {
            final coverDir = Directory('$internalBase/$id');
            if (await coverDir.exists()) await coverDir.delete(recursive: true);
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('[Download] Validation error: $e');
    }
  }

  /// Try to fill in missing metadata from the API (for old downloads).
  Future<void> enrichMetadata(ApiService api) async {
    bool changed = false;
    final entries = Map<String, DownloadInfo>.from(_downloads);
    for (final entry in entries.entries) {
      final info = entry.value;
      if (info.status != DownloadStatus.downloaded) continue;

      bool needsUpdate = false;
      String? title = info.title;
      String? author = info.author;
      String? coverUrl = info.coverUrl;
      String? localCoverPath = info.localCoverPath;

      // For podcast episodes, the itemId is a composite "showUUID-episodeId".
      // Extract the library item ID (first 36 chars = UUID) for API calls.
      final apiItemId = info.itemId.length > 36
          ? info.itemId.substring(0, 36)
          : info.itemId;

      // Enrich missing title/author from server
      if (title == null || title.isEmpty) {
        try {
          final item = await api.getLibraryItem(apiItemId);
          if (item != null) {
            final media = item['media'] as Map<String, dynamic>? ?? {};
            final metadata = media['metadata'] as Map<String, dynamic>? ?? {};
            title = metadata['title'] as String? ?? title;
            author = metadata['authorName'] as String? ?? author;
            coverUrl = api.getCoverUrl(apiItemId, width: 1200);
            needsUpdate = true;
            debugPrint(
              '[Download] Enriched metadata for ${info.itemId}: $title',
            );
          }
        } catch (e) {
          debugPrint('[Download] Enrich failed for ${info.itemId}: $e');
        }
      }

      // Cache cover in internal storage if not already cached
      if (localCoverPath == null || !File(localCoverPath).existsSync()) {
        final internalBase = await _internalBasePath;
        final existingCover = File('$internalBase/${info.itemId}/cover.jpg');
        if (existingCover.existsSync()) {
          // Already on disk from a previous download, just not tracked
          localCoverPath = existingCover.path;
          needsUpdate = true;
        } else {
          // Also check the custom download path (old downloads may have cover there)
          final basePath = await downloadBasePath;
          final oldCover = File('$basePath/${info.itemId}/cover.jpg');
          if (oldCover.existsSync()) {
            localCoverPath = oldCover.path;
            needsUpdate = true;
          } else {
            // Download from server into internal storage
            final url = _hiResCoverUrl(
              coverUrl ?? api.getCoverUrl(apiItemId, width: 1200),
            );
            try {
              final resp = await http
                  .get(Uri.parse(url), headers: api.mediaHeaders)
                  .timeout(const Duration(seconds: 10));
              if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
                final dir = Directory('$internalBase/${info.itemId}');
                if (!dir.existsSync()) dir.createSync(recursive: true);
                final coverFile = File('${dir.path}/cover.jpg');
                await coverFile.writeAsBytes(resp.bodyBytes);
                final evicted = PaintingBinding.instance.imageCache.evict(
                  FileImage(coverFile),
                );
                localCoverPath = coverFile.path;
                needsUpdate = true;
                debugPrint(
                  '[Download] Cached cover for ${info.itemId} '
                  '(${resp.bodyBytes.length} bytes, evict=$evicted)',
                );
              }
            } catch (e) {
              debugPrint('[Download] Cover cache failed for ${info.itemId}: $e');
            }
          }
        }
      } else if (_coverUpgradeChecked.add(info.itemId)) {
        // Covers saved before the 1200px fetch were 400px thumbnails, which
        // look blurry now that the card and full screen player render them at
        // near screen width. Replace them in place, once per item per
        // session (a book whose original cover really is small would
        // otherwise refetch forever).
        final width = await _imageFileWidth(localCoverPath);
        if (width != null && width < 800) {
          final url = _hiResCoverUrl(
            coverUrl ?? api.getCoverUrl(apiItemId, width: 1200),
          );
          try {
            final resp = await http
                .get(Uri.parse(url), headers: api.mediaHeaders)
                .timeout(const Duration(seconds: 10));
            if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
              final coverFile = File(localCoverPath);
              await coverFile.writeAsBytes(resp.bodyBytes);
              PaintingBinding.instance.imageCache.evict(FileImage(coverFile));
              // 本地封面被原地替换：通知卡片重建，让它重新读取 mtime/size
              // identity，模糊背景和配色缓存才会跟着换新。
              notifyListeners();
              debugPrint(
                '[Download] Upgraded ${width}px cover for ${info.itemId} '
                '(${resp.bodyBytes.length} bytes)',
              );
            }
          } catch (e) {
            debugPrint('[Download] Cover upgrade failed for ${info.itemId}: $e');
          }
        }
      }

      if (needsUpdate) {
        _downloads[entry.key] = DownloadInfo(
          itemId: info.itemId,
          status: info.status,
          localPaths: info.localPaths,
          sessionData: info.sessionData,
          title: title ?? info.title,
          author: author ?? info.author,
          coverUrl: coverUrl ?? info.coverUrl,
          localCoverPath: localCoverPath,
          libraryId: info.libraryId,
        );
        changed = true;
      }
    }
    if (changed) {
      await _save();
      notifyListeners();
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, dynamic>{};
    for (final entry in _downloads.entries) {
      if (entry.value.status == DownloadStatus.downloaded) {
        map[entry.key] = entry.value.toJson();
      }
    }
    await prefs.setString('downloads', jsonEncode(map));
    await prefs.setString('kept_ebooks', jsonEncode({
      for (final e in _keptEbooks.entries) e.key: e.value.toJson(),
    }));
    await prefs.setStringList('removed_ebooks', _ebookRemovedIds.toList());
    await prefs.setString('download_origins', jsonEncode(_origins));
  }

  /// Carry a completed download over when its book item is rebuilt under a
  /// new id (delete item -> rescan). The audio/ebook files stay where they
  /// are, so only the record moves: keys, the embedded session's item id
  /// (offline playback / progress sync read it), cover path and origin.
  /// Returns true when a download record was found and migrated.
  Future<bool> migrateItemId(String oldItemId, String newItemId) async {
    if (oldItemId == newItemId) return false;
    final old = _downloads[oldItemId];
    final hadKept = _keptEbooks.containsKey(oldItemId);
    if (old == null && !hadKept) return false;

    final coverFrom = old?.localCoverPath ??
        _keptEbooks[oldItemId]?.localCoverPath;
    final newCover = await _migrateCoverPath(coverFrom, oldItemId, newItemId);

    DownloadInfo move(DownloadInfo info) => DownloadInfo(
          itemId: newItemId,
          status: info.status,
          progress: info.progress,
          localPaths: info.localPaths,
          sessionData: _replaceItemIdInSession(info.sessionData, oldItemId, newItemId),
          title: info.title,
          author: info.author,
          coverUrl: info.coverUrl?.replaceAll(oldItemId, newItemId),
          localCoverPath: newCover ?? info.localCoverPath,
          localDirPath: info.localDirPath,
          libraryId: info.libraryId,
        );

    final movedDownload = old != null && !_downloads.containsKey(newItemId);
    if (old != null && _downloads.containsKey(newItemId)) {
      // The new item already has its own download: keep that one and drop
      // the stale old record (the files on disk are left alone).
      _downloads.remove(oldItemId);
    } else if (old != null) {
      _downloads.remove(oldItemId);
      _downloads[newItemId] = move(old);
    }

    if (hadKept) {
      final kept = _keptEbooks.remove(oldItemId)!;
      if (!_keptEbooks.containsKey(newItemId)) {
        _keptEbooks[newItemId] = move(kept);
      }
    }

    final origin = _origins.remove(oldItemId);
    if (origin != null) _origins.putIfAbsent(newItemId, () => origin);
    if (_autoDownloadBlocked.remove(oldItemId)) {
      await _saveAutoDownloadBlocks();
    }

    await _save();
    notifyListeners();
    debugPrint('[Download] Migrated download $oldItemId -> $newItemId '
        '(moved=$movedDownload)');
    return movedDownload;
  }

  /// Replace every exact [oldId] string value inside a session JSON payload
  /// (libraryItemId, libraryItem.id, URLs carrying the id, ...).
  String? _replaceItemIdInSession(
    String? sessionData,
    String oldId,
    String newId,
  ) {
    if (sessionData == null || sessionData.isEmpty) return sessionData;
    try {
      final decoded = jsonDecode(sessionData);
      return jsonEncode(_replaceStrings(decoded, oldId, newId));
    } catch (_) {
      return sessionData.replaceAll(oldId, newId);
    }
  }

  static dynamic _replaceStrings(dynamic value, String oldId, String newId) {
    if (value is String) return value.replaceAll(oldId, newId);
    if (value is List) {
      return [for (final e in value) _replaceStrings(e, oldId, newId)];
    }
    if (value is Map) {
      final out = <String, dynamic>{};
      value.forEach((k, v) {
        final key = k is String ? k.replaceAll(oldId, newId) : k;
        out['$key'] = _replaceStrings(v, oldId, newId);
      });
      return out;
    }
    return value;
  }

  /// Copy the cached cover from the old item's folder to the new id's folder.
  /// Falls back to the old path when the copy cannot be done.
  Future<String?> _migrateCoverPath(
    String? oldPath,
    String oldId,
    String newId,
  ) async {
    if (oldPath == null || oldPath.isEmpty) return oldPath;
    if (isContentUri(oldPath) || !oldPath.contains(oldId)) return oldPath;
    final newPath = oldPath.replaceAll(oldId, newId);
    try {
      final src = File(oldPath);
      if (!src.existsSync()) return oldPath;
      final dst = File(newPath);
      if (!dst.parent.existsSync()) dst.parent.createSync(recursive: true);
      await src.copy(newPath);
      return newPath;
    } catch (e) {
      debugPrint('[Download] Cover migration failed (non-fatal): $e');
      return oldPath;
    }
  }

  List<String>? getLocalPaths(String itemId) {
    final info = _downloads[itemId];
    if (info == null || info.status != DownloadStatus.downloaded) return null;
    return info.localPaths;
  }

  String? getCachedSessionData(String itemId) {
    return _downloads[itemId]?.sessionData;
  }

  /// Get the local cover file path for an item. Checks the persisted path first,
  /// then probes internal and download dirs. The cover cache outlives the audio
  /// (a delete keeps it), so this resolves even with no download record - the
  /// offline fallback in getCoverUrl() depends on it.
  Future<String?> getLocalCoverPath(String itemId) async {
    final info = _downloads[itemId];

    // Check persisted path
    final persisted = info?.localCoverPath;
    if (persisted != null && File(persisted).existsSync()) {
      return persisted;
    }

    // Check internal storage (where covers are now cached)
    final internalBase = await _internalBasePath;
    final internalCover = File('$internalBase/$itemId/cover.jpg');
    if (internalCover.existsSync()) return internalCover.path;

    // Check custom download path (old downloads may have cover there)
    final basePath = await downloadBasePath;
    if (basePath != internalBase) {
      final customCover = File('$basePath/$itemId/cover.jpg');
      if (customCover.existsSync()) return customCover.path;
    }

    return null;
  }

  /// Returns null on success, error message string on failure.
  /// For podcast episodes, pass [episodeId] so the correct API endpoint is used.
  /// [shouldStart] lets a caller invalidate the request while setup is waiting.
  ///
  /// With [replaceExisting] a completed download of [itemId] is re-downloaded
  /// instead of being blocked by the "already downloaded" guard. Files land at
  /// the same deterministic per-track names, so already-present files are kept
  /// and the final record replaces the old one - exactly right for adding more
  /// chapters to a partially downloaded book. Callers should pass the union of
  /// what is already downloaded and the newly selected chapters.
  Future<String?> downloadItem({
    required ApiService api,
    required String itemId,
    required String title,
    String? author,
    String? coverUrl,
    String? episodeId,
    String? libraryId,
    // Chapter indices to download, or null/empty for the whole item.
    List<int>? selectedChapters,
    bool Function()? shouldStart,
    // Set by the auto-download planners. An item the user deleted by hand is
    // skipped when automatic; a manual (or download-on-stream) call clears
    // that block, since the user asked for it back.
    bool automatic = false,
    // Bypass the "already downloaded" guard so a completed download can be
    // re-downloaded in place. Files land at the same deterministic per-track
    // names, so already-present files are kept and only the newly selected
    // chapters are fetched; the final record is the union of the two.
    bool replaceExisting = false,
  }) async {
    if (AppPlatform.lacksDownloads) {
      return 'Downloads are not available in the browser.';
    }
    if (shouldStart?.call() == false) return null;
    // Episodes are keyed "podcastId-episodeId" everywhere below. A caller
    // holding the bare podcast id (the transcription download prompt did)
    // used to fail in the key math before a single request went out.
    if (episodeId != null && !itemId.endsWith('-$episodeId')) {
      debugPrint('[Download] composing the episode key from '
          'podcast $itemId + episode $episodeId');
      itemId = '$itemId-$episodeId';
    }
    coverUrl = coverToSave(api, itemId, coverUrl);
    _noteOrigin(itemId);
    try {
      await init().timeout(const Duration(seconds: 8));
    } on TimeoutException catch (e) {
      debugPrint('[Download] Downloader initialization still in progress: $e');
      return 'Downloads are still starting. Please try again in a moment.';
    } catch (e) {
      debugPrint('[Download] Downloader initialization failed: $e');
      return 'Downloads could not start. Please try again.';
    }
    if (shouldStart?.call() == false) return null;

    if (automatic && _autoDownloadBlocked.contains(itemId)) {
      debugPrint(
        '[Download] skipped auto-download of "$title" ($itemId): the user deleted it. A manual download, or playing it with download-on-stream on, brings it back',
      );
      return null;
    }
    if (!automatic && _autoDownloadBlocked.remove(itemId)) {
      await _saveAutoDownloadBlocks();
    }

    if (_activeDownloadIds.contains(itemId)) return null;
    if (isDownloaded(itemId) && !replaceExisting) return null;
    // Already queued — don't duplicate
    if (_queue.any((q) => q.itemId == itemId)) return null;
    // Already in flight or paused — a paused book must be resumed, not restarted
    // (restarting would enqueue tasks that collide with the paused ones).
    if (_pending.containsKey(itemId)) return null;

    // Check wifi-only setting
    final wifiOnly = await PlayerSettings.getWifiOnlyDownloads();
    if (shouldStart?.call() == false) return null;
    if (wifiOnly) {
      final connectivity = await Connectivity().checkConnectivity();
      if (shouldStart?.call() == false) return null;
      if (!connectivity.contains(ConnectivityResult.wifi)) {
        return 'Downloads are set to Wi-Fi only. Connect to Wi-Fi or change this in Settings.';
      }
    }

    final maxConcurrent = await PlayerSettings.getMaxConcurrentDownloads();
    if (shouldStart?.call() == false) return null;

    // The checks above ran before settings were loaded, so another tap may
    // have started or queued this item in the meantime.
    if (_activeDownloadIds.contains(itemId) ||
        (isDownloaded(itemId) && !replaceExisting) ||
        _queue.any((q) => q.itemId == itemId) ||
        _pending.containsKey(itemId)) {
      return null;
    }

    // If at capacity, queue this one
    if (_activeDownloadIds.length >= maxConcurrent) {
      if (shouldStart?.call() == false) return null;
      debugPrint(
        '[Download] Queued "$title" ($itemId); slots ${_activeDownloadIds.length}/$maxConcurrent full, ${_queue.length} waiting',
      );
      _queue.add(
        _QueuedDownload(
          api: api,
          itemId: itemId,
          title: title,
          author: author,
          coverUrl: coverUrl,
          episodeId: episodeId,
          libraryId: libraryId,
          selectedChapters: selectedChapters,
        ),
      );
      _downloads[itemId] = DownloadInfo(
        itemId: itemId,
        status: DownloadStatus.downloading,
        progress: 0,
        title: title,
        author: author,
        coverUrl: coverUrl,
        libraryId: libraryId,
      );
      notifyListeners();
      return null;
    }

    // Launch immediately (fire-and-forget so caller doesn't block)
    if (shouldStart?.call() == false) return null;
    unawaited(
      _executeDownload(
        api: api,
        itemId: itemId,
        title: title,
        author: author,
        coverUrl: coverUrl,
        episodeId: episodeId,
        libraryId: libraryId,
        selectedChapters: selectedChapters,
      ),
    );
    return null;
  }

  /// Download entry point for short-lived background isolates (the episode
  /// notification job). Same guards as [downloadItem], but awaits the enqueue
  /// (the isolate dies as soon as the task returns, which would cut off a
  /// fire-and-forget mid-flight) and skips the in-memory concurrency queue
  /// (queued entries would die with the isolate; background_downloader
  /// schedules the handed-over tasks natively either way).
  Future<void> enqueueBackgroundDownload({
    required ApiService api,
    required String itemId,
    required String title,
    String? author,
    String? coverUrl,
    String? episodeId,
    String? libraryId,
  }) async {
    await init();

    if (_activeDownloadIds.contains(itemId)) return;
    if (isDownloaded(itemId)) return;
    if (_queue.any((q) => q.itemId == itemId)) return;
    final wifiOnly = await PlayerSettings.getWifiOnlyDownloads();
    if (wifiOnly) {
      final connectivity = await Connectivity().checkConnectivity();
      // Not on WiFi: skip silently - the in-app catch-up still sees the
      // episode as new and downloads it on the next open.
      if (!connectivity.contains(ConnectivityResult.wifi)) return;
    }
    await _executeDownload(
      api: api,
      itemId: itemId,
      title: title,
      author: author,
      coverUrl: coverUrl,
      episodeId: episodeId,
      libraryId: libraryId,
    );
  }

  /// Fill free download slots from the queue.
  Future<void> _processQueue() async {
    final maxConcurrent = await PlayerSettings.getMaxConcurrentDownloads();
    while (_queue.isNotEmpty && _activeDownloadIds.length < maxConcurrent) {
      final next = _queue.removeAt(0);
      // Skip if cancelled/removed while waiting
      if (isDownloaded(next.itemId)) continue;
      if (_activeDownloadIds.contains(next.itemId)) continue;
      unawaited(
        _executeDownload(
          api: next.api,
          itemId: next.itemId,
          title: next.title,
          author: next.author,
          coverUrl: next.coverUrl,
          episodeId: next.episodeId,
          libraryId: next.libraryId,
          selectedChapters: next.selectedChapters,
        ),
      );
    }
  }

  static String _taskId(String itemId, int trackIndex) =>
      '$itemId::$trackIndex';

  /// Statuses from which a task will never progress further.
  static const Set<TaskStatus> _terminal = {
    TaskStatus.complete,
    TaskStatus.failed,
    TaskStatus.notFound,
    TaskStatus.canceled,
  };

  /// Re-fetch any companion ebooks whose fire-and-forget download never landed
  /// (killed mid-transfer, offline at the time). Called when the app comes up
  /// with a working connection; cheap when everything is already cached.
  Future<void> catchUpEbookCaches(ApiService api) async {
    // An ebook opened from a streamed book has a cached file and nothing
    // that lists it. Give those a record once, so they show offline.
    for (final id in await cachedEbookItemIds()) {
      if (_downloads.containsKey(id) || _keptEbooks.containsKey(id)) continue;
      if (_ebookRemovedIds.contains(id)) continue;
      if (!_ebookRecheckDone.add('kept:$id')) continue;
      await keepEbook(api: api, itemId: id);
    }
    var changed = false;
    for (final entry in _downloads.entries.toList()) {
      final info = entry.value;
      if (info.status != DownloadStatus.downloaded) continue;
      if (info.sessionData == null) continue;
      try {
        final session = jsonDecode(info.sessionData!) as Map<String, dynamic>;
        var item = session['libraryItem'] as Map<String, dynamic>?;
        var ebookFile = resolveEbookFile(item);
        final apiItemId = session['libraryItemId'] as String? ?? info.itemId;
        // The user deleted this copy on purpose: do not repair the session or
        // fetch the file back.
        if (_ebookRemovedIds.contains(entry.key) ||
            _ebookRemovedIds.contains(apiItemId)) {
          continue;
        }
        if (ebookFile == null) {
          // The record was written when the book was downloaded. An epub
          // dropped into the folder later never reaches it, so offline Read
          // says there is no ebook while the web app shows one. Ask the
          // server once per run for books whose record has none.
          if (session['episodeId'] != null || item == null) continue;
          if (!_ebookRecheckDone.add(apiItemId)) continue;
          final fresh = await api.getLibraryItem(apiItemId);
          ebookFile = resolveEbookFile(fresh);
          if (fresh == null || ebookFile == null) continue;
          final freshMedia = fresh['media'] as Map<String, dynamic>? ?? {};
          final media =
              Map<String, dynamic>.from(item['media'] as Map<String, dynamic>? ?? {});
          media['ebookFile'] = freshMedia['ebookFile'];
          item = Map<String, dynamic>.from(item)
            ..['media'] = media
            ..['libraryFiles'] = [ebookFile];
          session['libraryItem'] = item;
          _downloads[entry.key] = DownloadInfo(
            itemId: info.itemId,
            status: info.status,
            progress: info.progress,
            localPaths: info.localPaths,
            sessionData: jsonEncode(session),
            title: info.title,
            author: info.author,
            coverUrl: info.coverUrl,
            localCoverPath: info.localCoverPath,
            localDirPath: info.localDirPath,
            libraryId: info.libraryId,
          );
          changed = true;
          debugPrint('[Download] ebook appeared on the server after the '
              'download: $apiItemId (${ebookFile['ebookFormat'] ?? ebookFile['metadata']?['ext']})');
        }
        // The ebook is no longer pre-downloaded here: the reader streams it on
        // demand (HTTP Range + block cache), so a downloaded audiobook does not
        // pull its whole companion ebook into the cache in the background. A
        // version the user explicitly cached for offline stays where it is.
      } catch (e) {
        debugPrint('[Download] ebook catch-up failed for ${info.itemId}: $e');
      }
    }
    if (changed) {
      await _save();
      notifyListeners();
    }
  }

  // Books already asked about this run, so a library of downloads costs one
  // item fetch each per launch, not one per reconnect.
  final Set<String> _ebookRecheckDone = {};

  /// Resolve a book/episode to durable per-file download tasks and enqueue them.
  /// Returns once the tasks are handed to `background_downloader`; progress and
  /// completion are driven asynchronously by [_onTaskUpdate] / [_finalizeSuccess]
  /// (which also fire after an app relaunch).
  Future<void> _executeDownload({
    required ApiService api,
    required String itemId,
    required String title,
    String? author,
    String? coverUrl,
    String? episodeId,
    String? libraryId,
    List<int>? selectedChapters,
  }) async {
    _activeDownloadIds.add(itemId);
    _cancelledIds.remove(itemId);
    debugPrint('[Download] Starting $itemId');

    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloading,
      progress: 0,
      title: title,
      author: author,
      coverUrl: coverUrl,
      libraryId: libraryId,
    );
    notifyListeners();

    if (episodeId == null && await _isNarratedEpubBook(api, itemId)) {
      await _executeNarrationDownload(
          api: api, itemId: itemId, title: title, author: author, coverUrl: coverUrl, libraryId: libraryId);
      return;
    }

    // SAF custom folder (Android only): files go to a flat per-book folder
    // under the user-granted tree via content URIs, no storage permission.
    final useSaf =
        AppPlatform.isAndroid &&
        _customDownloadUri != null &&
        _customDownloadUri!.isNotEmpty;
    String? bookDirRef; // filesystem path or content:// URI, for cleanup
    Directory? bookDir; // filesystem branches only
    try {
      // For episodes, itemId is a composite key like 'podcastId-episodeId'.
      // Extract the real library item ID for the API call.
      final apiItemId = episodeId != null
          ? itemId.substring(0, itemId.length - episodeId.length - 1)
          : itemId;

      // Offline metadata and the /file/:ino path of every track, read from the
      // item itself. A play session carries the same data, but opening one
      // makes the server close whatever session this phone is streaming on:
      // the stream then died about 20 seconds into every download and had to
      // reload, heard as a blip. The session stays as the fallback for a
      // server whose item has no track list.
      final sessionData =
          await _sessionShapedItem(api, apiItemId, episodeId) ??
              (episodeId != null
                  ? await api.startEpisodePlaybackSession(apiItemId, episodeId)
                  : await api.startPlaybackSession(apiItemId));
      if (sessionData == null) throw Exception('Failed to start session');

      final allTracks = sessionData['audioTracks'] as List<dynamic>?;
      if (allTracks == null || allTracks.isEmpty) {
        throw Exception('No audio tracks');
      }

      // Narrow to the files covering the user's chapter selection (whole item
      // when nothing was selected). `trackStarts` are absolute offsets in the
      // full book so offline playback can keep the true timeline.
      final resolved = _resolveSelectedTracks(
        allTracks,
        sessionData,
        selectedChapters,
      );
      final audioTracks = resolved.tracks;
      final trackStarts = resolved.starts;
      final tracksAreChapters = resolved.tracksAreChapters;
      // In the 1:1 layout the picked files' full-book indices are exactly the
      // chapter indices, so saved-chapter math can be exact instead of
      // re-guessing via time-overlap (which drags phantom neighbours in).
      final downloadedChapters = tracksAreChapters ? resolved.indices : null;

      // The caller's names come from whatever list started the download, and
      // a queue entry has been seen carrying another episode's title and an
      // episode title as the show. The server's answer is for exactly this
      // item, so it names the record and the folder. An episode's "author"
      // is its show, which is how downloads are grouped.
      final serverMeta = sessionData['mediaMetadata'] as Map<String, dynamic>?;
      final serverTitle = (sessionData['displayTitle'] as String?)?.trim() ?? '';
      final authorField = episodeId != null ? 'title' : 'authorName';
      final serverAuthor = (serverMeta?[authorField] as String?)?.trim() ?? '';
      if (serverTitle.isNotEmpty && serverTitle != title) {
        debugPrint('[Download] Title from the server differs from the local copy');
        title = serverTitle;
      }
      var renamed = false;
      if (serverAuthor.isNotEmpty && serverAuthor != author) {
        debugPrint('[Download] Author from the server differs from the local copy');
        author = serverAuthor;
        renamed = true;
      }
      if (renamed || _downloads[itemId]?.title != title) {
        final running = _downloads[itemId];
        if (running != null && running.status == DownloadStatus.downloading) {
          _downloads[itemId] = DownloadInfo(
            itemId: itemId,
            status: DownloadStatus.downloading,
            progress: running.progress,
            title: title,
            author: author,
            coverUrl: coverUrl,
            libraryId: libraryId,
          );
          notifyListeners();
        }
      }

      final sessionId = sessionData['id'] as String?;
      await api.prepareDownload(apiItemId);
      final files = _resolveDurableFiles(api, apiItemId, audioTracks,
          sessionId: sessionId);
      // A server without the permanent file links (an ABS look-alike) only
      // gives this session's temporary ones, which die when the session
      // closes, so it stays open until the download ends.
      final usesSessionLinks = files.any((f) => _isSessionLink(f.url));
      if (usesSessionLinks) {
        _linkSessions[itemId] = (api: api, sessionId: sessionId!);
        debugPrint('[Download] No permanent file links, downloading '
            'through play session $sessionId (kept open until the download ends)');
      }

      // The companion ebook is recorded in the saved session (so offline Read
      // knows one exists) but NOT pre-downloaded: the reader streams it on
      // demand over HTTP Range with a block cache, so a downloaded book no
      // longer pulls its whole companion ebook in the background. Users who want
      // the whole file offline use the explicit "download ebook" action.
      final ebookFile = resolveEbookFile(
        sessionData['libraryItem'] as Map<String, dynamic>?,
      );

      // Per-book destination. Android downloads into the app-specific external
      // files dir by default, and (for SAF custom folders) into a temp dir that
      // is moved into the user's chosen folder under "Author/Title" on
      // completion (a direct SAF write can't nest subfolders). iOS downloads
      // into the app group container.
      var nestedName = _nestedAudioDir(author, title);
      // Books sharing a title and author (a release split into parts) used to
      // share one folder, so deleting or failing one wiped the others' files.
      if (_folderTakenByOther(nestedName, itemId)) {
        nestedName = '$nestedName (${_idTail(itemId)})';
      }
      String? relDir; // Android: relative to applicationDocuments
      if (_fullPathDownloads) {
        final basePath = await downloadBasePath;
        nestedName = _clearOfForeignFiles(basePath, nestedName, itemId);
        bookDir = Directory('$basePath/$nestedName');
      } else {
        final appDir = await getApplicationDocumentsDirectory();
        relDir = 'downloads/$nestedName';
        bookDir = Directory('${appDir.path}/$relDir');
      }
      if (!bookDir.existsSync()) bookDir.createSync(recursive: true);
      bookDirRef = bookDir.path;
      debugPrint(
        '[Download] "$title" location=${useSaf ? 'SAF' : 'default'} dir=${bookDir.path} tracks=${files.length}',
      );

      final localCoverPath = await _cacheCover(api, itemId, coverUrl);

      // The listening card keys its blurred background by cover identity, and a
      // local cover is a different identity than the network URL it pre-warms -
      // so the moment this download completes, `getCoverUrl` starts returning
      // this path and the card has to build a blur it never asked for. Build it
      // now, while tracks are still arriving, instead of in the same burst as
      // the completion toast and the local audio handover.
      if (localCoverPath != null && localCoverPath.isNotEmpty) {
        unawaited(
          CoverBlurCache.instance.warm(
            FileImage(File(localCoverPath)),
            coverCacheIdentity(localCoverPath),
          ),
        );
      }

      // Keep a trimmed libraryItem in the persisted session: metadata, chapters
      // and the ebook info survive for offline Read, while the bulky episode
      // and audio file lists are dropped (mirrors _stripLibraryItem).
      // libraryFiles shrinks to just the resolved ebook entry, which covers
      // audiobooks-only libraries where every ebook is supplementary and
      // media.ebookFile is never set.
      final slimSession = Map<String, dynamic>.from(sessionData);
      // Persist only the downloaded files plus each one's absolute start in the
      // full-book timeline, so offline playback keeps the real chapter
      // positions even when some files were skipped.
      slimSession['audioTracks'] = audioTracks;
      slimSession['trackStartOffsets'] = trackStarts;
      if (tracksAreChapters && downloadedChapters != null) {
        slimSession['tracksAreChapters'] = true;
        slimSession['downloadedChapters'] = downloadedChapters;
      }
      final fullItem = sessionData['libraryItem'] as Map<String, dynamic>?;
      if (fullItem == null) {
        slimSession.remove('libraryItem');
      } else {
        final slimItem = Map<String, dynamic>.from(fullItem);
        final media = slimItem['media'] as Map<String, dynamic>?;
        if (media != null) {
          final own = ownEpisodeRecord(media, episodeId);
          slimItem['media'] = Map<String, dynamic>.from(media)
            ..remove('episodes')
            ..remove('audioFiles');
          if (own != null) (slimItem['media'] as Map<String, dynamic>)['episodes'] = [own];
        }
        slimItem['libraryFiles'] = [if (ebookFile != null) ebookFile];
        slimSession['libraryItem'] = slimItem;
      }
      if (sessionId != null && !usesSessionLinks) {
        unawaited(api.closePlaybackSession(sessionId));
      }

      // Cancelled while we were resolving? Bail before enqueueing anything.
      if (_cancelledIds.remove(itemId)) {
        _closeLinkSession(itemId);
        await _cleanupBookDir(bookDirRef, itemId);
        _activeDownloadIds.remove(itemId);
        _downloads.remove(itemId);
        notifyListeners();
        unawaited(_processQueue());
        return;
      }

      final expectedPaths = [
        for (final f in files) '${bookDir.path}/${f.filename}',
      ];
      final wifiOnly = await PlayerSettings.getWifiOnlyDownloads();

      final pending = _PendingBook(
        itemId: itemId,
        apiItemId: apiItemId,
        episodeId: episodeId,
        title: title,
        author: author,
        coverUrl: coverUrl,
        localCoverPath: localCoverPath,
        libraryId: libraryId,
        bookDir: bookDirRef,
        trackCount: files.length,
        expectedPaths: expectedPaths,
        slimSessionJson: jsonEncode(slimSession),
        safTreeUri: useSaf ? _customDownloadUri : null,
        safSubfolder: useSaf ? nestedName : null,
        selectedChapters: selectedChapters,
      );
      _pending[itemId] = pending;
      await _persistPending();

      if (pending.paused) {
        // Paused while we were resolving / between enqueues: don't launch a
        // fresh batch of tasks, just leave the item paused.
        _activeDownloadIds.remove(itemId);
        notifyListeners();
        return;
      }

      // One notification per book instead of one per file task. Multi-file
      // books group their tasks under a per-book group notification (the
      // package's group progress is finished-files / total, so the bar steps
      // per file); single-file books keep the byte-accurate per-task progress.
      // The title is baked into the strings because task tokens aren't
      // substituted in group notifications.
      final l = _l();
      final multiFile = files.length > 1;
      final runningNotif = AppPlatform.isIOS
          // Static text on iOS: iOS can't update a notification in place, so
          // dynamic tokens would re-issue it on every change.
          ? TaskNotification(
              title,
              l?.downloadNotifDownloadingTitle ?? 'Downloading',
            )
          : TaskNotification(
              title,
              multiFile ? '{numFinished} / {numTotal}' : '{progress}',
            );
      final completeNotif = TaskNotification(
        l?.downloadNotifCompleteTitle ?? 'Download Complete',
        l?.downloadNotifCompleteBody(title) ??
            '$title is ready to listen offline',
      );
      final errorNotif = TaskNotification(
        l?.downloadNotifFailedTitle ?? 'Download Failed',
        title,
      );

      for (int i = 0; i < files.length; i++) {
        final meta = jsonEncode({'itemId': itemId, 'i': i, 'n': files.length});
        final Task task;
        if (_fullPathDownloads) {
          task = DownloadTask(
            taskId: _taskId(itemId, i),
            url: files[i].url,
            headers: api.downloadHeadersFor(files[i].url),
            filename: files[i].filename,
            baseDirectory: BaseDirectory.root,
            directory: bookDir.path,
            group: _dlGroup,
            metaData: meta,
            updates: Updates.statusAndProgress,
            requiresWiFi: wifiOnly,
            retries: 3,
            allowPause: true,
          );
        } else {
          task = DownloadTask(
            taskId: _taskId(itemId, i),
            url: files[i].url,
            headers: api.downloadHeadersFor(files[i].url),
            filename: files[i].filename,
            baseDirectory: BaseDirectory.applicationDocuments,
            directory: relDir!,
            group: _dlGroup,
            metaData: meta,
            updates: Updates.statusAndProgress,
            requiresWiFi: wifiOnly,
            retries: 3,
            allowPause: true,
          );
        }
        // Must be registered before enqueue - the config is serialized into
        // the native task, so it survives app kills along with the task.
        FileDownloader().configureNotificationForTask(
          task,
          running: runningNotif,
          complete: completeNotif,
          error: errorNotif,
          progressBar: true,
          groupNotificationId: multiFile ? itemId : '',
        );
        final ok = await FileDownloader().enqueue(task);
        debugPrint(
          '[Download] enqueue ${i + 1}/${files.length} ok=$ok file=${files[i].filename}',
        );
        if (!ok) throw Exception('Failed to enqueue track ${i + 1}');
      }
      debugPrint('[Download] Enqueued ${files.length} task(s) for $itemId');
    } catch (e) {
      await _failBook(
        itemId,
        cause: e,
        bookDirRef: bookDirRef,
        title: title,
        author: author,
        coverUrl: coverUrl,
      );
    }
  }

  /// Whether [itemId] is a book whose audio is its EPUB's narration: known on
  /// this phone for Audiobookshelf, said by the item itself on BookOrbit.
  Future<bool> _isNarratedEpubBook(ApiService api, String itemId) async {
    if (!api.isBookOrbit) return NarratedBooks.contains(itemId);
    try {
      final item = await api.getLibraryItem(itemId);
      return (item?['media'] as Map?)?['narration'] != null;
    } catch (e) {
      debugPrint('[Download] could not tell whether $itemId is narrated: $e');
      return false;
    }
  }

  /// An EPUB that reads itself aloud downloads whole, as one background task
  /// with the usual notifications, so it carries on with the app in the
  /// background or closed. Its audio is taken out once it lands
  /// ([_finishNarration]).
  Future<void> _executeNarrationDownload({
    required ApiService api,
    required String itemId,
    required String title,
    String? author,
    String? coverUrl,
    String? libraryId,
  }) async {
    final useSaf = AppPlatform.isAndroid && _customDownloadUri != null && _customDownloadUri!.isNotEmpty;
    String? bookDirRef;
    try {
      final item = await api.getLibraryItem(itemId);
      final ebookFile = resolveEbookFile(item);
      final ino = ebookFile?['ino'] as String?;
      if (item == null || ebookFile == null || ino == null || ino.isEmpty) {
        throw Exception('No EPUB to download');
      }
      final metadata = (item['media'] as Map?)?['metadata'] as Map?;
      final serverTitle = (metadata?['title'] as String?)?.trim() ?? '';
      final serverAuthor = (metadata?['authorName'] as String?)?.trim() ?? '';
      if (serverTitle.isNotEmpty) title = serverTitle;
      if (serverAuthor.isNotEmpty) author = serverAuthor;

      var nestedName = (author != null && author.isNotEmpty)
          ? '${_sanitizePath(author)}/${_sanitizePath(title)}'
          : _sanitizePath(title);
      if (_folderTakenByOther(nestedName, itemId)) {
        nestedName = '$nestedName (${_idTail(itemId)})';
      }
      final Directory bookDir;
      String? relDir;
      if (_fullPathDownloads) {
        final basePath = await downloadBasePath;
        nestedName = _clearOfForeignFiles(basePath, nestedName, itemId);
        bookDir = Directory('$basePath/$nestedName');
      } else {
        final appDir = await getApplicationDocumentsDirectory();
        relDir = 'downloads/$nestedName';
        bookDir = Directory('${appDir.path}/$relDir');
      }
      if (!bookDir.existsSync()) bookDir.createSync(recursive: true);
      bookDirRef = bookDir.path;

      final localCoverPath = await _cacheCover(api, itemId, coverUrl);
      // What taking the audio out needs later, even with the app restarted
      // offline: the item, without its bulky file lists.
      final slimItem = Map<String, dynamic>.from(item)..remove('userMediaProgress');
      slimItem['media'] = Map<String, dynamic>.from(slimItem['media'] as Map? ?? const {})
        ..remove('audioFiles');
      slimItem['libraryFiles'] = [ebookFile];

      if (_cancelledIds.remove(itemId)) {
        await _cleanupBookDir(bookDirRef, itemId);
        _activeDownloadIds.remove(itemId);
        _downloads.remove(itemId);
        notifyListeners();
        unawaited(_processQueue());
        return;
      }

      final fileMeta = ebookFile['metadata'] as Map?;
      final filename = _sanitizePath(fileMeta?['filename'] as String? ?? 'book.epub');
      final size = (fileMeta?['size'] as num?)?.toInt();
      final target = await api.narratedEpubDownload(itemId, ino);
      _narrationApis[itemId] = api;
      final url = target.url;
      final wifiOnly = await PlayerSettings.getWifiOnlyDownloads();
      // BookOrbit streams and keeps places by its own timings, so the
      // download keeps them too, saved now while the server is reachable.
      var serverTimings = false;
      if (api.isBookOrbit) {
        final timings = await NarrationService.instance.audioNarration(api, itemId);
        if (timings != null) {
          await NarrationService.instance.keepTimings(itemId, timings);
          serverTimings = true;
        } else {
          debugPrint('[Download] BookOrbit gave no timings for $itemId - the EPUB\'s own will be used');
        }
      }

      _pending[itemId] = _PendingBook(
        itemId: itemId,
        apiItemId: itemId,
        title: title,
        author: author,
        coverUrl: coverUrl,
        localCoverPath: localCoverPath,
        libraryId: libraryId,
        bookDir: bookDirRef,
        trackCount: 1,
        expectedPaths: ['${bookDir.path}/$filename'],
        slimSessionJson: jsonEncode({'libraryItem': slimItem}),
        narration: true,
        serverTimings: serverTimings,
      );
      await _persistPending();

      final l = _l();
      final runningNotif = AppPlatform.isIOS
          ? TaskNotification(title, l?.downloadNotifDownloadingTitle ?? 'Downloading')
          : TaskNotification(title, '{progress}');
      final completeNotif = TaskNotification(
        l?.downloadNotifCompleteTitle ?? 'Download Complete',
        l?.downloadNotifCompleteBody(title) ?? '$title is ready to listen offline',
      );
      final errorNotif = TaskNotification(l?.downloadNotifFailedTitle ?? 'Download Failed', title);
      final meta = jsonEncode({'itemId': itemId, 'i': 0, 'n': 1});
      final DownloadTask task;
      if (_fullPathDownloads) {
        task = DownloadTask(
          taskId: _taskId(itemId, 0),
          url: url,
          headers: target.headers,
          filename: filename,
          baseDirectory: BaseDirectory.root,
          directory: bookDir.path,
          group: _dlGroup,
          metaData: meta,
          updates: Updates.statusAndProgress,
          requiresWiFi: wifiOnly,
          retries: 3,
          allowPause: true,
        );
      } else {
        task = DownloadTask(
          taskId: _taskId(itemId, 0),
          url: url,
          headers: target.headers,
          filename: filename,
          baseDirectory: BaseDirectory.applicationDocuments,
          directory: relDir!,
          group: _dlGroup,
          metaData: meta,
          updates: Updates.statusAndProgress,
          requiresWiFi: wifiOnly,
          retries: 3,
          allowPause: true,
        );
      }
      FileDownloader().configureNotificationForTask(
        task,
        running: runningNotif,
        complete: completeNotif,
        error: errorNotif,
        progressBar: true,
      );
      final ok = await FileDownloader().enqueue(task);
      debugPrint('[Download] narration EPUB for $itemId enqueued ok=$ok: $filename, '
          '${size ?? '?'} bytes, from ${Uri.parse(url).path}, dir=${bookDir.path}, '
          '${serverTimings ? "BookOrbit's timings kept, " : ''}'
          'audio goes to ${useSaf ? 'the custom folder' : 'app storage'} once it lands');
      if (!ok) throw Exception('Failed to enqueue the EPUB');
    } catch (e) {
      await _failBook(itemId,
          cause: e, bookDirRef: bookDirRef, title: title, author: author, coverUrl: coverUrl);
    }
  }

  /// A narrated EPUB landed: its audio is taken out and kept as the book's
  /// download, the reader gets a copy without the audio, and the EPUB is
  /// deleted. Runs when the download finishes, or as the app starts when it
  /// finished while the app was closed, so it never holds the caller up.
  Future<void> _finishNarration(String itemId, _PendingBook p, String epubPath) async {
    final started = DateTime.now();
    var bytes = 0;
    try {
      bytes = File(epubPath).lengthSync();
    } catch (_) {}
    debugPrint('[Download] narration EPUB for $itemId landed ($bytes bytes) - taking its audio out');
    Map<String, dynamic>? item;
    try {
      item = (jsonDecode(p.slimSessionJson ?? '{}') as Map<String, dynamic>)['libraryItem']
          as Map<String, dynamic>?;
    } catch (_) {}
    var ok = false;
    try {
      if (item != null) {
        ok = await NarrationService.instance.keepFromEpub(item, itemId, epubPath, p.bookDir,
            localCoverPath: p.localCoverPath, serverTimings: p.serverTimings);
      } else {
        debugPrint('[Download] narration for $itemId has no saved item to keep it with');
      }
    } catch (e) {
      debugPrint('[Download] taking the narration out of $itemId failed: $e');
    }
    if (!ok) {
      p.finalizing = false; // let _failBook proceed
      await _failBook(itemId, cause: 'The narration could not be taken out of the EPUB');
      return;
    }
    _activeDownloadIds.remove(itemId);
    _pending.remove(itemId);
    await _persistPending();
    await _deleteDbRecords(itemId, p.trackCount);
    notifyListeners();
    debugPrint('[Download] Complete: ${p.itemId} (narration, kept '
        '${DateTime.now().difference(started).inMilliseconds}ms after the EPUB landed)');
    unawaited(_processQueue());
  }

  /// Rebuild forced-direct-play track URLs against the current server/token so
  /// native tasks can outlive the playback session that supplied the metadata.
  /// What a download needs from a play session - tracks, chapters, duration
  /// and the item for offline metadata - built from the item instead, in the
  /// session's shape so everything that reads a stored download is unchanged.
  /// Null when the item does not give a usable track list; the caller then
  /// falls back to a real session.
  Future<Map<String, dynamic>?> _sessionShapedItem(
      ApiService api, String apiItemId, String? episodeId) async {
    try {
      final fetched = await api.getLibraryItem(apiItemId);
      if (fetched == null) return null;
      final item = Map<String, dynamic>.from(fetched)..remove('userMediaProgress');
      final media = item['media'] as Map<String, dynamic>? ?? const {};
      final metadata = media['metadata'] as Map<String, dynamic>? ?? const {};

      List<dynamic> tracks;
      List<dynamic> chapters;
      num? duration;
      String? title;
      String? author;
      if (episodeId != null) {
        final episode = (media['episodes'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .where((e) => e['id'] == episodeId)
            .firstOrNull;
        final track = episode?['audioTrack'];
        if (episode == null || track is! Map<String, dynamic>) return null;
        tracks = [track];
        chapters = episode['chapters'] as List<dynamic>? ?? const [];
        duration = episode['duration'] as num? ?? track['duration'] as num?;
        title = episode['title'] as String?;
        author = metadata['author'] as String?;
      } else {
        tracks = media['tracks'] as List<dynamic>? ?? const [];
        chapters = media['chapters'] as List<dynamic>? ?? const [];
        duration = media['duration'] as num?;
        title = metadata['title'] as String?;
        author = metadata['authorName'] as String?;
      }
      if (tracks.isEmpty || duration == null || duration <= 0) return null;
      // Throws on a track without a /file/:ino path.
      _resolveDurableFiles(api, apiItemId, tracks);

      debugPrint('[Download] Track list read from the item, no play session opened '
          '(${tracks.length} tracks)');
      return {
        'libraryItemId': apiItemId,
        'episodeId': episodeId,
        'mediaType': item['mediaType'],
        'mediaMetadata': metadata,
        'displayTitle': title,
        'displayAuthor': author,
        'duration': duration,
        'chapters': chapters,
        'audioTracks': tracks,
        'libraryItem': item,
      };
    } catch (e) {
      debugPrint('[Download] Item has no usable track list ($e) - using a play session');
      return null;
    }
  }

  /// The permanent `/api/items/:id/file/:ino` link of every track. With a
  /// play session's [sessionId], a track that has none may use that
  /// session's temporary `/public/session/:id/track/:index` link instead.
  List<({String url, String filename})> _resolveDurableFiles(
    ApiService api,
    String apiItemId,
    List<dynamic> audioTracks, {
    String? sessionId,
  }) {
    final out = <({String url, String filename})>[];
    for (int i = 0; i < audioTracks.length; i++) {
      final track = audioTracks[i] as Map<String, dynamic>;
      final contentUrl = track['contentUrl'] as String? ?? '';
      final uri = Uri.tryParse(contentUrl);
      if (uri == null) {
        throw Exception('Invalid direct file URL for track ${i + 1}');
      }
      if (uri.hasScheme || uri.hasAuthority) {
        final serverUri = Uri.parse(api.cleanBaseUrl);
        if (!uri.hasScheme ||
            !uri.hasAuthority ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.origin != serverUri.origin) {
          throw Exception('Track ${i + 1} points to a different server');
        }
      }
      // A narrated EPUB's audio, on servers that serve it file by file.
      final narration = api.buildNarrationDownloadUrl(apiItemId, contentUrl);
      if (narration != null) {
        out.add((url: narration, filename: _trackFileName(track, i)));
        continue;
      }
      final segments = uri.pathSegments;
      String? ino;
      for (int segment = 0; segment + 4 < segments.length; segment++) {
        if (segments[segment] != 'api' ||
            segments[segment + 1] != 'items' ||
            segments[segment + 3] != 'file' ||
            segment + 5 != segments.length) {
          continue;
        }
        if (segments[segment + 2] != apiItemId) {
          throw Exception('Track ${i + 1} belongs to a different library item');
        }
        ino = segments[segment + 4];
        break;
      }
      if (ino == null &&
          sessionId != null &&
          sessionId.isNotEmpty &&
          uri.path.contains('/public/session/$sessionId/track/')) {
        out.add((url: api.buildTrackUrl(contentUrl), filename: _trackFileName(track, i)));
        continue;
      }
      if (ino == null ||
          ino.isEmpty ||
          ino.contains('/') ||
          ino.contains('?') ||
          ino.contains('#')) {
        throw Exception('Missing direct file URL for track ${i + 1}');
      }
      out.add((url: api.buildDownloadFileUrl(apiItemId, ino), filename: _trackFileName(track, i)));
    }
    return out;
  }

  /// Picks which audio files to download for [chapterSelection].
  ///
  /// Chapters are timed markers, not files, so a selection maps to the set of
  /// audio files whose time range the chapters overlap (a file may hold several
  /// embedded chapters). When the server lays the book out as one file per
  /// chapter (track list == chapter list), the selection maps 1:1 to files by
  /// index instead — boundary fuzz in the chapter markers can't drag a
  /// neighbour's file in. Returns every track when the selection is null/empty
  /// or can't be resolved. `starts` are each chosen file's absolute offset in
  /// the full book, letting offline playback keep the true timeline. `indices`
  /// are the chosen files' full-book indices (for the 1:1 layout these are
  /// exactly the chapter indices, which the saved-chapter math keys on);
  /// `tracksAreChapters` is true when that direct mapping was used.
  ({
    List<dynamic> tracks,
    List<double> starts,
    List<int> indices,
    bool tracksAreChapters,
  })
  _resolveSelectedTracks(
    List<dynamic> allTracks,
    Map<String, dynamic> sessionData,
    List<int>? chapterSelection,
  ) {
    final durations = <double>[
      for (final t in allTracks)
        ((t as Map<String, dynamic>)['duration'] as num?)?.toDouble() ?? 0,
    ];
    final starts = <double>[];
    double acc = 0;
    for (final d in durations) {
      starts.add(acc);
      acc += d;
    }

    final ({
      List<dynamic> tracks,
      List<double> starts,
      List<int> indices,
      bool tracksAreChapters,
    })
    all = (
      tracks: allTracks,
      starts: starts,
      indices: [for (var i = 0; i < allTracks.length; i++) i],
      tracksAreChapters: false,
    );

    if (chapterSelection == null || chapterSelection.isEmpty) {
      return all;
    }

    // The picker is built from the *playing item's* chapter list: for a podcast
    // episode that is the episode's chapters, not the show's. The play session
    // exposes exactly that as `chapters` (the player uses it for the now-playing
    // chapter UI), so prefer it and only fall back to the library item's list.
    final sessionChapters = sessionData['chapters'] as List<dynamic>?;
    final chapters = (sessionChapters != null && sessionChapters.isNotEmpty)
        ? sessionChapters
        : (((sessionData['libraryItem'] as Map<String, dynamic>?)?['media']
                  as Map<String, dynamic>?)?['chapters']
              as List<dynamic>?);
    if (chapters == null || chapters.isEmpty) {
      return all;
    }

    // One file per chapter: map the selection straight onto the files. The
    // overlap rule below is meant for embedded multi-chapter files and would
    // drag in the next chapter's file whenever its marker overshoots the
    // boundary.
    if (allTracks.length == chapters.length) {
      final direct = <int>{};
      for (final ci in chapterSelection) {
        if (ci >= 0 && ci < allTracks.length) direct.add(ci);
      }
      if (direct.isNotEmpty) {
        final ordered = direct.toList()..sort();
        debugPrint(
          '[Download] resolveSelected: chapters=${chapters.length} '
          'selection=$chapterSelection picked=${ordered.length}/'
          '${allTracks.length} tracks=$ordered (1:1)',
        );
        return (
          tracks: [for (final i in ordered) allTracks[i]],
          starts: [for (final i in ordered) starts[i]],
          indices: ordered,
          tracksAreChapters: true,
        );
      }
    }

    final picked = <int>{};
    for (final ci in chapterSelection) {
      if (ci < 0 || ci >= chapters.length) continue;
      final ch = chapters[ci] as Map<String, dynamic>;
      final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
      final chEnd = _effectiveChapterEnd(chapters, ci);
      for (int i = 0; i < allTracks.length; i++) {
        if (durations[i] <= 0) continue;
        final fileStart = starts[i];
        final fileEnd = fileStart + durations[i];
        if (chStart < fileEnd && chEnd > fileStart) picked.add(i);
      }
    }
    if (picked.isEmpty) return all;

    final ordered = picked.toList()..sort();
    debugPrint(
      '[Download] resolveSelected: chapters=${chapters.length} '
      'selection=$chapterSelection picked=${ordered.length}/'
      '${allTracks.length} tracks=$ordered',
    );
    return (
      tracks: [for (final i in ordered) allTracks[i]],
      starts: [for (final i in ordered) starts[i]],
      indices: ordered,
      tracksAreChapters: false,
    );
  }

  /// Derive the on-disk filename for a track, preferring its original name so
  /// the layout matches what older (http-based) downloads produced.
  String _trackFileName(Map<String, dynamic> track, int i) {
    final contentUrl = track['contentUrl'] as String? ?? '';
    final trackMeta = track['metadata'] as Map<String, dynamic>?;
    var originalName = trackMeta?['filename'] as String? ?? '';
    if (originalName.isEmpty) {
      final contentPath = Uri.tryParse(contentUrl)?.path ?? contentUrl;
      originalName = undoPercentEscapes(contentPath.split('/').last);
      if (originalName.contains('?')) {
        originalName = originalName.split('?').first;
      }
    }
    if (originalName.isNotEmpty && originalName.contains('.')) {
      return _sanitizePath(originalName.replaceAll(RegExp(r'\.[^.]+$'), '')) +
          originalName.substring(originalName.lastIndexOf('.'));
    }
    final mimeType = track['mimeType'] as String? ?? 'audio/mpeg';
    final ext = mimeType.contains('mp4')
        ? 'm4a'
        : mimeType.contains('flac')
        ? 'flac'
        : mimeType.contains('ogg')
        ? 'ogg'
        : 'mp3';
    return 'track_${i.toString().padLeft(3, '0')}.$ext';
  }

  /// The player card and full screen player render the downloaded cover at
  /// near screen width, so the stored copy has to be sharper than the 400px
  /// thumbnail URL most callers hold. Leaves local paths and widthless URLs
  /// alone.
  static String _hiResCoverUrl(String url) =>
      url.replaceAllMapped(RegExp(r'width=\d+'), (_) => 'width=1200');

  /// Pixel width of an image file without fully decoding it. Returns null
  /// when the file can't be read as an image.
  static Future<int?> _imageFileWidth(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      descriptor.dispose();
      buffer.dispose();
      return w;
    } catch (_) {
      return null;
    }
  }

  /// Cache the cover into INTERNAL storage (lockscreen / Android Auto / offline).
  /// Always internal, since a custom external audio path may lack write access.
  final Set<String> _coverRefreshTried = {};

  /// A downloaded book keeps the cover it had when it was downloaded, and
  /// Android Auto, the watch and the playback notification all show that
  /// copy. When the book changed on the server after the copy was saved
  /// ([updatedAtMs] is newer), the cover may have too, so fetch it again into
  /// the same file. True when the file was replaced.
  Future<bool> refreshCoverIfStale(
    ApiService api,
    String itemId,
    int updatedAtMs,
  ) async {
    final path = _downloads[itemId]?.localCoverPath;
    if (path == null || path.isEmpty) return false;
    if (!_coverRefreshTried.add('$itemId@$updatedAtMs')) return false;
    final file = File(path);
    try {
      if (await file.exists() &&
          (await file.lastModified()).millisecondsSinceEpoch >= updatedAtMs) {
        return false;
      }
      final r = await http
          .get(
            Uri.parse(
              _hiResCoverUrl(
                api.getCoverUrl(itemId, width: 800, updatedAt: updatedAtMs),
              ),
            ),
            headers: api.mediaHeaders,
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return false;
      await file.parent.create(recursive: true);
      await file.writeAsBytes(r.bodyBytes, flush: true);
      PaintingBinding.instance.imageCache.evict(FileImage(file));
      debugPrint(
        '[Download] Refreshed the saved cover for $itemId, the server changed it',
      );
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[Download] Saved cover refresh failed for $itemId: $e');
      return false;
    }
  }

  /// The cover a download of [itemId] keeps. A cover picked on this device is
  /// looked up when it is shown; saved as the book's own it would outlive
  /// being cleared and show up for other accounts.
  @visibleForTesting
  static String? coverToSave(ApiService api, String itemId, String? coverUrl) {
    if (coverUrl == null || coverUrl != MetadataOverrideService().coverUrlFor(itemId)) {
      return coverUrl;
    }
    return api.getCoverUrl(itemId.length > 36 ? itemId.substring(0, 36) : itemId, width: 800);
  }

  Future<String?> _cacheCover(
    ApiService api,
    String itemId,
    String? coverUrl,
  ) async {
    if (coverUrl == null || coverUrl.isEmpty) return null;
    try {
      final coverResp = await http
          .get(Uri.parse(_hiResCoverUrl(coverUrl)), headers: api.mediaHeaders)
          .timeout(const Duration(seconds: 10));
      if (coverResp.statusCode == 200 && coverResp.bodyBytes.isNotEmpty) {
        final internalBase = await _internalBasePath;
        final coverDir = Directory('$internalBase/$itemId');
        final coverFile = File('${coverDir.path}/cover.jpg');
        final tempFile = File('${coverFile.path}.part');
        if (!coverDir.existsSync()) coverDir.createSync(recursive: true);
        // Atomic write: a kill mid-write must not leave a torn cover.jpg that a
        // valid-looking probe would later accept and try to render.
        await tempFile.writeAsBytes(coverResp.bodyBytes);
        await tempFile.rename(coverFile.path);
        // FileImage keys on the path, so an overwrite of cover.jpg would keep
        // serving the previous decode. Evict here - where the bytes actually
        // change - rather than when a download is deleted, which is not when the
        // artwork changed and used to flash the cover it was meant to preserve.
        PaintingBinding.instance.imageCache.evict(FileImage(coverFile));
        debugPrint('[Download] Cached cover image: ${coverFile.path}');
        return coverFile.path;
      }
    } catch (e) {
      debugPrint('[Download] Cover cache failed (non-fatal): $e');
      try {
        final stale = File(
          '${_cachedInternalBasePath ?? ''}/$itemId/cover.jpg.part',
        );
        if (stale.existsSync()) stale.deleteSync();
      } catch (_) {}
    }
    return null;
  }

  // ── background_downloader update handling ──

  (String, int)? _decodeMeta(String metaData) {
    if (metaData.isEmpty) return null;
    try {
      final m = jsonDecode(metaData) as Map<String, dynamic>;
      final itemId = m['itemId'] as String?;
      final i = m['i'] as int?;
      if (itemId == null || i == null) return null;
      return (itemId, i);
    } catch (_) {
      return null;
    }
  }

  void _onTaskUpdate(TaskUpdate update) {
    final meta = _decodeMeta(update.task.metaData);
    if (meta == null) return;
    final itemId = meta.$1;
    final i = meta.$2;
    final p = _pending[itemId];
    if (p == null) return;
    p.lastUpdate = DateTime.now();

    if (update is TaskProgressUpdate) {
      final prog = update.progress;
      if (prog >= 0 && prog <= 1) {
        p.trackProgress[i] = prog;
        _emitBookProgress(itemId, p);
      }
    } else if (update is TaskStatusUpdate) {
      if (_signInRanOut(itemId, p, update)) {
        p.signInRenewals++;
        unawaited(_carryOnWithFreshSignIn(itemId, i, update));
        return;
      }
      unawaited(
        _handleTaskStatus(
          itemId: itemId,
          trackIndex: i,
          status: update.status,
          exception: update.exception,
          responseCode: update.responseStatusCode,
        ),
      );
    }
  }

  /// A narrated EPUB downloads whole as one long request, signed in once.
  /// When it has to start a new request (a dropped connection, Android's
  /// nine-minute work limit) after BookOrbit's 15-minute sign-in has lapsed,
  /// the server says 401 and the plugin retries with the same headers.
  bool _signInRanOut(String itemId, _PendingBook p, TaskStatusUpdate update) {
    if (update.status != TaskStatus.failed || !p.narration) return false;
    if (p.cancelled || p.failing || p.signInRenewals >= 2) return false;
    if (!_narrationApis.containsKey(itemId)) return false;
    final ex = update.exception;
    final code = update.responseStatusCode ?? (ex is TaskHttpException ? ex.httpResponseCode : null);
    return code == 401;
  }

  Future<void> _carryOnWithFreshSignIn(String itemId, int trackIndex, TaskStatusUpdate update) async {
    final task = update.task;
    final api = _narrationApis[itemId];
    if (task is DownloadTask && api != null) {
      try {
        final headers = await api.renewedMediaHeaders();
        final renewed = task.copyWith(headers: {...task.headers, ...headers});
        final resumed = await FileDownloader().resume(renewed);
        final ok = resumed || await FileDownloader().enqueue(renewed);
        debugPrint('[Download] $itemId: the sign-in ran out mid-download, '
            '${ok ? (resumed ? 'resuming' : 'starting over') : 'could not go on'} with a fresh one');
        if (ok) return;
      } catch (e) {
        debugPrint('[Download] $itemId: could not renew the download sign-in: $e');
      }
    }
    await _handleTaskStatus(
      itemId: itemId,
      trackIndex: trackIndex,
      status: update.status,
      exception: update.exception,
      responseCode: update.responseStatusCode,
    );
  }

  Future<void> _handleTaskStatus({
    required String itemId,
    required int trackIndex,
    required TaskStatus status,
    TaskException? exception,
    int? responseCode,
  }) async {
    final p = _pending[itemId];
    if (p == null) return;
    p.lastUpdate = DateTime.now();
    p.trackStatus[trackIndex] = status;
    debugPrint(
      '[Download] task $itemId #$trackIndex status=${status.name}'
      '${exception != null ? ' ex=$exception' : ''}'
      '${responseCode != null ? ' code=$responseCode' : ''}',
    );
    if (status == TaskStatus.complete) p.trackProgress[trackIndex] = 1.0;

    // A hard failure aborts the whole book so it does not wait forever for
    // sibling tracks that will never finish on their own.
    if ((status == TaskStatus.failed || status == TaskStatus.notFound) &&
        !p.cancelled &&
        !p.failing) {
      p.failing = true;
      p.failException = exception;
      p.failCode = responseCode;
      // While paused we only remember the failure; routing waits for the
      // resume so an intentional pause can't tear the book down.
      if (!p.paused) unawaited(_cancelSiblings(itemId, p));
    }
    await _checkBookTerminal(itemId, p);
  }

  void _emitBookProgress(String itemId, _PendingBook p) {
    if (p.paused) return; // a late progress update must not un-pause the UI
    final now = DateTime.now();
    if (now.difference(p.lastUi).inMilliseconds < 250) return;
    p.lastUi = now;
    unawaited(_updateBookNotification(itemId, p, now));
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloading,
      progress: p.overallProgress,
      title: p.title,
      author: p.author,
      coverUrl: p.coverUrl,
      libraryId: p.libraryId,
    );
    notifyListeners();
  }

  /// Once every track of a book is terminal, route to success / fail / cancel.
  Future<void> _checkBookTerminal(String itemId, _PendingBook p) async {
    if (p.finalizing) return;
    if (p.paused) return; // pause cancelled sibling tasks; keep the book alive
    for (int i = 0; i < p.trackCount; i++) {
      final s = p.trackStatus[i];
      if (s == null || !_terminal.contains(s)) return;
    }
    _narrationApis.remove(itemId);
    if (p.trackStatus.values.every((s) => s == TaskStatus.complete)) {
      p.finalizing = true;
      await _finalizeSuccess(itemId);
    } else if (p.failing) {
      await _failBook(
        itemId,
        taskException: p.failException,
        responseCode: p.failCode,
      );
    } else {
      p.finalizing = true;
      await _handleCanceled(itemId);
    }
  }

  @visibleForTesting
  Future<void> debugSeedPendingDownload({
    required String itemId,
    required int trackCount,
  }) async {
    final bookDir =
        '${Directory.systemTemp.path}/absorb_download_service_test/$itemId';
    _pending[itemId] = _PendingBook(
      itemId: itemId,
      apiItemId: itemId,
      title: 'Test download',
      bookDir: bookDir,
      trackCount: trackCount,
      expectedPaths: List.generate(
        trackCount,
        (index) => '$bookDir/$index.mp3',
      ),
    );
    _activeDownloadIds.add(itemId);
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloading,
      title: 'Test download',
    );
    await _persistPending();
  }

  @visibleForTesting
  Future<void> debugHandleTaskStatus({
    required String itemId,
    required int trackIndex,
    required TaskStatus status,
    int? responseCode,
  }) => _handleTaskStatus(
    itemId: itemId,
    trackIndex: trackIndex,
    status: status,
    responseCode: responseCode,
  );

  @visibleForTesting
  List<({String url, String filename})> debugResolveDurableFiles({
    required ApiService api,
    required String itemId,
    required List<dynamic> audioTracks,
    String? sessionId,
  }) =>
      _resolveDurableFiles(api, itemId, audioTracks, sessionId: sessionId);
  @visibleForTesting
  void debugPutDownload(DownloadInfo info) => _downloads[info.itemId] = info;

  @visibleForTesting
  void debugPutKeptEbook(DownloadInfo info) => _keptEbooks[info.itemId] = info;

  @visibleForTesting
  Future<void> debugReset() async {
    _reconcileTimer?.cancel();
    _reconcileTimer = null;
    await _updatesSub?.cancel();
    _updatesSub = null;
    _downloads.clear();
    _keptEbooks.clear();
    _activeDownloadIds.clear();
    _cancelledIds.clear();
    _pending.clear();
    _queue.clear();
    _downloaderConfigured = false;
    _initFuture = null;
    _iosAudioMigrationFuture = null;
    _initialized = false;
    backgroundIsolateMode = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_downloads');
  }

  /// Move a completed book's internal files into the SAF folder [treeUri] under
  /// [subfolder] (e.g. "Author/Title"), via the native DocumentFile helper.
  /// Returns the created folder URI and the per-file content URIs, or null if
  /// the move failed. [markerJson] (a JSON string identifying the book) is
  /// written into the SAF folder as a small marker file so a later folder scan
  /// can recognize the book without opening any audio bytes.
  Future<({String dirUri, List<String> fileUris})?> _moveBookToSaf(
    String treeUri,
    String subfolder,
    List<String> filenames,
    List<String> tempPaths, [
    String? markerJson,
    String? markerSubfolder,
  ]) async {
    try {
      final res = await _storageChannel.invokeMethod<Map>('moveBookToSaf', {
        'treeUri': treeUri,
        'subfolder': subfolder,
        'filenames': filenames,
        'tempPaths': tempPaths,
        if (markerJson != null) 'marker': markerJson,
        if (markerSubfolder != null) 'markerSubfolder': markerSubfolder,
      });
      final dirUri = res?['dirUri'] as String?;
      final fileUris = (res?['fileUris'] as List?)
          ?.map((e) => e as String)
          .toList();
      if (dirUri == null ||
          fileUris == null ||
          fileUris.length != filenames.length) {
        return null;
      }
      return (dirUri: dirUri, fileUris: fileUris);
    } catch (e) {
      debugPrint('[Download] moveBookToSaf failed: $e');
      return null;
    }
  }

  /// Export a standalone copy of a local file ([tempPath], its name is
  /// [fileName]) into the `ebooks` subfolder of the user's custom SAF download
  /// location — the sibling of where audiobooks land plain. Also writes a tiny
  /// `<fileName>.absorb-ebook` metadata file (carrying [metaJson]) so a later
  /// folder scan after reinstall can restore the "exported" state and its
  /// delete entry. Returns the file + metadata content URIs, or null when
  /// there's no custom location or the write failed (the caller can then fall
  /// back to the manual save dialog). The temp file is deleted by the native
  /// side once the copy lands.
  Future<({String fileUri, String? metaUri})?> saveEbookCopyToSaf(
    String tempPath,
    String fileName,
    String metaJson,
  ) async {
    final uri = _customDownloadUri;
    if (uri == null || uri.isEmpty) return null;
    try {
      final res = await _storageChannel.invokeMethod<Map>('saveEbookToSaf', {
        'treeUri': uri,
        'fileName': fileName,
        'tempPath': tempPath,
        'meta': metaJson,
      });
      final fileUri = res?['fileUri'] as String?;
      if (fileUri == null || fileUri.isEmpty) return null;
      return (fileUri: fileUri, metaUri: res?['metaUri'] as String?);
    } catch (e) {
      debugPrint('[Download] saveEbookToSaf failed: $e');
      return null;
    }
  }

  static const _savedEbookRefsKey = 'saved_ebook_refs';

  /// Persist that [itemId] has an exported copy at [fileUri] (an optional
  /// `<name>.absorb-ebook` metadata URI is stored too so it can be deleted
  /// together). [version] is the exported ebook's `ino`, so several versions of
  /// one book can each be exported and tracked side by side. Shared with the
  /// folder-scan restore path.
  Future<void> recordSavedEbook(
    String itemId,
    String fileUri, [
    String? metaUri,
    String? version,
  ]) async {
    final saved = await ScopedPrefs.getStringList('saved_ebooks');
    if (!saved.contains(itemId)) {
      saved.add(itemId);
      await ScopedPrefs.setStringList('saved_ebooks', saved);
    }
    final key = version ?? '';
    await _writeEbookRefs((refs) {
      final versions = _toVersionMap(refs[itemId]);
      versions[key] = {
        'uri': fileUri,
        if (metaUri != null && metaUri.isNotEmpty) 'meta': metaUri,
      };
      refs[itemId] = versions;
    });
  }

  /// Normalize any stored shape for one item into `version -> {uri, meta}`.
  /// Accepts the current per-version map, the earlier single `{uri,meta,v}`
  /// object, and the original bare-URI string.
  Map<String, dynamic> _toVersionMap(dynamic existing) {
    if (existing is Map) {
      final m = existing.cast<String, dynamic>();
      if (m.containsKey('uri')) {
        return _normalizeEbookRefObject(m).map((k, r) => MapEntry(k, {
              if (r.uri != null) 'uri': r.uri,
              if (r.meta != null) 'meta': r.meta,
            }));
      }
      return Map<String, dynamic>.from(m);
    }
    if (existing is String) {
      final s = existing.trim();
      if (s.isEmpty) return <String, dynamic>{};
      if (!s.startsWith('{')) return {'': {'uri': s}};
      try {
        return _toVersionMap(jsonDecode(s));
      } catch (_) {}
    }
    return <String, dynamic>{};
  }

  Map<String, ({String? uri, String? meta})> _normalizeEbookRefObject(
    Map<String, dynamic> m,
  ) {
    final uri = m['uri'] as String?;
    if (uri == null || uri.isEmpty) return const {};
    final v = (m['v'] as String?) ?? '';
    return {v: (uri: uri, meta: m['meta'] as String?)};
  }

  /// Every exported copy recorded for [itemId], keyed by ebook version (the
  /// file's `ino`, or '' when unknown). Empty when nothing is exported. This is
  /// the multi-version view; [savedEbookRef] is the single-version convenience
  /// wrapper for callers that only deal with a book's primary export.
  Future<Map<String, ({String? uri, String? meta})>> savedEbookVersionRefs(
      String itemId) async {
    final refsRaw = await ScopedPrefs.getString(_savedEbookRefsKey);
    if (refsRaw == null || refsRaw.isEmpty) return const {};
    try {
      final refs = (jsonDecode(refsRaw) as Map).cast<String, dynamic>();
      if (!refs.containsKey(itemId)) return const {};
      final out = <String, ({String? uri, String? meta})>{};
      _toVersionMap(refs[itemId]).forEach((k, value) {
        if (value is Map) {
          final uri = value['uri'] as String?;
          if (uri == null || uri.isEmpty) return;
          out[k] = (uri: uri, meta: value['meta'] as String?);
        }
      });
      return out;
    } catch (e) {
      debugPrint('[Download] savedEbookVersionRefs failed: $e');
      return const {};
    }
  }

  /// Resolve one saved-ebook ref for [itemId] (the version-identified entry
  /// when there is one, else any). Returns null when not exported. Tolerates the
  /// legacy plain-`uri` format written before meta refs existed.
  Future<({String? uri, String? meta, String? version})?> savedEbookRef(
      String itemId) async {
    final refs = await savedEbookVersionRefs(itemId);
    if (refs.isEmpty) return null;
    var entry = refs.entries.first;
    for (final e in refs.entries) {
      if (e.key.isNotEmpty) {
        entry = e;
        break;
      }
    }
    return (
      uri: entry.value.uri,
      meta: entry.value.meta,
      version: entry.key.isEmpty ? null : entry.key,
    );
  }

  /// Item ids with an exported ebook copy recorded on the device. The export
  /// lives in the user's download folder (SAF `ebooks/` on Android, a real path
  /// elsewhere) and is tracked separately from the offline ebook cache.
  Future<Set<String>> savedEbookItemIds() async {
    final saved = await ScopedPrefs.getStringList('saved_ebooks');
    return saved.toSet();
  }

  /// Drop the exported-copy state for [itemId] (called after the copy files
  /// were deleted). Leaves the actual files to the caller.
  Future<void> clearSavedEbook(String itemId) async {
    final saved = await ScopedPrefs.getStringList('saved_ebooks');
    saved.remove(itemId);
    await ScopedPrefs.setStringList('saved_ebooks', saved);
    await _writeEbookRefs((refs) => refs.remove(itemId));
  }

  /// Drop just one exported version of [itemId], keeping the others. When the
  /// last version goes the item id is forgotten too.
  Future<void> clearSavedEbookVersion(String itemId, String version) async {
    await _writeEbookRefs((refs) {
      final versions = _toVersionMap(refs[itemId])..remove(version);
      if (versions.isEmpty) {
        refs.remove(itemId);
      } else {
        refs[itemId] = versions;
      }
    });
    if ((await savedEbookVersionRefs(itemId)).isEmpty) {
      final saved = await ScopedPrefs.getStringList('saved_ebooks');
      if (saved.remove(itemId)) {
        await ScopedPrefs.setStringList('saved_ebooks', saved);
      }
    }
  }

  /// Tail of the serialized saved-ebook-refs writes (see [_writeEbookRefs]).
  Future<void> _ebookRefsWrite = Future.value();

  Future<void> _writeEbookRefs(
    void Function(Map<String, dynamic> refs) mutate,
  ) {
    // Serialize the read-modify-write: two concurrent exports/deletes (or a
    // delete racing a save) would otherwise both read the same map and the
    // later write would drop the other's ref.
    final next = _ebookRefsWrite.then((_) async {
      final raw = await ScopedPrefs.getString(_savedEbookRefsKey);
      final refs = raw == null || raw.isEmpty
          ? <String, dynamic>{}
          : (jsonDecode(raw) as Map).cast<String, dynamic>();
      mutate(refs);
      await ScopedPrefs.setString(_savedEbookRefsKey, jsonEncode(refs));
    });
    _ebookRefsWrite = next.catchError((_) {});
    return next;
  }

  /// Whether any exported copy for [itemId] still exists on disk. SAF
  /// content:// URIs are probed through the native side (Dart can't stat them);
  /// when existence can't be determined the copy is treated as present so we
  /// never wrongly drop a real export. Returns false when nothing was recorded.
  Future<bool> savedEbookCopyExists(String itemId) async {
    final refs = await savedEbookVersionRefs(itemId);
    for (final ref in refs.values) {
      if (await _ebookRefFilesExist(ref.uri, ref.meta)) return true;
    }
    return false;
  }

  Future<bool> _ebookRefFilesExist(String? uri, String? meta) async {
    for (final r in [uri, meta]) {
      if (r == null || r.isEmpty) continue;
      if (!isContentUri(r)) {
        try {
          if (!File(r).existsSync()) return false;
        } catch (_) {
          return false;
        }
      } else if (!await _safUriExists(r)) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _safUriExists(String uri) async {
    try {
      final res = await _storageChannel
          .invokeMethod<Map>('checkSafFiles', {
            'uris': [uri],
          })
          .timeout(const Duration(seconds: 8));
      if (res == null) return true;
      final v = res[uri];
      // New native replies carry {exists, size}; older ones were bare booleans.
      if (v is Map) return v['exists'] == true;
      return v == true;
    } catch (e) {
      return true; // conservative when the probe itself fails
    }
  }

  /// Byte size of one exported copy at [uri], or 0 when absent/unreadable. SAF
  /// content:// files are measured by the native probe; real paths are stat-ed.
  Future<int> savedEbookUriBytes(String? uri) => _exportBytes(uri);

  Future<int> _exportBytes(String? uri) async {
    if (uri == null || uri.isEmpty) return 0;
    if (isContentUri(uri)) {
      try {
        final res = await _storageChannel
            .invokeMethod<Map>('checkSafFiles', {
              'uris': [uri],
            })
            .timeout(const Duration(seconds: 8));
        final v = res?[uri];
        if (v is Map) {
          final s = v['size'];
          if (s is num) return s.toInt();
        }
      } catch (_) {}
      return 0;
    }
    try {
      final f = File(uri);
      return f.existsSync() ? f.lengthSync() : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Total bytes of every exported copy for [itemId], or 0 when none.
  Future<int> savedEbookBytes(String itemId) async {
    final refs = await savedEbookVersionRefs(itemId);
    var total = 0;
    for (final ref in refs.values) {
      total += await _exportBytes(ref.uri);
    }
    return total;
  }

  /// Total on-device bytes of the ebook for [itemId], counting each version once
  /// across the reader cache and any exported copies. An export of a version
  /// that is also in the reader cache (the same file, copied to the download
  /// folder) is not counted twice; an export with no cache twin still counts.
  Future<int> ebookDeviceBytes(String itemId) async {
    final versions = cachedEbookVersionBytesSync(itemId);
    final refs = await savedEbookVersionRefs(itemId);
    final counted = <String>{};
    var total = 0;
    for (final ref in refs.entries) {
      final bytes = await _exportBytes(ref.value.uri);
      if (bytes <= 0) continue;
      total += bytes;
      // Mark the cache version this export duplicates so it isn't added again.
      // Prefer the recorded version key; fall back to a size match for refs
      // written before versions were tracked (a byte-for-byte cache copy).
      final key = ref.key;
      if (key.isNotEmpty && versions.containsKey(key)) {
        counted.add(key);
      } else {
        for (final e in versions.entries) {
          if (e.value == bytes && !counted.contains(e.key)) {
            counted.add(e.key);
            break;
          }
        }
      }
    }
    versions.forEach((k, v) {
      if (!counted.contains(k)) total += v;
    });
    return total;
  }

  /// Delete a saved ebook copy ([ref] is a content:// URI or a real file path)
  /// that [saveEbookCopyToSaf] or the manual save dialog produced earlier.
  /// Returns whether the file existed and was removed.
  Future<bool> deleteBookFileAt(String ref) async {
    try {
      if (isContentUri(ref)) {
        return await FileDownloader().uri.deleteFile(Uri.parse(ref));
      }
      final f = File(ref);
      if (!f.existsSync()) return false;
      f.deleteSync();
      return true;
    } catch (e) {
      debugPrint('[Download] deleting saved ebook copy failed: $e');
      return false;
    }
  }

  /// Delete every exported ebook copy for [itemId]: the files (and their
  /// metadata sidecars) on the device plus the recorded state. Mirrors the
  /// detail sheet's "delete export" so the downloads screen can drop it too.
  /// Returns whether a copy was recorded.
  Future<bool> deleteSavedEbook(String itemId) async {
    final refs = await savedEbookVersionRefs(itemId);
    if (refs.isEmpty) {
      await clearSavedEbook(itemId);
      return false;
    }
    for (final ref in refs.values) {
      if (ref.uri != null && ref.uri!.isNotEmpty) {
        await deleteBookFileAt(ref.uri!);
      }
      if (ref.meta != null && ref.meta!.isNotEmpty) {
        await deleteBookFileAt(ref.meta!);
      }
    }
    await clearSavedEbook(itemId);
    return true;
  }

  /// Delete just one exported version of [itemId], leaving the others. Returns
  /// whether that version was recorded.
  Future<bool> deleteSavedEbookVersion(String itemId, String version) async {
    final refs = await savedEbookVersionRefs(itemId);
    final ref = refs[version];
    if (ref == null) return false;
    if (ref.uri != null && ref.uri!.isNotEmpty) {
      await deleteBookFileAt(ref.uri!);
    }
    if (ref.meta != null && ref.meta!.isNotEmpty) {
      await deleteBookFileAt(ref.meta!);
    }
    await clearSavedEbookVersion(itemId, version);
    return true;
  }

  /// Puts one file into a folder the user just picked on Android.
  Future<bool> moveIntoPickedFolder(Uri folder, String filename, String tempPath) async =>
      await _moveBookToSaf(folder.toString(), '', [filename], [tempPath]) != null;

  static bool _isSessionLink(String url) =>
      Uri.tryParse(url)?.path.contains('/public/session/') ?? false;

  /// Close the play session a download used for temporary links. Kept in
  /// memory only: after an app restart the session is left for the server
  /// to clear.
  void _closeLinkSession(String itemId) {
    final link = _linkSessions.remove(itemId);
    if (link == null) return;
    debugPrint('[Download] Closing play session ${link.sessionId} used for "$itemId"');
    unawaited(link.api.closePlaybackSession(link.sessionId));
  }

  Future<void> _finalizeSuccess(String itemId) async {
    final p = _pending[itemId];
    if (p == null) return;
    _closeLinkSession(itemId);

    // Files always land in internal storage first. Async `exists()` (not the
    // blocking `existsSync()`) so finalizing a 1000+ track book can't stall
    // the UI isolate while audio is playing - 1300 synchronous syscalls at
    // once is exactly the "顿一下" the download-complete notification shows.
    final present = await Future.wait([
      for (final path in p.expectedPaths) File(path).exists(),
    ]);
    final localPaths = [
      for (var i = 0; i < p.expectedPaths.length; i++)
        if (present[i]) p.expectedPaths[i],
    ];
    if (localPaths.length != p.trackCount) {
      debugPrint(
        '[Download] Finalize "$itemId": only ${localPaths.length}/${p.trackCount} '
        'files present, treating as failure',
      );
      p.finalizing = false; // let _failBook proceed
      await _failBook(itemId, cause: 'Missing files after download');
      return;
    }

    if (p.narration) {
      unawaited(_finishNarration(itemId, p, localPaths.first));
      return;
    }

    var finalPaths = localPaths;
    String? finalDirPath = p.bookDir;

    // SAF: move the downloaded files into the user's chosen folder under
    // "Author/Title" and play/delete via the returned content URIs. If the move
    // fails the book stays usable from its internal copy. A tiny marker file is
    // written into the SAF folder so a later scan can recognize this book.
    if (p.isSaf) {
      final filenames = [for (final path in localPaths) path.split('/').last];
      // A tiny marker file is written into the SAF folder so a later scan can
      // recognize this book and restore it fully offline. It carries the slim
      // session (the same JSON this download persists) so playback metadata
      // survives without the network; only the audio bytes are re-scanned.
      final marker = _encodeMarker(
        jsonEncode({
          'itemId': p.itemId,
          'apiItemId': p.apiItemId,
          'episodeId': p.episodeId,
          'title': p.title,
          'author': p.author,
          'libraryId': p.libraryId,
          'coverUrl': p.coverUrl,
          'session': _compactMarkerSession(p.slimSessionJson),
        }),
      );
      // The marker no longer rides inside the book folder: it goes to the
      // sibling hidden mirror `audiobooks/.absorb/<Author>/<Title>` so all
      // markers share one layout with the ebook metadata.
      final markerSubfolder = p.safSubfolder?.replaceFirst(
        '$audiobooksSubdir/',
        '$audiobooksSubdir/$absorbMetaDir/',
      );
      final moved = await _moveBookToSaf(
        p.safTreeUri!,
        p.safSubfolder ?? '',
        filenames,
        localPaths,
        marker,
        markerSubfolder,
      );
      if (moved != null) {
        finalPaths = moved.fileUris;
        finalDirPath = moved.dirUri;
        await _cleanupBookDir(p.bookDir, p.itemId); // drop the now-empty internal temp dir
      } else {
        debugPrint(
          '[Download] SAF move failed for "$itemId", keeping internal copy',
        );
      }
    } else if (AppPlatform.isIOS) {
      for (final path in localPaths) {
        await _excludeFromBackup(path);
      }
    }

    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloaded,
      localPaths: finalPaths,
      sessionData: p.slimSessionJson,
      title: p.title,
      author: p.author,
      coverUrl: p.coverUrl,
      localCoverPath: p.localCoverPath,
      localDirPath: finalDirPath,
      libraryId: p.libraryId,
    );
    _activeDownloadIds.remove(itemId);
    _pending.remove(itemId);

    // In-app confirmation first, before the bookkeeping and the audio
    // handover. Everything else here used to run ahead of it, so the toast (and
    // the frame it lands in) waited on two SharedPreferences writes and a
    // platform-channel DB sweep - the "download finished, everything held still
    // for a beat" moment.
    showNavigatorOverlayToast(
      rootNavigatorKey.currentState,
      _l()?.downloadNotifCompleteBody(p.title) ??
          "'${p.title}' is ready to listen offline",
      icon: Icons.check_circle_outline_rounded,
    );

    // Persist before notifying, so a kill right after the rebuild can't leave
    // the UI showing a download the next launch doesn't know about.
    await _save();
    await _persistPending();
    notifyListeners();
    // Task records are only cleanup - the package prunes them on its own too -
    // so they must not sit between the user and the audio handover.
    unawaited(_deleteDbRecords(itemId, p.trackCount));

    // Hot-swap if this book is currently streaming. switchToLocal reads the
    // live position, so it's safe even when this fires from a background update.
    try {
      final player = AudioPlayerService();
      if (player.hasBook) {
        await player.switchToLocal(itemId);
      }
    } catch (_) {}

    debugPrint('[Download] Complete: ${p.itemId} (${localPaths.length} files)');
    unawaited(_processQueue());
  }

  Future<void> _failBook(
    String itemId, {
    Object? cause,
    TaskException? taskException,
    int? responseCode,
    String? title,
    String? author,
    String? coverUrl,
    String? bookDirRef,
  }) async {
    final p = _pending[itemId];
    if (p != null) {
      if (p.finalizing) return;
      p.finalizing = true;
    }
    _closeLinkSession(itemId);
    final t = title ?? p?.title ?? '';
    final a = author ?? p?.author;
    final c = coverUrl ?? p?.coverUrl;
    final dir = bookDirRef ?? p?.bookDir;

    if (p != null) await _cancelSiblings(itemId, p, force: true);
    // Stall/zombie fails have no errored task, so the canceled siblings end
    // the group notification as "complete" - dismiss it. When a task really
    // failed the group correctly shows the error notification; leave that.
    if (p != null && !p.failing && p.trackCount > 1) {
      _dismissGroupNotification(itemId);
    }
    await _cleanupBookDir(dir, itemId);

    final msg = _mapError(cause, taskException, responseCode);
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.error,
      title: t,
      author: a,
      coverUrl: c,
    );
    _activeDownloadIds.remove(itemId);
    _pending.remove(itemId);
    await _persistPending();
    await _deleteDbRecords(itemId, p?.trackCount ?? 0);
    _cancelledIds.remove(itemId);
    debugPrint(
      '[Download] Failed "$t": $msg (${cause ?? taskException?.description})',
    );
    _toastFailure(t, cause, taskException, responseCode);
    notifyListeners();
    unawaited(_processQueue());
  }

  /// A failed book used to just drop back to the download button, so a book
  /// whose server folder holds a file the server 404s looked like it never
  /// started (GH #310). Say what went wrong.
  void _toastFailure(
      String title, Object? cause, TaskException? te, int? code) {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    final l = AppLocalizations.of(navigator.context);
    if (l == null) return;
    final s = '${cause ?? ''} ${te?.description ?? ''}'.toLowerCase();
    final String message;
    if (code == 404) {
      message = l.downloadFailedMissingFile(title);
    } else if (s.contains('no space') || s.contains('enospc')) {
      message = l.downloadFailedNoSpace(title);
    } else if (s.contains('permission') ||
        s.contains('not permitted') ||
        code == 403) {
      message = l.downloadFailedPermission(title);
    } else {
      message = l.downloadFailedGeneric(title);
    }
    showNavigatorOverlayToast(navigator, message,
        icon: Icons.error_outline_rounded);
  }

  Future<void> _handleCanceled(String itemId) async {
    final p = _pending[itemId];
    _closeLinkSession(itemId);
    // A canceled book still ends its group notification as "complete" (the
    // package counts canceled tasks as finished, not failed), which would
    // leave a lingering "Download Complete" for a book the user just
    // canceled - dismiss it.
    if ((p?.trackCount ?? 0) > 1) _dismissGroupNotification(itemId);
    await _cleanupBookDir(p?.bookDir, itemId);
    _downloads.remove(itemId);
    _activeDownloadIds.remove(itemId);
    _pending.remove(itemId);
    await _persistPending();
    await _deleteDbRecords(itemId, p?.trackCount ?? 0);
    _cancelledIds.remove(itemId);
    debugPrint('[Download] Cancelled: $itemId');
    notifyListeners();
    unawaited(_processQueue());
  }

  /// Dismiss a book's group download notification. The package posts the
  /// terminal group notification from native workers slightly after the last
  /// task ends, so sweep twice. Android only: on iOS the package posts under
  /// string identifiers flutter_local_notifications can't target, and there a
  /// stray "complete" only sits silently in the notification center.
  void _dismissGroupNotification(String itemId) {
    if (!AppPlatform.isAndroid) return;
    final id = _groupNotifId(itemId);
    for (final delay in const [Duration(seconds: 1), Duration(seconds: 4)]) {
      Future.delayed(delay, () async {
        try {
          await FlutterLocalNotificationsPlugin().cancel(id);
        } catch (e) {
          debugPrint('[Download] dismiss group notification failed: $e');
        }
      });
    }
  }

  /// The package derives its group notification id on the Kotlin side as
  /// "groupNotification$name".hashCode() - reproduce Java's string hash so we
  /// can address the same notification.
  int _groupNotifId(String itemId) {
    var h = 0;
    for (final u in 'groupNotification$itemId'.codeUnits) {
      h = (h * 31 + u) & 0xFFFFFFFF;
    }
    return h >= 0x80000000 ? h - 0x100000000 : h;
  }

  /// Byte-accurate progress for a multi-file book's notification (Android).
  /// The package's group notification only counts finished files, so with
  /// parallel per-file tasks the bar sits at 0 until files start completing
  /// (a half-downloaded book reads "0 / 5"). We already aggregate the real
  /// byte progress for the in-app UI, so post it onto the same notification
  /// id the package uses. The package only re-posts on task state changes
  /// (enqueue/start/finish), so between those moments this owns the
  /// notification, and the package's terminal complete/error post still
  /// lands last.
  Future<void> _updateBookNotification(
    String itemId,
    _PendingBook p,
    DateTime now,
  ) async {
    if (!AppPlatform.isAndroid || p.trackCount <= 1) return;
    if (p.finalizing || p.cancelled) return;
    final done = p.trackStatus.values
        .where((s) => s == TaskStatus.complete)
        .length;
    if (done >= p.trackCount) return; // the terminal post owns it from here
    final pct = (p.overallProgress * 100).clamp(0.0, 100.0).round();
    if (pct == p.notifPct && done == p.notifDone) return;
    if (now.difference(p.notifPost).inMilliseconds < 1000) return;
    p.notifPct = pct;
    p.notifDone = done;
    p.notifPost = now;
    try {
      await FlutterLocalNotificationsPlugin().show(
        _groupNotifId(itemId),
        p.title,
        '$done / ${p.trackCount}',
        NotificationDetails(
          // Same channel the package posts on, so no second channel shows up
          // in the app's notification settings.
          android: AndroidNotificationDetails(
            'background_downloader',
            'Downloads',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showProgress: true,
            maxProgress: 100,
            progress: pct,
            // The package's own download icon (kept alive by its Kotlin R
            // reference), so the icon doesn't flick when the package posts.
            icon: 'outline_file_download_24',
          ),
        ),
      );
    } catch (e) {
      debugPrint('[Download] progress notification failed: $e');
    }
  }

  Future<void> _cancelSiblings(
    String itemId,
    _PendingBook p, {
    bool force = false,
  }) async {
    final ids = <String>[];
    for (int i = 0; i < p.trackCount; i++) {
      final s = p.trackStatus[i];
      if (force || s == null || !_terminal.contains(s))
        ids.add(_taskId(itemId, i));
    }
    if (ids.isNotEmpty) {
      try {
        final cancelTasks = _cancelTasksOverride;
        if (cancelTasks != null) {
          await cancelTasks(ids);
        } else {
          await FileDownloader().cancelTasksWithIds(ids);
        }
      } catch (_) {}
    }
  }

  /// Remove a book's download folder. [bookDir] is a filesystem path. SAF
  /// downloads share the user's granted folder, so there's no per-book folder
  /// to remove (cleanup of SAF files is per-file via [deleteDownload]).
  ///
  /// [stopAt] is the download root to stop pruning at; pass it when the caller
  /// already resolved it, since resolving it costs a platform-channel hop.
  ///
  /// The recursive delete is gated on [bookDir] really being inside that root.
  /// [bookDir] comes back out of persisted download state, and a stale or
  /// tampered value would otherwise turn "remove this book's folder" into an
  /// unconditional recursive delete of whatever it points at. Refusing is the
  /// cheap direction to fail: the folder is left behind instead of lost.
  ///
  /// [itemId] guards folders books can share: when another download keeps
  /// files in the same folder, the folder itself must stay.
  Future<void> _cleanupBookDir(
    String? bookDir,
    String itemId, {
    Directory? stopAt,
  }) async {
    if (bookDir == null || isContentUri(bookDir)) return;
    if (_dirSharedWithOther(bookDir, itemId)) return;
    final dir = Directory(bookDir);
    try {
      // Checked before resolving the root: a folder that's already gone is the
      // common case (a second delete, or a book that only ever lived in SAF),
      // and resolving the base costs a platform-channel hop.
      if (!await dir.exists()) return;
      final base = stopAt ?? Directory(await downloadBasePath);
      if (!_isInside(dir.path, base.path)) {
        debugPrint(
          '[Download] skip folder delete outside download root: $bookDir',
        );
        return;
      }
      if (AppPlatform.isWindows) {
        for (final path
            in _pending[itemId]?.expectedPaths ?? const <String>[]) {
          final file = File(path);
          if (file.existsSync()) file.deleteSync();
        }
        await _removeOwnDir(dir);
        return;
      }
      // Async deletes only - the sync variants block the Dart (UI) isolate for
      // the whole recursive walk and stall every frame while they run.
      await dir.delete(recursive: true);
      await _pruneEmptyParents(dir.parent, base);
    } catch (_) {}
  }

  /// Removes a book folder Absorb made, and its author folder once that is
  /// empty. On Windows the folder sits among the user's own files, so it only
  /// goes when nothing is left in it, and the download folder itself stays.
  Future<void> _removeOwnDir(Directory dir) async {
    if (!dir.existsSync()) return;
    if (!AppPlatform.isWindows) {
      dir.deleteSync(recursive: true);
      final parent = dir.parent;
      if (parent.existsSync() && parent.listSync().isEmpty) parent.deleteSync();
      return;
    }
    if (dir.listSync().isNotEmpty) return;
    dir.deleteSync();
    final parent = dir.parent;
    final base = (await downloadBasePath).toLowerCase();
    if (_slashed(parent.path).toLowerCase() == base) return;
    if (parent.existsSync() && parent.listSync().isEmpty) parent.deleteSync();
  }

  static String _idTail(String itemId) =>
      itemId.length > 8 ? itemId.substring(itemId.length - 8) : itemId;

  /// In a folder the user picked, a book folder that already holds files is
  /// theirs, so the download goes beside it and never on top of it.
  String _clearOfForeignFiles(String basePath, String nestedName, String itemId) {
    if (!AppPlatform.isWindows) return nestedName;
    try {
      final dir = Directory('$basePath/$nestedName');
      if (dir.existsSync() && dir.listSync().isNotEmpty) {
        return '$nestedName (Absorb ${_idTail(itemId)})';
      }
    } catch (_) {}
    return nestedName;
  }

  /// Delete every empty folder above [from], walking up until a non-empty
  /// folder or the download root [stopAt] stops us.
  ///
  /// Downloads nest as `audiobooks/<Author>/<Title>` (plus a hidden
  /// `audiobooks/.absorb/<Author>/<Title>` marker mirror), so removing only the
  /// book folder - or only its immediate parent, as this used to - left the
  /// `Author` (and sometimes the book) folder behind in storage after the
  /// download was deleted. Climbing all the way up collapses the whole
  /// per-book nesting and stops at the first folder that still holds
  /// something, so a second book by the same author keeps its parent.
  Future<void> _pruneEmptyParents(Directory from, Directory stopAt) async {
    try {
      var current = from;
      while (_isInside(current.path, stopAt.path)) {
        // Never touch the download root itself.
        if (current.path == stopAt.path) return;
        if (await current.exists()) {
          if ((await current.list().toList()).isNotEmpty) return;
          await current.delete();
        }
        current = current.parent;
      }
    } catch (_) {
      // A leftover empty folder is cosmetic; never fail a delete over it.
    }
  }

  /// Removes a downloaded book's SAF folder and any parent it leaves empty.
  ///
  /// The folder names are sanitized here rather than natively so both sides agree
  /// on them by construction (the download created them through this same
  /// sanitizer). Best-effort: a leftover empty folder is cosmetic, so a failure
  /// must never surface as a failed delete.
  Future<void> _pruneSafBookDirs(DownloadInfo info) async {
    final tree = _customDownloadUri;
    if (!Platform.isAndroid || tree == null || tree.isEmpty) return;
    final author = info.author;
    try {
      await _storageChannel
          .invokeMethod<int>('pruneSafBookDirs', {
            'treeUri': tree,
            'authorName': (author != null && author.isNotEmpty)
                ? _sanitizePath(author)
                : '',
            // Same fallback the download used to build the folder, so a book
            // without a title still resolves to the folder it actually made.
            'titleName': _sanitizePath(info.title ?? info.itemId),
          })
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[Download] SAF folder prune failed: $e');
    }
  }

  /// True when [child] is [parent] itself or lives under it. Compares with a
  /// separator boundary so `/downloads/ab` doesn't count as inside
  /// `/downloads/a`.
  static bool _isInside(String child, String parent) {
    if (child == parent) return true;
    final normalized = parent.endsWith('/') ? parent : '$parent/';
    return child.startsWith(normalized);
  }

  /// True when another download already lives in [nestedName] ("Author/Title").
  /// Books sharing a title and author (a release split into parts) used to
  /// share one folder, so deleting or failing one wiped the others' files.
  bool _folderTakenByOther(String nestedName, String itemId) {
    bool matches(String? dir) {
      if (dir == null) return false;
      final d = undoPercentEscapes(dir).replaceAll(r'\', '/');
      return d.endsWith('/$nestedName');
    }

    for (final e in _downloads.entries) {
      if (e.key != itemId && matches(e.value.localDirPath)) return true;
    }
    for (final p in _pending.values) {
      if (p.itemId != itemId &&
          (matches(p.bookDir) || p.safSubfolder == nestedName)) {
        return true;
      }
    }
    return false;
  }

  /// Whether any other download keeps files in [dirPath]. Downloads made
  /// before folders were made unique can still share one, and removing the
  /// whole folder then deletes books the user never touched.
  /// True when [path] lies directly under the book folder [dirPath]. Covers
  /// real paths (`dir/file`) and SAF document URIs, where a child appends its
  /// encoded name to the folder URI (`dir%2Ffile`).
  bool _isUnderDir(String path, String dirPath) {
    if (path == dirPath) return false;
    if (path.startsWith('$dirPath/')) return true;
    return path.startsWith('$dirPath%2F') || path.startsWith('$dirPath%2f');
  }

  bool _dirSharedWithOther(String dirPath, String itemId) {
    final prefix = dirPath.endsWith('/') ? dirPath : '$dirPath/';
    for (final e in _downloads.entries) {
      if (e.key == itemId) continue;
      final info = e.value;
      if (info.localDirPath == dirPath) return true;
      if (info.localPaths.any((p) => p.startsWith(prefix))) return true;
    }
    for (final p in _pending.values) {
      if (p.itemId != itemId && p.bookDir == dirPath) return true;
    }
    return false;
  }

  String _mapError(Object? cause, TaskException? te, int? code) {
    final s = '${cause ?? ''} ${te?.description ?? ''}'.toLowerCase();
    if (s.contains('no space') || s.contains('enospc'))
      return 'Not enough storage space';
    if (s.contains('permission') ||
        s.contains('not permitted') ||
        code == 403) {
      return 'Permission denied - check download location in Settings';
    }
    return 'Download failed';
  }

  Future<void> _deleteDbRecords(String itemId, int trackCount) async {
    if (trackCount <= 0) return;
    try {
      final ids = [for (int i = 0; i < trackCount; i++) _taskId(itemId, i)];
      final deleteTaskRecord = _deleteTaskRecordOverride;
      if (deleteTaskRecord != null) {
        for (final id in ids) {
          try {
            await deleteTaskRecord(id);
          } catch (_) {}
        }
        return;
      }
      // One call for the whole book. The per-id variant is a platform-channel
      // round trip each, so finalizing a 1000+ track book queued thousands of
      // them on the UI isolate's await chain - landing right on the frame the
      // download-complete toast appeared, which read as a hitch. This is the
      // same batch shape `cancelTasksWithIds` already uses.
      await FileDownloader().database.deleteRecordsWithIds(ids);
    } catch (_) {}
  }

  // ── Resume-after-kill persistence ──

  Future<void> _persistPending() async {
    final prefs = await SharedPreferences.getInstance();
    if (_pending.isEmpty) {
      await prefs.remove('pending_downloads');
      return;
    }
    final map = {for (final e in _pending.entries) e.key: e.value.toJson()};
    await prefs.setString('pending_downloads', jsonEncode(map));
  }

  Future<void> _loadPending() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('pending_downloads');
    if (json == null) return;
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      for (final e in map.entries) {
        final p = _PendingBook.fromJson(e.value as Map<String, dynamic>);
        _pending[e.key] = p;
        if (p.paused) {
          // Stay paused across relaunches: don't hold the download slot.
          _markPaused(e.key, p);
          continue;
        }
        _activeDownloadIds.add(e.key);
        _downloads[e.key] = DownloadInfo(
          itemId: e.key,
          status: DownloadStatus.downloading,
          progress: 0,
          title: p.title,
          author: p.author,
          coverUrl: p.coverUrl,
          libraryId: p.libraryId,
        );
      }
    } catch (e) {
      debugPrint('[Download] loadPending error: $e');
    }
  }

  Future<void> _loadAutoDownloadBlocks() async {
    final prefs = await SharedPreferences.getInstance();
    _autoDownloadBlocked
      ..clear()
      ..addAll(prefs.getStringList(_autoDownloadBlockedKey) ?? const []);
  }

  Future<void> _saveAutoDownloadBlocks() async {
    final prefs = await SharedPreferences.getInstance();
    if (_autoDownloadBlocked.isEmpty) {
      await prefs.remove(_autoDownloadBlockedKey);
    } else {
      await prefs.setStringList(
        _autoDownloadBlockedKey,
        _autoDownloadBlocked.toList(),
      );
    }
  }

  /// Rebuild in-flight progress from the package task DB after a relaunch, then
  /// finalize books that finished while we were dead and drop ones whose tasks
  /// are gone. Tasks still in flight keep running; their updates (plus
  /// resumeFromBackground) drive them to terminal.
  Future<void> _rehydratePending() async {
    if (_pending.isEmpty) return;
    List<TaskRecord> records;
    try {
      records = await FileDownloader().database.allRecords();
    } catch (_) {
      records = const [];
    }

    final tracked = <String, Set<int>>{};
    for (final r in records) {
      final meta = _decodeMeta(r.task.metaData);
      if (meta == null) continue;
      final p = _pending[meta.$1];
      if (p == null) continue;
      final i = meta.$2;
      p.trackStatus[i] = r.status;
      p.trackProgress[i] = r.status == TaskStatus.complete
          ? 1.0
          : (r.progress >= 0 && r.progress <= 1 ? r.progress : 0.0);
      (tracked[meta.$1] ??= {}).add(i);
    }

    for (final itemId in _pending.keys.toList()) {
      final p = _pending[itemId]!;
      if (p.paused) {
        // Paused items normally have no live tasks, but a pause that raced an
        // app kill can leave them running: pause any that are still live so
        // nothing keeps downloading in the background.
        final live = await _itemTasks(itemId, {
          TaskStatus.running,
          TaskStatus.enqueued,
          TaskStatus.waitingToRetry,
        });
        if (live.isNotEmpty) {
          try {
            await FileDownloader().pauseAll(tasks: live);
          } catch (_) {}
        }
        _markPaused(itemId, p);
        continue;
      }

      // Desync guard: a resume that was persisted moments before the app was
      // killed can leave `paused=false` while the package tasks are still
      // paused. Keep the item paused instead of showing a frozen "downloading".
      final trackedIdx = tracked[itemId];
      if (trackedIdx != null &&
          trackedIdx.any((i) => p.trackStatus[i] == TaskStatus.paused)) {
        p.paused = true;
        await _persistPending();
        _markPaused(itemId, p);
        continue;
      }

      bool allComplete = p.trackCount > 0;
      bool allTerminal = true;
      for (int i = 0; i < p.trackCount; i++) {
        final s = p.trackStatus[i];
        if (s != TaskStatus.complete) allComplete = false;
        if (s == null || !_terminal.contains(s)) allTerminal = false;
      }

      if (allComplete) {
        p.finalizing = true;
        await _finalizeSuccess(itemId);
      } else if (allTerminal) {
        // No p.finalizing pre-set here or below: _failBook refuses to run
        // when it's already true (see the reconciler note).
        await _failBook(itemId, cause: 'Interrupted download');
      } else if ((tracked[itemId]?.isEmpty ?? true)) {
        // The package has no record of these tasks (DB wiped) and we can't
        // rebuild durable URLs here, so surface as failed for a manual retry.
        await _failBook(itemId, cause: 'Interrupted download');
      } else {
        // Still in flight: leave it; updates + resumeFromBackground finish it.
        _emitBookProgress(itemId, p);
      }
    }
  }

  /// [byUser] marks a deliberate removal: the auto-download planners then
  /// leave this item alone until a manual download, or a play with
  /// download-on-stream on, brings it back - see [downloadItem].
  Future<void> deleteDownload(
    String itemId, {
    bool skipStopCheck = false,
    bool byUser = false,
  }) async {
    // If this is still downloading or waiting for a slot, cancel it (which
    // cleans up partial files and the background tasks) rather than deleting.
    // cancelDownload() drops the record itself, so this path is already instant.
    if (_pending.containsKey(itemId) || _queue.any((q) => q.itemId == itemId)) {
      cancelDownload(itemId);
      return;
    }

    final info = _downloads[itemId];
    if (info == null) return;

    // Drop the record before any of the I/O, not after. The registry is what the
    // Downloads screen renders from (it reads `downloadedItems` live, not a
    // cached copy), so leaving the entry in place kept the row on screen - and in
    // select-all - for the whole walk: thousands of unlinks, a directory prune
    // and a registry rewrite. Unlinking first and updating after made a delete
    // look like it had done nothing until it finished.
    _downloads.remove(itemId);
    notifyListeners();

    if (byUser && _autoDownloadBlocked.add(itemId)) {
      // [byUser] marks a deliberate removal: the auto-download planners then
      // leave this item alone until a manual download, or a play with
      // download-on-stream on, brings it back - see [downloadItem].
      debugPrint(
        '[Download] $itemId removed by the user - auto-download leaves it alone from now on',
      );
      await _saveAutoDownloadBlocks();
    }

    // Stop playback if this item is currently playing to avoid crashes. An
    // episode key has to match the playing episode, not just its show:
    // matching on the show alone stopped whatever was playing whenever
    // another episode of the same podcast was deleted.
    if (!skipStopCheck) {
      final player = AudioPlayerService();
      final playingId = player.currentItemId;
      final playingKey = playingId == null
          ? null
          : player.currentEpisodeId == null
          ? playingId
          : '$playingId-${player.currentEpisodeId}';
      if (playingKey == itemId) {
        await player.stop();
      }
    }

    final sharedPaths = <String>{
      for (final e in _downloads.entries)
        if (e.key != itemId) ...e.value.localPaths,
    };
    // When the book's own folder is ours and the block below removes it, that
    // single unlink already takes every file under it: a SAF tree folder drops
    // its whole subtree, and _cleanupBookDir recurses. So anything inside it is
    // skipped here - otherwise a full book is hundreds of channel round trips
    // (one FileDownloader().uri.deleteFile per file) for nothing, which is what
    // made deletes sit there for a moment.
    final dirPath = info.localDirPath;
    final dirCovers = dirPath != null && !_dirSharedWithOther(dirPath, itemId);
    for (final path in info.localPaths) {
      if (sharedPaths.contains(path)) continue;
      if (dirCovers && _isUnderDir(path, dirPath)) continue;
      try {
        if (isContentUri(path)) {
          await FileDownloader().uri.deleteFile(Uri.parse(path));
        } else {
          final file = File(path);
          // Async delete: a full book is thousands of files, and the blocking
          // deleteSync() would freeze the UI for the whole deletion.
          if (await file.exists()) await file.delete();
        }
      } catch (_) {}
    }

    // Remove the download directory (new-style path from DownloadInfo, or
    // legacy UUID path). Both go through _cleanupBookDir so the whole
    // `audiobooks/<Author>/<Title>` nesting collapses instead of leaving the
    // Author (and book) folder behind.
    try {
      if (dirPath != null && _dirSharedWithOther(dirPath, itemId)) {
        // Other books still have files here: only this book's files go.
      } else if (dirPath != null && isContentUri(dirPath)) {
        // SAF book folder: one unlink takes the whole subtree.
        try {
          await FileDownloader().uri.deleteFile(Uri.parse(dirPath));
        } catch (_) {}
        // Then collapse the folder itself and any ancestor it leaves empty.
        // UriUtils has no directory-listing API, so emptiness can't be proven
        // from Dart - and deleting a non-empty SAF folder takes the whole
        // subtree, i.e. every other book by the same author. Native does the
        // list-then-delete per level instead, and stops at the first folder
        // that still holds something.
        await _pruneSafBookDirs(info);
      } else if (dirPath != null && Directory(dirPath).existsSync()) {
        await _removeOwnDir(Directory(dirPath));
      } else if (AppPlatform.isWindows) {
        // No folders named by id were ever made here.
      } else {
        final base = Directory(await downloadBasePath);
        await _cleanupBookDir(dirPath, itemId, stopAt: base);
        // Legacy fallback: UUID-based directory.
        await _cleanupBookDir('${base.path}/$itemId', itemId, stopAt: base);
        // The hidden marker mirror `audiobooks/.absorb/<Author>/<Title>` is a
        // sibling tree of its own, so it needs pruning separately.
        final mirror = _nestedAudioDir(info.author, info.title ?? itemId)
            .replaceFirst(
              '$audiobooksSubdir/',
              '$audiobooksSubdir/$absorbMetaDir/',
            );
        await _cleanupBookDir('${base.path}/$mirror', itemId, stopAt: base);
      }
    } catch (_) {}

    try {
      final internalBase = await _internalBasePath;
      // The cached cover is deliberately KEPT. It is a few hundred KB, keyed per
      // item, and it is the only cover source when the server is unreachable -
      // getCoverUrl() falls back to it whenever _api is null or the app is
      // offline. Deleting the audio must not delete the artwork: blanking the
      // cover here is what turned cards into title placeholders after a delete,
      // and on a cold start (no session loaded yet) it never recovered on its
      // own. _cacheCover overwrites this exact path on the next download, so a
      // stale cover is always replaced rather than shown forever.
      // Only the interrupted-write leftover goes.
      final stalePart = File('$internalBase/$itemId/cover.jpg.part');
      if (await stalePart.exists()) await stalePart.delete();
    } catch (e) {
      debugPrint('[Download] cover cleanup failed: $e');
    }

    // Drop the offline ebook copy too, unless the reader has a claim on it.
    if (!_keptEbooks.containsKey(itemId)) await deleteCachedEbook(itemId);

    if (!_keptEbooks.containsKey(itemId)) _origins.remove(itemId);
    await _save();
  }

  void cancelDownload(String itemId) {
    // Drop it from the waiting queue if it never started.
    _queue.removeWhere((q) => q.itemId == itemId);

    // Flag so an in-flight _executeDownload bails before enqueueing, and so a
    // book mid-resolution doesn't leak an active slot.
    _cancelledIds.add(itemId);

    final p = _pending[itemId];
    if (p != null && !p.finalizing) {
      p.cancelled = true;
      // Ask the package to cancel any live tasks, then clean up ourselves. We do
      // NOT wait for the package's `canceled` update: it never fires for tasks
      // the package no longer tracks (e.g. records left over after an app
      // update), which would leak the slot and wedge the whole queue.
      final ids = [for (int i = 0; i < p.trackCount; i++) _taskId(itemId, i)];
      unawaited(FileDownloader().cancelTasksWithIds(ids));
      unawaited(
        _handleCanceled(itemId),
      ); // frees the slot + processes the queue
    } else {
      _activeDownloadIds.remove(itemId);
    }

    // Drop a companion ebook the fire-and-forget fetch may have already
    // landed, so a cancelled download doesn't orphan it. A copy the reader
    // kept stays: cancelling a download must not take that claim away.
    if (!_keptEbooks.containsKey(itemId)) {
      unawaited(deleteCachedEbook(itemId));
    }

    // Instant UI feedback (cleanup paths also notify).
    _downloads.remove(itemId);
    notifyListeners();
  }

  // ── Pause / resume ──

  /// Surfaces [itemId] as paused: frees its download slot and updates the
  /// Downloads screen entry.
  void _markPaused(String itemId, _PendingBook p) {
    _activeDownloadIds.remove(itemId);
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.paused,
      progress: p.overallProgress,
      title: p.title,
      author: p.author,
      coverUrl: p.coverUrl,
      libraryId: p.libraryId,
    );
  }

  /// Returns the package's task objects for [itemId], filtered to [statuses].
  /// Used to pause/resume exactly the tracks of one book instead of the whole
  /// downloader.
  Future<List<DownloadTask>> _itemTasks(
    String itemId,
    Set<TaskStatus> statuses,
  ) async {
    final result = <DownloadTask>[];
    try {
      final records = await FileDownloader().database.allRecords();
      for (final r in records) {
        final meta = _decodeMeta(r.task.metaData);
        if (meta == null || meta.$1 != itemId) continue;
        if (!statuses.contains(r.status)) continue;
        final task = r.task;
        if (task is DownloadTask) result.add(task);
      }
    } catch (_) {}
    return result;
  }

  /// Pauses a running download natively: the package keeps every partial file
  /// and the task record, so [resumeDownload] continues from the same byte
  /// range without re-downloading tracks that already finished. Releases the
  /// download slot and surfaces the item in [pausedDownloads].
  Future<void> pauseDownload(String itemId) async {
    final p = _pending[itemId];
    if (p == null || p.finalizing || p.paused) return;
    p.paused = true;
    await _persistPending();

    final tasks = await _itemTasks(itemId, {
      TaskStatus.running,
      TaskStatus.enqueued,
      TaskStatus.waitingToRetry,
    });
    if (tasks.isNotEmpty) {
      try {
        await FileDownloader().pauseAll(tasks: tasks);
      } catch (_) {}
    } else {
      // Nothing live to pause (e.g. paused between enqueues): cancel any
      // leftovers so the slot frees; resume falls back to a normal download.
      unawaited(_cancelSiblings(itemId, p));
    }

    _markPaused(itemId, p);
    notifyListeners();
    unawaited(_processQueue());
  }

  /// Resumes a paused download, continuing the paused package tasks where they
  /// left off. Falls back to a fresh [downloadItem] run if the package has no
  /// paused records left (e.g. they were cleared between sessions).
  Future<void> resumeDownload(String itemId, {required ApiService api}) async {
    final p = _pending[itemId];
    if (p == null || !p.paused) return;
    p.paused = false;
    await _persistPending();

    final tasks = await _itemTasks(itemId, {TaskStatus.paused});
    if (tasks.isEmpty) {
      // Package has no paused records to continue from: try a clean restart.
      // Drop the stale paused marker first so downloadItem isn't blocked by it.
      _pending.remove(itemId);
      await _persistPending();
      final err = await downloadItem(
        api: api,
        itemId: p.itemId,
        title: p.title,
        author: p.author,
        coverUrl: p.coverUrl,
        episodeId: p.episodeId,
        libraryId: p.libraryId,
        selectedChapters: p.selectedChapters,
      );
      if (err != null) {
        // Couldn't restart (e.g. Wi-Fi-only while offline): put it back, paused.
        _pending[itemId] = p..paused = true;
        await _persistPending();
        _markPaused(itemId, p);
        notifyListeners();
      }
      return;
    }

    _activeDownloadIds.add(itemId);
    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloading,
      progress: p.overallProgress,
      title: p.title,
      author: p.author,
      coverUrl: p.coverUrl,
      libraryId: p.libraryId,
    );
    notifyListeners();
    unawaited(FileDownloader().resumeAll(tasks: tasks));
  }

  // ── Per-track management for completed downloads ──

  /// Lists every audio file of a completed download, index-aligned with
  /// [DownloadInfo.localPaths] / `sessionData['audioTracks']`.
  List<LocalTrackInfo> getLocalTracks(String itemId) {
    final info = _downloads[itemId];
    if (info == null || info.status != DownloadStatus.downloaded) {
      return const [];
    }
    final tracks = <Map<String, dynamic>>[];
    List<double>? starts;
    if (info.sessionData != null) {
      try {
        final s = jsonDecode(info.sessionData!) as Map<String, dynamic>;
        tracks.addAll(
          (s['audioTracks'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
              const [],
        );
        starts = (s['trackStartOffsets'] as List<dynamic>?)
            ?.map((e) => (e as num).toDouble())
            .toList();
      } catch (_) {}
    }
    final result = <LocalTrackInfo>[];
    double cumulative = 0;
    for (int i = 0; i < info.localPaths.length; i++) {
      final path = info.localPaths[i];
      final meta = i < tracks.length ? tracks[i] : null;
      final metaFile = meta?['metadata'];
      var title = metaFile is Map<String, dynamic>
          ? (metaFile['filename'] as String? ?? '')
          : '';
      if (title.isEmpty && !isContentUri(path)) {
        title = path.split(RegExp(r'[\\/]')).last;
      }
      final duration = (meta?['duration'] as num?)?.toDouble() ?? 0;
      final absStart = (starts != null && i < starts.length)
          ? starts[i]
          : cumulative;
      int size = 0;
      bool exists = false;
      bool saf = isContentUri(path);
      DateTime? downloadedAt;
      if (!saf) {
        try {
          final file = File(path);
          exists = file.existsSync();
          if (exists) {
            size = file.lengthSync();
            downloadedAt = file.lastModifiedSync();
          }
        } catch (_) {}
      } else {
        exists = true;
      }
      result.add(
        LocalTrackInfo(
          index: i,
          path: path,
          title: title.isEmpty ? 'Track ${i + 1}' : title,
          sizeBytes: size,
          exists: exists,
          durationSeconds: duration,
          absoluteStart: absStart,
          downloadedAt: downloadedAt,
        ),
      );
      cumulative += duration;
    }
    return result;
  }

  /// Time ranges of the *real* downloaded files of [itemId], aligned to
  /// [DownloadInfo.localPaths] (built through [getLocalTracks], which does the
  /// alignment and the existence check). Saved-chapter math must use this — the
  /// persisted session's original track list can drift from what actually
  /// landed on disk (failed/trimmed files), which would badge chapters as saved
  /// that have no audio file behind them.
  List<({double start, double end})> _realTrackRanges(String itemId) {
    final ranges = <({double start, double end})>[];
    for (final t in getLocalTracks(itemId)) {
      if (!t.exists || t.durationSeconds <= 0) continue;
      ranges.add((
        start: t.absoluteStart,
        end: t.absoluteStart + t.durationSeconds,
      ));
    }
    return ranges;
  }

  /// Boundary snapping used by both the download resolver and the saved-chapter
  /// math: chapter markers occasionally overshoot the next chapter's start by a
  /// few hundred ms (frame padding / trailing silence), which would make the
  /// strict overlap rule drag the *next* chapter's file into the download. Such
  /// a tiny overshoot is snapped back to the neighbour start; multi-second
  /// overlaps are kept.
  static const double _chapterBoundarySnapSeconds = 3;

  /// Effective end of the chapter at [ci] in [chapters], with the boundary snap
  /// from [_chapterBoundarySnapSeconds] applied. Falls back to the next
  /// chapter's start (open-ended for the last) when `end` is missing, so a
  /// marker is never treated as empty.
  static double _effectiveChapterEnd(List<dynamic> chapters, int ci) {
    final ch = chapters[ci] as Map<String, dynamic>;
    final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
    var chEnd = (ch['end'] as num?)?.toDouble() ?? 0;
    if (chEnd <= chStart) {
      chEnd = ci + 1 < chapters.length
          ? (((chapters[ci + 1] as Map<String, dynamic>)['start'] as num?)
                    ?.toDouble() ??
                double.infinity)
          : double.infinity;
    }
    if (ci + 1 < chapters.length) {
      final nextStart =
          (chapters[ci + 1] as Map<String, dynamic>)['start'] as num? ?? 0;
      if (nextStart > 0 &&
          chEnd > nextStart &&
          chEnd - nextStart <= _chapterBoundarySnapSeconds) {
        chEnd = nextStart.toDouble();
      }
    }
    return chEnd;
  }

  /// When the download used the 1:1 layout (one file per chapter), saved
  /// chapters are exactly the persisted full-book chapter indices — no
  /// time-overlap guessing, so a boundary overshoot can never phantom-mark a
  /// neighbour chapter. Returns null when the session wasn't 1:1 or the
  /// caller's [chapters] list doesn't match the one the download's session
  /// carries (indexes would then not align).
  Set<int>? _savedChaptersFromSession(
    Map<String, dynamic> session,
    List<dynamic> chapters,
  ) {
    if (session['tracksAreChapters'] != true) return null;
    final stored = session['downloadedChapters'] as List<dynamic>?;
    final sessionChapters = session['chapters'] as List<dynamic>?;
    if (stored == null || sessionChapters == null) return null;
    if (sessionChapters.length != chapters.length) return null;
    final result = <int>{};
    for (final c in stored) {
      final ci = (c as num).toInt();
      if (ci >= 0 && ci < chapters.length) result.add(ci);
    }
    return result;
  }

  /// Indices of [chapters] already covered by a completed download of
  /// [itemId]. The picker grey them out and keeps them when re-downloading.
  /// Mirrors the overlap rule in [_resolveSelectedTracks].
  Set<int> downloadedChapterIndices(String itemId, List<dynamic> chapters) {
    final result = <int>{};
    if (chapters.isEmpty || !isDownloaded(itemId)) return result;
    final info = _downloads[itemId];
    final src = info?.sessionData;
    if (src != null) {
      try {
        final exact = _savedChaptersFromSession(
          jsonDecode(src) as Map<String, dynamic>,
          chapters,
        );
        if (exact != null) return exact;
      } catch (_) {}
    }
    final tracks = getLocalTracks(itemId);
    if (tracks.isEmpty) return result;
    for (int ci = 0; ci < chapters.length; ci++) {
      final ch = chapters[ci] as Map<String, dynamic>;
      final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
      final chEnd = _effectiveChapterEnd(chapters, ci);
      for (final t in tracks) {
        if (t.durationSeconds <= 0) continue;
        final fileStart = t.absoluteStart;
        final fileEnd = fileStart + t.durationSeconds;
        if (chStart < fileEnd && chEnd > fileStart) {
          result.add(ci);
          break;
        }
      }
    }
    return result;
  }

  /// Number of chapters already saved by a completed download vs the book's
  /// full chapter count, derived from the persisted playback session (no
  /// filesystem I/O). Returns null when the item isn't downloaded or the
  /// session has no chapter list.
  ///
  /// Uses the same chapter/track overlap rule as [downloadedChapterIndices]
  /// (and therefore [_resolveSelectedTracks]) so the count matches the picker.
  ({int saved, int total})? chapterDownloadCounts(String itemId) {
    final info = _downloads[itemId];
    if (info == null || info.status != DownloadStatus.downloaded) {
      _chapterCountCache.remove(itemId);
      return null;
    }
    final src = info.sessionData;
    // The result depends on the real files too, so the cache key covers both.
    final pathKey = info.localPaths.join('\u0000');
    final cached = _chapterCountCache[itemId];
    if (cached != null && cached.src == src && cached.paths == pathKey) {
      return (saved: cached.saved, total: cached.total);
    }
    if (src == null) return null;
    try {
      final session = jsonDecode(src) as Map<String, dynamic>;
      final chapters = session['chapters'] as List<dynamic>? ?? const [];
      if (chapters.isEmpty) return null;
      final exact = _savedChaptersFromSession(session, chapters);
      if (exact != null) {
        _chapterCountCache[itemId] = (
          src: src,
          paths: pathKey,
          saved: exact.length,
          total: chapters.length,
        );
        return (saved: exact.length, total: chapters.length);
      }
      // Chapter coverage is judged from the real files on disk (getLocalTracks
      // aligns to localPaths + existence), never from the session's original
      // track list, so a failed or trimmed file can't badge its chapter saved.
      final ranges = _realTrackRanges(itemId);
      var saved = 0;
      for (var ci = 0; ci < chapters.length; ci++) {
        final ch = chapters[ci] as Map<String, dynamic>;
        final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
        final chEnd = _effectiveChapterEnd(chapters, ci);
        for (final r in ranges) {
          if (chStart < r.end && chEnd > r.start) {
            saved++;
            break;
          }
        }
      }
      _chapterCountCache[itemId] = (
        src: src,
        paths: pathKey,
        saved: saved,
        total: chapters.length,
      );
      return (saved: saved, total: chapters.length);
    } catch (e) {
      debugPrint('[Download] chapterDownloadCounts failed for $itemId: $e');
      return null;
    }
  }

  /// Bytes the server will pull for [chapterSelection] of [itemId]'s audio,
  /// resolved exactly like the download itself: [_sessionShapedItem] reads the
  /// item's own track list (no play session opened, so nothing being streamed
  /// gets killed), then [_resolveSelectedTracks] narrows it to the same files
  /// the download will take. Used by the chapter picker to show a download's
  /// footprint before the user confirms. Null when the size can't be resolved.
  Future<int?> selectedChapterBytes(
      ApiService api, String itemId, List<int> chapterSelection) async {
    try {
      if (chapterSelection.isEmpty) return null;
      final session = await _sessionShapedItem(api, itemId, null);
      if (session == null) return null;
      final allTracks = session['audioTracks'] as List<dynamic>?;
      if (allTracks == null || allTracks.isEmpty) return null;
      final selected =
          _resolveSelectedTracks(allTracks, session, chapterSelection).tracks;
      var total = 0;
      for (final t in selected) {
        final meta = (t as Map<String, dynamic>)['metadata'] as Map<String, dynamic>?;
        final size = meta?['size'];
        if (size is num) total += size.toInt();
      }
      return total > 0 ? total : null;
    } catch (e) {
      debugPrint('[Download] Chapter size estimate failed for $itemId: $e');
      return null;
    }
  }

  /// Bytes the server will pull for one podcast episode (its whole audio file).
  /// Same lightweight read as [selectedChapterBytes]: the item's own track list,
  /// no play session opened. Used by the episode download confirm so a large
  /// episode's footprint is shown before the user commits. Null when it can't be
  /// resolved.
  Future<int?> episodeBytes(
      ApiService api, String apiItemId, String episodeId) async {
    try {
      final session = await _sessionShapedItem(api, apiItemId, episodeId);
      final tracks = session?['audioTracks'] as List<dynamic>?;
      if (tracks == null || tracks.isEmpty) return null;
      var total = 0;
      for (final t in tracks) {
        final meta =
            (t as Map<String, dynamic>)['metadata'] as Map<String, dynamic>?;
        final size = meta?['size'];
        if (size is num) total += size.toInt();
      }
      return total > 0 ? total : null;
    } catch (e) {
      debugPrint('[Download] Episode size estimate failed for $apiItemId/$episodeId: $e');
      return null;
    }
  }

  /// Chapters of [chapters] covered by a completed download of [itemId],
  /// computed from the persisted session's track ranges only — no filesystem
  /// I/O. Mirrors the overlap rule in [_resolveSelectedTracks] (and therefore
  /// [downloadedChapterIndices]); safe to call from hot card build paths where
  /// [downloadedChapterIndices]' file probing would be too heavy. Falls back
  /// to the file-aware variant when no session data is available.
  Set<int> downloadedChapterIndicesCached(
    String itemId,
    List<dynamic> chapters,
  ) {
    if (itemId.isEmpty || chapters.isEmpty || !isDownloaded(itemId)) {
      _chapterIndicesCache.remove(itemId);
      return const {};
    }
    final info = _downloads[itemId];
    final src = info?.sessionData;
    // The result depends on the real files too, so the cache key covers both.
    final pathKey = (info?.localPaths ?? const <String>[]).join('\u0000');
    final cached = _chapterIndicesCache[itemId];
    if (cached != null && cached.src == src && cached.paths == pathKey) {
      return cached.indices;
    }
    Set<int> result;
    if (src == null) {
      result = downloadedChapterIndices(itemId, chapters);
    } else {
      try {
        final session = jsonDecode(src) as Map<String, dynamic>;
        final exact = _savedChaptersFromSession(session, chapters);
        if (exact != null) {
          result = exact;
        } else {
          // Coverage is judged from the real files on disk (aligned to
          // localPaths + existence), never from the session's original track
          // list, so a missing file can't badge a chapter as saved.
          final ranges = _realTrackRanges(itemId);
          if (ranges.isEmpty) {
            result = downloadedChapterIndices(itemId, chapters);
          } else {
            final computed = <int>{};
            for (var ci = 0; ci < chapters.length; ci++) {
              final ch = chapters[ci] as Map<String, dynamic>;
              final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
              final chEnd = _effectiveChapterEnd(chapters, ci);
              for (final r in ranges) {
                if (chStart < r.end && chEnd > r.start) {
                  computed.add(ci);
                  break;
                }
              }
            }
            result = computed;
          }
        }
      } catch (e) {
        debugPrint(
          '[Download] downloadedChapterIndicesCached failed for $itemId: $e',
        );
        result = downloadedChapterIndices(itemId, chapters);
      }
    }
    _chapterIndicesCache[itemId] = (src: src, paths: pathKey, indices: result);
    return result;
  }

  /// Whether the currently-relevant unit should read as "saved":
  ///
  /// - Podcast episode ([episodeId] set): the episode key owns its download,
  ///   so the whole-item state is per-episode already.
  /// - Book with no chapter list (single-file): the plain item key.
  /// - Multi-chapter book ([chapters] + [chapterIndex]): only when the chapter
  ///   at [chapterIndex] is actually covered by the download — a partial album
  ///   download must not badge every chapter as saved.
  bool isCurrentChapterSaved({
    String? episodeId,
    required String itemId,
    List<dynamic> chapters = const [],
    int chapterIndex = -1,
  }) {
    if (itemId.isEmpty) return false;
    if (episodeId != null) return isDownloaded('$itemId-$episodeId');
    if (chapters.isEmpty || chapterIndex < 0) return isDownloaded(itemId);
    return downloadedChapterIndicesCached(
      itemId,
      chapters,
    ).contains(chapterIndex);
  }

  /// Deletes one audio file of a completed download and keeps the item's
  /// metadata consistent (trims `localPaths` + `sessionData.audioTracks` so
  /// offline playback maps 1:1). Deleting the last remaining track removes the
  /// whole download. SAF (content URI) tracks are removed per-file too, via the
  /// same helper [deleteDownload] uses.
  Future<void> deleteLocalTrack(String itemId, int index) =>
      deleteLocalTracks(itemId, [index]);

  /// Deletes several audio files of a completed download in one pass, trimming
  /// `localPaths` and the session's parallel arrays together and saving the
  /// registry once. [indices] may be in any order and may omit the removed
  /// neighbours; deleting every track still there removes the whole download.
  Future<void> deleteLocalTracks(String itemId, List<int> indices) async {
    final info = _downloads[itemId];
    if (info == null || info.status != DownloadStatus.downloaded) return;
    final total = info.localPaths.length;
    final remove = <int>{
      for (final i in indices)
        if (i >= 0 && i < total) i,
    };
    if (remove.isEmpty) return;
    if (remove.length >= total) {
      await deleteDownload(itemId, skipStopCheck: true, byUser: true);
      return;
    }

    for (final i in remove) {
      final path = info.localPaths[i];
      try {
        if (isContentUri(path)) {
          await FileDownloader().uri.deleteFile(Uri.parse(path));
        } else {
          final file = File(path);
          if (file.existsSync()) await file.delete();
        }
      } catch (_) {}
    }

    final newPaths = <String>[
      for (var i = 0; i < total; i++)
        if (!remove.contains(i)) info.localPaths[i],
    ];
    var newSession = info.sessionData;
    if (newSession != null) {
      try {
        final s = jsonDecode(newSession) as Map<String, dynamic>;
        for (final key in const [
          'audioTracks',
          'trackStartOffsets',
          'downloadedChapters',
        ]) {
          final list = s[key];
          if (list is List) {
            s[key] = <dynamic>[
              for (var i = 0; i < list.length; i++)
                if (!remove.contains(i)) list[i],
            ];
          }
        }
        newSession = jsonEncode(s);
      } catch (_) {}
    }

    _downloads[itemId] = DownloadInfo(
      itemId: itemId,
      status: DownloadStatus.downloaded,
      localPaths: newPaths,
      sessionData: newSession,
      title: info.title,
      author: info.author,
      coverUrl: info.coverUrl,
      localCoverPath: info.localCoverPath,
      localDirPath: info.localDirPath,
      libraryId: info.libraryId,
    );
    await _save();
    notifyListeners();
  }

  /// Deletes the audio tracks covered by [chapterIndices] (indices into
  /// [chapters]) of a downloaded [itemId]. Mirrors the chapter↔track overlap
  /// rule used at download time so removing one chapter only drops the files
  /// that actually belong to it; removing the last remaining track removes the
  /// whole download (same as [deleteLocalTrack]). Returns how many tracks were
  /// deleted (0 when nothing matched).
  Future<int> deleteDownloadChapters(
    String itemId,
    List<dynamic> chapters,
    List<int> chapterIndices,
  ) async {
    final info = _downloads[itemId];
    if (info == null ||
        info.status != DownloadStatus.downloaded ||
        chapters.isEmpty ||
        chapterIndices.isEmpty) {
      return 0;
    }
    final src = info.sessionData;
    if (src == null) {
      // Legacy single-file download: no session tracks to trim, so a
      // chapter-level removal clears the whole download.
      await deleteDownload(itemId, skipStopCheck: true, byUser: true);
      return info.localPaths.length;
    }
    var tracks = <int>{};
    try {
      final session = jsonDecode(src) as Map<String, dynamic>;
      final exact = _savedChaptersFromSession(session, chapters);
      if (exact != null) {
        // 1:1 layout: the persisted full-book indices are exactly the chapter
        // indices at the same local positions (the resolver stores the picked
        // files in order). Removing a chapter drops precisely its own file —
        // no time-overlap guessing, so a boundary overshoot can't take the
        // neighbour's file along.
        final stored =
            session['downloadedChapters'] as List<dynamic>? ?? const [];
        for (var local = 0; local < stored.length; local++) {
          if (chapterIndices.contains((stored[local] as num).toInt())) {
            tracks.add(local);
          }
        }
      } else {
        // Only real files on disk are trimmed — the session's original track
        // list can drift from what actually landed.
        final ranges = _realTrackRanges(itemId);
        if (ranges.isEmpty) {
          await deleteDownload(itemId, skipStopCheck: true, byUser: true);
          return info.localPaths.length;
        }
        for (final ci in chapterIndices) {
          if (ci < 0 || ci >= chapters.length) continue;
          final ch = chapters[ci] as Map<String, dynamic>;
          final chStart = (ch['start'] as num?)?.toDouble() ?? 0;
          final chEnd = _effectiveChapterEnd(chapters, ci);
          for (var i = 0; i < ranges.length; i++) {
            final r = ranges[i];
            if (chStart < r.end && chEnd > r.start) tracks.add(i);
          }
        }
      }
    } catch (_) {
      // Fall back to clearing the download when the session can't be parsed.
      await deleteDownload(itemId, skipStopCheck: true, byUser: true);
      return info.localPaths.length;
    }
    if (tracks.isEmpty) return 0;
    final ordered = tracks.toList()..sort((a, b) => b.compareTo(a));
    for (final t in ordered) {
      await deleteLocalTrack(itemId, t);
    }
    return ordered.length;
  }

  /// Items the user paused mid-download.
  List<DownloadInfo> get pausedDownloads => _downloads.values
      .where((d) => d.status == DownloadStatus.paused)
      .toList();

  /// Open an exported ebook at [uri] straight from SAF storage, returning a
  /// readable, seekable local path (`/proc/self/fd/<n>`) plus the held file
  /// descriptor, or null when the provider can't expose a real file (e.g. a
  /// cloud drive serving a pipe) so the caller falls back to a cached copy.
  /// The fd must be released with [closeSafEbookFd] when the reader closes.
  Future<({int fd, String path, int length})?> openSafEbookFd(String uri) async {
    if (!Platform.isAndroid || !isContentUri(uri)) return null;
    try {
      final res = await _storageChannel
          .invokeMethod<Map>('openSafFileDescriptor', {'uri': uri});
      if (res == null) return null;
      final fd = (res['fd'] as num?)?.toInt();
      final path = res['path'] as String?;
      final length = (res['length'] as num?)?.toInt();
      if (fd == null || path == null || length == null || length <= 0) {
        if (fd != null) await closeSafEbookFd(fd);
        return null;
      }
      return (fd: fd, path: path, length: length);
    } catch (_) {
      return null;
    }
  }

  Future<void> closeSafEbookFd(int fd) async {
    try {
      await _storageChannel.invokeMethod('closeSafFileDescriptor', {'fd': fd});
    } catch (_) {}
  }

  /// Positional read of a held SAF descriptor ([fd]) at [offset]. Returns the
  /// bytes read (empty at/after EOF), or null on failure. This is the direct
  /// read path: the descriptor stays seekable, so readers can index and stream
  /// an exported book without it ever being copied to app storage.
  Future<Uint8List?> readSafEbookFd(int fd, int offset, int count) async {
    try {
      return await _storageChannel.invokeMethod<Uint8List>(
          'readSafFileDescriptor', {'fd': fd, 'offset': offset, 'count': count});
    } catch (_) {
      return null;
    }
  }

  /// Copy an exported ebook ([uri], a `content://` document) out of SAF into a
  /// real app-private file at [destPath], because not every provider's
  /// descriptor can be read in place. Returns true when the copy landed.
  Future<bool> materializeSafFile(String uri, String destPath) async {
    if (!Platform.isAndroid || !isContentUri(uri)) return false;
    try {
      final len = await _storageChannel.invokeMethod<num>(
          'materializeSafFile', {'uri': uri, 'destPath': destPath});
      return len != null && len > 0;
    } catch (_) {
      return false;
    }
  }
}

/// A book the reader can open, plus how to release it. [source] is the
/// random-access byte source the readers serve; [file] is set when a real file
/// backs it (a plain export path, the reader cache, or a transient copy). Only
/// callers that need an actual [File] (the CBZ unpacker) rely on [file].
class EbookOpenSource {
  EbookOpenSource(
    this.source, {
    this.file,
    this.deleteOnRelease = false,
    this.fromExport = false,
    this.streaming = false,
  });

  final BookSource source;
  final File? file;

  /// A transient app-private copy that [release] deletes when the reader closes.
  final bool deleteOnRelease;

  /// Whether the bytes came from the user's exported copy rather than the
  /// reader cache.
  final bool fromExport;

  /// Whether the bytes are read on demand straight from the server (HTTP Range)
  /// rather than from a local file. Nothing is persisted, so callers must not
  /// register it for offline.
  final bool streaming;

  /// Whether this source owns a transient temp file that [release] deletes.
  /// Callers must still call [release] for *every* source when the reader
  /// closes (an fd- or HTTP-backed source holds a descriptor/client that must be
  /// closed); this flag only says whether that also removes a temp file.
  bool get isTransient => deleteOnRelease;

  Future<void> release() async {
    await source.close();
    if (deleteOnRelease) {
      final f = file;
      if (f != null) {
        try {
          if (f.existsSync()) await f.delete();
        } catch (_) {}
      }
    }
  }
}

/// [BookSource] over a held Android SAF descriptor, read positionally through
/// the native side. The descriptor opened by SAF stays seekable, unlike a
/// re-opened `/proc/self/fd` path, so a reader can index and stream an exported
/// book without the app ever copying it into its own storage.
class FdBookSource implements BookSource {
  FdBookSource(this._dl, this._fd, this._length);

  final DownloadService _dl;
  final int _fd;
  final int _length;

  @override
  Future<int> length() async => _length;

  @override
  Future<Uint8List> read(int offset, int count) async {
    if (count <= 0 || offset < 0 || offset >= _length) return Uint8List(0);
    final n = count < _length - offset ? count : _length - offset;
    return await _dl.readSafEbookFd(_fd, offset, n) ?? Uint8List(0);
  }

  @override
  Future<void> close() => _dl.closeSafEbookFd(_fd);
}

/// Resolve how to open [itemId]'s [ebookFile]. Prefers an already-exported copy
/// - read straight from the user's download folder (a plain path, or on Android
/// a held SAF descriptor) so opening a saved book never makes a second copy -
/// and otherwise falls back to the app's reader cache, downloading it if needed.
/// The caller must always [EbookOpenSource.release] the source when the reader
/// closes: even a non-[EbookOpenSource.isTransient] one still holds an open file
/// descriptor or HTTP client. Pass [needFile] when the caller needs a real
/// [File] (the CBZ unpacker), which forces a copy instead of an fd-backed read.
Future<EbookOpenSource> resolveEbookOpenSource(
  ApiService api,
  String itemId,
  Map<String, dynamic> ebookFile,
  String title, {
  bool needFile = false,
  bool offline = false,
}) async {
  final local =
      await resolveLocalEbookSource(itemId, ebookFile, needFile: needFile);
  if (local != null) return local;
  if (offline) {
    // Nothing on the device at all: say so instead of waiting on requests
    // that can only fail out here.
    throw StateError(
        'the book is not on this device and the server is unreachable');
  }
  // Nothing local: stream the book from the server over HTTP Range so it opens
  // without downloading it whole. Only EPUB genuinely streams - epub.js fetches
  // zip sections on demand. foliate-js (MOBI/AZW3/FB2/CBZ) downloads the whole
  // file to a Blob before parsing, so streaming it would re-transfer the book
  // on every open with no cached copy - strictly worse than caching once. It is
  // also skipped when the caller needs a real [File] (the CBZ unpacker) or when
  // the server doesn't honour Range (then we cache a copy as before).
  if (!needFile && ebookExtFromFile(ebookFile) == '.epub') {
    final streamed = await _tryStreamingSource(api, itemId, ebookFile);
    if (streamed != null) return streamed;
  }
  final cached = await fetchEbookToCache(api, itemId, ebookFile, title);
  return EbookOpenSource(FileBookSource(cached), file: cached);
}

/// Opens [itemId]'s [ebookFile] as an HTTP Range source straight from the
/// server, or null when the item has no file id or the server doesn't honour
/// Range (so the caller caches instead).
Future<EbookOpenSource?> _tryStreamingSource(
  ApiService api,
  String itemId,
  Map<String, dynamic> ebookFile,
) async {
  final ino = ebookFile['ino']?.toString();
  if (ino == null || ino.isEmpty) {
    debugPrint('[EbookReader] stream skipped item=$itemId: ebookFile has no ino');
    return null;
  }
  final url = api.buildFileUrl(itemId, ino);
  final source = await HttpRangeBookSource.open(url, headers: api.mediaHeaders);
  if (source == null) {
    debugPrint('[EbookReader] stream unavailable item=$itemId ino=$ino');
    return null;
  }
  try {
    final length = await source.length();
    // Persist the fetched blocks to disk (bounded by the 流式缓存 setting) so
    // flipping back through pages doesn't re-download them. With that setting off
    // the cache is null and the book still streams, just without persistence.
    final cache = await EbookStreamCache.open(itemId, ebookFile);
    final effective =
        cache == null ? source : CachingBookSource(source, cache, length);
    return EbookOpenSource(effective, streaming: true);
  } catch (e) {
    // The stream is open (holds an http.Client); a failure building the cache
    // must release it and report "no stream" so the caller falls back to
    // caching the file rather than leaking the client and aborting the open.
    debugPrint('[EbookReader] stream setup failed item=$itemId ino=$ino: $e');
    await source.close();
    return null;
  }
}

/// An [EbookOpenSource] already on the device for [itemId]'s [ebookFile] - the
/// exported copy (read in place) when there is one, else the reader cache -
/// without downloading anything. Null when the ebook isn't available locally.
/// Used where a caller would rather stream/fall back than force a download.
Future<EbookOpenSource?> resolveLocalEbookSource(
  String itemId,
  Map<String, dynamic> ebookFile, {
  bool needFile = false,
}) async {
  final exported =
      await _openExportedEbook(itemId, ebookFile, needFile: needFile);
  if (exported != null) return exported;
  final cached = await ebookCacheFileFor(itemId, ebookFile);
  if (cached.existsSync() && await cached.length() > 0) {
    return EbookOpenSource(FileBookSource(cached), file: cached);
  }
  return null;
}

/// Open [itemId]'s [ebookFile] straight from its exported copy: a plain path
/// used as-is, or on Android a held SAF descriptor read positionally with no
/// copy (falling back to a transient app-private copy the reader deletes on
/// close when the descriptor can't be read in place). Deletes any redundant
/// reader cache for the same version first, so the exported copy stays the only
/// permanent one. Null when the item has no usable export.
Future<EbookOpenSource?> _openExportedEbook(
  String itemId,
  Map<String, dynamic> ebookFile, {
  bool needFile = false,
}) async {
  final dl = DownloadService();
  try {
    final refs = await dl.savedEbookVersionRefs(itemId);
    final uri = refs[ebookVersionKey(ebookFile)]?.uri;
    if (uri != null && uri.isNotEmpty) {
      if (!isContentUri(uri)) {
        final f = File(uri);
        if (f.existsSync() && await f.length() > 0) {
          await deleteCachedEbookVersion(itemId, ebookFile);
          return EbookOpenSource(FileBookSource(f), file: f, fromExport: true);
        }
      } else {
        // Direct read: keep the SAF descriptor open and read bytes at an offset
        // through the native side. Verify it reads at both ends before trusting
        // it (a descriptor that reads linearly from the start would break the
        // zip server's end-of-central-directory scan).
        if (!needFile) {
          final opened = await dl.openSafEbookFd(uri);
          if (opened != null) {
            if (await _fdReadable(dl, opened.fd, opened.length)) {
              debugPrint('[EbookReader] export direct fd=${opened.fd} '
                  'bytes=${opened.length}');
              await deleteCachedEbookVersion(itemId, ebookFile);
              return EbookOpenSource(
                  FdBookSource(dl, opened.fd, opened.length),
                  fromExport: true);
            }
            debugPrint('[EbookReader] export fd=${opened.fd} not readable, '
                'copying');
            await dl.closeSafEbookFd(opened.fd);
          }
        }
        // Fallback: materialize a transient app-private copy the reader deletes
        // on close, so nothing permanent is duplicated beside the export.
        final dir = await getTemporaryDirectory();
        final ext = ebookExtFromFile(ebookFile);
        final ino = ebookVersionKey(ebookFile);
        final safeId = safeEbookPathSegment(itemId);
        final safeIno = safeEbookPathSegment(ino);
        final safeExt = ext.isEmpty
            ? ''
            : '.${safeEbookPathSegment(ext.replaceFirst('.', ''))}';
        final dest = File(
            '${dir.path}/absorb_reader/$safeId${ino.isEmpty ? '' : '.$safeIno'}$safeExt');
        final ok = await dl.materializeSafFile(uri, dest.path);
        debugPrint('[EbookReader] export copy=$ok path=${dest.path}');
        if (ok) {
          await deleteCachedEbookVersion(itemId, ebookFile);
          return EbookOpenSource(FileBookSource(dest),
              file: dest, deleteOnRelease: true, fromExport: true);
        }
      }
    }
  } catch (_) {}
  return null;
}

/// Whether the held descriptor reads correctly at both ends and returns to the
/// start consistently - what the zip and foliate readers require.
Future<bool> _fdReadable(DownloadService dl, int fd, int length) async {
  try {
    if (length <= 0) return false;
    if (length < 64) {
      return (await dl.readSafEbookFd(fd, 0, 1))?.isNotEmpty ?? false;
    }
    final head = await dl.readSafEbookFd(fd, 0, 32);
    final tail = await dl.readSafEbookFd(fd, length - 32, 32);
    if (head == null || head.length != 32 || tail == null || tail.length != 32) {
      return false;
    }
    final head2 = await dl.readSafEbookFd(fd, 0, 32);
    if (head2 == null || head2.length != 32) return false;
    for (var i = 0; i < 32; i++) {
      if (head[i] != head2[i]) return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}
