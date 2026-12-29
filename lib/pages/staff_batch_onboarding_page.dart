import 'package:material_ui/material_ui.dart';

import '../core/services/supabase_service.dart';
import '../core/services/supabase_session_identity_service.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';

/// The approved roster and stable request IDs live only on the server.
/// Reloading reconciles actual registration state instead of resending.
class StaffBatchOnboardingPage extends StatefulWidget {
  final VoidCallback onBack;
  const StaffBatchOnboardingPage({super.key, required this.onBack});

  @override
  State<StaffBatchOnboardingPage> createState() =>
      _StaffBatchOnboardingPageState();
}

class _StaffBatchOnboardingPageState extends State<StaffBatchOnboardingPage> {
  static const _clientEnabled =
      bool.fromEnvironment('UPP_ONE_STAFF_ONBOARDING');
  static const _version = '1.0-ONBOARDING-PRODUCTION-R3';
  static const _roles = {
    'management': 'Pengurusan',
    'technical_officer': 'Pegawai teknikal',
    'administration': 'Pentadbiran',
    'operational_support': 'Sokongan operasi',
    'finance': 'Kewangan',
  };
  static const _statuses = {
    'ready': 'Sedia untuk jemputan',
    'reserved': 'Permintaan ditempah; boleh disambung',
    'completed': 'Pendaftaran disahkan selesai',
    'blocked': 'Konflik / perlu semakan Administrator',
  };
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  List<Map<String, dynamic>> _rows = [];
  bool _busy = false;
  bool _enabled = false;
  bool _confirmed = false;
  String? _owner;
  String? _sessionId;
  String? _message;

  bool get _current => mounted && _owner != null && _sessionId != null &&
      SupabaseSessionIdentityService.currentSessionId == _sessionId &&
      SupabaseService.client.auth.currentSession?.user.id == _owner;

