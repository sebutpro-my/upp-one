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
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  final _service = const MyStaffProfileService();
  final _formKey = GlobalKey<FormState>();
  final _displayName = TextEditingController();
  final _phoneNumber = TextEditingController();

  MyStaffProfile? _profile;
  bool _loading = true;
  bool _failed = false;
  bool _editing = false;
  bool _saving = false;
  String? _notice;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _requestGeneration++;
    _displayName.dispose();
    _phoneNumber.dispose();
    super.dispose();
  }

  Future<void> _load({String? notice}) async {
    if (!mounted || _saving) return;
    final generation = ++_requestGeneration;

    setState(() {
      _loading = true;
      _failed = false;
      _editing = false;
      _profile = null;
      _notice = notice;
    });
    _displayName.clear();
    _phoneNumber.clear();

    try {
      final profile = await _service.fetchProfile();
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _profile = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  void _beginEdit() {
    final profile = _profile;
    if (_loading || _saving || _editing || profile == null ||
        !profile.hasProfile || !profile.isActive ||
        profile.updatedAt == null) {
      return;
    }
    _displayName.text = profile.displayName ?? '';
    _phoneNumber.text = profile.phoneNumber ?? '';
    setState(() {
      _editing = true;
      _notice = null;
    });
  }

  void _cancelEdit() {
    if (_saving) return;
    setState(() => _editing = false);
    _displayName.clear();
    _phoneNumber.clear();
  }

  String? _validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.runes.length > 100) {
      return 'Maksimum 100 aksara.';
    }
    if (name.runes.any((code) =>
        code < 32 || (code >= 127 && code <= 159))) {
      return 'Nama paparan mengandungi aksara tidak sah.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').trim();
    if (phone.isEmpty) return null;
    if (phone.length > 30 ||
        !RegExp(r'^[+]?[0-9][0-9 ()-]*$').hasMatch(phone)) {
      return 'Masukkan nombor telefon yang sah (maksimum 30 aksara).';
    }
    return null;
  }

  Future<void> _save() async {
    final original = _profile;
    if (!mounted || !_editing || _saving || _loading ||
        original == null || !original.hasProfile ||
        original.updatedAt == null) {
      return;
    }
    if (_formKey.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();
    final generation = ++_requestGeneration;
    final name = _displayName.text;
    final phone = _phoneNumber.text;

    setState(() {
      _saving = true;
      _notice = null;
    });

    String notice;
    try {
      final result = await _service.updateProfile(
        originalProfile: original,
        displayName: name,
        phoneNumber: phone,
      );
      notice = switch (result.status) {
        MyProfileUpdateStatus.updated =>
          'Perubahan profil berjaya disimpan.',
        MyProfileUpdateStatus.unchanged =>
          'Tiada perubahan pada profil.',
        MyProfileUpdateStatus.conflict =>
          'Profil telah berubah. Semak maklumat terkini sebelum mengedit semula.',
      };
    } catch (_) {
      // A failed response does not prove that the mutation failed.
      // Never retry a mutation automatically.
      notice = 'Keputusan penyimpanan tidak dapat disahkan. '
          'Semak profil terkini sebelum mencuba semula.';
    }

    if (!mounted || generation != _requestGeneration) return;
    setState(() => _saving = false);
    await _load(notice: notice);
  }

  String _value(String? value) =>
      value == null || value.trim().isEmpty ? 'Belum ditetapkan' : value;

  String _roleLabel(String code) => UserRole.fromCode(code)?.label ?? code;

  Widget _section({
    required String title,
    required IconData icon,
    required bool isDark,
    required List<Widget> children,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary(isDark)),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: AppTypography.headingSmall(isDark))),
            ],
          ),
          const Divider(height: 28),
          ...children,
        ],
      ),
    );
  }

  Widget _field({required String label, required String value, required bool isDark}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.bodySmall(isDark).copyWith(
            color: AppColors.secondaryText(isDark),
          )),
          const SizedBox(height: 5),
          SelectableText(value, style: AppTypography.bodyMedium(isDark).copyWith(
            fontWeight: FontWeight.w500,
          )),
        ],
      ),
    );
  }

  Widget _header(MyStaffProfile profile, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary(isDark).withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: Text(profile.initials, style: AppTypography.headingLarge(isDark).copyWith(
              color: AppColors.primary(isDark),
            )),
          ),
          const SizedBox(height: 16),
          Text(profile.fullName ?? 'Pengguna UPP ONE', textAlign: TextAlign.center,
            style: AppTypography.headingLarge(isDark)),
          const SizedBox(height: 8),
          Text(profile.positionLabel ?? 'Jawatan belum ditetapkan', textAlign: TextAlign.center,
            style: AppTypography.bodyMedium(isDark)),
          const SizedBox(height: 12),
          const AppStatusBadge(label: 'Akaun Aktif', tone: AppStatusBadgeTone.success),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          Text('Unit Pembangunan dan Penyelenggaraan', textAlign: TextAlign.center,
            style: AppTypography.bodySmall(isDark)),
          const SizedBox(height: 4),
          Text('Jabatan Agama Islam Negeri Johor', textAlign: TextAlign.center,
            style: AppTypography.bodySmall(isDark).copyWith(color: AppColors.secondaryText(isDark))),
        ],
      ),
    );
  }

  Widget _editForm(MyStaffProfile profile, bool isDark) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(label: 'Nama penuh (baca sahaja)', value: _value(profile.fullName), isDark: isDark),
          TextFormField(
            key: const Key('my_profile_display_name'),
            controller: _displayName,
            enabled: !_saving,
            style: AppTypography.bodyMedium(isDark),
            decoration: const InputDecoration(
              labelText: 'Nama paparan',
              helperText: 'Pilihan',
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
            validator: _validateName,
          ),
          const SizedBox(height: 20),
          TextFormField(
            key: const Key('my_profile_phone_number'),
            controller: _phoneNumber,
            enabled: !_saving,
            style: AppTypography.bodyMedium(isDark),
            decoration: const InputDecoration(
              labelText: 'Nombor telefon',
              helperText: 'Pilihan',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            validator: _validatePhone,
          ),
          const SizedBox(height: 20),
          _field(label: 'E-mel rasmi (baca sahaja)', value: _value(profile.officialEmail), isDark: isDark),
          Text('Hanya nama paparan dan nombor telefon boleh dikemas kini sendiri. '
            'Kosongkan medan untuk membuang maklumat pilihan tersebut.',
            style: AppTypography.bodySmall(isDark)),
          const SizedBox(height: 16),
          if (_saving) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text('Menyimpan perubahan...', textAlign: TextAlign.center,
              style: AppTypography.bodyMedium(isDark)),
          ] else ...[
            AppButton(
              key: const Key('my_profile_save'),
              label: 'Simpan Perubahan',
              icon: Icons.save_outlined,
              onPressed: () { _save(); },
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('my_profile_cancel'),
              label: 'Batal',
              type: AppButtonType.secondary,
              onPressed: _cancelEdit,
            ),
          ],
        ],
      ),
    );
  }

  Widget _personalDetails(MyStaffProfile profile, bool isDark) {
    return _section(
      title: 'Maklumat Peribadi', icon: Icons.person_outline, isDark: isDark,
      children: [
        if (_editing) _editForm(profile, isDark) else ...[
          _field(label: 'Nama penuh', value: _value(profile.fullName), isDark: isDark),
          _field(label: 'Nama paparan', value: _value(profile.displayName), isDark: isDark),
          _field(label: 'E-mel rasmi', value: _value(profile.officialEmail), isDark: isDark),
          _field(label: 'Nombor telefon', value: _value(profile.phoneNumber), isDark: isDark),
          if (profile.updatedAt != null && profile.isActive)
            AppButton(
              key: const Key('my_profile_edit'),
              label: 'Kemas Kini Profil',
              icon: Icons.edit_outlined,
              onPressed: _beginEdit,
            ),
        ],
      ],
    );
  }

  Widget _serviceDetails(MyStaffProfile profile, bool isDark) {
    return _section(
      title: 'Maklumat Perkhidmatan', icon: Icons.work_outline, isDark: isDark,
      children: [
        _field(label: 'Jawatan', value: _value(profile.positionLabel), isDark: isDark),
        _field(label: 'Gred jawatan', value: _value(profile.positionGrade), isDark: isDark),
        _field(label: 'Pegawai penyelia', value: _value(profile.supervisorName), isDark: isDark),
        _field(label: 'Kawasan penyeliaan', value: profile.supervisionAreas.isEmpty
          ? 'Belum ditetapkan' : profile.supervisionAreas.join('\n'), isDark: isDark),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, size: 18, color: AppColors.secondaryText(isDark)),
            const SizedBox(width: 8),
            Expanded(child: Text('Maklumat perkhidmatan diuruskan oleh pentadbir.',
              style: AppTypography.bodySmall(isDark).copyWith(color: AppColors.secondaryText(isDark)))),
          ],
        ),
      ],
    );
  }

  Widget _accountDetails(MyStaffProfile profile, bool isDark) {
    return _section(
      title: 'Maklumat Akaun', icon: Icons.shield_outlined, isDark: isDark,
      children: [
        _field(label: 'E-mel log masuk', value: _value(profile.loginEmail), isDark: isDark),
        _field(label: 'Peranan sistem', value: profile.roles.isEmpty
          ? 'Belum ditetapkan' : profile.roles.map(_roleLabel).join('\n'), isDark: isDark),
        _field(label: 'Status akaun', value: 'Aktif', isDark: isDark),
        _field(label: 'Penyedia autentikasi', value: 'Supabase Auth', isDark: isDark),
      ],
    );
  }

  Widget _incompleteProfile(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: AppColors.statusInfo(isDark)),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Profil Belum Lengkap', style: AppTypography.label(isDark).copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('Akaun anda aktif tetapi belum mempunyai rekod profil kakitangan.',
                style: AppTypography.bodyMedium(isDark)),
            ],
          )),
        ],
      ),
    );
  }

  Widget _errorState(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.statusError(isDark)),
          const SizedBox(height: 16),
          Text('Profil Tidak Dapat Dimuatkan', textAlign: TextAlign.center,
            style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 12),
          Text('Semak sambungan internet atau kebenaran akses anda.', textAlign: TextAlign.center,
            style: AppTypography.bodyMedium(isDark)),
          const SizedBox(height: 20),
          AppButton(key: const Key('my_profile_retry'), label: 'Cuba Semula', icon: Icons.refresh,
            onPressed: () { _load(notice: _notice); }),
        ],
      ),
    );
  }

  Widget _noticeCard(String notice, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: AppColors.statusInfo(isDark)),
          const SizedBox(width: 12),
          Expanded(child: Text(notice, key: const Key('my_profile_notice'),
            style: AppTypography.bodyMedium(isDark))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = _profile;
    final notice = _notice;

    return Scaffold(
      key: const Key('my_profile_page'),
      backgroundColor: AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('my_profile_back'),
                    onPressed: _saving ? null : widget.onBack,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Kembali'),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Profil Saya', style: AppTypography.headingLarge(isDark)),
                const SizedBox(height: 8),
                Text('Maklumat peribadi, perkhidmatan dan akaun anda.', style: AppTypography.bodyMedium(isDark)),
                const SizedBox(height: 20),
                if (notice != null) ...[
                  _noticeCard(notice, isDark),
                  const SizedBox(height: 16),
                ],
                if (_loading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('Memuatkan profil...', textAlign: TextAlign.center, style: AppTypography.bodyMedium(isDark)),
                ] else if (_failed || profile == null) ...[
                  _errorState(isDark),
                ] else ...[
                  _header(profile, isDark),
                  const SizedBox(height: 16),
                  if (profile.hasProfile) ...[
                    _personalDetails(profile, isDark),
                    const SizedBox(height: 16),
                    _serviceDetails(profile, isDark),
                    const SizedBox(height: 16),
                  ] else ...[
                    _incompleteProfile(isDark),
                    const SizedBox(height: 16),
                  ],
                  _accountDetails(profile, isDark),
                  if (!_editing && !_saving) ...[
                    const SizedBox(height: 20),
                    AppButton(
                      key: const Key('my_profile_refresh'),
                      label: 'Muat Semula Profil', icon: Icons.refresh,
                      type: AppButtonType.secondary,
                      onPressed: () { _load(); },
                    ),
                  ],
                ],
                const SizedBox(height: 24),
                Text('UPP ONE | V1.0', textAlign: TextAlign.center, style: AppTypography.caption(isDark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
