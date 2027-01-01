import '../config/finance_release_config.dart';
import '../config/projects_release_config.dart';
import '../config/tasks_release_config.dart';

enum AppDestination {
  dashboard,
  correspondence,
  documents,
  tasks,
  projects,
  finance,
  activities,
  reports,
  staff,
  profile,
  settings,
}

class AppNavigationItem {
  final AppDestination destination;
  final String label;
  final String permissionCode;
  final bool available;

  const AppNavigationItem({
    required this.destination,
    required this.label,
    required this.permissionCode,
    this.available = false,
  });

  static const items = <AppNavigationItem>[
    AppNavigationItem(destination: AppDestination.dashboard, label: 'Dashboard', permissionCode: 'dashboard.view', available: true),
    AppNavigationItem(destination: AppDestination.correspondence, label: 'Surat Menyurat', permissionCode: 'correspondence.view', available: true),
    AppNavigationItem(destination: AppDestination.documents, label: 'Dokumen & Fail', permissionCode: 'documents.view', available: true),
    AppNavigationItem(destination: AppDestination.tasks, label: 'Tugasan', permissionCode: 'tasks.view', available: tasksReleaseEnabled),
    AppNavigationItem(destination: AppDestination.projects, label: 'Projek & Kontrak', permissionCode: 'projects.view', available: projectsReleaseEnabled),
    AppNavigationItem(destination: AppDestination.finance, label: 'Peruntukan & Kewangan', permissionCode: 'finance.view', available: financeReleaseEnabled),
    AppNavigationItem(destination: AppDestination.activities, label: 'Aktiviti Unit', permissionCode: 'activities.view'),
    AppNavigationItem(destination: AppDestination.reports, label: 'Analitik & Laporan', permissionCode: 'reports.view'),
    AppNavigationItem(destination: AppDestination.staff, label: 'Pengurusan Kakitangan', permissionCode: 'accounts.view', available: true),
    AppNavigationItem(destination: AppDestination.profile, label: 'Profil Saya', permissionCode: 'dashboard.view', available: true),
    AppNavigationItem(destination: AppDestination.settings, label: 'Tetapan', permissionCode: 'dashboard.view', available: true),
  ];

  static List<AppNavigationItem> visibleItems(
    bool Function(String permissionCode) allows,
  ) => List<AppNavigationItem>.unmodifiable(
    items.where((item) => allows(item.permissionCode)).map((item) =>
      item.destination == AppDestination.staff && !allows('accounts.manage')
        ? const AppNavigationItem(destination: AppDestination.staff,
            label: 'Direktori Kakitangan', permissionCode: 'accounts.view',
            available: true)
        : item),
  );
}
