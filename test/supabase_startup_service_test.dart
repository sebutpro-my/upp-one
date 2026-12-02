import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/supabase_startup_result.dart';
import 'package:upp_one/core/services/supabase_startup_service.dart';

void main() {
  group('Startup service configuration', () {
    test('default timeout is fifteen seconds', () {
      expect(
        SupabaseStartupService.defaultTimeout,
        const Duration(seconds: 15),
      );
    });

    test('new runner has no active initialization', () {
      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () async {},
      );

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );

      expect(runner.canRetry, isTrue);
    });

    test('invalid configuration blocks initialization', () async {
      int calls = 0;

      final runner = SupabaseStartupRunner(
        isConfigured: () => false,
        isInitialized: () => false,
        initializer: () async {
          calls++;
        },
      );

      final result = await runner.initialize();

      expect(result.hasError, isTrue);

      expect(
        result.error,
        SupabaseStartupError.invalidConfiguration,
      );

      expect(result.canRetry, isFalse);
      expect(calls, 0);
    });

    test('already initialized SDK returns ready', () async {
      int calls = 0;

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => true,
        initializer: () async {
          calls++;
        },
      );

      final result = await runner.initialize();

      expect(result.isReady, isTrue);
      expect(calls, 0);
    });
  });

  group('Startup service initialization', () {
    test('successful initialization returns ready', () async {
      bool initialized = false;

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () async {
          initialized = true;
        },
      );

      final result = await runner.initialize();

      expect(result.isReady, isTrue);

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );
    });

    test('incomplete initialization returns failure', () async {
      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () async {},
      );

      final result = await runner.initialize();

      expect(
        result.error,
        SupabaseStartupError.initializationFailed,
      );

      expect(result.hasError, isTrue);
      expect(runner.canRetry, isTrue);
    });

    test('SDK exception returns initialization failure', () async {
      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () async {
          throw Exception('Simulated SDK error');
        },
      );

      final result = await runner.initialize();

      expect(
        result.error,
        SupabaseStartupError.initializationFailed,
      );

      expect(runner.canRetry, isTrue);

      expect(
        result.errorMessage,
        isNot(contains('Simulated SDK error')),
      );
    });

    test('unexpected error returns unknown error', () async {
      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () async {
          throw StateError('Simulated state error');
        },
      );

      final result = await runner.initialize();

      expect(
        result.error,
        SupabaseStartupError.unknown,
      );

      expect(runner.canRetry, isTrue);

      expect(
        result.errorMessage,
        isNot(contains('Simulated state error')),
      );
    });
  });

  group('Startup service timeout', () {
    test('pending initialization is tracked', () async {
      bool initialized = false;

      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () => pending.future,
      );

      final attempt = runner.initialize();

      expect(
        runner.isInitializationInProgress,
        isTrue,
      );

      expect(runner.canRetry, isFalse);

      initialized = true;
      pending.complete();

      final result = await attempt;

      expect(result.isReady, isTrue);

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );
    });

    test('pending SDK returns timeout result', () async {
      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () => pending.future,
      );

      final result = await runner.initialize(
        timeout: const Duration(milliseconds: 20),
      );

      expect(
        result.error,
        SupabaseStartupError.timeout,
      );

      expect(result.hasError, isTrue);
      expect(result.canRetry, isTrue);

      pending.complete();

      await Future<void>.delayed(Duration.zero);
    });

    test('timeout does not cancel active SDK process', () async {
      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () => pending.future,
      );

      await runner.initialize(
        timeout: const Duration(milliseconds: 20),
      );

      expect(
        runner.isInitializationInProgress,
        isTrue,
      );

      expect(runner.canRetry, isFalse);

      pending.complete();

      await Future<void>.delayed(Duration.zero);

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );
    });

    test('late SDK success recovers after timeout', () async {
      bool initialized = false;
      int calls = 0;

      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () {
          calls++;
          return pending.future;
        },
      );

      final first = await runner.initialize(
        timeout: const Duration(milliseconds: 20),
      );

      expect(
        first.error,
        SupabaseStartupError.timeout,
      );

      final second = runner.initialize();

      initialized = true;
      pending.complete();

      final result = await second;

      expect(result.isReady, isTrue);
      expect(calls, 1);

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );
    });

    test('late SDK failure clears active process', () async {
      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => false,
        initializer: () => pending.future,
      );

      final result = await runner.initialize(
        timeout: const Duration(milliseconds: 20),
      );

      expect(
        result.error,
        SupabaseStartupError.timeout,
      );

      pending.completeError(
        Exception('Late SDK failure'),
      );

      await Future<void>.delayed(Duration.zero);

      expect(
        runner.isInitializationInProgress,
        isFalse,
      );

      expect(runner.canRetry, isTrue);
    });
  });

  group('Startup service concurrency and recovery', () {
    test('concurrent requests share one SDK process', () async {
      bool initialized = false;
      int calls = 0;

      final pending = Completer<void>();

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () {
          calls++;
          return pending.future;
        },
      );

      final first = runner.initialize();
      final second = runner.initialize();
      final third = runner.initialize();

      await Future<void>.delayed(Duration.zero);

      expect(calls, 1);

      initialized = true;
      pending.complete();

      final results = await Future.wait([
        first,
        second,
        third,
      ]);

      expect(
        results.every((result) => result.isReady),
        isTrue,
      );

      expect(calls, 1);
    });

    test('new attempt succeeds after earlier failure', () async {
      bool initialized = false;
      int calls = 0;

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () async {
          calls++;

          if (calls == 1) {
            throw Exception('First attempt failed');
          }

          initialized = true;
        },
      );

      final first = await runner.initialize();

      expect(first.hasError, isTrue);
      expect(runner.canRetry, isTrue);

      final second = await runner.initialize();

      expect(second.isReady, isTrue);
      expect(calls, 2);
    });

    test('successful SDK is not initialized again', () async {
      bool initialized = false;
      int calls = 0;

      final runner = SupabaseStartupRunner(
        isConfigured: () => true,
        isInitialized: () => initialized,
        initializer: () async {
          calls++;
          initialized = true;
        },
      );

      final first = await runner.initialize();
      final second = await runner.initialize();
      final third = await runner.initialize();

      expect(first.isReady, isTrue);
      expect(second.isReady, isTrue);
      expect(third.isReady, isTrue);
      expect(calls, 1);
    });
  });
}