  bool get _ready => _clientEnabled && _enabled && !_busy &&
      _rows.isNotEmpty && !_rows.any((row) => row['status'] == 'blocked') &&
      _rows.any((row) => row['status'] != 'completed');

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    if (!_current) {
      throw StateError('Session changed');
    }
    final client = SupabaseService.client;
    final session = client.auth.currentSession;
    if (session == null) {
      throw StateError('No session');
    }
    final response = await client.functions.invoke('manage-staff-accounts',
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
      body: body,
    ).timeout(Duration(seconds: body['operation'] == 'register_staff' ? 90 : 30));
    if (!_current || response.status != 200 || response.data is! Map) {
      throw StateError('Unconfirmed response');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['version'] != _version || data['success'] != true) {
      throw StateError('Unexpected response');
    }
    return data;
  }

  Future<void> _load() async {
    if (_busy) {
      return;
    }
    final session = SupabaseService.client.auth.currentSession;
    final sessionId = SupabaseSessionIdentityService.currentSessionId;
    if (session == null || sessionId == null) {
      return;
    }
    setState(() {
      _owner = session.user.id;
      _sessionId = sessionId;
      _busy = true;
      _enabled = false;
      _confirmed = false;
      _rows = [];
      _message = null;
    });
    try {
      final data = await _invoke({'operation': 'batch_preview'});
      final raw = data['rows'];
      if (data['code'] != 'BATCH_PREVIEW' ||
          data['account_mutations_enabled'] is! bool ||
          raw is! List || raw.isEmpty || raw.length > 16) {
        throw StateError('Invalid preview');
      }
      final ids = <String>{};
      final emails = <String>{};
      final rows = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is! Map) {
          throw StateError('Invalid roster item');
        }
        final row = Map<String, dynamic>.from(item);
        final id = row['request_id'];
        final email = row['login_email'];
        if (id is! String || !_uuid.hasMatch(id) || !ids.add(id) ||
            email is! String || email.isEmpty || !emails.add(email) ||
            row['full_name'] is! String ||
            row['position_code'] is! String ||
            !_roles.containsKey(row['role_code']) ||
            !_statuses.containsKey(row['status'])) {
          throw StateError('Invalid roster item');
        }
        rows.add(row);
      }
      if (!_current) {
        return;
      }
      setState(() {
        _rows = rows;
        _enabled = data['account_mutations_enabled'] == true;
        _message = rows.any((row) => row['status'] == 'blocked')
            ? 'Terdapat konflik. Tiada jemputan boleh dimulakan sehingga disemak.'
            : 'Senarai disahkan oleh pelayan. Semak setiap nama, e-mel dan peranan.';
      });
    } catch (_) {
      if (_current) {
        setState(() => _message = 'Senarai tidak dapat disahkan. Semak scope batch dan sambungan.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _send() async {
    if (!_ready || !_confirmed || !_current) {
      return;
    }
    // Snapshot the reviewed list. Stop on the first uncertain result.
    final rows = List<Map<String, dynamic>>.of(_rows);
    setState(() {
      _busy = true;
      _enabled = false;
      _confirmed = false;
      _message = 'Jemputan sedang diproses satu demi satu. Kekalkan halaman ini.';
    });
    try {
      for (final row in rows) {
        if (!_current) {
          return;
        }
        if (row['status'] == 'completed') {
          continue;
        }
        final id = row['request_id'];
        final data = await _invoke({
          'operation': 'register_staff',
          'request_id': id,
          'login_email': row['login_email'],
          'role_code': row['role_code'],
          'profile': {
            'full_name': row['full_name'],
            'position_code': row['position_code'],
          },
        });
        if (!_current) {
          return;
        }
        if (data['code'] != 'REGISTRATION_COMPLETED' ||
            data['request_id'] != id) {
          throw StateError('Registration not confirmed');
        }
        setState(() => row['status'] = 'completed');
      }
      if (_current) {
        setState(() => _message =
            'Semua permintaan disahkan selesai. Tutup gate onboarding dan muat semula status.');
      }
    } catch (_) {
      if (_current) {
        setState(() => _message =
            'Proses dihentikan. Muat semula status daripada pelayan sebelum menyambung. Jangan jana ID baharu.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final completed = _rows.where((row) => row['status'] == 'completed').length;
    return Scaffold(body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: _busy ? null : widget.onBack,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Senarai'),
        )),
        Text('Pendaftaran Kakitangan Berkelompok',
          style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Senarai kelulusan dibaca daripada pelayan. '
            'Setiap staf menerima jemputan individu dan menetapkan kata laluan sendiri.'),
        const SizedBox(height: 12),
        AppButton(label: 'Muat Semula Senarai dan Status',
          type: AppButtonType.secondary, onPressed: _busy ? null : _load),
        if (_busy) const LinearProgressIndicator(),
        if (_message != null) Padding(
          padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_message!)),
        if (_rows.isNotEmpty) ...[
          Text('Selesai: $completed / ${_rows.length}'),
          Text(_enabled && _clientEnabled ? 'Gate jemputan tersedia'
            : 'Mod semakan / penghantaran ditutup'),
          const SizedBox(height: 12),
          for (final row in _rows) Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row['full_name'] as String,
                  style: Theme.of(context).textTheme.titleMedium),
                SelectableText(row['login_email'] as String),
                Text('${row['position_code']} — ${_roles[row['role_code']]}'),
                Text(_statuses[row['status']] ?? 'Tidak diketahui'),
                SelectableText('ID: ${row['request_id']}'),
              ],
            )),
          ),
          CheckboxListTile(
            value: _confirmed,
            onChanged: _ready ? (value) => setState(() => _confirmed = value == true) : null,
            title: const Text('Saya telah menyemak dan meluluskan semua baki jemputan.'),
          ),
          AppButton(label: 'Hantar Semua Baki Jemputan',
            onPressed: _ready && _confirmed ? _send : null),
        ],
      ]),
    ))));
  }
}
