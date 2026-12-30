/// Pure string redaction for log output (console, file and share/export).
///
/// Kept free of Flutter/platform imports so redaction rules can be unit tested
/// directly without bootstrapping an engine.
class LogSanitizer {
  LogSanitizer._();

  /// Query parameter names whose values should be masked in logged URLs.
  static final _sensitiveParamPattern = RegExp(
    r'token|code|secret|password|key|verifier|challenge|state|cookie|auth|bearer',
    caseSensitive: false,
  );

  /// `Bearer <credential>` anywhere (including `Authorization: Bearer ...`).
  /// Must run before the key=value pass so `Authorization: Bearer x` cannot
  /// consume `Bearer` as the value and leave `x` in the clear.
  static final _bearerValuePattern = RegExp(
    r'\bbearer\s+[A-Za-z0-9._~+/=-]{4,}',
    caseSensitive: false,
  );

  /// Standalone `key=value` / `key: value` / `"key": "value"` credentials.
  static final _bareCredentialPattern = RegExp(
    r'''\b(token|secret|password|authorization|cookie|set-cookie|api[_-]?key|session(?:[_-]?id)?|code[_-]?verifier|code|verifier|state|refresh[_-]?token|access[_-]?token|key)\b["']?\s*[=:]\s*["']?(?!null\b|\*\*\*|true\b|false\b|bearer\b)[^\s"',;}\]]+''',
    caseSensitive: false,
  );

  /// `/public/session/<id>` paths carry the unauthenticated stream credential.
  static final _publicSessionPathPattern = RegExp(
    r'(/public/session/)[^/\s?#]+',
  );

  /// URLs of any scheme (`https://…` as well as OAuth deep links like
  /// `absorb://…?code=…`). Excludes trailing delimiters commonly adjacent to
  /// URLs in logs.
  static final _urlPattern = RegExp(
    r'''[a-zA-Z][a-zA-Z0-9+.-]*://[^\s\]"')]+''',
  );

  /// Sanitize a log message: mask bearer tokens, URLs and query params, public
  /// session path credentials, and bare key=value / JSON key credentials.
  ///
  /// Book, chapter and author names remain visible by explicit decision so
  /// exported logs stay useful for diagnosing playback.
  static String sanitize(String message) {
    var result = message.replaceAll(_bearerValuePattern, 'Bearer ***');
    result = sanitizeUrls(result);
    result = result.replaceAllMapped(
      _publicSessionPathPattern,
      (m) => '${m.group(1)}***',
    );
    result = result.replaceAllMapped(
      _bareCredentialPattern,
      (m) => '${m.group(1)}=***',
    );
    return result;
  }

  /// Mask server hosts in URLs with a connection-type label (`[local-ip]`,
  /// `[tailscale]`, `[reverse-proxy]`) while keeping API paths intact for
  /// debugging. Non-http schemes (OAuth redirect deep links) keep only their
  /// scheme, path and masked query so `code`/`state` params cannot leak.
  static String sanitizeUrls(String content) {
    final foundHosts = <String>{};

    var result = content.replaceAllMapped(_urlPattern, (match) {
      final url = match.group(0)!;
      try {
        final uri = Uri.parse(url);
        final scheme = uri.scheme.toLowerCase();
        final host = uri.host.toLowerCase();
        // Only scrub full hostnames (with a dot, e.g. a real domain) outside
        // URLs so short labels like `api` never mangle the rest of the text.
        if ((scheme == 'http' || scheme == 'https') &&
            host.length >= 6 &&
            host.contains('.')) {
          foundHosts.add(host);
        }
        String label;
        if (scheme != 'http' && scheme != 'https') {
          label = '[$scheme]';
        } else if (host == 'localhost' || host == '127.0.0.1') {
          label = '[localhost]';
        } else if (host.endsWith('.ts.net')) {
          label = '[tailscale]';
        } else if (_isPrivateIp(host)) {
          label = '[local-ip]';
        } else if (scheme == 'https') {
          label = '[reverse-proxy]';
        } else {
          label = '[remote-http]';
        }
        final path = uri.path.isNotEmpty ? uri.path : '';
        final query = _maskQuery(uri);
        return '$label$path$query';
      } catch (_) {
        return '[url-redacted]';
      }
    });

    for (final host in foundHosts) {
      result = result.replaceAll(host, '[host-redacted]');
    }
    return result;
  }

  /// Keep query parameter names but mask values of sensitive ones.
  static String _maskQuery(Uri uri) {
    if (uri.queryParameters.isEmpty) return '';
    final masked = uri.queryParameters.entries
        .map((e) {
          if (_sensitiveParamPattern.hasMatch(e.key)) {
            return '${e.key}=***';
          }
          return '${e.key}=${e.value}';
        })
        .join('&');
    return '?$masked';
  }

  static bool _isPrivateIp(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    if (a == null || b == null) return false;
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }
}
