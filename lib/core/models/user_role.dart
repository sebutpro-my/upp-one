enum UserRole {
  systemAdmin('system_admin', 'Pentadbir Sistem'),
  management('management', 'Pengurusan'),
  unitHead('unit_head', 'Ketua Unit'),
  technicalOfficer('technical_officer', 'Pegawai Teknikal'),
  administration('administration', 'Pentadbiran'),
  finance('finance', 'Kewangan'),
  operationalSupport(
    'operational_support',
    'Sokongan Operasi',
  ),
  viewer('viewer', 'Pemerhati');

  final String code;

  final String label;

  const UserRole(
    this.code,
    this.label,
  );

  static UserRole? fromCode(String? code) {
    for (final role in values) {
      if (role.code == code) {
        return role;
      }
    }

    return null;
  }
}
