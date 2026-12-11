
import 'package:material_ui/material_ui.dart';

import '../core/models/my_staff_profile.dart';
import '../core/models/user_role.dart';
import '../core/services/my_staff_profile_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_status_badge.dart';

class MyProfilePage extends StatefulWidget {
  final VoidCallback onBack;

  const MyProfilePage({
    super.key,
    required this.onBack,
  });

  @override
  State<MyProfilePage> createState() =>
      _MyProfilePageState();
}

class _MyProfilePageState
    extends State<MyProfilePage> {
  final _service = const MyStaffProfileService();

  MyStaffProfile? _profile;

  bool _loading = true;
  bool _failed = false;

  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _requestGeneration++;
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;

    final generation = ++_requestGeneration;

    setState(() {
      _loading = true;
      _failed = false;
      _profile = null;
    });

    try {
      final profile =
          await _service.fetchProfile();

      if (!mounted ||
          generation != _requestGeneration) {
        return;
      }

      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (_) {
      if (!mounted ||
          generation != _requestGeneration) {
        return;
      }

      setState(() {
        _profile = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  String _value(String? value) =>
      value == null || value.trim().isEmpty
          ? 'Belum ditetapkan'
          : value;

  String _roleLabel(String code) =>
      UserRole.fromCode(code)?.label ?? code;

  Widget _section({
    required String title,
    required IconData icon,
    required bool isDark,
    required List<Widget> children,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: AppColors.primary(isDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography
                      .headingSmall(isDark),
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          ...children,
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography
                .bodySmall(isDark)
                .copyWith(
              color:
                  AppColors.secondaryText(isDark),
            ),
          ),
          const SizedBox(height: 5),
          SelectableText(
            value,
            style: AppTypography
                .bodyMedium(isDark)
                .copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(
    MyStaffProfile profile,
    bool isDark,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary(isDark)
                  .withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: Text(
              profile.initials,
              style: AppTypography
                  .headingLarge(isDark)
                  .copyWith(
                color: AppColors.primary(isDark),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            profile.fullName ??
                'Pengguna UPP ONE',
            textAlign: TextAlign.center,
            style:
                AppTypography.headingLarge(isDark),
          ),
          const SizedBox(height: 8),
          Text(
            profile.positionLabel ??
                'Jawatan belum ditetapkan',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodyMedium(isDark),
          ),
          const SizedBox(height: 12),
          const AppStatusBadge(
            label: 'Akaun Aktif',
            tone: AppStatusBadgeTone.success,
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            'Unit Pembangunan dan Penyelenggaraan',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodySmall(isDark),
          ),
          const SizedBox(height: 4),
          Text(
            'Jabatan Agama Islam Negeri Johor',
            textAlign: TextAlign.center,
            style: AppTypography
                .bodySmall(isDark)
                .copyWith(
              color:
                  AppColors.secondaryText(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _personalDetails(
    MyStaffProfile profile,
    bool isDark,
  ) {
    return _section(
      title: 'Maklumat Peribadi',
      icon: Icons.person_outline,
      isDark: isDark,
      children: [
        _field(
          label: 'Nama penuh',
          value: _value(profile.fullName),
          isDark: isDark,
        ),
        _field(
          label: 'Nama paparan',
          value: _value(profile.displayName),
          isDark: isDark,
        ),
        _field(
          label: 'E-mel rasmi',
          value: _value(profile.officialEmail),
          isDark: isDark,
        ),
        _field(
          label: 'Nombor telefon',
          value: _value(profile.phoneNumber),
          isDark: isDark,
        ),
      ],
    );
  }

  Widget _serviceDetails(
    MyStaffProfile profile,
    bool isDark,
  ) {
    return _section(
      title: 'Maklumat Perkhidmatan',
      icon: Icons.work_outline,
      isDark: isDark,
      children: [
        _field(
          label: 'Jawatan',
          value: _value(profile.positionLabel),
          isDark: isDark,
        ),
        _field(
          label: 'Gred jawatan',
          value: _value(profile.positionGrade),
          isDark: isDark,
        ),
        _field(
          label: 'Pegawai penyelia',
          value: _value(profile.supervisorName),
          isDark: isDark,
        ),
        _field(
          label: 'Kawasan penyeliaan',
          value: profile.supervisionAreas.isEmpty
              ? 'Belum ditetapkan'
              : profile.supervisionAreas
                  .join('\n'),
          isDark: isDark,
        ),
        Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline,
              size: 18,
              color:
                  AppColors.secondaryText(isDark),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Maklumat perkhidmatan '
                'diuruskan oleh pentadbir.',
                style: AppTypography
                    .bodySmall(isDark)
                    .copyWith(
                  color:
                      AppColors.secondaryText(
                    isDark,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _accountDetails(
    MyStaffProfile profile,
    bool isDark,
  ) {
    return _section(
      title: 'Maklumat Akaun',
      icon: Icons.shield_outlined,
      isDark: isDark,
      children: [
        _field(
          label: 'E-mel log masuk',
          value: _value(profile.loginEmail),
          isDark: isDark,
        ),
        _field(
          label: 'Peranan sistem',
          value: profile.roles.isEmpty
              ? 'Belum ditetapkan'
              : profile.roles
                  .map(_roleLabel)
                  .join('\n'),
          isDark: isDark,
        ),
        _field(
          label: 'Status akaun',
          value: 'Aktif',
          isDark: isDark,
        ),
        _field(
          label: 'Penyedia autentikasi',
          value: 'Supabase Auth',
          isDark: isDark,
        ),
      ],
    );
  }

  Widget _incompleteProfile(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: AppColors.statusInfo(isDark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Profil Belum Lengkap',
                  style: AppTypography
                      .label(isDark)
                      .copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Akaun anda aktif tetapi '
                  'belum mempunyai rekod '
                  'profil kakitangan.',
                  style: AppTypography
                      .bodyMedium(isDark),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: AppColors.statusError(isDark),
          ),
          const SizedBox(height: 16),
          Text(
            'Profil Tidak Dapat Dimuatkan',
            textAlign: TextAlign.center,
            style:
                AppTypography.headingSmall(isDark),
          ),
          const SizedBox(height: 12),
          Text(
            'Semak sambungan internet '
            'atau kebenaran akses anda.',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodyMedium(isDark),
          ),
          const SizedBox(height: 20),
          AppButton(
            key: const Key('my_profile_retry'),
            label: 'Cuba Semula',
            icon: Icons.refresh,
            onPressed: () {
              _load();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final profile = _profile;

    return Scaffold(
      key: const Key('my_profile_page'),
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 760,
            ),
            child: ListView(
              padding:
                  const EdgeInsets.all(20),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key(
                      'my_profile_back',
                    ),
                    onPressed: widget.onBack,
                    icon: const Icon(
                      Icons.arrow_back,
                    ),
                    label: const Text('Kembali'),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Profil Saya',
                  style: AppTypography
                      .headingLarge(isDark),
                ),
                const SizedBox(height: 8),
                Text(
                  'Maklumat peribadi, '
                  'perkhidmatan dan akaun anda.',
                  style: AppTypography
                      .bodyMedium(isDark),
                ),
                const SizedBox(height: 20),

                if (_loading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    'Memuatkan profil...',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .bodyMedium(isDark),
                  ),
                ] else if (_failed ||
                    profile == null) ...[
                  _errorState(isDark),
                ] else ...[
                  _header(profile, isDark),
                  const SizedBox(height: 16),

                  if (profile.hasProfile) ...[
                    _personalDetails(
                      profile,
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _serviceDetails(
                      profile,
                      isDark,
                    ),
                    const SizedBox(height: 16),
                  ] else ...[
                    _incompleteProfile(isDark),
                    const SizedBox(height: 16),
                  ],

                  _accountDetails(profile, isDark),
                  const SizedBox(height: 20),

                  AppButton(
                    key: const Key(
                      'my_profile_refresh',
                    ),
                    label: 'Muat Semula Profil',
                    icon: Icons.refresh,
                    type: AppButtonType.secondary,
                    onPressed: () {
                      _load();
                    },
                  ),
                ],

                const SizedBox(height: 24),
                Text(
                  'UPP ONE | V1.0',
                  textAlign: TextAlign.center,
                  style:
                      AppTypography.caption(isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
