enum AccessModule {
  dashboard('dashboard', 'Dashboard'),
  correspondence('correspondence', 'Surat Menyurat'),
  documents('documents', 'Fail dan Dokumen'),
  tasks('tasks', 'Tugasan'),
  projects('projects', 'Projek dan Kontrak'),
  finance('finance', 'Kewangan'),
  activities('activities', 'Aktiviti Unit'),
  reports('reports', 'Laporan'),
  accounts('accounts', 'Pengurusan Akaun'),
  settings('settings', 'Tetapan Sistem'),
  audit('audit', 'Rekod Audit');

  final String code;

  final String label;

  const AccessModule(
    this.code,
    this.label,
  );

  static AccessModule? fromCode(String? code) {
    for (final module in values) {
      if (module.code == code) {
        return module;
      }
    }

    return null;
  }
}

enum AccessAction {
  view('view', 'Lihat'),
  create('create', 'Tambah'),
  update('update', 'Kemas Kini'),
  assign('assign', 'Agih Tugasan'),
  review('review', 'Semak'),
  approve('approve', 'Lulus'),
  archive('archive', 'Arkib'),
  restore('restore', 'Pulihkan'),
  export('export', 'Eksport'),
  manage('manage', 'Urus');

  final String code;

  final String label;

  const AccessAction(
    this.code,
    this.label,
  );

  static AccessAction? fromCode(String? code) {
    for (final action in values) {
      if (action.code == code) {
        return action;
      }
    }

    return null;
  }
}

class UserPermission {
  final AccessModule module;

  final AccessAction action;

  const UserPermission({
    required this.module,
    required this.action,
  });

  String get code =>
      '${module.code}.${action.code}';

  static UserPermission? fromCode(
    String? code,
  ) {
    if (code == null) {
      return null;
    }

    final parts = code.split('.');

    if (parts.length != 2) {
      return null;
    }

    final module =
        AccessModule.fromCode(parts[0]);

    final action =
        AccessAction.fromCode(parts[1]);

    if (module == null || action == null) {
      return null;
    }

    return UserPermission(
      module: module,
      action: action,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is UserPermission &&
        other.module == module &&
        other.action == action;
  }

  @override
  int get hashCode =>
      Object.hash(module, action);
}
