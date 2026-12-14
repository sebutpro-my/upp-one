import 'package:material_ui/material_ui.dart';

/// Exposes the existing root theme controller to application descendants.
/// This scope owns no storage and grants no application permissions.
class AppThemeScope extends InheritedWidget {
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChangeMode;
  final String appVersion;

  const AppThemeScope({
    super.key,
    required this.mode,
    required this.onChangeMode,
    required this.appVersion,
    required super.child,
  });

  static AppThemeScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
  }

  @override
  bool updateShouldNotify(AppThemeScope oldWidget) {
    return oldWidget.mode != mode ||
        oldWidget.onChangeMode != onChangeMode ||
        oldWidget.appVersion != appVersion;
  }
}
