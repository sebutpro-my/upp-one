
import '../models/my_staff_profile.dart';
import 'supabase_service.dart';
import 'supabase_session_identity_service.dart';

class MyStaffProfileService {
  const MyStaffProfileService();

  Future<MyStaffProfile> fetchProfile() async {
    final client = SupabaseService.client;

    final userId =
        client.auth.currentUser?.id;

    final sessionId =
        SupabaseSessionIdentityService
            .currentSessionId;

    if (userId == null ||
        sessionId == null ||
        SupabaseSessionIdentityService
            .sessionExists != true) {
      throw StateError(
        'Authenticated session required.',
      );
    }

    final response = await client
        .rpc('get_my_staff_profile')
        .timeout(
          const Duration(seconds: 20),
        );

    if (client.auth.currentUser?.id != userId ||
        SupabaseSessionIdentityService
            .currentSessionId != sessionId ||
        SupabaseSessionIdentityService
            .sessionExists != true) {
      throw StateError(
        'Session changed during profile request.',
      );
    }

    if (response is! Map) {
      throw const FormatException(
        'Invalid staff profile response.',
      );
    }

    final profile = MyStaffProfile.fromJson(
      Map<String, dynamic>.from(response),
    );

    if (profile.userId != userId ||
        !profile.isActive) {
      throw StateError(
        'Profile identity verification failed.',
      );
    }

    return profile;
  }
}
