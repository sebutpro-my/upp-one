import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

enum SessionAuthSignal {
  initialSession,
  signedIn,
  signedOut,
  tokenRefreshed,
  userUpdated,
  passwordRecovery,
  recheckRequired,
}

class SupabaseAuthStateService {
  SupabaseAuthStateService._();

  static Stream<SessionAuthSignal> watch() {
    if (!SupabaseService.isInitialized) {
      throw StateError(
        'Supabase service is not initialized.',
      );
    }

    final events = SupabaseService
        .client.auth.onAuthStateChange
        .map((state) => state.event);

    return mapEvents(events);
  }

  static Stream<SessionAuthSignal> mapEvents(
    Stream<AuthChangeEvent> events,
  ) {
    return events.map(mapEvent);
  }

  static SessionAuthSignal mapEvent(
    AuthChangeEvent event,
  ) {
    switch (event) {
      case AuthChangeEvent.initialSession:
        return SessionAuthSignal.initialSession;

      case AuthChangeEvent.signedIn:
        return SessionAuthSignal.signedIn;

      case AuthChangeEvent.signedOut:
        return SessionAuthSignal.signedOut;

      case AuthChangeEvent.tokenRefreshed:
        return SessionAuthSignal.tokenRefreshed;

      case AuthChangeEvent.userUpdated:
        return SessionAuthSignal.userUpdated;

      case AuthChangeEvent.passwordRecovery:
        return SessionAuthSignal.passwordRecovery;

      default:
        return SessionAuthSignal.recheckRequired;
    }
  }
}
