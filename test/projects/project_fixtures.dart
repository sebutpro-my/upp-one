import 'dart:typed_data';

import 'package:upp_one/core/services/guarded_rpc_client.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/projects/repositories/projects_repository.dart';
import 'package:upp_one/modules/projects/services/project_photo_service.dart';

const identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const projectId = '10000000-0000-4000-8000-000000000001';
const requestId = '20000000-0000-4000-8000-000000000001';

const summaryJson = <String, Object?>{
  'can_create': true, 'active': 4, 'mine': 1, 'pending': 2,
  'in_progress': 1, 'late': 0,
};

Map<String, Object?> projectJson() => {
  'id': projectId, 'reference_no': 'UPP/2026/001',
  'title': 'Menaik taraf bumbung sekolah rekaan', 'budget_code': '73002',
  'implementer': 'JKR', 'district': 'Kluang', 'approval': 'approved',
  'phase': 'in_progress', 'progress': 40, 'pic_user_id': identity.userId,
  'pic_name': 'Pegawai Rekaan', 'is_mine': true, 'is_late': false,
  'ceiling_cost': '1250000.50', 'end_date': '2027-03-01',
  'created_at': '2026-12-31T01:00:00.123456+00:00', 'version': 5,
};

Map<String, Object?> projectDetailJson({
  List<String> actions = const ['progress', 'phase', 'contract', 'note'],
  List<String> phases = const ['planning', 'procurement', 'on_hold'],
}) => {
  ...projectJson(),
  'kind': 'new', 'category': 'project', 'owner_agency': 'JAINJ',
  'parliament': 'Sembrong', 'location': 'Sekolah rekaan', 'scope': null,
  'procurement_method': 'quotation', 'contractor_name': 'Syarikat Rekaan',
  'contract_price': '990000.00', 'award_date': null,
  'start_date': '2026-12-01', 'planned_end_date': '2027-03-01',
  'extended_end_date': null, 'created_by_name': 'Kerani Rekaan',
  'fundings': [
    {'year': 2026, 'source': 'P73', 'amount': '700000.25'},
    {'year': 2026, 'source': 'LKWA', 'amount': '300000.00'},
  ],
  'actions': actions, 'phase_options': phases, 'events_total': 1,
  'events': [
    {
      'id': '30000000-0000-4000-8000-000000000001', 'event': 'created',
      'actor_name': 'Kerani Rekaan', 'phase': 'planning', 'progress': 0,
      'note': null, 'created_at': '2026-12-31T01:00:00+00:00',
    },
  ],
};

const visitId = '40000000-0000-4000-8000-000000000001';
const photoId = '50000000-0000-4000-8000-000000000001';
const photoPath = '$projectId/$visitId/$photoId.jpg';

Map<String, Object?> monitoringJson({
  bool canEdit = false, bool award = false, bool photo = false,
}) => {
  'id': projectId, 'can_edit': canEdit,
  'documents': [
    for (final code in ['award', 'work_order', 'claim'])
      {
        'code': code, 'is_complete': code == 'award' && award, 'note': null,
        'completed_at': code == 'award' && award
            ? '2026-12-31T01:00:00+00:00' : null,
        'updated_by_name': null, 'version': 0,
      },
  ],
  'visits': [
    {
      'id': visitId, 'kind': 'site_visit', 'visit_date': '2026-12-20',
      'attendees': 'Pasukan rekaan', 'note': null,
      'created_by_name': 'Pegawai Rekaan', 'version': 1,
      'photos': [if (photo) {'id': photoId, 'path': photoPath, 'caption': null}],
    },
  ],
};

class FakePhotoService extends ProjectPhotoService {
  final List<String> log;
  final bool failUpload;
  final Future<void>? pickGate;
  const FakePhotoService(this.log, {this.failUpload = false, this.pickGate});

  @override
  Future<List<Uint8List>> pick({required int limit}) async {
    log.add('pick:$limit');
    await pickGate;
    return [Uint8List.fromList([1, 2, 3])];
  }

  @override
  Future<void> upload(String path, Uint8List jpeg) async {
    if (failUpload) throw StateError('offline');
    log.add('upload:$path');
  }

  @override
  Future<Uint8List> download(String path) async {
    log.add('download:$path');
    throw StateError('no image in tests');
  }

  @override
  Future<void> delete(String path) async => log.add('delete:$path');
}

ProjectsRepository fakeRepository(RpcRunner run) => ProjectsRepository(
    GuardedRpcClient.withDependencies(
      identity: identity,
      currentIdentity: () => identity,
      isAvailable: () => true,
      run: run,
    ));
