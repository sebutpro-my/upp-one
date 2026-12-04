import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/session_lifecycle_controller.dart';

class LifecycleFixture {
  DateTime now = DateTime.utc(
    2026, 12, 4, 8,
  );

  bool permitted = true;

  bool failCheck = false;

  bool failActivity = false;

  int checkCalls = 0;

  int activityCalls = 0;

  Completer<void>? pendingCheck;

  Completer<void>? pendingActivity;

  late final SessionLifecycleController
      controller = SessionLifecycleController(
    clock: () => now,
    canInteract: () => permitted,
    recheck: () async {
      checkCalls++;

      if (failCheck) {
        throw StateError(
          'Simulated check failure',
        );
      }

      final pending = pendingCheck;

      if (pending != null) {
        await pending.future;
      }
    },
    recordActivity: () async {
      activityCalls++;

      if (failActivity) {
        throw StateError(
          'Simulated activity failure',
        );
      }

      final pending = pendingActivity;

      if (pending != null) {
        await pending.future;
      }
    },
  );

  void advance(Duration duration) {
    now = now.add(duration);
  }

  void dispose() {
    controller.dispose();
  }
}

void main() {
  late LifecycleFixture fixture;

  late SessionLifecycleController controller;

  bool disposed = false;

  setUp(() {
    fixture = LifecycleFixture();

    controller = fixture.controller;

    disposed = false;
  });

  tearDown(() {
    if (!disposed) {
      fixture.dispose();
    }
  });

  test(
    'Initial lifecycle blocks access',
    () {
      expect(controller.isStarted, isFalse);
      expect(controller.isForeground, isFalse);
      expect(controller.isReady, isFalse);

      expect(
        controller.allowsInteraction,
        isFalse,
      );
    },
  );

  test(
    'Start performs initial session check',
    () async {
      await controller.start();

      expect(fixture.checkCalls, 1);
      expect(controller.isReady, isTrue);
      expect(controller.isForeground, isTrue);

      expect(
        controller.allowsInteraction,
        isTrue,
      );
    },
  );

  test(
    'Repeated start does not duplicate checks',
    () async {
      await controller.start();

      await controller.start();

      expect(fixture.checkCalls, 1);
    },
  );

  test(
    'Background startup remains blocked',
    () async {
      await controller.start(
        isForeground: false,
      );

      expect(fixture.checkCalls, 0);

      expect(controller.isReady, isFalse);

      await controller.resume();

      expect(fixture.checkCalls, 1);
      expect(controller.isReady, isTrue);
    },
  );

  test(
    'Suspended application blocks activity',
    () async {
      await controller.start();

      controller.suspend();

      await controller.recordActivity();

      expect(controller.isForeground, isFalse);
      expect(controller.isReady, isFalse);

      expect(
        controller.allowsInteraction,
        isFalse,
      );

      expect(fixture.activityCalls, 0);
    },
  );

  test(
    'Resume requires a new session check',
    () async {
      await controller.start();

      controller.suspend();

      fixture.pendingCheck = Completer<void>();

      final operation = controller.resume();

      expect(controller.isReady, isFalse);

      expect(
        controller.allowsInteraction,
        isFalse,
      );

      fixture.pendingCheck!.complete();

      await operation;

      expect(fixture.checkCalls, 2);
      expect(controller.isReady, isTrue);
    },
  );

  test(
    'Underlying session permission is respected',
    () async {
      await controller.start();

      fixture.permitted = false;

      expect(
        controller.allowsInteraction,
        isFalse,
      );

      await controller.recordActivity();

      expect(fixture.activityCalls, 0);
    },
  );

  test(
    'Activity forwarding is throttled',
    () async {
      await controller.start();

      await controller.recordActivity();

      fixture.advance(
        const Duration(milliseconds: 500),
      );

      await controller.recordActivity();

      expect(fixture.activityCalls, 1);

      fixture.advance(
        const Duration(milliseconds: 500),
      );

      await controller.recordActivity();

      expect(fixture.activityCalls, 2);
    },
  );

  test(
    'Concurrent activity does not create backlog',
    () async {
      await controller.start();

      fixture.pendingActivity = Completer<void>();

      final first = controller.recordActivity();

      fixture.advance(
        const Duration(seconds: 2),
      );

      final second = controller.recordActivity();

      fixture.pendingActivity!.complete();

      await Future.wait<void>([
        first,
        second,
      ]);

      expect(fixture.activityCalls, 1);

      expect(
        controller.isRecording,
        isFalse,
      );
    },
  );

  test(
    'Failed activity blocks access',
    () async {
      await controller.start();

      fixture.failActivity = true;

      await controller.recordActivity();

      expect(controller.isReady, isFalse);

      expect(controller.errorMessage, isNotNull);

      expect(
        controller.allowsInteraction,
        isFalse,
      );
    },
  );

  test(
    'Failed session check blocks access and allows retry',
    () async {
      fixture.failCheck = true;

      await controller.start();

      expect(controller.isReady, isFalse);

      expect(controller.errorMessage, isNotNull);

      fixture.failCheck = false;

      await controller.check();

      expect(controller.isReady, isTrue);

      expect(controller.errorMessage, isNull);
    },
  );

  test(
    'Late check result cannot reopen suspended application',
    () async {
      fixture.pendingCheck = Completer<void>();

      final operation = controller.start();

      controller.suspend();

      fixture.pendingCheck!.complete();

      await operation;

      expect(controller.isForeground, isFalse);

      expect(controller.isReady, isFalse);
    },
  );

  test(
    'Resume during pending check requires fresh validation',
    () async {
      fixture.pendingCheck = Completer<void>();

      final first = controller.start();

      controller.suspend();

      final second = controller.resume();

      fixture.pendingCheck!.complete();

      await Future.wait<void>([
        first,
        second,
      ]);

      expect(controller.isForeground, isTrue);
      expect(controller.isReady, isTrue);
      expect(fixture.checkCalls, 2);
    },
  );

    test(
    'Periodic checks stop after disposal',
    () async {
      int periodicCheckCalls = 0;

      final periodicCheck =
          Completer<void>();

      final periodicController =
          SessionLifecycleController(
        checkInterval: const Duration(
          milliseconds: 50,
        ),
        canInteract: () => true,
        recordActivity: () async {},
        recheck: () async {
          periodicCheckCalls++;

          if (periodicCheckCalls >= 2 &&
              !periodicCheck.isCompleted) {
            periodicCheck.complete();
          }
        },
      );

      bool periodicDisposed = false;

      try {
        await periodicController.start();

        expect(periodicCheckCalls, 1);
        expect(
          periodicController.isReady,
          isTrue,
        );

        await periodicCheck.future.timeout(
          const Duration(seconds: 5),
        );

        await periodicController.settled;

        expect(
          periodicCheckCalls,
          greaterThanOrEqualTo(2),
        );

        periodicController.dispose();
        periodicDisposed = true;

        final countAfterDisposal =
            periodicCheckCalls;

        await Future<void>.delayed(
          const Duration(milliseconds: 200),
        );

        expect(
          periodicCheckCalls,
          countAfterDisposal,
        );

        expect(
          periodicController.allowsInteraction,
          isFalse,
        );
      } finally {
        if (!periodicDisposed) {
          periodicController.dispose();
        }
      }
    },
  );
  test(
    'Routine check preserves previous readiness',
    () async {
      await controller.start();

      fixture.pendingCheck = Completer<void>();

      final operation = controller.check();

      expect(controller.isChecking, isTrue);
      expect(controller.isReady, isTrue);

      expect(
        controller.allowsInteraction,
        isFalse,
      );

      fixture.pendingCheck!.complete();

      await operation;

      expect(controller.isChecking, isFalse);
      expect(controller.isReady, isTrue);

      expect(
        controller.allowsInteraction,
        isTrue,
      );
    },
  );

  test(
    'Failed routine check invalidates readiness',
    () async {
      await controller.start();

      expect(controller.isReady, isTrue);

      fixture.failCheck = true;

      await controller.check();

      expect(controller.isReady, isFalse);
      expect(controller.errorMessage, isNotNull);

      expect(
        controller.allowsInteraction,
        isFalse,
      );
    },
  );

  test(
    'Resume still requires validation before access',
    () async {
      await controller.start();

      controller.suspend();

      fixture.pendingCheck = Completer<void>();

      final operation = controller.resume();

      expect(controller.isReady, isFalse);
      expect(controller.isChecking, isTrue);

      expect(
        controller.allowsInteraction,
        isFalse,
      );

      fixture.pendingCheck!.complete();

      await operation;

      expect(controller.isReady, isTrue);
      expect(controller.isChecking, isFalse);

      expect(
        controller.allowsInteraction,
        isTrue,
      );
    },
  );
}
