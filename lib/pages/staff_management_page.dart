import 'package:material_ui/material_ui.dart';
import 'staff_registration_form.dart';
import 'staff_batch_onboarding_page.dart';
import '../core/models/user_role.dart';

import '../core/models/user_access_profile.dart';
import '../core/models/registration_draft.dart';
import '../core/services/supabase_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_dropdown.dart';
import '../widgets/app_status_badge.dart';
import '../widgets/app_text_field.dart';

class StaffManagementPage extends StatefulWidget {
  final bool canManage;
  final bool canUpdate;
  final bool canCreate;
  final RegistrationDraft registrationDraft;
  final VoidCallback onBack;
  const StaffManagementPage({super.key, required this.canManage,
    required this.canUpdate, required this.canCreate,
    required this.registrationDraft, required this.onBack});

  @override
  State<StaffManagementPage> createState() => _StaffManagementPageState();
}

class _StaffManagementPageState extends State<StaffManagementPage> {
  final _search = TextEditingController();
  final _form = GlobalKey<FormState>();
  static const _fields = <String, String>{
    'full_name': 'Nama penuh', 'display_name': 'Nama paparan',
    'position_grade': 'Gred jawatan', 'official_email': 'E-mel rasmi',
    'phone_number': 'Nombor telefon',
  };
  static const _lengths = <String, int>{'full_name': 200, 'display_name': 100,
    'position_grade': 30, 'official_email': 254, 'phone_number': 30};
  final _edit = <String, TextEditingController>{
    for (final field in _fields.keys) field: TextEditingController(),
  };
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _positions = [];
  String _status = 'all';
  String? _selected;
  String? _position;
  String _supervisor = '';
  String? _confirmation;
  String? _message;
  bool _loading = true;
  bool _busy = false;
  bool _failed = false;
  bool _batchOpen = false;


  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _search.dispose();
    for (final controller in _edit.values) { controller.dispose(); }
    super.dispose();
  }

  String _value(Map<String, dynamic> row, String key) => row[key]?.toString() ?? '';
  String _name(Map<String, dynamic> row) => _value(row, 'full_name').isEmpty
      ? 'Profil belum lengkap' : _value(row, 'full_name');
  String _label(String status) => UserAccessStatus.fromCode(status)?.label ?? 'Tidak diketahui';
  AppStatusBadgeTone _tone(String status) => switch (status) {
    'active' => AppStatusBadgeTone.success,
    'pending' => AppStatusBadgeTone.warning,
    'suspended' => AppStatusBadgeTone.danger,
    _ => AppStatusBadgeTone.neutral,
  };
  Map<String, dynamic>? get _target {
    for (final row in _staff) { if (row['user_id'] == _selected) return row; }
    return null;
  }

  Future<void> _load({String? message}) async {
    if (!mounted) return;
    setState(() { _loading = true; _failed = false; _staff = []; _positions = [];
      _selected = null; _confirmation = null; _message = message; });
    try {
      final client = SupabaseService.client;
      final data = await client.rpc('list_staff_directory');
      final rows = (data as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final positions = widget.canManage
          ? await client.from('organization_positions').select('code,label,is_active').order('sort_order')
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() { _staff = rows; _positions = positions; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _failed = true; _loading = false; _staff = []; _positions = [];
        _message = 'Senarai tidak dapat dimuatkan. Semak sambungan atau kebenaran akses.'; });
    }
  }

  void _select(Map<String, dynamic> row) {
    setState(() {
      _selected = _value(row, 'user_id'); _confirmation = null; _message = null;
      for (final field in _fields.keys) { _edit[field]!.text = _value(row, field); }
      _position = _value(row, 'position_code');
      _supervisor = _value(row, 'supervisor_user_id');
    });
  }

  Future<void> _mutate(String rpc, Map<String, dynamic> params) async {
    if (_busy || _target == null || !widget.canManage) return;
    if (rpc == 'manage_staff_profile' && params['p_operation'] == 'update' && !widget.canUpdate) return;
    setState(() { _busy = true; _message = null; _confirmation = null; });
    try {
      final result = await SupabaseService.client.rpc(rpc, params: params);
      if (result != true) throw StateError('Rejected');
      if (!mounted) return;
      await _load(message: 'Perubahan berjaya disimpan.');
    } catch (_) {
      if (!mounted) return;
      // Do not retry blindly: a network interruption can hide a committed result.
      await _load(message: 'Perubahan tidak dapat disahkan. Semak rekod terkini sebelum mencuba semula.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validate(String field, String? raw) {
    final value = (raw ?? '').trim();
    if (field == 'full_name' && value.isEmpty) return 'Nama penuh wajib diisi.';
    if (value.length > _lengths[field]!) return 'Terlalu panjang.';
    if (field == 'official_email' && value.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) return 'E-mel tidak sah.';
    if (field == 'phone_number' && value.isNotEmpty && !RegExp(r'^[+]?[0-9][0-9 ()-]*$').hasMatch(value)) return 'Nombor telefon tidak sah.';
    return null;
  }

  Widget _detail(Map<String, dynamic> row) {
    final id = _value(row, 'user_id');
    final status = _value(row, 'status');
    final hasProfile = row['has_profile'] == true;
    final self = id == SupabaseService.client.auth.currentUser?.id;
    final positions = _positions.where((p) => p['is_active'] == true || p['code'] == _position).toList();
    final supervisors = _staff.where((s) => s['user_id'] != id && s['has_profile'] == true).toList();
    final supervisorValue = supervisors.any((s) => s['user_id'] == _supervisor) ? _supervisor : '';
    return AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_name(row), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Text(_value(row, 'position_label').isEmpty ? 'Jawatan belum ditetapkan' : _value(row, 'position_label')),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: AppStatusBadge(label: _label(status), tone: _tone(status))),
      if (widget.canManage && hasProfile) ...[
        const Divider(height: 32),
        const Text('Maklumat profil'),
        Form(key: _form, child: Column(children: [
          for (final entry in _fields.entries) ...[
            const SizedBox(height: 12),
            AppTextField(label: entry.value, controller: _edit[entry.key],
              maxLength: _lengths[entry.key], isRequired: entry.key == 'full_name',
              enabled: !_busy && widget.canUpdate,
              validator: (value) => _validate(entry.key, value)),
          ],
        ])),
        if (widget.canUpdate) ...[
          const SizedBox(height: 12),
          AppButton(label: 'Simpan Maklumat Profil', onPressed: _busy ? null : () {
            if (_form.currentState?.validate() != true) return;
            _mutate('manage_staff_profile', {'p_user_id': id, 'p_operation': 'update',
              'p_data': {for (final key in _fields.keys) key: _edit[key]!.text.trim().isEmpty ? null : _edit[key]!.text.trim()}});
          }),
        ],
        const Divider(height: 32),
        const Text('Jawatan dan penyelia'),
        const SizedBox(height: 12),
        AppDropdown<String>(key: ValueKey('position-$id'), label: 'Jawatan',
          initialValue: positions.any((p) => p['code'] == _position) ? _position : null,
          items: [for (final p in positions) DropdownMenuItem(value: _value(p, 'code'), child: Text(_value(p, 'label')))],
          enabled: !_busy, onChanged: (value) => setState(() => _position = value)),
        const SizedBox(height: 12),
        AppDropdown<String>(key: ValueKey('supervisor-$id'), label: 'Penyelia', initialValue: supervisorValue,
          items: [const DropdownMenuItem(value: '', child: Text('Tiada penyelia')),
            for (final s in supervisors) DropdownMenuItem(value: _value(s, 'user_id'), child: Text(_name(s)))],
          enabled: !_busy, onChanged: (value) => setState(() => _supervisor = value ?? '')),
        const SizedBox(height: 12),
        AppButton(label: 'Simpan Jawatan dan Penyelia', onPressed: _busy || _position == null || _position!.isEmpty ? null : () {
          _mutate('manage_staff_profile', {'p_user_id': id, 'p_operation': 'change_position',
            'p_data': {'position_code': _position, 'supervisor_user_id': _supervisor.isEmpty ? null : _supervisor}});
        }),
      ],
      if (widget.canManage) ...[
        const Divider(height: 32),
        _AccountAdministrationPanel(
          key: ValueKey('account-admin-$id'), userId: id,
          positionCode: _value(row, 'position_code'),
          parentBusy: _busy,
          onAppointmentBusy: (value) {
            if (mounted) setState(() => _busy = value);
          },
          onAppointmentResult: (message) => _load(message: message),
          actorNames: {
            for (final staff in _staff)
              if (_value(staff, 'full_name').trim().isNotEmpty)
                _value(staff, 'user_id'): _value(staff, 'full_name'),
          },
        ),
      ],
      if (widget.canManage && !self && hasProfile) ...[
        const Divider(height: 32), const Text('Pengurusan status akaun'), const SizedBox(height: 12),
        if (status != 'active') AppButton(label: 'Aktifkan Akaun', onPressed: _busy ? null : () => setState(() => _confirmation = 'activate')),
        if (status == 'active') AppButton(label: 'Gantung Akaun', type: AppButtonType.danger, onPressed: _busy ? null : () => setState(() => _confirmation = 'suspend')),
        if (status != 'inactive') ...[const SizedBox(height: 8), AppButton(label: 'Nyahaktifkan Akaun', type: AppButtonType.secondary, onPressed: _busy ? null : () => setState(() => _confirmation = 'deactivate'))],
        if (_confirmation != null) ...[
          const SizedBox(height: 12),
          Text('Sahkan tindakan ${_confirmation == 'activate' ? 'pengaktifan' : _confirmation == 'suspend' ? 'penggantungan' : 'nyahaktif'} untuk ${_name(row)}?'),
          const SizedBox(height: 8),
          AppButton(label: 'Sahkan Tindakan', onPressed: _busy ? null : () => _mutate('manage_account_status', {'p_user_id': id, 'p_operation': _confirmation})),
          AppButton(label: 'Batal', type: AppButtonType.secondary, onPressed: _busy ? null : () => setState(() => _confirmation = null)),
        ],
      ],
      if (!hasProfile) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Akaun ini belum mempunyai profil kakitangan.')),
      const SizedBox(height: 16),
      AppButton(label: 'Kembali ke Senarai', type: AppButtonType.secondary, onPressed: _busy ? null : () => setState(() { _selected = null; _confirmation = null; })),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    if (_batchOpen && widget.canManage && widget.canCreate && !_loading && !_failed) {
      return StaffBatchOnboardingPage(onBack: () {
        setState(() => _batchOpen = false);
        _load();
      });
    }
    if (widget.registrationDraft.isOpen && widget.canManage &&
        widget.canCreate && !_loading && !_failed) {
      return StaffRegistrationForm(
        positions: _positions.where((p) => p['is_active'] == true).toList(),
        draft: widget.registrationDraft,
        onBack: () => setState(widget.registrationDraft.clear),
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final query = _search.text.trim().toLowerCase();
    final filtered = _staff.where((row) => (_status == 'all' || row['status'] == _status) &&
      ('${_name(row)} ${_value(row, 'position_label')} ${_value(row, 'display_name')}').toLowerCase().contains(query)).toList();
    final target = _target;
    return Scaffold(backgroundColor: AppColors.background(dark), body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760), child: ListView(padding: const EdgeInsets.all(20), children: [
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _busy ? null : widget.onBack, icon: const Icon(Icons.arrow_back), label: const Text('Kembali ke Dashboard'))),
        Text(widget.canManage ? 'Pengurusan Kakitangan' : 'Direktori Kakitangan', style: AppTypography.headingLarge(dark)),
        const SizedBox(height: 8), Text(widget.canManage ? 'Urus profil, jawatan, peranan dan status akaun.' : 'Direktori kakitangan — paparan sahaja.'),
        if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_message!)),
        const SizedBox(height: 12),
        if (_loading || _busy) const LinearProgressIndicator(),
        if (!_loading && !_busy && _failed) AppButton(label: 'Cuba Semula', onPressed: () => _load()),
        if (!_loading && !_failed && target != null) _detail(target),
        if (!_loading && !_failed && target == null) ...[
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Jumlah akaun: ${_staff.length}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final s in UserAccessStatus.values) AppStatusBadge(label: '${s.label}: ${_staff.where((r) => r['status'] == s.code).length}', tone: _tone(s.code))]),
          ])),
          const SizedBox(height: 16),
          AppTextField(label: 'Carian kakitangan', controller: _search, prefixIcon: Icons.search, onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          AppDropdown<String>(label: 'Status akaun', initialValue: _status, items: [const DropdownMenuItem(value: 'all', child: Text('Semua status')), for (final s in UserAccessStatus.values) DropdownMenuItem(value: s.code, child: Text(s.label))], onChanged: (v) => setState(() => _status = v ?? 'all')),
          const SizedBox(height: 12), AppButton(label: 'Muat Semula', icon: Icons.refresh, type: AppButtonType.secondary, onPressed: _busy ? null : () => _load()),
          if (widget.canManage) ...[
            const SizedBox(height: 12),
            if (widget.canCreate)
              AppButton(label: 'Daftar Kakitangan Baharu', icon: Icons.person_add, onPressed: _busy ? null : () => setState(() => widget.registrationDraft.isOpen = true)),
            if (widget.canCreate) ...[
              const SizedBox(height: 8),
              AppButton(label: 'Pendaftaran Berkelompok', type: AppButtonType.secondary,
                onPressed: _busy ? null : () => setState(() => _batchOpen = true)),
            ],
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text(bool.fromEnvironment('UPP_ONE_STAFF_ONBOARDING')
                  ? 'Onboarding Production terkawal. Penghantaran tertakluk kepada kebenaran pelayan.'
                  : 'Borang dalam mod semakan. Penghantaran jemputan masih ditutup.')),
          ],
          if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Tiada rekod sepadan.')),
          for (final row in filtered) ...[
            const SizedBox(height: 10), AppCard(onTap: _busy ? null : () => _select(row), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name(row), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4), Text(_value(row, 'position_label').isEmpty ? 'Jawatan belum ditetapkan' : _value(row, 'position_label')),
              const SizedBox(height: 8), AppStatusBadge(label: _label(_value(row, 'status')), tone: _tone(_value(row, 'status'))),
            ])),
          ],
        ],
      ]),
    ))));
  }
}

