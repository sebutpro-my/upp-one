import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/supabase_service.dart';
import '../core/services/supabase_session_identity_service.dart';
import '../core/services/form_draft_service.dart';
import '../core/models/registration_draft.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_dropdown.dart';
import '../widgets/app_text_field.dart';

/// Staff onboarding with controlled server authorization and status recovery.
class StaffRegistrationForm extends StatefulWidget {
  final List<Map<String, dynamic>> positions;
  final VoidCallback onBack;
  final RegistrationDraft draft;

  const StaffRegistrationForm({super.key, required this.positions, required this.onBack, required this.draft});

  @override
  State<StaffRegistrationForm> createState() => _StaffRegistrationFormState();
}

class _StaffRegistrationFormState extends State<StaffRegistrationForm> {
  static const _labels = <String, String>{
    'full_name': 'Nama penuh',
    'display_name': 'Nama paparan',
    'login_email': 'E-mel log masuk',
    'official_email': 'E-mel rasmi',
    'phone_number': 'Nombor telefon',
    'position_grade': 'Gred jawatan',
  };
  static const _limits = <String, int>{
    'full_name': 200, 'display_name': 100, 'login_email': 254,
    'official_email': 254, 'phone_number': 30, 'position_grade': 30,
  };
  static const _roles = <String, String>{
    'management': 'Pengurusan',
    'technical_officer': 'Pegawai teknikal',
    'administration': 'Pentadbiran',
    'finance': 'Kewangan',
    'operational_support': 'Sokongan operasi',
    'viewer': 'Pemerhati',
  };
  static const _suggestions = <String, String>{
    'ppp': 'management', 'jurutera': 'technical_officer',
    'pj': 'technical_officer', 'ptk': 'technical_officer',
    'pt': 'administration', 'ps': 'operational_support', 'pk': 'finance',
  };
  final _form = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{
    for (final field in _labels.keys) field: TextEditingController(),
  };
  String? _position;
  String? _role;
  String? _message;
  bool _busy = false;
  bool _verified = false;
  static const _clientEnabled = bool.fromEnvironment('UPP_ONE_STAFF_ONBOARDING');
  // Only R3 can enable new invitations from this build. R1 and R2 remain
  // compatible for read-only status reconciliation during a closed-gate rollout.
  static const _serverVersion = '1.0-ONBOARDING-PRODUCTION-R3';
  static const _statusVersions = {
    '1.0-ONBOARDING-PRODUCTION-R1',
    '1.0-ONBOARDING-PRODUCTION-R2',
    _serverVersion,
  };
  final _statusId = TextEditingController();
  bool _ready = false;
  bool get _attempted => widget.draft.invitationAttempted;
  bool get _completed => widget.draft.invitationCompleted;
  bool _confirmInvite = false;
  String? _verifiedSessionId;
  int _roleRevision = 0;
  int _positionRevision = 0;
  Timer? _autoSaveTimer;
  bool _autoSaveEnabled = false;
  bool _autoSaveDirty = false;
  bool _confirmServerDelete = false;
  bool _confirmServerRestore = false;
  String? _draftMessage;
  static const _draftService = FormDraftService();
  static const _draftKind = 'staff_registration';

  @override
  void initState() {
    super.initState();
    for (final entry in _controllers.entries) {
      entry.value.text = widget.draft.fields[entry.key] ?? '';
    }
    if (widget.positions.any((p) => p['code'] == widget.draft.position)) {
      _position = widget.draft.position;
      _role = _roles.containsKey(widget.draft.role) ? widget.draft.role : null;
    }
    widget.draft.position = _position;
    widget.draft.role = _role;
    _autoSaveDirty = widget.draft.hasChanges;
    _statusId.text = widget.draft.requestId ?? '';
    if (_attempted) {
      _message = 'Semak status jemputan menggunakan ID permintaan. Jangan hantar semula.';
    }
  }

  void _saveDraft() {
    for (final entry in _controllers.entries) {
      widget.draft.fields[entry.key] = entry.value.text;
    }
    widget.draft.position = _position;
    widget.draft.role = _role;
  }

