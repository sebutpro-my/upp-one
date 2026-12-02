import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/config/supabase_config.dart';

void main() {
  const String validUrl =
      'https://example.supabase.co';

  const String validKey =
      'sb_publishable_test_key_123456789';

  bool validate({
    String url = validUrl,
    String key = validKey,
  }) {
    return SupabaseConfig.isValidConfiguration(
      projectUrl: url,
      apiKey: key,
    );
  }

  group('SupabaseConfig valid configuration', () {
    test('accepts valid URL and publishable key', () {
      expect(validate(), isTrue);
    });

    test('accepts URL with trailing slash', () {
      expect(
        validate(url: '$validUrl/'),
        isTrue,
      );
    });

    test('accepts publishable key with hyphens', () {
      expect(
        validate(key: 'sb_publishable_test-key'),
        isTrue,
      );
    });

    test('accepts another Supabase project domain', () {
      expect(
        validate(
          url: 'https://another.supabase.co',
        ),
        isTrue,
      );
    });
  });

  group('SupabaseConfig invalid URL', () {
    test('rejects empty URL', () {
      expect(
        validate(url: ''),
        isFalse,
      );
    });

    test('rejects URL with surrounding whitespace', () {
      expect(
        validate(url: ' $validUrl '),
        isFalse,
      );
    });

    test('rejects HTTP URL', () {
      expect(
        validate(
          url: 'http://example.supabase.co',
        ),
        isFalse,
      );
    });

    test('rejects URL without scheme', () {
      expect(
        validate(url: 'example.supabase.co'),
        isFalse,
      );
    });

    test('rejects unrelated domain', () {
      expect(
        validate(url: 'https://example.com'),
        isFalse,
      );
    });

    test('rejects misleading domain suffix', () {
      expect(
        validate(
          url: 'https://example.supabase.co.test.com',
        ),
        isFalse,
      );
    });

    test('rejects URL containing user information', () {
      expect(
        validate(
          url: 'https://user@example.supabase.co',
        ),
        isFalse,
      );
    });

    test('rejects URL containing query parameters', () {
      expect(
        validate(url: '$validUrl?test=1'),
        isFalse,
      );
    });

    test('rejects URL containing fragment', () {
      expect(
        validate(url: '$validUrl#test'),
        isFalse,
      );
    });

    test('rejects URL containing API path', () {
      expect(
        validate(url: '$validUrl/rest/v1'),
        isFalse,
      );
    });
  });

  group('SupabaseConfig invalid API key', () {
    test('rejects empty API key', () {
      expect(
        validate(key: ''),
        isFalse,
      );
    });

    test('rejects API key with surrounding whitespace', () {
      expect(
        validate(key: ' $validKey '),
        isFalse,
      );
    });

    test('rejects API key with internal whitespace', () {
      expect(
        validate(
          key: 'sb_publishable_invalid key',
        ),
        isFalse,
      );
    });

    test('rejects secret API key', () {
      expect(
        validate(key: 'sb_secret_test_key'),
        isFalse,
      );
    });

    test('rejects legacy API key format', () {
      expect(
        validate(key: 'eyJhbGciOiJIUzI1NiJ9.test'),
        isFalse,
      );
    });

    test('rejects publishable prefix without value', () {
      expect(
        validate(key: 'sb_publishable_'),
        isFalse,
      );
    });
  });
}