// Kept inside the existing guarded staff detail, not a separate Navigator route.
class _AccountAdministrationPanel extends StatefulWidget {
  final String userId;
  final Map<String, String> actorNames;
  final String positionCode;
  final Future<void> Function(String) onAppointmentResult;
  final bool parentBusy;
  final ValueChanged<bool> onAppointmentBusy;
  const _AccountAdministrationPanel({super.key, required this.userId,
    required this.actorNames, required this.positionCode,
    required this.onAppointmentResult, required this.parentBusy,
    required this.onAppointmentBusy});

  @override
  State<_AccountAdministrationPanel> createState() => _AccountAdministrationPanelState();
}

class _AccountAdministrationPanelState extends State<_AccountAdministrationPanel> {
  final String? _actor = SupabaseService.client.auth.currentUser?.id;
  Map<String, dynamic>? _details;
  List<Map<String, dynamic>>? _history;
  Set<String> _selectedRoles = {};
  bool _busy = false;
  bool _confirm = false;
  bool _opened = false;
  String? _notice;
  String? _auditNotice;
  Map<String, dynamic>? _appointment;
  final _approvalReference = TextEditingController();

  @override
  void dispose() {
    _approvalReference.dispose();
    super.dispose();
  }

  bool get _appointmentCandidate => _current && _editable &&
      widget.positionCode == 'ppp' && _roles.length == 1 &&
      _roles.single == 'management';
  bool get _appointmentReady => _appointmentCandidate &&
      _appointment?['enabled'] == true && _appointment?['eligible'] == true &&
      _appointment?['target_user_id'] == widget.userId &&
      _approvalReference.text.trim().length >= 3 &&
      _approvalReference.text.trim().length <= 200;

