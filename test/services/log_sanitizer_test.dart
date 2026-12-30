import 'package:flutter_test/flutter_test.dart';
import 'package:absorb/services/log_sanitizer.dart';

void main() {
  group('LogSanitizer', () {
    test('masks bearer tokens and Authorization headers completely', () {
      final s = LogSanitizer.sanitize(
        'headers={Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.secretPayload.sig, Cookie: session=abc123xyz}',
      );
      expect(s.contains('secretPayload'), isFalse);
      expect(s.contains('abc123xyz'), isFalse);
      expect(s, contains('Bearer ***'));
    });

    test('masks OAuth code/state/verifier in custom-scheme deep links and text', () {
      final s = LogSanitizer.sanitize(
        'absorb://callback?code=secretCode99&state=xyzstate&code_verifier=pkceSecret '
        'state=xyzstate2',
      );
      expect(s.contains('secretCode99'), isFalse);
      expect(s.contains('pkceSecret'), isFalse);
      expect(s.contains('xyzstate'), isFalse);
      expect(s.contains('xyzstate2'), isFalse);
    });

    test('masks public session credentials in full and relative URLs', () {
      const id = '0b540dd6-bad6-48d2-834b-33c3d700e900';
      final s = LogSanitizer.sanitize(
        'https://my-abs.example.com/public/session/$id/track/0?token=tokSecret '
        '/public/session/$id/track/1',
      );
      expect(s.contains(id), isFalse);
      expect(s.contains('tokSecret'), isFalse);
      expect(s.contains(r'$1'), isFalse);
    });

    test('masks JSON-style credentials and Set-Cookie values', () {
      final s = LogSanitizer.sanitize(
        '{"token": "jsonTokSecret", "refreshToken":"rtSecret99"} '
        'Set-Cookie: session=cookieVal77; Path=/',
      );
      expect(s.contains('jsonTokSecret'), isFalse);
      expect(s.contains('rtSecret99'), isFalse);
      expect(s.contains('cookieVal77'), isFalse);
    });

    test('preserves non-sensitive diagnostics and non-ASCII titles', () {
      final s = LogSanitizer.sanitize(
        '[Player] 我的全世界就是你 statusCode=401 keyCode=79 token=null isReady=true '
        'https://api/v1/items works with api calls',
      );
      expect(s.contains('我的全世界就是你'), isTrue);
      expect(s.contains('statusCode=401'), isTrue);
      expect(s.contains('keyCode=79'), isTrue);
      expect(s.contains('token=null'), isTrue);
      expect(s.contains('works with api calls'), isTrue);
    });
  });
}
