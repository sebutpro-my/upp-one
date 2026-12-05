import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';

import 'supabase_access_profile_runtime_test.dart'
    as base;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Access Profile Runtime Security', () {
    late base.RuntimeFixture fixture;

    setUp(() {
      fixture = base.RuntimeFixture();

      addTearDown(fixture.dispose);
    });

    test('Logout rejects pending token refresh',
        () async {
      await fixture.runtime.start();

      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      expect(
        fixture.runtime.controller.isLoading,
        isTrue,
      );

      fixture.emit(
        AuthChangeEvent.signedOut,
      );

      pending.complete(
        base.readyProfile(),
      );

      await base.settleEvents();

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      await fixture.runtime.refresh();

      expect(fixture.fetchCalls, 2);
    });

    test('Logout blocks refresh with stale identity',
        () async {
      await fixture.runtime.start();

      fixture.emit(
        AuthChangeEvent.signedOut,
      );

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      await fixture.runtime.refresh();

      await base.settleEvents();

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Recovery rejects pending profile refresh',
        () async {
      await fixture.runtime.start();

      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      fixture.emit(
        AuthChangeEvent.passwordRecovery,
      );

      pending.complete(
        base.readyProfile(),
      );

      await base.settleEvents();

      expect(
        fixture.runtime.controller.result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Closed auth stream revokes access',
        () async {
      await fixture.runtime.start();

      await fixture.authEvents.close();

      expect(
        fixture.runtime.isHealthy,
        isFalse,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      await fixture.runtime.refresh();

      expect(fixture.fetchCalls, 1);
    });

    test('Disposed runtime rejects pending response',
        () async {
      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final starting =
          fixture.runtime.start();

      expect(
        fixture.runtime.controller.isLoading,
        isTrue,
      );

      await fixture.runtime.dispose();

      pending.complete(
        base.readyProfile(),
      );

      await starting;

      expect(
        fixture.runtime.isStarted,
        isFalse,
      );

      expect(
        fixture.runtime.isHealthy,
        isFalse,
      );

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Background startup fetches only on resume',
        () async {
      final backgroundFixture =
          base.RuntimeFixture(
        initiallyForeground: false,
      );

      addTearDown(
        backgroundFixture.dispose,
      );

      await backgroundFixture.runtime.start();

      expect(
        backgroundFixture.fetchCalls,
        0,
      );

      expect(
        backgroundFixture.runtime
            .allowsProtectedContent,
        isFalse,
      );

      backgroundFixture.runtime
          .didChangeAppLifecycleState(
        AppLifecycleState.resumed,
      );

      await base.settleEvents();

      expect(
        backgroundFixture.fetchCalls,
        1,
      );

      expect(
        backgroundFixture.runtime
            .allowsProtectedContent,
        isTrue,
      );
    });
  });
}
