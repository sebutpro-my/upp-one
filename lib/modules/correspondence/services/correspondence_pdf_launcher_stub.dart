
import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';

// =====================================================
// UPP ONE
// MODULE 3.4D-2
// PDF LAUNCHER - NON-WEB FALLBACK
// =====================================================

class CorrespondencePdfLauncher {
  const CorrespondencePdfLauncher();

  bool get isSupported => false;

  CorrespondencePdfLaunchTicket? prepare({
    required String correspondenceId,
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
  }) {
    return null;
  }
}

class CorrespondencePdfLaunchTicket {
  const CorrespondencePdfLaunchTicket._();

  bool get isPending => false;

  bool open({
    required CorrespondenceDocumentAccessGrant grant,
    required bool Function() isContextActive,
  }) {
    return false;
  }

  void cancel() {}
}
