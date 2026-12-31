import 'package:bagamber_clipstudio/core/security/filtergraph_escaper.dart';
import 'package:bagamber_clipstudio/core/security/path_sanitizer.dart';
import 'package:bagamber_clipstudio/core/security/redacted_logger.dart';
import 'package:bagamber_clipstudio/core/security/url_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UrlValidator', () {
    const validator = UrlValidator();

    test('accepts supported http/https media URLs and detects platforms', () {
      expect(
        validator.validateMediaUrl('https://www.youtube.com/shorts/abc123').platform,
        MediaPlatform.youtube,
      );
      expect(
        validator.validateMediaUrl('https://vm.tiktok.com/ZM123/').platform,
        MediaPlatform.tiktok,
      );
      expect(
        validator.validateMediaUrl('https://www.instagram.com/reel/xyz/').platform,
        MediaPlatform.instagram,
      );
      expect(
        validator.validateMediaUrl('https://x.com/user/status/123').platform,
        MediaPlatform.x,
      );
      expect(
        validator.validateMediaUrl('https://www.threads.net/@u/post/1').platform,
        MediaPlatform.threads,
      );
    });

    test('rejects dangerous schemes and embedded credentials', () {
      expect(validator.validateMediaUrl('file:///etc/passwd').isValid, isFalse);
      expect(validator.validateMediaUrl('javascript:alert(1)').isValid, isFalse);
      expect(validator.validateMediaUrl('https://user:pass@youtube.com/v').isValid, isFalse);
      expect(validator.validateHttpsEndpoint('http://example.com/update.json').isValid, isFalse);
      expect(
        validator.validateHttpsEndpoint('http://localhost:8000/v1', allowLocalHttp: true).isValid,
        isTrue,
      );
    });
  });

  group('PathSanitizer', () {
    const sanitizer = PathSanitizer();

    test('strips traversal, reserved Windows names, bidi overrides, and emojis', () {
      expect(sanitizer.sanitizeBaseName('CON'), 'CON_file');
      expect(sanitizer.sanitizeBaseName('../evil\u202Ename🔥'), 'evilname');
      expect(sanitizer.sanitizeBaseName('a:b*c?d"e<f>g|h'), 'a_b_c_d_e_f_g_h');
      expect(sanitizer.sanitizeBaseName('   '), 'clip');
    });

    test('blocks directory escape in resolveWithin', () {
      expect(
        () => sanitizer.resolveWithin('/tmp/authorized', '../escape.mp4'),
        throwsFormatException,
      );
      expect(
        sanitizer.resolveWithin('/tmp/authorized', 'video.mp4'),
        '/tmp/authorized/video.mp4',
      );
    });
  });

  group('FiltergraphEscaper & RedactedLogger', () {
    const esc = FiltergraphEscaper();

    test('escapes Windows paths and ASS override characters', () {
      expect(esc.escapeFilterPath(r'C:\temp\a:b[0].ass'), r'C\:/temp/a\:b\[0\].ass');
      expect(esc.escapeAssText(r'Hello {bold}\nLine2'), r'Hello \{bold\}\\nLine2');
      expect(esc.wrapRtlIfNeeded('اردو', isRtl: true).startsWith('\u2067'), isTrue);
    });

    test('redacts API keys, headers, and user home directories', () {
      final logger = RedactedLogger();
      const fakeKey = 'AIzaSyTestFakeKeyValue1234567890abcd';
      final cleaned = logger.redact('key=$fakeKey Authorization: Bearer tok123 /home/alice/x');
      expect(cleaned, isNot(contains(fakeKey)));
      expect(cleaned, isNot(contains('tok123')));
      expect(cleaned, isNot(contains('alice')));
    });
  });
}
