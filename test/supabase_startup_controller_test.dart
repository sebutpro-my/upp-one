import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/supabase_startup_controller.dart';
import 'package:upp_one/core/models/supabase_startup_result.dart';

void main() {
  group('Startup controller initial state', () {
    test('initial status is idle', () {
      final controller =
          SupabaseStartupController();

      addTearDown(controller.dispose);

      expect(
        controller.result.status,
        SupabaseStartupStatus.idle,
      );
    });

    test('initial flags are false', () {
      final controller =
          SupabaseStartupController();

      addTearDown(controller.dispose);

      expect(controller.isReady, isFalse);
      expect(controller.isInitializing, isFalse);
      expect(controller.hasError, isFalse);
      expect(controller.canRetry, isFalse);
    });

    test('initial attempt count is zero', () {
      final controller =
          SupabaseStartupController();

      addTearDown(controller.dispose);

      expect(controller.attemptCount, 0);
    });

    test('retry before start is blocked', () async {
      int calls = 0;

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;
          return const SupabaseStartupResult.ready();
        },
      );

      addTearDown(controller.dispose);

      await controller.retry();

      expect(calls, 0);
      expect(controller.attemptCount, 0);

      expect(
        controller.result.status,
        SupabaseStartupStatus.idle,
      );
    });
  });

  group('Startup controller initialization', () {
    test('start changes status to initializing', () async {
      final pending =
          Completer<SupabaseStartupResult>();

      final controller =
          SupabaseStartupController(
        initializer: () => pending.future,
      );

      addTearDown(controller.dispose);

      final attempt = controller.start();

      expect(controller.isInitializing, isTrue);
      expect(controller.canRetry, isFalse);
      expect(controller.attemptCount, 1);

      pending.complete(
        const SupabaseStartupResult.ready(),
      );

      await attempt;
    });

    test('successful start returns ready', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.ready(),
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.isReady, isTrue);
      expect(controller.hasError, isFalse);
      expect(controller.isInitializing, isFalse);
      expect(controller.attemptCount, 1);
    });

    test('failed start returns correct error', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.failed(
          error:
              SupabaseStartupError.initializationFailed,
        ),
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.hasError, isTrue);
      expect(controller.canRetry, isTrue);

      expect(
        controller.result.error,
        SupabaseStartupError.initializationFailed,
      );
    });

    test('timeout permits retry', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.failed(
          error: SupabaseStartupError.timeout,
        ),
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.hasError, isTrue);
      expect(controller.canRetry, isTrue);

      expect(
        controller.result.error,
        SupabaseStartupError.timeout,
      );
    });

    test('invalid configuration blocks retry', () async {
      int calls = 0;

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;

          return const SupabaseStartupResult.failed(
            error:
                SupabaseStartupError.invalidConfiguration,
          );
        },
      );

      addTearDown(controller.dispose);

      await controller.start();
      await controller.retry();

      expect(controller.hasError, isTrue);
      expect(controller.canRetry, isFalse);
      expect(controller.attemptCount, 1);
      expect(calls, 1);
    });

    test('unexpected exception becomes unknown error', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async {
          throw Exception(
            'Internal initialization exception',
          );
        },
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(
        controller.result.error,
        SupabaseStartupError.unknown,
      );

      expect(controller.canRetry, isTrue);

      expect(
        controller.result.errorMessage,
        isNot(
          contains(
            'Internal initialization exception',
          ),
        ),
      );
    });

    test('unexpected idle result becomes unknown error', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.idle(),
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.hasError, isTrue);

      expect(
        controller.result.error,
        SupabaseStartupError.unknown,
      );
    });

    test('unexpected initializing result becomes unknown error', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.initializing(),
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.hasError, isTrue);
      expect(controller.isInitializing, isFalse);

      expect(
        controller.result.error,
        SupabaseStartupError.unknown,
      );
    });
  });

  group('Startup controller retry protection', () {
    test('successful retry recovers from failure', () async {
      int calls = 0;

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;

          if (calls == 1) {
            return const SupabaseStartupResult.failed(
              error: SupabaseStartupError.timeout,
            );
          }

          return const SupabaseStartupResult.ready();
        },
      );

      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.hasError, isTrue);

      await controller.retry();

      expect(controller.isReady, isTrue);
      expect(controller.attemptCount, 2);
      expect(controller.canRetry, isFalse);
      expect(calls, 2);
    });

    test('failed retry remains retryable', () async {
      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.failed(
          error:
              SupabaseStartupError.initializationFailed,
        ),
      );

      addTearDown(controller.dispose);

      await controller.start();
      await controller.retry();

      expect(controller.hasError, isTrue);
      expect(controller.canRetry, isTrue);
      expect(controller.attemptCount, 2);
    });

    test('concurrent start requests are blocked', () async {
      int calls = 0;

      final pending =
          Completer<SupabaseStartupResult>();

      final controller =
          SupabaseStartupController(
        initializer: () {
          calls++;
          return pending.future;
        },
      );

      addTearDown(controller.dispose);

      final first = controller.start();

      await controller.start();
      await controller.start();

      expect(calls, 1);
      expect(controller.attemptCount, 1);

      pending.complete(
        const SupabaseStartupResult.ready(),
      );

      await first;

      expect(controller.isReady, isTrue);
    });

    test('concurrent retry requests are blocked', () async {
      int calls = 0;

      final pending =
          Completer<SupabaseStartupResult>();

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;

          if (calls == 1) {
            return const SupabaseStartupResult.failed(
              error: SupabaseStartupError.timeout,
            );
          }

          return pending.future;
        },
      );

      addTearDown(controller.dispose);

      await controller.start();

      final retry = controller.retry();

      await controller.retry();
      await controller.retry();

      expect(calls, 2);
      expect(controller.attemptCount, 2);
      expect(controller.isInitializing, isTrue);
      expect(controller.canRetry, isFalse);

      pending.complete(
        const SupabaseStartupResult.ready(),
      );

      await retry;

      expect(controller.isReady, isTrue);
    });

    test('ready controller blocks further attempts', () async {
      int calls = 0;

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;
          return const SupabaseStartupResult.ready();
        },
      );

      addTearDown(controller.dispose);

      await controller.start();
      await controller.start();
      await controller.retry();

      expect(controller.isReady, isTrue);
      expect(controller.attemptCount, 1);
      expect(calls, 1);
    });
  });

  group('Startup controller lifecycle', () {
    test('listeners receive status transitions', () async {
      final statuses =
          <SupabaseStartupStatus>[];

      final controller =
          SupabaseStartupController(
        initializer: () async =>
            const SupabaseStartupResult.ready(),
      );

      addTearDown(controller.dispose);

      controller.addListener(() {
        statuses.add(controller.result.status);
      });

      await controller.start();

      expect(
        statuses,
        [
          SupabaseStartupStatus.initializing,
          SupabaseStartupStatus.ready,
        ],
      );
    });

    test('disposed controller blocks new attempts', () async {
      int calls = 0;

      final controller =
          SupabaseStartupController(
        initializer: () async {
          calls++;
          return const SupabaseStartupResult.ready();
        },
      );

      controller.dispose();

      await controller.start();
      await controller.retry();

      expect(calls, 0);
      expect(controller.attemptCount, 0);
      expect(controller.canRetry, isFalse);
    });

    test('late completion after disposal is ignored', () async {
      int notifications = 0;

      final pending =
          Completer<SupabaseStartupResult>();

      final controller =
          SupabaseStartupController(
        initializer: () => pending.future,
      );

      controller.addListener(() {
        notifications++;
      });

      final attempt = controller.start();

      expect(notifications, 1);

      controller.dispose();

      pending.complete(
        const SupabaseStartupResult.ready(),
      );

      await attempt;

      expect(notifications, 1);
      expect(controller.isReady, isFalse);
      expect(controller.canRetry, isFalse);
    });
  });
}