  Future<void> _previewAppointment() async {
    if (_busy || widget.parentBusy || !_appointmentCandidate || _changed || _confirm) return;
    setState(() {
      _busy = true;
      _appointment = null;
      _approvalReference.clear();
      _notice = null;
    });
    try {
      final response = await SupabaseService.client.rpc(
        'preview_unit_head_appointment',
        params: {'p_target_user_id': widget.userId},
      );
      if (!_current) return;
      final preview = Map<String, dynamic>.from(response as Map);
      if (preview['target_user_id'] != widget.userId) {
        throw StateError('Appointment target mismatch');
      }
      setState(() => _appointment = preview);
    } catch (_) {
      if (_current) {
        setState(() => _notice = 'Semakan pelantikan tidak dapat disahkan.');
      }
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _appoint() async {
    if (_busy || widget.parentBusy || !_appointmentReady || !_current || _changed || _confirm) return;
    final holder = _appointment!['current_holder_id'];
    final reference = _approvalReference.text.trim();
    final onBusy = widget.onAppointmentBusy;
    final onResult = widget.onAppointmentResult;
    onBusy(true);
    setState(() {
      _busy = true;
      _appointment = null;
      _approvalReference.clear();
      _notice = null;
    });
    String notice;
    try {
      final response = await SupabaseService.client.rpc('appoint_unit_head', params: {
        'p_target_user_id': widget.userId,
        'p_expected_holder_id': holder,
        'p_approval_reference': reference,
      });
      final result = Map<String, dynamic>.from(response as Map);
      notice = switch (result['status']) {
        'updated' => 'Pelantikan Ketua Unit berjaya. Ketua Unit baharu perlu log masuk semula.',
        'conflict' => 'Pemegang Ketua Unit berubah. Semak semula sebelum pelantikan.',
        _ => 'Pelantikan tidak dapat disahkan. Semak rekod dan audit sebelum mencuba semula.',
      };
    } catch (_) {
      notice = 'Pelantikan tidak dapat disahkan. Semak rekod dan audit sebelum mencuba semula.';
    }
    try {
      if (_current) await onResult(notice);
    } finally {
      onBusy(false);
    }
  }

  Widget _appointmentSection() {
    final preview = _appointment;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(height: 32),
      Text('Pelantikan Ketua Unit', style: Theme.of(context).textTheme.titleMedium),
      const Text('Pelantikan khas bagi jawatan Penolong Pengarah Pembangunan. '
          'Rekod kelulusan jabatan diperlukan.'),
      const SizedBox(height: 8),
      AppButton(label: 'Semak Pelantikan Ketua Unit', type: AppButtonType.secondary,
          onPressed: _busy || widget.parentBusy || _changed || _confirm ? null : _previewAppointment),
      if (preview != null) ...[
        const SizedBox(height: 12),
        Text('Calon: ${preview['target_name'] ?? 'Nama tidak tersedia'}'),
        Text(preview['current_holder_id'] == null
            ? 'Pemegang semasa: Tiada'
            : 'Pemegang semasa: ${preview['current_holder_name'] ?? 'Nama tidak tersedia'} '
                '(${preview['current_holder_status'] ?? 'Status tidak tersedia'})'),
        if (preview['enabled'] != true)
          const Text('Pelantikan ditutup pada pelayan. Tiada perubahan dibenarkan.')
        else if (preview['eligible'] != true)
          const Text('Calon atau pemegang semasa tidak memenuhi syarat.')
        else ...[
          const Text('Peranan calon: Pengurusan → Ketua Unit. '
              'Jika ada pemegang lama, peranannya menjadi Pemerhati dan akaunnya dinyahaktifkan. '
              'Sesi dan draf pelayan akaun terlibat akan dibersihkan.'),
          const SizedBox(height: 12),
          AppTextField(label: 'Rujukan kelulusan pelantikan', controller: _approvalReference,
              isRequired: true, maxLength: 200, enabled: !_busy,
              onChanged: (_) => setState(() {})),
          const SizedBox(height: 8),
          AppButton(label: 'Sahkan Pelantikan Ketua Unit', type: AppButtonType.danger,
              onPressed: _busy || widget.parentBusy || !_appointmentReady ? null : _appoint),
        ],
        AppButton(label: 'Batal Pelantikan', type: AppButtonType.secondary,
            onPressed: _busy ? null : () => setState(() {
              _appointment = null;
              _approvalReference.clear();
            })),
      ],
    ]);
  }

