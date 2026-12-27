import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'bookorbit_mapper.dart';
import 'narrated_books.dart';
import 'scoped_prefs.dart';

/// One session as the book's activity card lists it.
class BookActivityRow {
  final int? at;
  final double seconds;

  /// Percent of the book the session ended at, when it is known.
  final double? reached;
  final String? format;
  final bool reading;
  const BookActivityRow({this.at, required this.seconds, this.reached, this.format, this.reading = false});

  Map<String, dynamic> toJson() => {'a': at, 's': seconds, 'r': reached, 'f': format, 'rd': reading};

  static BookActivityRow fromJson(Map<String, dynamic> j) => BookActivityRow(
        at: (j['a'] as num?)?.toInt(),
        seconds: (j['s'] as num?)?.toDouble() ?? 0,
        reached: (j['r'] as num?)?.toDouble(),
        format: j['f'] as String?,
        reading: j['rd'] == true,
      );
}

/// A book's own activity, summed up the way BookOrbit's "Your reading" card
/// does it: totals, how far the latest session got, minutes per day and the
/// latest few sessions.
class BookActivity {
  final int sessions;
  final double seconds;

  /// Percent reached by the latest session that recorded one.
  final double? progress;
  final int? lastAt;
  final Map<String, double> minutesByDay;
  final List<BookActivityRow> recent;
  const BookActivity({
    required this.sessions,
    required this.seconds,
    this.progress,
    this.lastAt,
    this.minutesByDay = const {},
    this.recent = const [],
  });

  double get avgSeconds => sessions == 0 ? 0 : seconds / sessions;

  static const int _rows = 5;

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// From BookOrbit's own reading log, whose summary covers every session
  /// even when the page holds only the latest.
  static BookActivity fromBookOrbit(Map<String, dynamic> log) {
    final stats = log['stats'] as Map? ?? const {};
    final days = <String, double>{};
    for (final d in (stats['dailySummary'] as List<dynamic>? ?? const []).whereType<Map>()) {
      final day = d['day'] as String?;
      if (day != null) days[day] = (d['totalMinutes'] as num?)?.toDouble() ?? 0;
    }
    final items = (log['items'] as List<dynamic>? ?? const []).whereType<Map>();
    return BookActivity(
      sessions: (stats['totalSessions'] as num?)?.toInt() ?? 0,
      seconds: (stats['totalSeconds'] as num?)?.toDouble() ?? 0,
      progress: (stats['latestEndProgress'] as num?)?.toDouble(),
      lastAt: BookOrbitMapper.ms(stats['lastSessionAt']),
      minutesByDay: days,
      recent: [
        for (final s in items.take(_rows))
          BookActivityRow(
            at: BookOrbitMapper.ms(s['startedAt']),
            seconds: (s['durationSeconds'] as num?)?.toDouble() ?? 0,
            reached: (s['endProgress'] as num?)?.toDouble(),
            format: s['format'] as String?,
            reading: s['sessionType'] == 'read' ||
                (s['sessionType'] == null && !BookOrbitMapper.isAudioFormat(s['format'] as String?)),
          ),
      ],
    );
  }

  /// From Audiobookshelf listening sessions, newest first. A session's own
  /// length is the book's; [bookSeconds] stands in where the server kept none
  /// (an EPUB's narration is sized as the ebook, at zero).
  static BookActivity fromSessions(List<Map<String, dynamic>> sessions, {double? bookSeconds}) {
    var total = 0.0;
    int? last;
    double? progress;
    final days = <String, double>{};
    final rows = <BookActivityRow>[];
    for (final s in sessions) {
      final seconds = (s['timeListening'] as num?)?.toDouble() ?? 0;
      total += seconds;
      final started = (s['startedAt'] as num?)?.toInt();
      final at = (s['updatedAt'] as num?)?.toInt() ?? started;
      if (at != null && (last == null || at > last)) last = at;
      final when = started ?? at;
      final day = s['date'] as String? ??
          (when == null ? null : dayKey(DateTime.fromMillisecondsSinceEpoch(when)));
      if (day != null) days[day] = (days[day] ?? 0) + seconds / 60;
      final reading = s['mediaPlayer'] == ApiService.readingMediaPlayer;
      final own = (s['duration'] as num?)?.toDouble() ?? 0;
      final length = own > 0 ? own : (bookSeconds ?? 0);
      final position = (s['currentTime'] as num?)?.toDouble();
      final reached = reading || length <= 0 || position == null
          ? null
          : (position / length * 100).clamp(0.0, 100.0);
      progress ??= reached;
      if (rows.length < _rows) {
        rows.add(BookActivityRow(at: when, seconds: seconds, reached: reached, reading: reading));
      }
    }
    return BookActivity(
      sessions: sessions.length,
      seconds: total,
      progress: progress,
      lastAt: last,
      minutesByDay: days,
      recent: rows,
    );
  }

