import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_dashboard_navigation.dart';

void main() {
  const destinations = CorrespondenceDashboardDestination.values;
  const labels = ['Surat Menyurat', 'Surat Masuk', 'Surat Keluar',
    'Tindakan Saya', 'Rekod Selesai', 'Carian Surat', 'Pengurusan Fail'];
  test('all seven destinations have distinct expected labels', () {
    expect(destinations.map((d) => d.label).toList(), labels);
    expect(labels.toSet().length, destinations.length);
  });
  for (final destination in destinations) {
    test('${destination.name}: view permission required', () {
      expect(destination.allows(const {}), isFalse);
      expect(destination.allows(const {'dashboard.view'}), isFalse);
      expect(destination.allows(const {'correspondence.create'}), isFalse);
      expect(destination.allows(const {'correspondence.view'}), isTrue);
      expect(destination.allows(const {'correspondence.view',
        'correspondence.create'}), isTrue);
    });
    test('${destination.name}: exact read request contract', () {
      final request = destination.readRequest();
      final isFiles = destination == CorrespondenceDashboardDestination.files;
      expect(request.rpcName, isFiles ? 'list_file_references' : 'list_correspondence');
      final expected = <String, Object?>{
        'p_search': null,
        'p_limit': destination == CorrespondenceDashboardDestination.dashboard ? 5 : 20,
        'p_before_created_at': null,
        'p_before_id': null,
        if (isFiles) 'p_active_only': true,
        if (!isFiles) ...{
          'p_direction': switch (destination) {
            CorrespondenceDashboardDestination.incoming => 'incoming',
            CorrespondenceDashboardDestination.outgoing => 'outgoing',
            _ => null,
          },
          'p_status': destination == CorrespondenceDashboardDestination.completed ? 'completed' : null,
          'p_priority': null,
          'p_file_reference_id': null,
          'p_date_from': null,
          'p_date_to': null,
          'p_assigned_to_me': destination == CorrespondenceDashboardDestination.myActions,
          'p_archive_filter': 'active',
        },
      };
      expect(request.params, expected);
    });
    test('${destination.name}: immutable independent request parameters', () {
      final first = destination.readRequest();
      final second = destination.readRequest();
      expect(identical(first, second), isFalse);
      expect(first.params, second.params);
      expect(() => first.params['p_limit'] = 99, throwsUnsupportedError);
      expect(second.params['p_limit'], first.params['p_limit']);
    });
  }
}
