import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/models/app_session_state.dart';
import 'package:upp_one/core/services/supabase_auth_state_service.dart';

final referenceTime = DateTime.utc(
  2026,
  12,
  4,
  8,
);

AuthSessionInfo validSession() {
  return AuthSessionInfo(
    userId: 'test-user-id',
    email: 'ujian@example.com',
    expiresAt: referenceTime.add(
      const Duration(hours: 1),
    ),
  );
}

void main() {
  group('AppSessionState basic states', () {
    test(
      'Checking blocks protected content',
      () {
        const state =
            AppSessionState.checking();

        expect(state.isChecking, isTrue);
        expect(state.session, isNull);

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isFalse,
        );
      },
    );

    test(
      'Unauthenticated blocks protected content',
      () {
        const state =
            AppSessionState.unauthenticated();

        expect(
          state.isUnauthenticated,
          isTrue,
        );

        expect(state.session, isNull);

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isFalse,
        );
      },
    );

    test(
      'Active valid session allows protected content',
      () {
        final session = validSession();

        final state = AppSessionState.active(
          session: session,
          referenceTime: referenceTime,
        );

        expect(state.isActive, isTrue);
        expect(state.session, same(session));

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isTrue,
        );
      },
    );

    test(
      'Warning requires explicit continuation',
      () {
        final state = AppSessionState.warning(
          session: validSession(),
          referenceTime: referenceTime,
        );

        expect(state.isWarning, isTrue);
        expect(state.session, isNotNull);

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isFalse,
        );
      },
    );

    test(
      'Ending state blocks protected content',
      () {
        const state = AppSessionState.ending(
          reason:
              SessionEndReason.inactivityTimeout,
        );

        expect(state.isEnding, isTrue);
        expect(state.session, isNull);

        expect(
          state.reason,
          SessionEndReason.inactivityTimeout,
        );

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isFalse,
        );
      },
    );

    test(
      'Unavailable state blocks protected content',
      () {
        const state =
            AppSessionState.unavailable();

        expect(state.isUnavailable, isTrue);

        expect(
          state.reason,
          SessionEndReason
              .verificationUnavailable,
        );

        expect(
          state.allowsProtectedContentAt(
            referenceTime,
          ),
          isFalse,
        );
      },
    );
  });

  group('AppSessionState validation', () {
    final invalidSessions = <
        String,
        AuthSessionInfo>{
      'expired session': AuthSessionInfo(
        userId: 'test-user',
        email: 'ujian@example.com',
        expiresAt: referenceTime,
      ),
      'missing expiry': const AuthSessionInfo(
        userId: 'test-user',
        email: 'ujian@example.com',
        expiresAt: null,
      ),
      'missing identity': AuthSessionInfo(
        userId: '   ',
        email: 'ujian@example.com',
        expiresAt: referenceTime.add(
          const Duration(hours: 1),
        ),
      ),
      'missing email': AuthSessionInfo(
        userId: 'test-user',
        email: '',
        expiresAt: referenceTime.add(
          const Duration(hours: 1),
        ),
      ),
    };

    for (final entry
        in invalidSessions.entries) {
      test(
        'Rejects ${entry.key}',
        () {
          final active =
              AppSessionState.active(
            session: entry.value,
            referenceTime: referenceTime,
          );

          final warning =
              AppSessionState.warning(
            session: entry.value,
            referenceTime: referenceTime,
          );

          for (final state in [
            active,
            warning,
          ]) {
            expect(
              state.isUnavailable,
              isTrue,
            );

            expect(state.session, isNull);

            expect(
              state.reason,
              SessionEndReason.invalidSession,
            );

            expect(
              state.allowsProtectedContentAt(
                referenceTime,
              ),
              isFalse,
            );
          }
        },
      );
    }

    test(
      'Active state blocks content once token expires',
      () {
        final state = AppSessionState.active(
          session: validSession(),
          referenceTime: referenceTime,
        );

        expect(
          state.allowsProtectedContentAt(
            referenceTime.add(
              const Duration(minutes: 59),
            ),
          ),
          isTrue,
        );

        expect(
          state.allowsProtectedContentAt(
            referenceTime.add(
              const Duration(hours: 1),
            ),
          ),
          isFalse,
        );
      },
    );

    test(
      'All termination reasons have safe messages',
      () {
        for (final reason
            in SessionEndReason.values) {
          final state =
              AppSessionState.unauthenticated(
            reason: reason,
          );

          expect(state.reason, reason);

          if (reason == SessionEndReason.none) {
            expect(state.message, isEmpty);
          } else {
            expect(state.message, isNotEmpty);
          }

          expect(
            state.allowsProtectedContentAt(
              referenceTime,
            ),
            isFalse,
          );
        }
      },
    );
  });

  group('Supabase auth state event mapping', () {
    const mappings = <
        AuthChangeEvent,
        SessionAuthSignal>{
      AuthChangeEvent.initialSession:
          SessionAuthSignal.initialSession,

      AuthChangeEvent.signedIn:
          SessionAuthSignal.signedIn,

      AuthChangeEvent.signedOut:
          SessionAuthSignal.signedOut,

      AuthChangeEvent.tokenRefreshed:
          SessionAuthSignal.tokenRefreshed,

      AuthChangeEvent.userUpdated:
          SessionAuthSignal.userUpdated,

      AuthChangeEvent.passwordRecovery:
          SessionAuthSignal.passwordRecovery,
    };

    for (final entry in mappings.entries) {
      test(
        'Maps ${entry.key.name} correctly',
        () {
          expect(
            SupabaseAuthStateService.mapEvent(
              entry.key,
            ),
            entry.value,
          );
        },
      );
    }

    test(
      'Event stream preserves authentication event order',
      () async {
        final events =
            Stream<AuthChangeEvent>.fromIterable([
          AuthChangeEvent.initialSession,
          AuthChangeEvent.signedIn,
          AuthChangeEvent.tokenRefreshed,
          AuthChangeEvent.signedOut,
        ]);

        final signals =
            SupabaseAuthStateService.mapEvents(
          events,
        );

        await expectLater(
          signals,
          emitsInOrder([
            SessionAuthSignal.initialSession,
            SessionAuthSignal.signedIn,
            SessionAuthSignal.tokenRefreshed,
            SessionAuthSignal.signedOut,
            emitsDone,
          ]),
        );
      },
    );

    test(
      'Stream errors remain observable',
      () async {
        final error = StateError(
          'Simulated authentication stream error',
        );

        final events =
            Stream<AuthChangeEvent>.error(error);

        final signals =
            SupabaseAuthStateService.mapEvents(
          events,
        );

        await expectLater(
          signals,
          emitsInOrder([
            emitsError(same(error)),
            emitsDone,
          ]),
        );
      },
    );
  });
}