  Map<String, dynamic> toJson() => {
        'n': sessions,
        's': seconds,
        'p': progress,
        'l': lastAt,
        'd': minutesByDay,
        'r': [for (final r in recent) r.toJson()],
      };

  static BookActivity fromJson(Map<String, dynamic> j) => BookActivity(
        sessions: (j['n'] as num?)?.toInt() ?? 0,
        seconds: (j['s'] as num?)?.toDouble() ?? 0,
        progress: (j['p'] as num?)?.toDouble(),
        lastAt: (j['l'] as num?)?.toInt(),
        minutesByDay: {
          for (final e in ((j['d'] as Map?) ?? const {}).entries)
            '${e.key}': (e.value as num?)?.toDouble() ?? 0,
        },
        recent: (j['r'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(BookActivityRow.fromJson)
            .toList(),
      );
}

/// One other user's standing on a book, from the admin scan.
class BookUserStat {
  final String username;
  final double progress;
  final bool finished;
  final int? finishedAt;

  /// When this user's progress on the item last moved. Cached alongside the
  /// total so a later visit can tell, without fetching anything heavy, that
  /// their sessions haven't changed.
  final int lastUpdate;
  double seconds = 0;

  /// Missing on totals cached before it was stored.
  final String? userId;
  BookUserStat(this.username, this.progress, this.finished, this.finishedAt,
      this.lastUpdate, {this.userId});

  /// A progress row with nothing on it isn't listening.
  bool get listened => finished || progress > 0 || seconds > 0;

  bool isMe({String? id, String? username}) =>
      id != null && userId != null ? userId == id : this.username == username;

  Map<String, dynamic> toJson() => {
        'id': userId,
        'u': username,
        'p': progress,
        'f': finished,
        'fa': finishedAt,
        'lu': lastUpdate,
        's': seconds,
      };

  static BookUserStat fromJson(Map<String, dynamic> j) => BookUserStat(
        j['u'] as String? ?? '',
        (j['p'] as num?)?.toDouble() ?? 0,
        j['f'] == true,
        (j['fa'] as num?)?.toInt(),
        (j['lu'] as num?)?.toInt() ?? 0,
        userId: j['id'] as String?,
      )..seconds = (j['s'] as num?)?.toDouble() ?? 0;
}

/// Listening stats for one book (or podcast episode): the reader's own
/// sessions, and for admins a server-wide picture. Lives past any one sheet,
/// so the detail sheet can start the load the moment it opens and the stats
/// sheet finds the numbers ready, or already on their way.
class BookStats extends ChangeNotifier {
  final String itemId;
  final String? episodeId;
  BookStats(this.itemId, this.episodeId);

  bool loading = true;
  bool failed = false;

  /// Own sessions, newest first, as the server sent them.
  List<Map<String, dynamic>> sessions = const [];
  double mySeconds = 0;
  int mySessions = 0;
  int? myFirst;
  int? myLast;
  BookActivity? activity;

  bool isAdmin = false;
  bool serverLoading = false;
  bool serverWideLoaded = false;
  List<BookUserStat> users = [];

  /// Progress through the per-user session scan, for the wait message.
  int scanDone = 0;
  int scanTotal = 0;
  int? checkedAt;

  /// When the last full load finished, to skip a pointless repeat.
  DateTime? _loadedAt;
  Future<void>? _inFlight;

  String get cacheKey => episodeId != null
      ? 'bookStats_${itemId}_$episodeId'
      : 'bookStats_$itemId';

  List<BookUserStat> get listeners => users.where((u) => u.listened).toList();

  /// Everyone who listened except the signed-in account.
  int othersCount({String? id, String? username}) =>
      listeners.where((u) => !u.isMe(id: id, username: username)).length;

  /// The service mutates the fields above and calls this after each step.
  void bump() => notifyListeners();
}

class _UserSessionTotals {
  _UserSessionTotals(this.byItem, this.byEpisode, this.at);

  final Map<String, double> byItem;
  final Map<String, double> byEpisode;
  final DateTime at;
}

class BookStatsService {
  BookStatsService._();
  static final BookStatsService instance = BookStatsService._();

  static const Duration _freshFor = Duration(minutes: 5);
  static const Duration _userSessionsFreshFor = Duration(minutes: 5);

  final Map<String, BookStats> _books = {};
  final Map<String, _UserSessionTotals> _userSessionsCache = {};
  final Map<String, Future<_UserSessionTotals?>> _userSessionsInFlight = {};

  static String _key(String itemId, String? episodeId) =>
      episodeId != null ? '$itemId-$episodeId' : itemId;

  BookStats stats(String itemId, {String? episodeId}) =>
      _books.putIfAbsent(
          _key(itemId, episodeId), () => BookStats(itemId, episodeId));

  /// Load [itemId]'s stats unless they are fresh or already loading; a
  /// caller arriving mid-load simply waits on the same work.
  ///
  /// [loadServerWide] is false when only the book's own activity is needed
  /// (opening a detail sheet): the admin server-wide scan downloads every
  /// user's full session history (several MB), so it is deferred until the
  /// stats sheet or the "other listeners" list actually asks for it.
  Future<void> ensureLoaded(
    String itemId,
    ApiService api, {
    String? episodeId,
    required bool isAdmin,
    bool force = false,
    bool loadServerWide = true,
  }) {
    final s = stats(itemId, episodeId: episodeId);
    final inFlight = s._inFlight;
    if (inFlight != null) {
      if (isAdmin && loadServerWide) {
        // A detail sheet may have started the own-only load; when the stats
        // sheet joins it, chain the admin scan after that load finishes
        // instead of silently dropping the request.
        return inFlight.then((_) => ensureLoaded(
              itemId,
              api,
              episodeId: episodeId,
              isAdmin: isAdmin,
              force: force,
              loadServerWide: true,
            ));
      }
      return inFlight;
    }
    final loadedAt = s._loadedAt;
    final fresh = !force &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < _freshFor &&
        (!isAdmin || s.isAdmin);
    if (fresh) {
      if (!(isAdmin && loadServerWide && !s.serverWideLoaded)) {
        return Future.value();
      }
      final run = _loadServerWide(s, api, force: force)
          .whenComplete(() => s._inFlight = null);
      s._inFlight = run;
      return run;
    }
    final run = _load(s, api, isAdmin, force: force, loadServerWide: loadServerWide)
        .whenComplete(() => s._inFlight = null);
    s._inFlight = run;
    return run;
  }

  Future<_UserSessionTotals?> _userSessionTotals(
    ApiService api,
    String userId, {
    required bool force,
  }) {
    final key = '${api.baseUrl}|$userId';
    final cached = _userSessionsCache[key];
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.at) < _userSessionsFreshFor) {
      return Future.value(cached);
    }
    final running = _userSessionsInFlight[key];
    if (running != null) return running;
    final future = _fetchUserSessionTotals(api, userId);
    _userSessionsInFlight[key] = future;
    return future.whenComplete(() {
      if (identical(_userSessionsInFlight[key], future)) {
        _userSessionsInFlight.remove(key);
      }
    });
  }

