/// In-memory working state owned by one ManagedSessionPage.
/// Never persisted to browser storage or shared between sessions.
class RegistrationDraft {
  bool isOpen = false;
  final Map<String, String> fields = {};
  String? position;
  String? role;
  String? serverRevision;

  bool get hasChanges => fields.values.any((value) => value.isNotEmpty) ||
      position != null || role != null;

  void clear() {
    isOpen = false;
    fields.clear();
    position = null;
    role = null;
    serverRevision = null;
  }
}
