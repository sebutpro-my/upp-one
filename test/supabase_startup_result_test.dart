import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/supabase_startup_result.dart';

void main() {
  group('Supabase startup status', () {
    test('idle has correct status', () {
      const result =
          SupabaseStartupResult.idle();

      expect(
        result.status,
        SupabaseStartupStatus.idle,
      );
    });

    test('idle has no active flags', () {
      const result =
          SupabaseStartupResult.idle();

      expect(result.isReady, isFalse);
      expect(result.isInitializing, isFalse);
      expect(result.hasError, isFalse);
      expect(result.canRetry, isFalse);
    });

    test('initializing has correct status', () {
      const result =
          SupabaseStartupResult.initializing();

      expect(
        result.status,
        SupabaseStartupStatus.initializing,
      );
    });

    test('initializing blocks retry', () {
      const result =
          SupabaseStartupResult.initializing();

      expect(result.isInitializing, isTrue);
      expect(result.isReady, isFalse);
      expect(result.hasError, isFalse);
      expect(result.canRetry, isFalse);
    });

    test('ready has correct status', () {
      const result =
          SupabaseStartupResult.ready();

      expect(
        result.status,
        SupabaseStartupStatus.ready,
      );
    });

    test('ready has correct flags', () {
      const result =
          SupabaseStartupResult.ready();

      expect(result.isReady, isTrue);
      expect(result.isInitializing, isFalse);
      expect(result.hasError, isFalse);
      expect(result.canRetry, isFalse);
    });

    test('failed has correct status', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.timeout,
      );

      expect(
        result.status,
        SupabaseStartupStatus.failed,
      );
    });

    test('failed has correct flags', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.timeout,
      );

      expect(result.hasError, isTrue);
      expect(result.isReady, isFalse);
      expect(result.isInitializing, isFalse);
    });
  });

  group('Supabase startup error types', () {
    test('idle has no error', () {
      const result =
          SupabaseStartupResult.idle();

      expect(
        result.error,
        SupabaseStartupError.none,
      );

      expect(result.errorMessage, isEmpty);
    });

    test('initializing has no error', () {
      const result =
          SupabaseStartupResult.initializing();

      expect(
        result.error,
        SupabaseStartupError.none,
      );

      expect(result.errorMessage, isEmpty);
    });

    test('ready has no error', () {
      const result =
          SupabaseStartupResult.ready();

      expect(
        result.error,
        SupabaseStartupError.none,
      );

      expect(result.errorMessage, isEmpty);
    });

    test('invalid configuration is retained', () {
      const result =
          SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.invalidConfiguration,
      );

      expect(
        result.error,
        SupabaseStartupError.invalidConfiguration,
      );
    });

    test('timeout error is retained', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.timeout,
      );

      expect(
        result.error,
        SupabaseStartupError.timeout,
      );
    });

    test('initialization failure is retained', () {
      const result =
          SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.initializationFailed,
      );

      expect(
        result.error,
        SupabaseStartupError.initializationFailed,
      );
    });

    test('unknown error is retained', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.unknown,
      );

      expect(
        result.error,
        SupabaseStartupError.unknown,
      );
    });
  });

  group('Supabase startup retry and messages', () {
    test('invalid configuration blocks retry', () {
      const result =
          SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.invalidConfiguration,
      );

      expect(result.canRetry, isFalse);

      expect(
        result.errorMessage,
        'Konfigurasi sistem tidak sah. '
        'Sila hubungi pentadbir sistem.',
      );
    });

    test('timeout permits retry', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.timeout,
      );

      expect(result.canRetry, isTrue);

      expect(
        result.errorMessage,
        'Sistem mengambil masa terlalu lama '
        'untuk dimulakan. Sila cuba semula.',
      );
    });

    test('initialization failure permits retry', () {
      const result =
          SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.initializationFailed,
      );

      expect(result.canRetry, isTrue);

      expect(
        result.errorMessage,
        'UPP ONE tidak dapat dimulakan. '
        'Sila cuba semula.',
      );
    });

    test('unknown error permits retry', () {
      const result =
          SupabaseStartupResult.failed(
        error: SupabaseStartupError.unknown,
      );

      expect(result.canRetry, isTrue);

      expect(
        result.errorMessage,
        'Ralat sistem tidak dijangka berlaku. '
        'Sila cuba semula.',
      );
    });

    test('failed result rejects none error', () {
      expect(
        () => SupabaseStartupResult.failed(
          error: SupabaseStartupError.none,
        ),
        throwsAssertionError,
      );
    });
  });
}
