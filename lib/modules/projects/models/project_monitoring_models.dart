// UPP ONE — Fasa 5. Document checklist, site visits and photos.
import '../../correspondence/models/correspondence_models.dart';

enum ProjectDocumentKind {
  award('award', 'SST dan Surat Tawaran'),
  workOrder('work_order', 'Inden Kerja'),
  claim('claim', 'Dokumen Tuntutan Bayaran');

  final String code;
  final String label;
  const ProjectDocumentKind(this.code, this.label);
}

enum ProjectVisitKind {
  siteVisit('site_visit', 'Lawatan tapak'),
  startMeeting('start_meeting', 'Lawatan mula kerja bersama kontraktor'),
  monitoring('monitoring', 'Pemantauan tapak'),
  completion('completion', 'Pemantauan siap kerja'),
  handover('handover', 'Penyerahan projek');

  final String code;
  final String label;
  const ProjectVisitKind(this.code, this.label);
}

class ProjectDocument {
  final ProjectDocumentKind kind;
  final bool isComplete;
  final String? note;
  final String? completedAt;
  final String? updatedByName;

  /// Zero until someone saves this item for the first time.
  final int version;

  ProjectDocument._(JsonMap json)
      : kind = ProjectDocumentKind.values.firstWhere(
            (item) => item.code == json['code'],
            orElse: () => throw const FormatException('Invalid document')),
        isComplete = RpcJson.boolean(json, 'is_complete'),
        note = RpcJson.optionalText(json, 'note'),
        completedAt = RpcJson.optionalTimestamp(json, 'completed_at'),
        updatedByName = RpcJson.optionalText(json, 'updated_by_name'),
        version = json['version'] == 0 ? 0 : RpcJson.version(json['version']);

  factory ProjectDocument.fromJson(Object? value) =>
      ProjectDocument._(RpcJson.object(value));
}

class ProjectPhoto {
  final String id;
  final String path;

  ProjectPhoto._(this.id, this.path);

  factory ProjectPhoto.fromJson(Object? value) {
    final json = RpcJson.object(value);
    final id = RpcJson.uuid(RpcJson.text(json, 'id'));
    final path = RpcJson.text(json, 'path');
    if (!path.endsWith('/$id.jpg') || path.split('/').length != 3) {
      throw const FormatException('Invalid photo path');
    }
    return ProjectPhoto._(id, path);
  }
}

class ProjectVisit {
  final String id;
  final ProjectVisitKind kind;
  final String visitDate;
  final String? attendees;
  final String? note;
  final String createdByName;
  final int version;
  final List<ProjectPhoto> photos;

  ProjectVisit._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        kind = ProjectVisitKind.values.firstWhere(
            (item) => item.code == json['kind'],
            orElse: () => throw const FormatException('Invalid visit')),
        visitDate = RpcJson.date(RpcJson.text(json, 'visit_date')),
        attendees = RpcJson.optionalText(json, 'attendees'),
        note = RpcJson.optionalText(json, 'note'),
        createdByName = RpcJson.text(json, 'created_by_name'),
        version = RpcJson.version(json['version']),
        photos = RpcJson.list(json['photos'], ProjectPhoto.fromJson);

  factory ProjectVisit.fromJson(Object? value) =>
      ProjectVisit._(RpcJson.object(value));
}

class ProjectMonitoring {
  final String projectId;
  final bool canEdit;
  final List<ProjectDocument> documents;
  final List<ProjectVisit> visits;

  ProjectMonitoring._(JsonMap json)
      : projectId = RpcJson.uuid(RpcJson.text(json, 'id')),
        canEdit = RpcJson.boolean(json, 'can_edit'),
        documents = RpcJson.list(json['documents'], ProjectDocument.fromJson),
        visits = RpcJson.list(json['visits'], ProjectVisit.fromJson);

  factory ProjectMonitoring.fromJson(Object? value) =>
      ProjectMonitoring._(RpcJson.object(value));

  int get completeDocuments =>
      documents.where((item) => item.isComplete).length;
  int visitCount(ProjectVisitKind kind) =>
      visits.where((item) => item.kind == kind).length;
  int get completeStages =>
      ProjectVisitKind.values.where((kind) => visitCount(kind) > 0).length;
}
