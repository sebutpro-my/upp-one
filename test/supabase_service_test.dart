import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/config/supabase_config.dart';
import 'package:upp_one/core/services/supabase_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SupabaseService initialization guards', () {
    test('test environment has no Supabase configuration', () {
      expect(
        SupabaseConfig.isConfigured,
        isFalse,
      );
    });

    test('service starts in uninitialized state', () {
      expect(
        SupabaseService.isInitialized,
        isFalse,
      );
    });

    test('client access before initialization is rejected', () {
      expect(
        () => SupabaseService.client,
        throwsA(
          isA<StateError>(),
        ),
      );
    });

    test('initialization rejects missing configuration', () async {
      await expectLater(
        SupabaseService.initialize(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Supabase configuration is missing or invalid.',
          ),
        ),
      );
    });

    test('failed initialization keeps service uninitialized', () async {
      await expectLater(
        SupabaseService.initialize(),
        throwsA(isA<StateError>()),
      );

      expect(
        SupabaseService.isInitialized,
        isFalse,
      );
    });

    test('repeated initialization attempts remain protected', () async {
      for (int attempt = 0; attempt < 3; attempt++) {
        await expectLater(
          SupabaseService.initialize(),
          throwsA(isA<StateError>()),
        );
      }

      expect(
        SupabaseService.isInitialized,
        isFalse,
      );

      expect(
        () => SupabaseService.client,
        throwsA(isA<StateError>()),
      );
    });
  });
}
