// UPP ONE — Fasa 5. Secure project RPCs; no direct table access.
import '../../../core/services/guarded_rpc_client.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../models/project_models.dart';
import '../models/project_monitoring_models.dart';

class ProjectsRepository {
  final GuardedRpcClient _client;
  const ProjectsRepository(this._client);

  Future<CorrespondencePage<ProjectRecord>> list(ProjectQuery query,
          {CorrespondenceCursor? cursor}) =>
      _client.call('list_projects', query.toParams(cursor: cursor), (value) =>
          CorrespondencePage<ProjectRecord>.fromJson(
              value, ProjectRecord.fromJson));

  Future<ProjectSummary> summary() => _client.call(
      'get_project_summary', const {}, ProjectSummary.fromJson);

  Future<ProjectDetail> get(String id) => _client.call(
      'get_project', {'p_id': RpcJson.uuid(id)}, (value) {
        final detail = ProjectDetail.fromJson(value);
        _sameRecord(id, detail.record.id);
        return detail;
      });

  Future<List<ProjectPic>> pics() => _client.call('list_project_pics',
      const {}, (value) => RpcJson.list(value, ProjectPic.fromJson));

  Future<ProjectMutationResult> create(ProjectDraft draft) =>
      _client.call('create_project', {
        'p_request_id': draft.requestId,
        'p_year': draft.year,
        'p_data': draft.toPayload(),
      }, ProjectMutationResult.fromJson, mutation: true);

  Future<ProjectMutationResult> _change(
          String name, ProjectRecord project, JsonMap params) =>
      _client.call(name, {
        'p_id': project.id,
        'p_expected_version': project.version,
        ...params,
      }, (value) {
        final result = ProjectMutationResult.fromJson(value);
        _sameRecord(project.id, result.id);
        return result;
      }, mutation: true);

  Future<ProjectMutationResult> update(
          ProjectRecord project, ProjectDraft draft) =>
      _change('update_project', project, {'p_data': draft.toPayload()});

  Future<ProjectMutationResult> updateContract(
          ProjectRecord project, JsonMap data) =>
      _change('update_project_contract', project, {'p_data': data});

  Future<ProjectMutationResult> review(ProjectRecord project,
          {required bool approve, required String note}) =>
      _change('review_project', project, {
        'p_decision': approve ? 'approve' : 'return',
        'p_note': _optional(note),
      });

  Future<ProjectMutationResult> assignPic(
          ProjectRecord project, String userId, String note) =>
      _change('assign_project_pic', project,
          {'p_user_id': RpcJson.uuid(userId), 'p_note': _optional(note)});

  Future<ProjectMutationResult> updateProgress(
          ProjectRecord project, int progress, String note) =>
      _change('update_project_progress', project,
          {'p_progress': progress, 'p_note': _optional(note)});

  Future<ProjectMutationResult> changePhase(
          ProjectRecord project, ProjectPhase phase, String note) =>
      _change('change_project_phase', project,
          {'p_phase': phase.code, 'p_note': _optional(note)});

  Future<ProjectMutationResult> addNote(ProjectRecord project, String note) =>
      _change('add_project_note', project, {'p_note': note.trim()});

  Future<ProjectMonitoring> monitoring(String id) => _client.call(
      'get_project_monitoring', {'p_id': RpcJson.uuid(id)}, (value) {
        final result = ProjectMonitoring.fromJson(value);
        _sameRecord(id, result.projectId);
        return result;
      });

  Future<ProjectMutationResult> setDocument(String projectId,
          ProjectDocument document, {required bool complete, required String note}) =>
      _client.call('set_project_document', {
        'p_id': projectId,
        'p_code': document.kind.code,
        'p_expected_version': document.version,
        'p_complete': complete,
        'p_note': _optional(note),
      }, ProjectMutationResult.fromJson, mutation: true);

  Future<ProjectMutationResult> addVisit(
          String projectId, String requestId, JsonMap data) =>
      _client.call('add_project_visit', {
        'p_request_id': RpcJson.uuid(requestId),
        'p_id': projectId,
        'p_data': data,
      }, ProjectMutationResult.fromJson, mutation: true);

  Future<ProjectMutationResult> updateVisit(ProjectVisit visit, JsonMap data) =>
      _client.call('update_project_visit', {
        'p_visit_id': visit.id,
        'p_expected_version': visit.version,
        'p_data': data,
      }, ProjectMutationResult.fromJson, mutation: true);

  Future<ProjectPhoto> reservePhoto(String visitId) => _client.call(
      'reserve_project_photo', {'p_visit_id': visitId, 'p_caption': null},
      ProjectPhoto.fromJson, mutation: true);

  Future<ProjectMutationResult> confirmPhoto(String photoId) => _client.call(
      'confirm_project_photo', {'p_photo_id': photoId},
      ProjectMutationResult.fromJson, mutation: true);

  Future<ProjectMutationResult> removePhoto(String photoId) => _client.call(
      'remove_project_photo', {'p_photo_id': photoId},
      ProjectMutationResult.fromJson, mutation: true);

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  static void _sameRecord(String expected, String actual) {
    if (expected.toLowerCase() != actual.toLowerCase()) {
      throw const FormatException('Project identity mismatch');
    }
  }
}