  Future<_UserSessionTotals?> _fetchUserSessionTotals(
    ApiService api,
    String userId,
  ) async {
    final byItem = <String, double>{};
    final byEpisode = <String, double>{};
    var page = 0;
    while (true) {
      final payload = await api.getUserListeningSessions(
        userId,
        page: page,
        itemsPerPage: 1000,
      );
      if (payload == null) return null;
      final sessions = (payload['sessions'] as List<dynamic>?) ?? const [];
      for (final raw in sessions) {
        if (raw is! Map) continue;
        final itemId = raw['libraryItemId'];
        if (itemId is! String || itemId.isEmpty) continue;
        final seconds = (raw['timeListening'] as num?)?.toDouble() ?? 0;
        byItem[itemId] = (byItem[itemId] ?? 0) + seconds;
        final episodeId = raw['episodeId'];
        if (episodeId is String && episodeId.isNotEmpty) {
          final epKey = '$itemId-$episodeId';
          byEpisode[epKey] = (byEpisode[epKey] ?? 0) + seconds;
        }
      }
      final numPages = (payload['numPages'] as num?)?.toInt() ?? 1;
      if (sessions.isEmpty || page + 1 >= numPages) break;
      page++;
    }
    final result = _UserSessionTotals(byItem, byEpisode, DateTime.now());
    _userSessionsCache['${api.baseUrl}|$userId'] = result;
    return result;
  }

