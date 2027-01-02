// UPP ONE — Fasa 6A. Finance RPC repository.
import '../../../core/services/guarded_rpc_client.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../../projects/models/project_models.dart';
import '../models/finance_models.dart';
import '../reports/finance_report.dart';

class FinanceRepository {
  final GuardedRpcClient _client;
  const FinanceRepository(this._client);

  static const pageSize = 20;

  Future<FinanceOverview> overview(int year) => _client.call(
      'get_finance_overview', {'p_year': year}, FinanceOverview.fromJson);

  Future<List<FinanceEntry>> entries(String allocationId) => _client.call(
      'get_finance_allocation', {'p_id': RpcJson.uuid(allocationId)},
      (value) => RpcJson.list(
          RpcJson.object(value)['entries'], FinanceEntry.fromJson));

  Future<FinancePage<FinanceCommitment>> commitments(
          int year, CommitmentView view, String search, int offset) =>
      _client.call('list_finance_commitments', {
        'p_year': year,
        'p_view': view.code,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': pageSize,
        'p_offset': offset,
      }, (value) => FinancePage.fromJson(value, FinanceCommitment.fromJson));

  Future<FinancePage<FinanceClaim>> claims(
          ClaimView view, String search, int offset) =>
      _client.call('list_finance_claims', {
        'p_view': view.code,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': pageSize,
        'p_offset': offset,
      }, (value) => FinancePage.fromJson(value, FinanceClaim.fromJson));

  Future<FinanceReportData> report(int year) => _client.call(
      'get_finance_report', {'p_year': year}, FinanceReportData.fromJson);

  /// [kind] is project, variation or claim.
  Future<ProjectMutationResult> setReference(
          String kind, String id, JsonMap data) =>
      _change('set_finance_reference',
          {'p_kind': kind, 'p_id': id, 'p_data': data});

  Future<SavingPage> savings(int year, String search, int offset) =>
      _client.call('list_finance_savings', {
        'p_year': year,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': pageSize,
        'p_offset': offset,
      }, SavingPage.fromJson);

  Future<List<SavingTarget>> savingTargets(String projectId) => _client.call(
      'list_saving_targets', {'p_id': projectId},
      (value) => RpcJson.list(value, SavingTarget.fromJson));

  Future<ProjectFinance> project(String id) => _client.call(
      'get_project_finance', {'p_id': RpcJson.uuid(id)}, (value) {
        final result = ProjectFinance.fromJson(value);
        if (result.projectId.toLowerCase() != id.toLowerCase()) {
          throw const FormatException('Project identity mismatch');
        }
        return result;
      });

  Future<ProjectMutationResult> _change(String name, JsonMap params) =>
      _client.call(name, params, ProjectMutationResult.fromJson,
          mutation: true);

  Future<ProjectMutationResult> recordAllocation(
          String requestId, JsonMap data) =>
      _change('record_finance_allocation',
          {'p_request_id': requestId, 'p_data': data});

  Future<ProjectMutationResult> voidAllocation(String id, String? note) =>
      _change('void_finance_allocation', {'p_entry_id': id, 'p_note': note});

  Future<ProjectMutationResult> setProjection(
          String projectId, int version, List<JsonMap> items) =>
      _change('set_project_projection', {
        'p_id': projectId, 'p_expected_version': version, 'p_items': items,
      });

  Future<ProjectMutationResult> setVotes(
          String projectId, int version, int year, List<JsonMap> items) =>
      _change('set_project_votes', {
        'p_id': projectId, 'p_expected_version': version,
        'p_year': year, 'p_items': items,
      });

  Future<ProjectMutationResult> transferSaving(
          String requestId, String projectId, JsonMap data) =>
      _change('transfer_project_saving', {
        'p_request_id': requestId, 'p_id': projectId, 'p_data': data,
      });

  Future<ProjectMutationResult> voidSaving(String id, String? note) =>
      _change('void_project_saving', {'p_transfer_id': id, 'p_note': note});

  Future<ProjectMutationResult> addVariation(
          String requestId, String projectId, JsonMap data) =>
      _change('add_contract_variation', {
        'p_request_id': requestId, 'p_id': projectId, 'p_data': data,
      });

  Future<ProjectMutationResult> voidVariation(String id, String? note) =>
      _change('void_contract_variation',
          {'p_variation_id': id, 'p_note': note});

  Future<ProjectMutationResult> addClaim(
          String requestId, String projectId, JsonMap data) =>
      _change('add_finance_claim', {
        'p_request_id': requestId, 'p_id': projectId, 'p_data': data,
      });

  Future<ProjectMutationResult> updateClaim(
          String id, int version, JsonMap data) =>
      _change('update_finance_claim', {
        'p_claim_id': id, 'p_expected_version': version, 'p_data': data,
      });

  Future<ProjectMutationResult> setDocument(
          FinanceClaim claim, ClaimDocument document, bool complete) =>
      _change('set_finance_claim_document', {
        'p_claim_id': claim.id, 'p_expected_version': claim.version,
        'p_code': document.code, 'p_complete': complete,
      });

  Future<ProjectMutationResult> advance(
          String id, int version, ClaimAction action,
          {String? amount, String? note}) =>
      _change('advance_finance_claim', {
        'p_claim_id': id, 'p_expected_version': version,
        'p_action': action.code, 'p_amount': amount, 'p_note': note,
      });

  Future<ProjectMutationResult> recordPayment(
          String requestId, String claimId, JsonMap data) =>
      _change('record_finance_payment', {
        'p_request_id': requestId, 'p_claim_id': claimId, 'p_data': data,
      });

  Future<ProjectMutationResult> voidPayment(String id, String? note) =>
      _change('void_finance_payment', {'p_payment_id': id, 'p_note': note});
}
