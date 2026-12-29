import 'correspondence_models.dart';
import 'correspondence_request_models.dart';

/// Local destinations only. Creating a request does not execute an RPC.
enum CorrespondenceDashboardDestination {
  dashboard,
  incoming,
  outgoing,
  myActions,
  completed,
  search,
  files,
  dispatchQueue,
}

extension CorrespondenceDashboardNavigation on CorrespondenceDashboardDestination {
  String get label => switch (this) {
    CorrespondenceDashboardDestination.dashboard => 'Surat Menyurat',
    CorrespondenceDashboardDestination.incoming => 'Surat Masuk',
    CorrespondenceDashboardDestination.outgoing => 'Surat Keluar',
    CorrespondenceDashboardDestination.myActions => 'Tindakan Saya',
    CorrespondenceDashboardDestination.completed => 'Rekod Selesai',
    CorrespondenceDashboardDestination.search => 'Carian Surat',
    CorrespondenceDashboardDestination.files => 'Pengurusan Fail',
    CorrespondenceDashboardDestination.dispatchQueue => 'Menunggu Penghantaran',
  };

  bool allows(Set<String> permissions) =>
      permissions.contains('correspondence.view') &&
      (this != CorrespondenceDashboardDestination.dispatchQueue ||
          permissions.contains('correspondence.update'));

  /// The dashboard request is for recent visible active records, not totals.
  CorrespondenceRequest readRequest() => switch (this) {
    CorrespondenceDashboardDestination.dashboard =>
      CorrespondenceRequest.list(limit: 5),
    CorrespondenceDashboardDestination.incoming =>
      CorrespondenceRequest.list(direction: LetterDirection.incoming),
    CorrespondenceDashboardDestination.outgoing =>
      CorrespondenceRequest.list(direction: LetterDirection.outgoing),
    CorrespondenceDashboardDestination.myActions =>
      CorrespondenceRequest.list(assignedToMe: true),
    CorrespondenceDashboardDestination.completed =>
      CorrespondenceRequest.list(status: LetterStatus.completed),
    CorrespondenceDashboardDestination.search => CorrespondenceRequest.list(),
    CorrespondenceDashboardDestination.files => CorrespondenceRequest.listFiles(),
    CorrespondenceDashboardDestination.dispatchQueue =>
      CorrespondenceRequest.list(direction: LetterDirection.outgoing,
          status: LetterStatus.registered),
  };
}