  Future<void> _load(
    BookStats s,
    ApiService api,
    bool isAdmin, {
    bool force = false,
    bool loadServerWide = true,
  }) async {
    await _loadCache(s);
    if (api is BookOrbitApiService) {
      await _loadBookOrbit(s, api);
    } else {
      await _loadOwn(s, api);
    }
    s.isAdmin = isAdmin;
    s.bump();
    // Kept now, not only after the server-wide scan an admin gets, so the
    // next open of the sheet shows the chart at once from this visit.
    await _saveCache(s);
    if (isAdmin) {
      if (loadServerWide) await _loadServerWide(s, api, force: force);
    } else {
      s.checkedAt = DateTime.now().millisecondsSinceEpoch;
      await _saveCache(s);
    }
    s._loadedAt = DateTime.now();
    s.bump();
  }

  /// BookOrbit keeps its own log of every session on the book, reading and
  /// listening alike, with a summary of all of them.
  Future<void> _loadBookOrbit(BookStats s, BookOrbitApiService api) async {
    try {
      final log = await api.readingLog(s.itemId);
      final a = BookActivity.fromBookOrbit(log);
      s.activity = a;
      s.sessions = const [];
      s.mySeconds = a.seconds;
      s.mySessions = a.sessions;
      s.myFirst = BookOrbitMapper.ms((log['stats'] as Map?)?['firstSessionAt']);
      s.myLast = a.lastAt;
      s.failed = false;
    } catch (e) {
      debugPrint('[BookStats] reading log failed for ${s.itemId}: $e');
      s.failed = s.activity == null;
    }
    s.loading = false;
  }

