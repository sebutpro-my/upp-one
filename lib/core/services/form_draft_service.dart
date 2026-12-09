import 'supabase_service.dart';

/// Server drafts are opt-in. Each kind must be explicitly supported by the RPC.
/// No draft payload or credential is persisted in browser storage here.
class FormDraftService {
  const FormDraftService();

  Future<Map<String, dynamic>> execute({
    required String action,
    required String kind,
    String? revision,
    Map<String, dynamic>? payload,
  }) async {
    final client = SupabaseService.client;
    final owner = client.auth.currentUser?.id;
    if (owner == null) throw StateError('Draft session unavailable');
    final result = await client.rpc('manage_form_draft', params: {
      'p_action': action,
      'p_kind': kind,
      'p_revision': revision,
      'p_payload': payload,
    }).timeout(const Duration(seconds: 20));
    if (client.auth.currentUser?.id != owner || result is! Map) {
      throw StateError('Draft response unavailable');
    }
    return Map<String, dynamic>.from(result);
  }
}