  bool get _current => mounted && _actor != null &&
      SupabaseService.client.auth.currentUser?.id == _actor;
  List<String> get _roles => List<String>.from(_details?['roles'] as List? ?? const []);
  bool get _editable => _details?['editable'] == true;
  bool get _changed => _selectedRoles.length != _roles.length ||
      !_selectedRoles.containsAll(_roles);
  String _roleLabel(String code) => UserRole.fromCode(code)?.label ?? code;
  String _roleList(dynamic value) => value is List
      ? value.map((item) => _roleLabel(item.toString())).join(', ') : '—';
  String _operation(String code) => switch (code) {
    'create' => 'Pendaftaran akaun',
    'update' => 'Kemas kini profil',
    'update_self_profile' => 'Kemas kini profil sendiri',
    'change_position' => 'Perubahan jawatan / penyelia',
    'change_roles' => 'Perubahan peranan',
    'activate' => 'Pengaktifan akaun',
    'suspend' => 'Penggantungan akaun',
    'deactivate' => 'Nyahaktif akaun',
    _ => code,
  };

  String _auditTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Masa tidak tersedia';
    const months = ['Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun',
      'Julai', 'Ogos', 'September', 'Oktober', 'November', 'Disember'];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');
    return '${date.day} ${months[date.month - 1]} ${date.year} · $hour:$minute:$second (waktu tempatan)';
  }

  Widget _auditValue(String label, String value) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: theme.textTheme.labelMedium),
        const SizedBox(height: 6),
        Text(value, style: theme.textTheme.bodyMedium),
      ]),
    );
  }

  Widget _auditCard(Map<String, dynamic> row) {
    final theme = Theme.of(context);
    final operation = row['operation']?.toString() ?? '';
    final actorId = row['actor_user_id']?.toString() ?? '';
    final actorName = widget.actorNames[actorId] ??
        (actorId.isNotEmpty && actorId == _actor
            ? 'Akaun anda (nama profil belum tersedia)'
            : 'Nama pelaksana tidak tersedia');
    final hasRoles = row['old_roles'] is List && row['new_roles'] is List;
    final hasStatus = row['old_status'] != null && row['new_status'] != null;
    final approvalReference = row['appointment_reference']?.toString();
    String statusLabel(dynamic value) =>
        UserAccessStatus.fromCode(value.toString())?.label ?? value.toString();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
        color: theme.colorScheme.surface,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(operation == 'change_roles' ? Icons.security : Icons.history,
            color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_operation(operation), style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(_auditTime(row['created_at']), style: theme.textTheme.bodySmall),
          ])),
        ]),
        if (hasRoles || hasStatus) ...[
          const Divider(height: 24),
          _auditValue('Sebelum perubahan', hasRoles
              ? _roleList(row['old_roles']) : statusLabel(row['old_status'])),
          Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Icon(Icons.arrow_downward, color: theme.colorScheme.primary)),
          _auditValue('Selepas perubahan', hasRoles
              ? _roleList(row['new_roles']) : statusLabel(row['new_status'])),
        ] else ...[
          const SizedBox(height: 12),
          Text('Butiran sebelum dan selepas tidak direkodkan untuk aktiviti ini.',
            style: theme.textTheme.bodySmall),
        ],
        const Divider(height: 24),
        if (approvalReference != null) ...[
          _auditValue('Rujukan kelulusan pelantikan', approvalReference),
          const SizedBox(height: 12),
        ],
        Text('Dilaksanakan oleh', style: theme.textTheme.labelMedium),
        const SizedBox(height: 4),
        Text(actorName, style: theme.textTheme.bodyMedium),
        if (actorId.isNotEmpty) ...[
          const SizedBox(height: 4),
          SelectableText('ID pelaksana: $actorId', style: theme.textTheme.bodySmall),
        ],
      ]),
    );
  }

  Future<void> _load({String? notice}) async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _opened = true;
      _details = null;
      _history = null;
      _selectedRoles = {};
      _confirm = false;
      _notice = notice;
      _auditNotice = null;
      _appointment = null;
      _approvalReference.clear();
    });
    try {
      final result = await SupabaseService.client.rpc('get_account_role_details',
          params: {'p_user_id': widget.userId});
      final details = Map<String, dynamic>.from(result as Map);
      final roles = List<String>.from(details['roles'] as List);
      if (!_current) return;
      setState(() {
        _details = details;
        _selectedRoles = roles.toSet();
      });
      try {
        final history = await SupabaseService.client.rpc('list_account_activity',
            params: {'p_user_id': widget.userId, 'p_limit': 50});
        if (!_current) return;
        setState(() => _history = (history as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList());
      } catch (_) {
        if (_current) {
          setState(() => _auditNotice = 'Sejarah tidak dapat dimuatkan. Semak akses atau sambungan.');
        }
      }
    } catch (_) {
      if (_current) {
        setState(() => _notice = 'Butiran peranan tidak dapat dimuatkan. Semak akses atau sambungan.');
      }
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_current || _busy || !_editable || !_changed || !_confirm ||
        _selectedRoles.isEmpty || widget.userId == _actor) {
      return;
    }
    final expected = _roles..sort();
    final proposed = _selectedRoles.toList()..sort();
    setState(() { _busy = true; _confirm = false; _notice = null; });
    String notice;
    try {
      final response = await SupabaseService.client.rpc('manage_account_roles', params: {
        'p_user_id': widget.userId,
        'p_expected_roles': expected,
        'p_new_roles': proposed,
      });
      final result = Map<String, dynamic>.from(response as Map);
      notice = switch (result['status']) {
        'updated' => 'Peranan disimpan. Kakitangan perlu log masuk semula.',
        'unchanged' => 'Tiada perubahan peranan.',
        'conflict' => 'Konflik peranan. Semak pilihan terkini sebelum mencuba semula.',
        _ => 'Keputusan tidak dapat disahkan. Semak rekod terkini.',
      };
    } catch (_) {
      notice = 'Perubahan tidak dapat disahkan. Semak rekod terkini sebelum mencuba semula.';
    }
    if (!_current) return;
    setState(() => _busy = false);
    await _load(notice: notice);
  }

  @override
  Widget build(BuildContext context) {
    final details = _details;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Pentadbiran akaun', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      AppButton(label: _opened ? 'Muat Semula Peranan dan Sejarah' : 'Peranan, Kebenaran dan Sejarah',
        type: AppButtonType.secondary, onPressed: _busy ? null : () => _load()),
      if (_busy) const LinearProgressIndicator(),
      if (_notice != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_notice!)),
      if (details != null) ...[
        const SizedBox(height: 12),
        Text('Peranan Sistem', style: Theme.of(context).textTheme.titleMedium),
        Text(_editable ? 'Pilih sekurang-kurangnya satu peranan.' : 'Akaun atau peranan ini dilindungi / tidak boleh diubah.'),
        for (final role in UserRole.values)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(role.label),
            value: _selectedRoles.contains(role.code),
            onChanged: !_editable || _busy || _confirm || _appointment != null ||
                role == UserRole.systemAdmin || role == UserRole.unitHead
                ? null : (value) => setState(() {
                  if (value == true) {
                    _selectedRoles.add(role.code);
                  } else {
                    _selectedRoles.remove(role.code);
                  }
                }),
          ),
        if (_editable) AppButton(label: 'Simpan Peranan',
          onPressed: _busy || _confirm || _appointment != null || !_changed || _selectedRoles.isEmpty
              ? null : () => setState(() => _confirm = true)),
        if (_confirm) ...[
          const SizedBox(height: 8),
          Text('Sebelum: ${_roleList(_roles)}'),
          Text('Selepas: ${_roleList(_selectedRoles.toList()..sort())}'),
          const Text('Sesi lama dan draf pelayan kakitangan akan dibersihkan. Kakitangan perlu log masuk semula.'),
          AppButton(label: 'Sahkan Perubahan Peranan', onPressed: _busy ? null : _save),
          AppButton(label: 'Batal', type: AppButtonType.secondary,
            onPressed: _busy ? null : () => setState(() => _confirm = false)),
        ],
        if (_appointmentCandidate) _appointmentSection(),
        const Divider(height: 32),
        Text('Kebenaran Akses', style: Theme.of(context).textTheme.titleMedium),
        const Text('Kebenaran berdasarkan peranan yang telah disimpan, bukan pilihan belum disahkan.'),
        if ((details['permissions'] as List).isEmpty) const Text('Tiada kebenaran dipetakan.'),
        for (final permission in details['permissions'] as List)
          ListTile(contentPadding: EdgeInsets.zero,
            title: Text(permission['code'].toString()),
            subtitle: Text(permission['description']?.toString() ?? '')),
        const Divider(height: 32),
        Text('Sejarah Aktiviti Akaun', style: Theme.of(context).textTheme.titleMedium),
        const Text('Sehingga 50 rekod terkini.'),
        if (_auditNotice != null) Text(_auditNotice!),
        if (_history?.isEmpty == true) const Text('Tiada rekod aktiviti.'),
        for (final row in _history ?? <Map<String, dynamic>>[])
          _auditCard(row),
      ],
    ]);
  }
}