  Future<void> _loadOwn(BookStats s, ApiService api) async {
    final sessions = await api.getMyItemListeningSessions(
      s.itemId,
      episodeId: s.episodeId,
    );
    var total = 0.0;
    int? first;
    int? last;
    final list = <Map<String, dynamic>>[];
    for (final raw in sessions) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      list.add(m);
      total += (m['timeListening'] as num?)?.toDouble() ?? 0;
      final at = (m['updatedAt'] as num?)?.toInt() ??
          (m['startedAt'] as num?)?.toInt();
      if (at != null) {
        if (first == null || at < first) first = at;
        if (last == null || at > last) last = at;
      }
    }
    list.sort((a, b) {
      final ta = (a['updatedAt'] as num?)?.toInt() ?? (a['startedAt'] as num?)?.toInt() ?? 0;
      final tb = (b['updatedAt'] as num?)?.toInt() ?? (b['startedAt'] as num?)?.toInt() ?? 0;
      return tb.compareTo(ta);
    });
    s.sessions = list;
    s.activity = BookActivity.fromSessions(list,
        bookSeconds: s.episodeId == null ? NarratedBooks.duration(s.itemId) : null);
    s.mySeconds = total;
    s.mySessions = list.length;
    s.myFirst = first;
    s.myLast = last;
    s.loading = false;
    s.failed = false;
  }

  /// Last visit's numbers, shown instantly so nothing is empty while the
  /// scan brings them up to date.
  Future<void> _loadCache(BookStats s) async {
    if (s.checkedAt != null) return;
    final raw = await ScopedPrefs.getString(s.cacheKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final me = j['me'] as Map<String, dynamic>?;
      s.checkedAt = (j['at'] as num?)?.toInt();
      if (me != null) {
        s.mySeconds = (me['s'] as num?)?.toDouble() ?? 0;
        s.mySessions = (me['n'] as num?)?.toInt() ?? 0;
        s.myFirst = (me['f'] as num?)?.toInt();
        s.myLast = (me['l'] as num?)?.toInt();
      }
      final act = j['act'];
      if (act is Map<String, dynamic>) s.activity = BookActivity.fromJson(act);
      s.users = (j['users'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookUserStat.fromJson)
          .toList();
      s.loading = false;
      s.bump();
    } catch (_) {}
  }

  Future<void> _saveCache(BookStats s) async {
    final payload = jsonEncode({
      'at': s.checkedAt,
      'me': {
        's': s.mySeconds,
        'n': s.mySessions,
        'f': s.myFirst,
        'l': s.myLast,
      },
      if (s.activity != null) 'act': s.activity!.toJson(),
      'users': [for (final u in s.users) u.toJson()],
    });
    await ScopedPrefs.setString(s.cacheKey, payload);
  }

  Future<void> _loadServerWide(
    BookStats s,
    ApiService api, {
    bool force = false,
  }) async {
    s.serverLoading = true;
    s.bump();
    try {
      final userList = await api.getUsers();
      // Anything already scanned, keyed by name so a cached total can be
      // reused when that person's progress hasn't moved since.
      final cached = {for (final u in s.users) u.username: u};
      final found = <String, BookUserStat>{};
      for (final entry in userList) {
        if (entry is! Map) continue;
        final id = entry['id'] as String?;
        if (id == null) continue;
        // The users list is deliberately minimal server-side and carries no
        // progress at all - only the single-user endpoint returns it.
        final u = await api.getUser(id);
        if (u == null) continue;
        for (final p in (u['mediaProgress'] as List<dynamic>? ?? const [])) {
          if (p is! Map) continue;
          if (p['libraryItemId'] != s.itemId) continue;
          if (s.episodeId != null && p['episodeId'] != s.episodeId) continue;
          found[id] = BookUserStat(
            u['username'] as String? ?? '',
            (p['progress'] as num?)?.toDouble() ?? 0,
            p['isFinished'] == true,
            (p['finishedAt'] as num?)?.toInt(),
            (p['lastUpdate'] as num?)?.toInt() ?? 0,
            userId: id,
          );
          break;
        }
      }
      // The session scan is the slow part, so skip anyone whose progress
      // hasn't moved since the last visit and reuse their stored total.
      final pending = <String, BookUserStat>{};
      for (final e in found.entries) {
        final was = cached[e.value.username];
        if (was != null && was.lastUpdate >= e.value.lastUpdate) {
          e.value.seconds = was.seconds;
        } else {
          pending[e.key] = e.value;
        }
      }
      s.scanDone = 0;
      s.scanTotal = pending.length;
      s.bump();
      for (final entry in pending.entries) {
        final totals = await _userSessionTotals(
          api,
          entry.key,
          force: force,
        );
        if (totals == null) {
          entry.value.seconds = cached[entry.value.username]?.seconds ?? 0;
        } else if (s.episodeId != null) {
          entry.value.seconds =
              totals.byEpisode['${s.itemId}-${s.episodeId}'] ?? 0;
        } else {
          entry.value.seconds = totals.byItem[s.itemId] ?? 0;
        }
        s.scanDone++;
        s.bump();
      }
      debugPrint('[BookStats] item=${s.itemId} users=${userList.length} '
          'withProgress=${found.length} rescanned=${pending.length}');
      s.users = found.values.toList()
        ..sort((a, b) => b.seconds.compareTo(a.seconds));
      s.checkedAt = DateTime.now().millisecondsSinceEpoch;
      s.serverWideLoaded = true;
      await _saveCache(s);
    } catch (e) {
      debugPrint('[BookStats] server-wide scan failed for ${s.itemId}: $e');
    } finally {
      s.serverLoading = false;
      s.bump();
    }
  }
}
