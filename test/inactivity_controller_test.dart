import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/inactivity_controller.dart';

class InactivityFixture {
  DateTime now = DateTime.utc(
    2026, 12, 4, 8,
  );

  late final InactivityController controller =
      InactivityController(
    clock: () => now,
  );

  void advance(Duration duration) {
    now = now.add(duration);
    controller.recheck();
  }
}

void main() {
  late InactivityFixture fixture;
  late InactivityController controller;

  setUp(() {
    fixture = InactivityFixture();
    controller = fixture.controller;
  });

  tearDown(() {
    controller.dispose();
  });

  test('Default policy is 30 minutes and 5 minute warning', () {
    expect(
      controller.timeout,
      const Duration(minutes: 30),
    );

    expect(
      controller.warningPeriod,
      const Duration(minutes: 5),
    );

    expect(
      controller.warningThreshold,
      const Duration(minutes: 25),
    );

    expect(controller.isStopped, isTrue);
    expect(controller.allowsInteraction, isFalse);
  });

  test('Start activates inactivity monitoring', () {
    controller.start();

    expect(controller.isActive, isTrue);

    expect(
      controller.lastActivityAt,
      fixture.now,
    );

    expect(
      controller.remaining,
      const Duration(minutes: 30),
    );

    expect(
      controller.allowsInteraction,
      isTrue,
    );
  });

  test('Activity before warning resets deadline', () {
    controller.start();

    fixture.advance(
      const Duration(minutes: 24),
    );

    expect(
      controller.recordActivity(),
      isTrue,
    );

    expect(
      controller.lastActivityAt,
      fixture.now,
    );

    expect(
      controller.remaining,
      const Duration(minutes: 30),
    );

    fixture.advance(
      const Duration(minutes: 24),
    );

    expect(controller.isActive, isTrue);
  });

  test('Warning starts exactly at 25 minutes', () {
    controller.start();

    fixture.advance(
      const Duration(
        minutes: 24,
        seconds: 59,
      ),
    );

    expect(controller.isActive, isTrue);

    fixture.advance(
      const Duration(seconds: 1),
    );

    expect(controller.isWarning, isTrue);

    expect(
      controller.remaining,
      const Duration(minutes: 5),
    );

    expect(
      controller.allowsInteraction,
      isFalse,
    );
  });

  test('Ordinary activity cannot dismiss warning', () {
    controller.start();

    final originalActivity =
        controller.lastActivityAt;

    fixture.advance(
      const Duration(minutes: 26),
    );

    expect(
      controller.recordActivity(),
      isFalse,
    );

    expect(controller.isWarning, isTrue);

    expect(
      controller.lastActivityAt,
      originalActivity,
    );
  });

  test('Verified explicit continuation resets warning', () {
    controller.start();

    fixture.advance(
      const Duration(minutes: 26),
    );

    expect(
      controller.continueSession(
        sessionVerified: true,
      ),
      isTrue,
    );

    expect(controller.isActive, isTrue);

    expect(
      controller.remaining,
      const Duration(minutes: 30),
    );

    expect(
      controller.lastActivityAt,
      fixture.now,
    );
  });

  test('Unverified session cannot continue', () {
    controller.start();

    fixture.advance(
      const Duration(minutes: 25),
    );

    expect(
      controller.continueSession(
        sessionVerified: false,
      ),
      isFalse,
    );

    expect(controller.isWarning, isTrue);
    expect(controller.allowsInteraction, isFalse);
  });

  test('Expiry occurs exactly at 30 minutes', () {
    controller.start();

    fixture.advance(
      const Duration(
        minutes: 29,
        seconds: 59,
      ),
    );

    expect(controller.isWarning, isTrue);

    fixture.advance(
      const Duration(seconds: 1),
    );

    expect(controller.isExpired, isTrue);

    expect(
      controller.remaining,
      Duration.zero,
    );

    expect(controller.recordActivity(), isFalse);

    expect(
      controller.continueSession(
        sessionVerified: true,
      ),
      isFalse,
    );

    expect(controller.allowsInteraction, isFalse);
  });

  test('Late interaction cannot bypass deadline', () {
    controller.start();

    fixture.now = fixture.now.add(
      const Duration(minutes: 35),
    );

    expect(
      controller.allowsInteraction,
      isFalse,
    );

    expect(
      controller.recordActivity(),
      isFalse,
    );

    expect(controller.isExpired, isTrue);
  });

  test('Restored activity timestamp preserves elapsed time', () {
    controller.start(
      lastActivityAt: fixture.now.subtract(
        const Duration(minutes: 27),
      ),
    );

    expect(controller.isWarning, isTrue);

    expect(
      controller.remaining,
      const Duration(minutes: 3),
    );

    controller.stop();

    controller.start(
      lastActivityAt: fixture.now.subtract(
        const Duration(minutes: 31),
      ),
    );

    expect(controller.isExpired, isTrue);
  });

  test('Future activity timestamp fails closed', () {
    controller.start(
      lastActivityAt: fixture.now.add(
        const Duration(minutes: 1),
      ),
    );

    expect(controller.isExpired, isTrue);

    expect(
      controller.allowsInteraction,
      isFalse,
    );
  });

  test('Repeated start does not reset activity and stop permits new monitoring', () {
    controller.start();

    final originalActivity =
        controller.lastActivityAt;

    fixture.advance(
      const Duration(minutes: 10),
    );

    controller.start();

    expect(
      controller.lastActivityAt,
      originalActivity,
    );

    controller.stop();

    expect(controller.isStopped, isTrue);
    expect(controller.lastActivityAt, isNull);
    expect(controller.recordActivity(), isFalse);

    controller.start();

    expect(controller.isActive, isTrue);

    expect(
      controller.lastActivityAt,
      fixture.now,
    );
  });
}
