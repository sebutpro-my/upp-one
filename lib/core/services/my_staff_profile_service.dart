
import '../models/my_staff_profile.dart';
import 'supabase_service.dart';
import 'supabase_session_identity_service.dart';

enum MyProfileUpdateStatus {
  updated,
  unchanged,
  conflict,
}

class MyProfileUpdateResult {
  final MyProfileUpdateStatus status;
  final DateTime updatedAt;

  const MyProfileUpdateResult({
    required this.status,
    required this.updatedAt,
  });

  factory MyProfileUpdateResult.fromJson(
    Map<String, dynamic> json,
  ) {
    final status = switch (json['status']) {
      'updated' => MyProfileUpdateStatus.updated,
      'unchanged' => MyProfileUpdateStatus.unchanged,
      'conflict' => MyProfileUpdateStatus.conflict,
      _ => throw const FormatException(
          'Invalid profile update status.',
        ),
    };

    final timestamp = json['updated_at'];

    if (timestamp is! String) {
      throw const FormatException(
        'Invalid profile update timestamp.',
      );
    }

    return MyProfileUpdateResult(
      status: status,
      updatedAt: DateTime.parse(timestamp),
    );
  }
}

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

  Future<MyProfileUpdateResult> updateProfile({
    required MyStaffProfile originalProfile,
    required String? displayName,
    required String? phoneNumber,
  }) async {
    final client = SupabaseService.client;

    final userId =
        client.auth.currentUser?.id;

    final sessionId =
        SupabaseSessionIdentityService
            .currentSessionId;

    final expectedUpdatedAt =
        originalProfile.updatedAt;

    if (userId == null ||
        sessionId == null ||
        SupabaseSessionIdentityService
            .sessionExists != true ||
        originalProfile.userId != userId ||
        !originalProfile.isActive ||
        !originalProfile.hasProfile ||
        expectedUpdatedAt == null) {
      throw StateError(
        'Authorized staff profile required.',
      );
    }

    String? normalize(String? value) {
      final trimmed = value?.trim();

      return trimmed == null || trimmed.isEmpty
          ? null
          : trimmed;
    }

    final normalizedName =
        normalize(displayName);

    final normalizedPhone =
        normalize(phoneNumber);

    if (normalizedName != null &&
        (normalizedName.runes.length > 100 ||
            normalizedName.runes.any(
              (code) =>
                  code < 32 ||
                  (code >= 127 && code <= 159),
            ))) {
      throw const FormatException(
        'Invalid display name.',
      );
    }

    if (normalizedPhone != null &&
        (normalizedPhone.length > 30 ||
            !RegExp(
              r'^[+]?[0-9][0-9 ()-]*$',
            ).hasMatch(normalizedPhone))) {
      throw const FormatException(
        'Invalid phone number.',
      );
    }

    final response = await client
        .rpc(
          'update_my_staff_profile',
          params: {
            'p_data': {
              'display_name': normalizedName,
              'phone_number': normalizedPhone,
            },
            'p_expected_updated_at':
                expectedUpdatedAt
                    .toUtc()
                    .toIso8601String(),
          },
        )
        .timeout(
          const Duration(seconds: 20),
        );

    if (client.auth.currentUser?.id != userId ||
        SupabaseSessionIdentityService
            .currentSessionId != sessionId ||
        SupabaseSessionIdentityService
            .sessionExists != true) {
      throw StateError(
        'Session changed during profile update.',
      );
    }

    if (response is! Map) {
      throw const FormatException(
        'Invalid profile update response.',
      );
    }

    return MyProfileUpdateResult.fromJson(
      Map<String, dynamic>.from(response),
    );
  }
}
