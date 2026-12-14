import 'package:material_ui/material_ui.dart';

import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';

/// Personal settings content. Mount inside the authorized application shell.
/// The shell must recheck eligibility before executing navigation callbacks.
/// Theme state belongs to the existing application theme controller.
class PersonalSettingsPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenAdministrativeSettings;
  final ThemeMode? themeMode;
  final ValueChanged<ThemeMode>? onChangeThemeMode;
  final String? appVersion;

  const PersonalSettingsPage({
    super.key,
    required this.permissions,
    this.onToggleTheme,
    this.onOpenProfile,
    this.onOpenNotifications,
    this.onOpenAdministrativeSettings,
    this.themeMode,
    this.onChangeThemeMode,
    this.appVersion,
  });

  Widget _section(bool isDark, String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 12),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
            ],
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _action({
    required bool isDark,
    required String title,
    required String description,
    required IconData icon,
    required Key actionKey,
    required VoidCallback? onPressed,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTypography.label(isDark)),
        const SizedBox(height: 4),
        Text(description, style: AppTypography.bodySmall(isDark)),
        const SizedBox(height: 8),
        if (onPressed != null)
          OutlinedButton.icon(
            key: actionKey,
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(title),
          )
        else
          Text('Belum tersedia.', style: AppTypography.caption(isDark)),
      ],
    );
  }

  String _modeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Cerah';
      case ThemeMode.dark:
        return 'Gelap';
      case ThemeMode.system:
        return 'Ikut sistem';
    }
  }

  Widget _appearance(bool isDark) {
    final mode = themeMode;
    final changeMode = onChangeThemeMode;
    final toggle = onToggleTheme;
    return _section(isDark, 'Penampilan', [
      Text(
        'Tema paparan semasa: ${isDark ? 'Gelap' : 'Cerah'}',
        key: const Key('personal_settings_effective_theme'),
        style: AppTypography.bodyMedium(isDark),
      ),
      if (mode != null && changeMode != null) ...[
        Text('Pilihan tema', style: AppTypography.label(isDark)),
        DropdownButton<ThemeMode>(
          key: const Key('personal_settings_theme_mode'),
          isExpanded: true,
          value: mode,
          items: [
            for (final option in ThemeMode.values)
              DropdownMenuItem<ThemeMode>(
                value: option,
                child: Text(_modeLabel(option)),
              ),
          ],
          onChanged: (value) {
            if (value != null && value != mode) {
              changeMode(value);
            }
          },
        ),
      ] else if (toggle != null) ...[
        OutlinedButton.icon(
          key: const Key('personal_settings_toggle_theme'),
          onPressed: toggle,
          icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
          label: Text(isDark ? 'Tukar kepada tema cerah' : 'Tukar kepada tema gelap'),
        ),
        Text(
          'Pilihan ikut sistem belum disambungkan pada halaman ini.',
          style: AppTypography.caption(isDark),
        ),
      ] else
        Text('Kawalan tema belum disambungkan.',
            style: AppTypography.caption(isDark)),
      Text(
        'Tetapan tema menggunakan kawalan aplikasi sedia ada.',
        style: AppTypography.bodySmall(isDark),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (!permissions.contains('dashboard.view')) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final version = appVersion?.trim();
    return SingleChildScrollView(
      key: const Key('personal_settings_page'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Tetapan', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Tetapan Peribadi', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text(
                'Urus penampilan dan akses kepada fungsi peribadi UPP ONE.',
                style: AppTypography.bodyMedium(isDark),
              ),
              const SizedBox(height: 20),
              _appearance(isDark),
              const SizedBox(height: 16),
              _section(isDark, 'Profil Saya', [
                _action(
                  isDark: isDark,
                  title: 'Buka Profil Saya',
                  description: 'Semak profil dan kemas kini maklumat yang dibenarkan.',
                  icon: Icons.person_outline,
                  actionKey: const Key('personal_settings_open_profile'),
                  onPressed: onOpenProfile,
                ),
              ]),
              const SizedBox(height: 16),
              _section(isDark, 'Notifikasi', [
                _action(
                  isDark: isDark,
                  title: 'Buka Pusat Notifikasi',
                  description: 'Lihat dan urus status bacaan notifikasi anda.',
                  icon: Icons.notifications_none,
                  actionKey: const Key('personal_settings_open_notifications'),
                  onPressed: onOpenNotifications,
                ),
                Text(
                  'Pilihan penerimaan notifikasi mengikut kategori belum tersedia.',
                  style: AppTypography.caption(isDark),
                ),
              ]),
              const SizedBox(height: 16),
              _section(isDark, 'Akaun & Keselamatan', [
                Text(
                  'Akses aplikasi tertakluk kepada status akaun, peranan, permission dan sesi pengguna.',
                  style: AppTypography.bodyMedium(isDark),
                ),
                Text(
                  'Penukaran kata laluan melalui halaman ini belum tersedia. Untuk bantuan akaun, hubungi pentadbir sistem.',
                  style: AppTypography.bodySmall(isDark),
                ),
              ]),
              if (permissions.contains('settings.view')) ...[
                const SizedBox(height: 16),
                _section(isDark, 'Tetapan Pentadbiran', [
                  _action(
                    isDark: isDark,
                    title: 'Buka Tetapan Pentadbiran',
                    description: 'Akses tertakluk kepada permission pentadbiran yang berkenaan.',
                    icon: Icons.settings_outlined,
                    actionKey: const Key('personal_settings_open_admin'),
                    onPressed: onOpenAdministrativeSettings,
                  ),
                ]),
              ],
              const SizedBox(height: 16),
              _section(isDark, 'Perihal UPP ONE', [
                Text('UPP ONE', style: AppTypography.headingSmall(isDark)),
                Text(
                  'Unit Pembangunan & Penyelenggaraan\nJabatan Agama Islam Negeri Johor',
                  style: AppTypography.bodyMedium(isDark),
                ),
                Text(
                  'Versi: ${version == null || version.isEmpty ? 'Belum disambungkan' : version}',
                  style: AppTypography.bodySmall(isDark),
                ),
                Text(
                  'Sistem dalaman dalam pembangunan. Bukan pengesahan pelepasan rasmi.',
                  style: AppTypography.caption(isDark),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
