import '../../correspondence/models/correspondence_document.dart';

/// Authorized metadata only. No storage locations or grants are retained.
class DocumentSearchEntry {
  const DocumentSearchEntry({
    required this.document,
    required this.subject,
    required this.registrationNumber,
    required this.referenceNumber,
  });

  final CorrespondenceDocument document;
  final String subject;
  final String? registrationNumber;
  final String? referenceNumber;

  factory DocumentSearchEntry.fromJson(Map<String, dynamic> json) {
    final document = CorrespondenceDocument.fromJson(json);
    final subject = json['correspondence_subject'];
    final registration = json['registration_number'];
    final reference = json['reference_number'];
    if (!document.canPreview ||
        subject is! String ||
        subject.trim().isEmpty ||
        (registration != null && registration is! String) ||
        (reference != null && reference is! String)) {
      throw const FormatException('Invalid document search metadata');
    }
    return DocumentSearchEntry(
      document: document,
      subject: subject,
      registrationNumber: registration is String ? registration : null,
      referenceNumber: reference is String ? reference : null,
    );
  }
}

typedef DocumentSearchCursor = ({String createdAt, String id});

class DocumentSearchResult {
  DocumentSearchResult._(List<DocumentSearchEntry> entries, this.nextCursor)
      : entries = List.unmodifiable(entries);

  final List<DocumentSearchEntry> entries;
  final DocumentSearchCursor? nextCursor;

  static const pageSize = 25;

  factory DocumentSearchResult.fromJson(Object? json) {
    if (json is! Map<String, dynamic> || json['success'] != true) {
      throw const FormatException('Invalid document search response');
    }
    final raw = json['documents'];
    final hasMore = json['has_more'];
    if (raw is! List || raw.length > pageSize || hasMore is! bool) {
      throw const FormatException('Invalid document search page');
    }
    final entries = <DocumentSearchEntry>[];
    final seen = <String>{};
    for (final row in raw) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Invalid document search row');
      }
      final entry = DocumentSearchEntry.fromJson(row);
      if (!seen.add(entry.document.id)) {
        throw const FormatException('Duplicate document');
      }
      entries.add(entry);
    }
    final cursor = json['next_cursor'];
    if (!hasMore) {
      if (cursor != null) {
        throw const FormatException('Unexpected document cursor');
      }
      return DocumentSearchResult._(entries, null);
    }
    if (entries.length != pageSize || cursor is! Map<String, dynamic>) {
      throw const FormatException('Missing document cursor');
    }
    final stamp = cursor['created_at'];
    final id = cursor['id'];
    final last = entries.last.document;
    if (stamp is! String ||
        id is! String ||
        id != last.id ||
        DateTime.tryParse(stamp)?.toUtc() != last.createdAt.toUtc()) {
      throw const FormatException('Invalid document cursor');
    }
    return DocumentSearchResult._(entries, (createdAt: stamp, id: id));
  }
}
