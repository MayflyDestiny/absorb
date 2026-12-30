import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/text_file_download.dart';
import '../build_info.dart';
import 'api_service.dart';
import '../utils/app_platform.dart';
import 'log_sanitizer.dart';

class LogService {
  static final LogService _instance = LogService._();
  factory LogService() => _instance;
  LogService._();

  static const supportEmail = 'absorb@barnabashq.com';

  // Keep 1MB max, trim to 512KB.
  static const _maxSize = 1 * 1024 * 1024; // 1 MB
  static const _keepSize = 512 * 1024; // 512 KB
  static const _flushInterval = Duration(milliseconds: 500);
  static const _maxPendingChars = 32 * 1024;
  static const _rotateCheckInterval = 40; // rotate check every N buffer flushes
  static const _createdAtKey = 'log_created_at';

  File? _logFile;
  final List<String> _webLogEntries = [];
  int _webLogSizeBytes = 0;
  bool _enabled = false;
  DebugPrintCallback? _originalDebugPrint;
  StringBuffer _pending = StringBuffer();
  Timer? _flushTimer;
  Future<void> _writeChain = Future<void>.value();
  int _flushesSinceRotate = 0;

  bool get enabled => _enabled;

  /// Call once at startup. Installs a sanitized [debugPrint] interceptor.
  /// If [loggingEnabled] is true, also captures output into the log file; if
  /// false, release builds silence [debugPrint] console output entirely so
  /// credentials and titles never reach system logs (logcat) and pay console
  /// serialization costs.
  Future<void> init(bool loggingEnabled) async {
    _enabled = loggingEnabled;
    _originalDebugPrint ??= debugPrint;
    debugPrint = _interceptedDebugPrint;
    if (!_enabled) return;

    if (kIsWeb) {
      _resetWebLogs();
      final now = DateTime.now().toIso8601String();
      _appendWebLog(
        '\n=== Session started $now (App Version: ${ApiService.appVersionFull}) ===\n',
      );
      return;
    }

    final dir = await getApplicationDocumentsDirectory();
    // On Windows this is the user's own Documents folder, shared with the
    // released app when a dev build is installed beside it.
    _logFile = File(_isDevBuild && AppPlatform.isWindows
        ? '${dir.path}/absorb_dev_logs.txt'
        : '${dir.path}/absorb_logs.txt');

    // Auto-clear if log is older than 24 hours.
    // Track creation time via a sidecar file since lastModified updates
    // on every write and can't be used for age checks.
    final createdAtFile = File('${dir.path}/$_createdAtKey');
    bool shouldClear = false;
    if (_logFile!.existsSync() && createdAtFile.existsSync()) {
      try {
        final createdMs = int.tryParse(createdAtFile.readAsStringSync().trim());
        if (createdMs != null) {
          final age = DateTime.now().difference(
            DateTime.fromMillisecondsSinceEpoch(createdMs),
          );
          if (age.inHours >= 24) shouldClear = true;
        }
      } catch (_) {
        shouldClear = true;
      }
    }

    if (shouldClear || !_logFile!.existsSync() || !createdAtFile.existsSync()) {
      // Start fresh - write device/server info header
      final header = StringBuffer()
        ..writeln('=== Absorb Log ===')
        ..writeln('App Version: ${versionWithBeta(ApiService.appVersionFull)}')
        ..writeln('Device: ${ApiService.deviceManufacturer} ${ApiService.deviceModel}')
        ..writeln('OS: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
        ..writeln('Created: ${DateTime.now().toIso8601String()}')
        ..writeln('==================')
        ..writeln();
      await _logFile!.writeAsString(header.toString());
      createdAtFile.writeAsStringSync(
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
    }

    // Rotate on startup if needed
    await _rotateIfNeeded();

    // Session header - stamps the app version here too, since the file
    // header above only gets rewritten on clear/24h rollover and can go
    // stale across an app update in between.
    final now = DateTime.now().toIso8601String();
    await _logFile!.writeAsString(
      '\n=== Session started $now (App Version: ${versionWithBeta(ApiService.appVersionFull)}) ===\n',
      mode: FileMode.append,
    );

    await _writeChain;
  }

  void _interceptedDebugPrint(String? message, {int? wrapWidth}) {
    if (message == null) return;
    final sanitized = LogSanitizer.sanitize(message);
    // Forward sanitized text to console in debug builds, or in release when
    // the user opted into logging. Otherwise keep release console silent.
    if (_enabled || kDebugMode) {
      _originalDebugPrint?.call(sanitized, wrapWidth: wrapWidth);
    }
    if (!_enabled) return;
    final ts = DateTime.now().toIso8601String();
    final entry = '[$ts] $sanitized\n';
    if (kIsWeb) {
      _appendWebLog(entry);
    } else if (_logFile != null) {
      _enqueue(entry);
    }
  }

  /// Write a log entry directly (for crash/error handlers that bypass
  /// debugPrint). Never throws and flushes asynchronously without blocking
  /// the isolate so it is safe to call from uncaught-error callbacks.
  void log(String message) {
    try {
      final ts = DateTime.now().toIso8601String();
      final entry = '[$ts] ${LogSanitizer.sanitize(message)}\n';
      if (kIsWeb) {
        if (_enabled) _appendWebLog(entry);
      } else if (_enabled && _logFile != null) {
        _enqueue(entry, immediate: true);
      }
    } catch (_) {
      // Never let logging throw inside an error handler.
    }
  }

  /// Buffer a line in memory and flush asynchronously so per-line disk I/O
  /// never blocks UI/audio isolates (previously `writeAsStringSync` per line).
  void _enqueue(String entry, {bool immediate = false}) {
    _pending.write(entry);
    if (immediate || _pending.length >= _maxPendingChars) {
      _flushPendingToChain();
    } else {
      _flushTimer ??= Timer(_flushInterval, _flushPendingToChain);
    }
  }

  void _flushPendingToChain() {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_pending.isEmpty) return;
    final chunk = _pending.toString();
    _pending = StringBuffer();
    _writeChain = _writeChain.then((_) => _writeChunk(chunk)).catchError((_) {});
  }

  Future<void> _writeChunk(String chunk) async {
    final file = _logFile;
    if (file == null) return;
    try {
      await file.writeAsString(chunk, mode: FileMode.append, flush: false);
      _flushesSinceRotate++;
      if (_flushesSinceRotate >= _rotateCheckInterval) {
        _flushesSinceRotate = 0;
        await _rotateIfNeeded();
      }
    } catch (_) {
      // Logging must never break the app (disk full, permission change, etc.).
    }
  }

  Future<void> _drainWrites() async {
    _flushPendingToChain();
    await _writeChain;
  }

  void _appendWebLog(String entry) {
    var storedEntry = entry;
    var entryBytes = utf8.encode(storedEntry);
    if (entryBytes.length > _keepSize) {
      storedEntry = utf8.decode(
        entryBytes.sublist(entryBytes.length - _keepSize),
        allowMalformed: true,
      );
      entryBytes = utf8.encode(storedEntry);
    }

    _webLogEntries.add(storedEntry);
    _webLogSizeBytes += entryBytes.length;
    if (_webLogSizeBytes <= _maxSize) return;

    while (_webLogEntries.length > 1 && _webLogSizeBytes > _keepSize) {
      final removed = _webLogEntries.removeAt(0);
      _webLogSizeBytes -= utf8.encode(removed).length;
    }
  }

  String _logHeader() {
    final os = kIsWeb
        ? 'Web browser'
        : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    return (StringBuffer()
          ..writeln('=== Absorb Log ===')
          ..writeln('App Version: ${ApiService.appVersionFull}')
          ..writeln(
            'Device: ${ApiService.deviceManufacturer} ${ApiService.deviceModel}',
          )
          ..writeln('OS: $os')
          ..writeln('Created: ${DateTime.now().toIso8601String()}')
          ..writeln('==================')
          ..writeln())
        .toString();
  }

  void _resetWebLogs() {
    _webLogEntries.clear();
    _webLogSizeBytes = 0;
    _appendWebLog(_logHeader());
  }

  /// If the log file exceeds [_maxSize], keep only the last [_keepSize] bytes.
  /// Operates on raw bytes so multi-byte (e.g. Chinese) logs cannot produce a
  /// negative character offset and silently disable rotation; cuts on a
  /// newline byte boundary. Called on [_writeChain] so writes never race.
  Future<void> _rotateIfNeeded() async {
    try {
      final file = _logFile;
      if (file == null || !await file.exists()) return;
      final bytes = await file.readAsBytes();
      if (bytes.length <= _maxSize) return;

      final trimStart = max(0, bytes.length - _keepSize);
      var cutAt = trimStart;
      while (cutAt < bytes.length && bytes[cutAt] != 0x0A) {
        cutAt++;
      }
      final start = cutAt < bytes.length ? cutAt + 1 : trimStart;
      await file.writeAsBytes(bytes.sublist(start), flush: true);
    } catch (_) {
      // Don't let rotation errors break logging
    }
  }

  Future<void> clearLogs() async {
    if (kIsWeb) {
      _resetWebLogs();
      return;
    }
    _flushTimer?.cancel();
    _flushTimer = null;
    _pending = StringBuffer();
    await _writeChain;
    if (_logFile != null && await _logFile!.exists()) {
      // Write a fresh header immediately so logs shared in the same session
      // still have device info (don't wait for next init/restart).
      final header = StringBuffer()
        ..writeln('=== Absorb Log ===')
        ..writeln('App Version: ${versionWithBeta(ApiService.appVersionFull)}')
        ..writeln('Device: ${ApiService.deviceManufacturer} ${ApiService.deviceModel}')
        ..writeln('OS: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
        ..writeln('Created: ${DateTime.now().toIso8601String()}')
        ..writeln('==================')
        ..writeln();
      await _logFile!.writeAsString(header.toString());
      // Reset creation timestamp
      try {
        final dir = _logFile!.parent;
        final createdAtFile = File('${dir.path}/$_createdAtKey');
        createdAtFile.writeAsStringSync(
          DateTime.now().millisecondsSinceEpoch.toString(),
        );
      } catch (_) {}
    }
  }

  /// Build device info string used by both email methods.
  String _deviceInfo({String? serverVersion}) {
    final buf = StringBuffer()
      ..writeln('App Version: ${versionWithBeta(ApiService.appVersionFull)}')
      ..writeln('Device: ${ApiService.deviceManufacturer} ${ApiService.deviceModel}')
      ..writeln('Device ID: ${ApiService.deviceId}');
    if (serverVersion != null) {
      buf.writeln('Server Version: $serverVersion');
    }
    buf.writeln('Timestamp: ${DateTime.now().toIso8601String()}');
    return buf.toString();
  }

  /// Share log file as attachment via share sheet with device info.
  ///
  /// [sharePositionOrigin] is required on iPad for the share popover anchor.
  Future<void> shareLogs({
    String? serverVersion,
    Rect? sharePositionOrigin,
  }) async {
    final info = _deviceInfo(serverVersion: serverVersion);
    if (!kIsWeb) await _drainWrites();

    if (kIsWeb) {
      final logs = _webLogEntries.join();
      final content = logs.isNotEmpty
          ? '${LogSanitizer.sanitizeUrls(logs)}\n=== Report Info ===\n$info'
          : '=== Absorb Log Report ===\n$info\n(No log data found — is logging enabled?)\n';
      await downloadTextFile(fileName: 'absorb_logs.txt', content: content);
      return;
    }

    // Windows' share flyout has no "save to file", so desktop saves instead.
    if (AppPlatform.isWindows || AppPlatform.isMacOS || AppPlatform.isLinux) {
      final logFile = _logFile;
      final logs = logFile != null && await logFile.exists()
          ? await logFile.readAsString()
          : '';
      final content = logs.isNotEmpty
          ? '${LogSanitizer.sanitizeUrls(logs)}\n=== Report Info ===\n$info'
          : '=== Absorb Log Report ===\n$info\n(No log data found - is logging enabled?)\n';
      await downloadTextFile(fileName: 'absorb_logs.txt', content: content);
      return;
    }

    final hasFile =
        _logFile != null &&
        await _logFile!.exists() &&
        await _logFile!.length() > 0;

    if (hasFile) {
      // Write sanitized copy to share instead of raw logs
      final raw = await _logFile!.readAsString();
      final sanitized = LogSanitizer.sanitizeUrls(raw);
      final sanitizedFile = await _shareFile(_logFile!.parent);
      await sanitizedFile.writeAsString(sanitized);

      await Share.shareXFiles(
        [XFile(sanitizedFile.path)],
        subject: 'Absorb Log Report',
        text: 'Send to: $supportEmail\n\n$info',
        sharePositionOrigin: sharePositionOrigin,
      );
    } else {
      await Share.share(
        'Send to: $supportEmail\n\n$info\n(No log file found — is logging enabled?)',
        subject: 'Absorb Log Report',
        sharePositionOrigin: sharePositionOrigin,
      );
    }
  }

  static const _isDevBuild = bool.fromEnvironment('DEV_BUILD');

  static const _nameStarts = [
    'Honey', 'Orange', 'Silver', 'Maple', 'Velvet', 'Copper', 'Lemon', 'Misty',
    'Rusty', 'Amber', 'Cobalt', 'Minty', 'Dusty', 'Golden', 'Paper', 'Salty',
    'Frosty', 'Plum', 'Sunny', 'Mossy', 'Cherry', 'Pepper', 'Cloudy', 'Tiny',
  ];
  static const _nameEnds = [
    'Bucket', 'Fire', 'Lantern', 'Otter', 'Kettle', 'Harbor', 'Pickle', 'Comet',
    'Biscuit', 'Meadow', 'Anchor', 'Walrus', 'Teapot', 'Canyon', 'Button', 'Rocket',
    'Pebble', 'Badger', 'Waffle', 'Thunder', 'Acorn', 'Compass', 'Noodle', 'Falcon',
  ];

  /// The file a shared log is written to. A dev build gives each one its own
  /// two word name, so logs sent one after another are easy to tell apart.
  Future<File> _shareFile(Directory dir) async {
    if (!_isDevBuild) return File('${dir.path}/absorb_logs_share.txt');
    final folder = Directory('${dir.path}/log_share');
    try {
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (_) {}
    await folder.create(recursive: true);
    final random = Random();
    final name = '${_nameStarts[random.nextInt(_nameStarts.length)]} '
        '${_nameEnds[random.nextInt(_nameEnds.length)]}';
    return File('${folder.path}/$name.txt');
  }

  /// Open a mailto: link with device info (no logs) for general contact.
  Future<void> contactEmail({String? serverVersion}) async {
    final info = _deviceInfo(serverVersion: serverVersion);
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      query: _encodeMailtoQuery({'subject': 'Absorb Feedback', 'body': info}),
    );
    await launchUrl(uri);
  }

  String _encodeMailtoQuery(Map<String, String> params) {
    return params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }
}
