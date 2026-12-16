// Development-only fixtures. Never accesses a Supabase client.
import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_dashboard_navigation.dart';
import 'supabase_correspondence_repository.dart';

CorrespondenceListController createSimulatedListController(
    CorrespondenceReadScope scope, {List<JsonMap> Function()? additionalRecords}) {
  final repository = SupabaseCorrespondenceRepository.withDependencies(
    isServiceReady: () => scope.isCurrent,
    isRecoveryRestricted: () => false,
    identityProvider: scope.currentIdentity,
    runRpc: (name, params) async => _simulatedList(name, params,
        additionalRecords: additionalRecords?.call() ?? const []),
  );
  return CorrespondenceListController(scope, repository);
}

Future<Object?> simulatedCorrespondenceListRpc(String name, JsonMap params) async =>
    _simulatedList(name, params);

JsonMap _simulatedList(String name, JsonMap params,
    {List<JsonMap> additionalRecords = const []}) {
  if (name != 'list_correspondence' ||
      params['p_archive_filter'] != 'active' ||
      params['p_file_reference_id'] != null ||
      params['p_date_from'] != null || params['p_date_to'] != null) {
    throw UnsupportedError('Unsupported simulation request');
  }
  const incoming = ['registered', 'awaiting_minutes', 'awaiting_action',
    'in_progress', 'completed', 'cancelled'];
  const outgoing = ['draft', 'under_review', 'returned', 'awaiting_signature',
    'signed', 'sent'];
  const priorities = ['normal', 'urgent', 'critical'];
  const subjects = ['Pemeriksaan tapak', 'Penyelenggaraan bangunan',
    'Mesyuarat teknikal', 'Permohonan maklumat', 'Laporan kemajuan',
    'Pengesahan dokumen'];
  final candidates = <JsonMap>[...additionalRecords];
  final rows = <JsonMap>[];
  for (var n = 36; n >= 1; n--) {
    final isIncoming = n.isEven;
    final status = (isIncoming ? incoming : outgoing)[((n - 1) ~/ 2) % 6];
    final stamp = DateTime.utc(2026, 12, 1, 0, n).toIso8601String();
    final row = <String, Object?>{
      'id': '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}',
      'direction': isIncoming ? 'incoming' : 'outgoing',
      'registration_number': 'SIM-${n.toString().padLeft(3, '0')}',
      'reference_number': 'SIM/RUJ/$n',
      'subject': '[SIMULASI] ${subjects[((n - 1) ~/ 2) % 6]} $n',
      'priority': priorities[((n - 1) ~/ 2) % 3],
      'visibility': 'restricted', 'status': status,
      'created_at': stamp, 'updated_at': stamp, 'version': 1,
    };
    if (!additionalRecords.any((item) => item['id'] == row['id'])) {
      candidates.add(row);
    }
  }
  candidates.sort((a, b) {
    final order = DateTime.parse(b['created_at'] as String)
        .compareTo(DateTime.parse(a['created_at'] as String));
    return order != 0 ? order : (b['id'] as String).compareTo(a['id'] as String);
  });
  for (final row in candidates) {
    final isIncoming = row['direction'] == 'incoming';
    final status = row['status'];
    final stamp = row['created_at'] as String;
    final search = (params['p_search'] as String? ?? '').toLowerCase();
    if (params['p_direction'] != null && params['p_direction'] != row['direction']) {
      continue;
    }
    if (params['p_status'] != null && params['p_status'] != status) {
      continue;
    }
    if (params['p_priority'] != null && params['p_priority'] != row['priority']) {
      continue;
    }
    // Synthetic active assignment, not a real user or permission mapping.
    if (params['p_assigned_to_me'] == true &&
        !(isIncoming && (status == 'awaiting_action' || status == 'in_progress') &&
            (row['simulation_assigned_to_me'] != false))) {
      continue;
    }
    if (search.isNotEmpty && !['subject', 'registration_number', 'reference_number']
        .any((key) => (row[key] as String? ?? '').toLowerCase().contains(search))) {
      continue;
    }
    final before = params['p_before_created_at'] as String?;
    if (before != null) {
      final order = DateTime.parse(stamp).compareTo(DateTime.parse(before));
      if (order > 0 || (order == 0 && (row['id'] as String)
          .compareTo(params['p_before_id'] as String) >= 0)) {
        continue;
      }
    }
    rows.add(row);
  }
  final limit = params['p_limit'] as int;
  final shown = rows.take(limit).toList();
  final more = rows.length > limit;
  return <String, Object?>{
    'items': shown, 'has_more': more,
    'next_cursor': more ? <String, Object?>{
      'id': shown.last['id'], 'created_at': shown.last['created_at'],
    } : null,
  };
}

/// Counts only local fixtures, never production records or a partial page.
class SimulatedCorrespondenceDashboard {
  final Map<CorrespondenceDashboardDestination, int> counts;
  final List<CorrespondenceRecord> recent;

  SimulatedCorrespondenceDashboard._(this.counts, this.recent);

  factory SimulatedCorrespondenceDashboard.load(
      {List<JsonMap> additionalRecords = const []}) {
    CorrespondencePage<CorrespondenceRecord> read(CorrespondenceRequest request,
        {CorrespondenceCursor? cursor}) {
      final params = <String, Object?>{
        ...request.params,
        'p_before_created_at': cursor?.createdAt,
        'p_before_id': cursor?.id,
      };
      return CorrespondencePage<CorrespondenceRecord>.fromJson(
        _simulatedList('list_correspondence', params,
            additionalRecords: additionalRecords),
        CorrespondenceRecord.fromJson,
      );
    }

    int count(CorrespondenceDashboardDestination destination) {
      final request = destination.readRequest();
      final ids = <String>{};
      final cursors = <String>{};
      CorrespondenceCursor? cursor;
      do {
        final page = read(request, cursor: cursor);
        ids.addAll(page.items.map((record) => record.id));
        cursor = page.nextCursor;
        if (cursor != null && !cursors.add(cursor.id)) {
          throw StateError('Repeated simulation cursor');
        }
      } while (cursor != null);
      return ids.length;
    }

    return SimulatedCorrespondenceDashboard._(
      Map.unmodifiable({
        for (final destination in const [
          CorrespondenceDashboardDestination.incoming,
          CorrespondenceDashboardDestination.outgoing,
          CorrespondenceDashboardDestination.myActions,
          CorrespondenceDashboardDestination.completed,
        ]) destination: count(destination),
      }),
      List.unmodifiable(read(
        CorrespondenceDashboardDestination.dashboard.readRequest(),
      ).items),
    );
  }
}

/// Resolve a synthetic record by stable ID, including session registrations.
CorrespondenceRecord? findSimulatedCorrespondence(String id, List<JsonMap> additionalRecords) {
  for (final row in additionalRecords) {
    if (row['id'] == id) {
      return CorrespondenceRecord.fromJson(row);
    }
  }
  final request = CorrespondenceRequest.list(limit: 100);
  final page = CorrespondencePage<CorrespondenceRecord>.fromJson(
    _simulatedList(request.rpcName, request.params),
    CorrespondenceRecord.fromJson,
  );
  for (final record in page.items) {
    if (record.id == id) {
      return record;
    }
  }
  return null;
}