  void _stopAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _autoSaveEnabled = false;
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    if (!_autoSaveEnabled || !_autoSaveDirty || _busy ||
        _confirmServerDelete || _confirmServerRestore || _confirmDiscard ||
        !widget.draft.hasChanges) {
      return;
    }
    _autoSaveTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || !_autoSaveEnabled || !_autoSaveDirty || _busy ||
          _confirmServerDelete || _confirmServerRestore || _confirmDiscard) {
        return;
      }
      unawaited(_serverDraft('save', automatic: true));
    });
  }

  void _changed() {
    _saveDraft();
    _clearResult();
    _autoSaveDirty = true;
    _draftMessage = null;
    _scheduleAutoSave();
  }

  Future<void> _requestRestore() async {
    if (_busy || _attempted || _confirmInvite) return;
    setState(_stopAutoSave);
    if (widget.draft.hasChanges) {
      setState(() {
        _confirmServerRestore = true;
        _confirmServerDelete = false;
      });
      return;
    }
    await _serverDraft('load');
  }

  Future<void> _serverDraft(String action, {bool replaceLocal = false, bool automatic = false}) async {
    if (_busy || _confirmInvite || (_attempted && !(action == 'delete' && _completed))) return;
    if (action == 'load' && widget.draft.hasChanges && !replaceLocal) return;
    if (action == 'save' && !widget.draft.hasChanges) return;
    if (action == 'delete' && widget.draft.serverRevision == null) return;
    _autoSaveTimer?.cancel();
    if (action != 'save') _stopAutoSave();
    _saveDraft();
    final payload = <String, dynamic>{
      for (final entry in _controllers.entries) entry.key: entry.value.text,
      'position_code': _position,
      'role_code': _role,
    };
    setState(() { _busy = true; _draftMessage = null; _confirmServerDelete = false; _confirmServerRestore = false; });
    try {
      final result = await _draftService.execute(
        action: action,
        kind: _draftKind,
        revision: action == 'load' ? null : widget.draft.serverRevision,
        payload: action == 'save' ? payload : null,
      );
      if (!mounted) return;
      final status = result['status'];
      if (status == 'conflict') {
        setState(() { _stopAutoSave(); _draftMessage = 'Salinan pelayan berubah atau tamat tempoh. Tiada draf ditindih. Gunakan Pulihkan Draf Tersimpan untuk mendapatkan versi terkini. Maklumat pada borang masih kekal sehingga anda mengesahkan pemulihan yang berjaya.'; });
        return;
      }
      if (action == 'load' && status == 'empty') {
        setState(() { widget.draft.serverRevision = null; _draftMessage = 'Tiada draf tersimpan yang masih sah.'; });
        return;
      }
      if (action == 'load' && status == 'found') {
        final saved = result['payload'];
        final revision = result['revision'];
        if (saved is! Map || revision is! String || revision.isEmpty) {
          throw StateError('Invalid draft');
        }
        final fields = <String, String>{};
        for (final field in _labels.keys) {
          final value = saved[field];
          if (value != null && (value is! String || value.length > _limits[field]!)) {
            throw StateError('Invalid draft field');
          }
          fields[field] = value as String? ?? '';
        }
        final position = saved['position_code'];
        final role = saved['role_code'];
        setState(() {
          for (final entry in fields.entries) {
            _controllers[entry.key]!.text = entry.value;
          }
          _position = position is String && widget.positions.any((p) => p['code'] == position) ? position : null;
          _role = _position != null && role is String && _roles.containsKey(role) ? role : null;
          _positionRevision++;
          _roleRevision++;
          widget.draft.serverRevision = revision;
          _saveDraft();
          _autoSaveDirty = false;
          _clearResult();
          _draftMessage = 'Draf dipulihkan. Semak maklumat sebelum meneruskan.';
        });
        return;
      }
      if (action == 'save' && status == 'saved' && result['revision'] is String) {
        setState(() {
          widget.draft.serverRevision = result['revision'] as String;
          _autoSaveDirty = false;
          _draftMessage = automatic ? 'Draf disimpan secara automatik pada pelayan.' : 'Draf disimpan pada pelayan. Boleh dipulihkan selama 24 jam. Tiada jemputan dihantar.';
        });
        return;
      }
      if (action == 'delete' && status == 'deleted') {
        setState(() {
          widget.draft.serverRevision = null;
          _draftMessage = 'Salinan pelayan dipadam. Maklumat yang sedang diisi masih kekal pada borang.';
        });
        return;
      }
      throw StateError('Unexpected draft response');
    } catch (_) {
      if (mounted) {
        setState(() { _stopAutoSave(); _draftMessage = 'Operasi draf tidak dapat disahkan. Auto-Save dihentikan. Semak sambungan dan pulihkan versi pelayan sebelum mencuba semula.'; });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leaveForm() {
    setState(_stopAutoSave);
    if (!widget.draft.hasChanges) {
      widget.onBack();
      return;
    }
    setState(() {
      _confirmDiscard = true;
    });
  }

  bool _confirmDiscard = false;

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _statusId.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _value(String field) => _controllers[field]!.text.trim();

  void _clearResult() {
    _confirmServerRestore = false;
    _verified = false;
    _ready = false;
    _verifiedSessionId = null;
    if (!_attempted) {
      if (_statusId.text == widget.draft.requestId) {
        _statusId.clear();
      }
      widget.draft.requestId = null;
    }
    _confirmInvite = false;
    _message = null;
  }

  String? _validate(String field, String? raw) {
    final value = (raw ?? '').trim();
    if ((field == 'full_name' || field == 'login_email') && value.isEmpty) {
      return 'Maklumat wajib diisi.';
    }
    if (value.length > _limits[field]!) return 'Terlalu panjang.';
    if ((field == 'login_email' || field == 'official_email') &&
        value.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'E-mel tidak sah.';
    }
    if (field == 'phone_number' && value.isNotEmpty &&
        !RegExp(r'^[+]?[0-9][0-9 ()-]*$').hasMatch(value)) {
      return 'Nombor telefon tidak sah.';
    }
    return null;
  }

  String _newRequestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Map<String, dynamic> _payload(String operation, String requestId) => {
    'operation': operation,
    'request_id': requestId,
    'login_email': _value('login_email').toLowerCase(),
    'role_code': _role,
    'profile': {
      'full_name': _value('full_name'),
      'position_code': _position,
      for (final key in ['display_name', 'official_email', 'phone_number', 'position_grade'])
        if (_value(key).isNotEmpty) key: _value(key),
    },
  };

  Future<void> _check() async {
    if (_busy || _attempted || _form.currentState?.validate() != true ||
        _position == null || !_roles.containsKey(_role) ||
        !widget.positions.any((p) => p['code'] == _position)) {
      return;
    }
    setState(() { _stopAutoSave(); _busy = true; _clearResult(); });
    try {
      final client = SupabaseService.client;
      final session = client.auth.currentSession;
      final sessionId = SupabaseSessionIdentityService.currentSessionId;
      if (session == null || sessionId == null) throw StateError('No session');
      bool current() => mounted &&
          client.auth.currentSession?.user.id == session.user.id &&
          SupabaseSessionIdentityService.currentSessionId == sessionId;
      final headers = {'Authorization': 'Bearer ${session.accessToken}'};
      final gate = await client.functions.invoke('manage-staff-accounts',
        headers: headers, body: {'operation': 'check_access'}).timeout(const Duration(seconds: 30));
      final data = gate.data;
      if (!current()) return;
      if (gate.status != 200 || data is! Map || data['code'] != 'AUTHORIZED' ||
          data['permission'] != 'accounts.create' || data['authorized'] != true ||
          data['account_mutations_enabled'] is! bool) {
        throw StateError('Gate not confirmed');
      }
      final enabled = _clientEnabled && data['version'] == _serverVersion &&
          data['account_mutations_enabled'] == true;
      final requestId = _newRequestId();
      final response = await client.functions.invoke('manage-staff-accounts', headers: headers,
        body: _payload('validate_registration', requestId)).timeout(const Duration(seconds: 30));
      if (!current()) return;
      final result = response.data;
      if (response.status != 200 || result is! Map ||
          result['code'] != 'REGISTRATION_DATA_VALID' ||
          result['request_id'] != requestId ||
          result['account_mutations_enabled'] != data['account_mutations_enabled'] ||
          result['version'] != data['version']) {
        throw StateError('Validation not confirmed');
      }
      setState(() {
        _verified = true;
        _ready = enabled;
        _verifiedSessionId = enabled ? sessionId : null;
        widget.draft.requestId = enabled ? requestId : null;
        _statusId.text = enabled ? requestId : '';
        _message = enabled
            ? 'Format disahkan. Semak e-mel penerima dan sahkan jemputan. Tiada akaun dicipta lagi.'
            : 'Format disahkan dalam mod semakan sahaja. Jemputan belum diaktifkan.';
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Semakan tidak dapat disahkan. Semak kebenaran dan tetapan ujian. Tiada jemputan dihantar.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _registrationAction({required bool send}) async {
    if (_busy || !_clientEnabled) return;
    final requestId = send ? widget.draft.requestId : _statusId.text.trim().toLowerCase();
    if (requestId == null || !RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$').hasMatch(requestId)) {
      setState(() => _message = 'Masukkan ID permintaan yang sah.');
      return;
    }
    if (send && (!_ready || !_verified || !_confirmInvite || _attempted ||
        _verifiedSessionId == null ||
        SupabaseSessionIdentityService.currentSessionId != _verifiedSessionId)) {
      return;
    }
    final client = SupabaseService.client;
    final session = client.auth.currentSession;
    final sessionId = SupabaseSessionIdentityService.currentSessionId;
    if (session == null || sessionId == null) return;
    bool current() => mounted && client.auth.currentSession?.user.id == session.user.id &&
        SupabaseSessionIdentityService.currentSessionId == sessionId;
    final body = send ? _payload('register_staff', requestId) :
        {'operation': 'registration_status', 'request_id': requestId};
    setState(() {
      _stopAutoSave();
      _busy = true;
      _confirmInvite = false;
      if (send) {
        widget.draft.invitationAttempted = true;
        _statusId.text = requestId;
      }
      _message = send ? 'Permintaan sedang diproses. Jangan hantar semula.' : 'Menyemak status.';
    });
    try {
      final headers = {'Authorization': 'Bearer ${session.accessToken}'};
      final response = await client.functions.invoke('manage-staff-accounts',
        headers: headers, body: body).timeout(const Duration(seconds: 90));
      if (!current()) return;
      final result = response.data;
      if (response.status != 200 || result is! Map ||
          (send ? result['version'] != _serverVersion
              : !_statusVersions.contains(result['version'])) ||
          result['request_id'] != requestId) {
        throw StateError('Unconfirmed registration outcome');
      }
      final completed = result['code'] == 'REGISTRATION_COMPLETED' ||
          (result['code'] == 'REGISTRATION_STATUS' && result['status'] == 'completed');
      if (!completed && result['code'] != 'REGISTRATION_STATUS') {
        throw StateError('Unconfirmed registration outcome');
      }
      setState(() {
        if (widget.draft.requestId == requestId && _attempted) {
          widget.draft.invitationCompleted = completed;
        }
        _message = completed
            ? 'Pendaftaran disahkan selesai. Semak senarai kakitangan dan peti e-mel penerima.'
            : 'Status permintaan: ${result['status']}. Jangan hantar semula; semak status atau hubungi pentadbir.';
      });
    } catch (_) {
      if (current()) {
        setState(() => _message = 'Keputusan belum dapat disahkan. Jangan hantar semula. Semak status menggunakan ID permintaan.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String field) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: AppTextField(label: _labels[field]!, controller: _controllers[field],
      maxLength: _limits[field], enabled: !_busy && !_attempted && !_confirmInvite,
      isRequired: field == 'full_name' || field == 'login_email',
      keyboardType: field.endsWith('email') ? TextInputType.emailAddress :
        field == 'phone_number' ? TextInputType.phone : TextInputType.text,
      validator: (v) => _validate(field, v),
      onChanged: (_) => setState(_changed)),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(backgroundColor: AppColors.background(dark),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(
            onPressed: _busy ? null : _leaveForm,
            icon: const Icon(Icons.arrow_back), label: const Text('Pengurusan Kakitangan'))),
          Text('Daftar Kakitangan Baharu', style: AppTypography.headingLarge(dark)),
          const SizedBox(height: 8),
          const Text(_clientEnabled
              ? 'Onboarding Production terkawal. Penghantaran memerlukan kebenaran pelayan.'
              : 'Borang dalam mod semakan. Penghantaran jemputan masih ditutup.'),
          const SizedBox(height: 12),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Draf pelayan (pilihan). Untuk ujian, gunakan data rekaan sahaja. Salinan boleh dipulihkan selama 24 jam selepas disimpan.'),
            const SizedBox(height: 8),
            AppButton(label: _autoSaveEnabled ? 'Matikan Auto-Save' : 'Hidupkan Auto-Save (5 saat)',
              type: AppButtonType.secondary,
              onPressed: _busy || _attempted || _confirmInvite || _confirmServerDelete || _confirmServerRestore || _confirmDiscard ? null : () {
                setState(() {
                  if (_autoSaveEnabled) {
                    _stopAutoSave();
                  } else {
                    _autoSaveEnabled = true;
                    _scheduleAutoSave();
                  }
                });
              }),
            Text(_autoSaveEnabled
              ? (_autoSaveDirty ? 'Auto-Save aktif. Perubahan menunggu penyimpanan.' : 'Auto-Save aktif. Tiada perubahan menunggu.')
              : 'Auto-Save tidak aktif. Simpan Draf masih boleh digunakan.'),
            const SizedBox(height: 8),
            AppButton(label: 'Pulihkan Draf Tersimpan', type: AppButtonType.secondary,
              onPressed: _busy || _attempted || _confirmInvite ? null : _requestRestore),
            if (_confirmServerRestore) ...[
              const SizedBox(height: 8),
              const Text('Pulihkan versi terkini daripada pelayan? Maklumat pada borang akan digantikan jika pemulihan berjaya.'),
              AppButton(label: 'Sahkan Pulih Draf', type: AppButtonType.secondary,
                onPressed: _busy ? null : () => _serverDraft('load', replaceLocal: true)),
              AppButton(label: 'Batal Pemulihan', type: AppButtonType.secondary,
                onPressed: _busy ? null : () => setState(() => _confirmServerRestore = false)),
            ],
            const SizedBox(height: 8),
            AppButton(label: 'Simpan Draf', type: AppButtonType.secondary,
              onPressed: _busy || _attempted || _confirmInvite || !widget.draft.hasChanges ? null : () => _serverDraft('save')),
            if (widget.draft.serverRevision != null) ...[
              const SizedBox(height: 8),
              AppButton(label: 'Padam Salinan Pelayan', type: AppButtonType.danger,
                onPressed: _busy || _confirmInvite || (_attempted && !_completed) ? null : () => setState(() { _stopAutoSave(); _confirmServerDelete = true; _confirmServerRestore = false; })),
              if (_confirmServerDelete) ...[
                const Text('Padam salinan pelayan? Maklumat pada borang tidak dipadam.'),
                AppButton(label: 'Sahkan Padam Salinan', type: AppButtonType.danger,
                  onPressed: _busy ? null : () => _serverDraft('delete')),
                AppButton(label: 'Batal Padam', type: AppButtonType.secondary,
                  onPressed: _busy ? null : () => setState(() => _confirmServerDelete = false)),
              ],
            ],
            if (_draftMessage != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_draftMessage!)),
          ])),
          const SizedBox(height: 16),
          AppCard(child: Form(key: _form, child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Maklumat Peribadi', style: Theme.of(context).textTheme.titleMedium),
              for (final field in ['full_name', 'display_name', 'login_email', 'official_email', 'phone_number']) _field(field),
              const Divider(height: 32),
              Text('Maklumat Perjawatan', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              AppDropdown<String>(key: ValueKey(_positionRevision), label: 'Jawatan', isRequired: true, enabled: !_busy && !_attempted && !_confirmInvite,
                initialValue: _position,
                items: [for (final p in widget.positions) DropdownMenuItem(value: p['code'] as String, child: Text(p['label'] as String))],
                onChanged: (v) => setState(() { _position = v; _role = _suggestions[v]; _roleRevision++; _changed(); })),
              _field('position_grade'),
              const SizedBox(height: 12),
              AppDropdown<String>(key: ValueKey(_roleRevision), label: 'Peranan sistem', isRequired: true,
                enabled: !_busy && !_attempted && !_confirmInvite, initialValue: _role,
                items: [for (final entry in _roles.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
                onChanged: (v) => setState(() { _role = v; _changed(); })),
              const SizedBox(height: 12),
              const Text('Peranan dicadangkan berdasarkan jawatan dan boleh disemak sebelum pendaftaran.'),
              const Divider(height: 32),
              if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 12),
                child: Text(_message!, style: Theme.of(context).textTheme.bodyMedium)),
              AppButton(label: _verified ? 'Semak Semula Maklumat' : 'Semak Maklumat',
                isLoading: _busy, onPressed: _busy || _attempted || _confirmInvite ? null : _check),
              const SizedBox(height: 8),
              if (_clientEnabled) ...[
                if (widget.draft.requestId != null) ...[
                  const Text('Simpan ID permintaan sebelum menghantar jemputan untuk semakan selepas gangguan.'),
                  SelectableText(widget.draft.requestId!),
                  AppButton(label: 'Salin ID permintaan', type: AppButtonType.secondary,
                    onPressed: () async {
                      try {
                        await Clipboard.setData(ClipboardData(text: widget.draft.requestId!));
                        if (mounted) setState(() => _message = 'ID permintaan disalin.');
                      } catch (_) {
                        if (mounted) setState(() => _message = 'Salinan gagal. Catat ID yang dipaparkan.');
                      }
                    }),
                ],
                AppButton(label: _completed ? 'Pendaftaran selesai' : 'Hantar Jemputan',
                  onPressed: _busy || !_ready || _attempted || _confirmInvite ? null : () => setState(() { _stopAutoSave(); _confirmInvite = true; })),
                if (_confirmInvite) ...[
                  Text('Sahkan hantar jemputan kepada ${_value('login_email')}?'),
                  AppButton(label: 'Sahkan Hantar Jemputan', onPressed: _busy ? null : () => _registrationAction(send: true)),
                  AppButton(label: 'Batal Penghantaran', type: AppButtonType.secondary, onPressed: _busy ? null : () => setState(() => _confirmInvite = false)),
                ],
                const SizedBox(height: 8),
                AppTextField(label: 'ID permintaan untuk semakan status', controller: _statusId,
                  maxLength: 36, enabled: !_busy && !_confirmInvite && !_attempted),
                AppButton(label: 'Semak Status Jemputan', type: AppButtonType.secondary,
                  onPressed: _busy || _confirmInvite ? null : () => _registrationAction(send: false)),
              ],
              const SizedBox(height: 8),
              AppButton(label: 'Batal', type: AppButtonType.secondary, onPressed: _busy ? null : _leaveForm),
              if (_confirmDiscard) ...[
                const SizedBox(height: 12),
                Text(_attempted && !_completed
                    ? 'Simpan ID permintaan sebelum keluar. Status jemputan belum disahkan; jangan daftar semula.'
                    : 'Buang maklumat dalam borang? Salinan pelayan, jika ada, tidak dipadam. Gunakan Padam Salinan Pelayan untuk memadamnya.'),
                AppButton(label: 'Buang Draf', onPressed: _busy ? null : widget.onBack),
                AppButton(label: 'Sambung Pengisian', type: AppButtonType.secondary,
                  onPressed: () => setState(() => _confirmDiscard = false)),
              ],
            ],
          ))),
        ]),
      ))));
  }
}
