
class MyStaffProfile {
  final String userId;
  final String status;
  final String? loginEmail;
  final bool hasProfile;
  final String? fullName;
  final String? displayName;
  final String? positionCode;
  final String? positionLabel;
  final String? positionGrade;
  final String? officialEmail;
  final String? phoneNumber;
  final String? supervisorName;
  final DateTime? updatedAt;
  final List<String> roles;
  final List<String> supervisionAreas;

  const MyStaffProfile({
    required this.userId,
    required this.status,
    required this.loginEmail,
    required this.hasProfile,
    required this.fullName,
    required this.displayName,
    required this.positionCode,
    required this.positionLabel,
    required this.positionGrade,
    required this.officialEmail,
    required this.phoneNumber,
    required this.supervisorName,
    required this.updatedAt,
    required this.roles,
    required this.supervisionAreas,
  });

  factory MyStaffProfile.fromJson(
    Map<String, dynamic> json,
  ) {
    String? readText(String key) {
      final value = json[key];

      if (value == null) return null;

      if (value is! String) {
        throw FormatException(
          'Invalid profile field: $key',
        );
      }

      final trimmed = value.trim();

      return trimmed.isEmpty
          ? null
          : trimmed;
    }

    List<String> readList(String key) {
      final value = json[key];

      if (value is! List ||
          value.any((item) => item is! String)) {
        throw FormatException(
          'Invalid profile list: $key',
        );
      }

      return List<String>.unmodifiable(
        value.cast<String>(),
      );
    }

    final userId = readText('user_id');
    final status = readText('status');
    final hasProfile = json['has_profile'];
    final fullName = readText('full_name');

    if (userId == null ||
        status != 'active' ||
        hasProfile is! bool ||
        (hasProfile && fullName == null)) {
      throw const FormatException(
        'Invalid staff profile response',
      );
    }

    final updatedAt = readText('updated_at');

    return MyStaffProfile(
      userId: userId,
      status: status!,
      loginEmail: readText('login_email'),
      hasProfile: hasProfile,
      fullName: fullName,
      displayName: readText('display_name'),
      positionCode: readText('position_code'),
      positionLabel: readText('position_label'),
      positionGrade: readText('position_grade'),
      officialEmail: readText('official_email'),
      phoneNumber: readText('phone_number'),
      supervisorName: readText('supervisor_name'),
      updatedAt: updatedAt == null
          ? null
          : DateTime.parse(updatedAt),
      roles: readList('roles'),
      supervisionAreas:
          readList('supervision_areas'),
    );
  }

  String get preferredName =>
      displayName ??
      fullName ??
      'Pengguna UPP ONE';

  String get initials {
    final parts = preferredName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'UP';

    if (parts.length == 1) {
      return String.fromCharCode(
        parts.first.runes.first,
      ).toUpperCase();
    }

    return (
      String.fromCharCode(
        parts.first.runes.first,
      ) +
      String.fromCharCode(
        parts.last.runes.first,
      )
    ).toUpperCase();
  }

  bool get isActive => status == 'active';
}
