import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/tasks/repositories/tasks_repository.dart';

const identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const taskId = '10000000-0000-4000-8000-000000000001';
const requestId = '20000000-0000-4000-8000-000000000001';

Map<String, Object?> taskJson({String status = 'in_progress'}) => {
  'id': taskId, 'title': 'Periksa paip bocor', 'priority': 'urgent',
  'status': status, 'progress': 40, 'due_date': '2027-01-15',
  'is_overdue': false, 'assignee_user_id': identity.userId,
  'assignee_name': 'Kakitangan Rekaan', 'is_mine': true,
  'created_at': '2026-12-31T01:00:00.123456+00:00',
  'updated_at': '2026-12-31T01:00:00.123456+00:00',
  'closed_at': null, 'version': 2,
};

Map<String, Object?> taskDetailJson({
  String status = 'in_progress',
  List<String> actions = const ['progress', 'submit', 'note'],
}) => {
  ...taskJson(status: status),
  'description': 'Blok A', 'created_by_name': 'Ketua Rekaan',
  'actions': actions, 'events_total': 1,
  'events': [
    {
      'id': '30000000-0000-4000-8000-000000000001', 'event': 'created',
      'actor_name': 'Ketua Rekaan', 'new_status': 'assigned', 'progress': 0,
      'note': null, 'created_at': '2026-12-31T01:00:00+00:00',
    },
  ],
};

TasksRepository fakeRepository(TaskRpcRunner run) =>
    TasksRepository.withDependencies(
      identity: identity,
      currentIdentity: () => identity,
      isAvailable: () => true,
      runRpc: run,
    );
