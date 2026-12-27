import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/modules/documents/models/document_search_result.dart';

Map<String, dynamic> document(int number) => {
  'id': '00000000-0000-4000-8000-${number.toString().padLeft(12, '0')}',
  'correspondence_id': '00000000-0000-4000-8000-000000000100',
  'document_group_id': '00000000-0000-4000-8000-000000000101',
  'document_version': 1,
  'document_kind': 'original',
  'title': 'Ujian',
  'provider': 'supabase',
  'access_level': 'restricted',
  'original_file_name': 'ujian.pdf',
  'mime_type': 'application/pdf',
  'file_size': 1000,
  'created_at': '2026-12-25T12:00:00.123456+00:00',
  'can_preview': true,
  'can_download': false,
  'correspondence_subject': 'Surat ujian',
  'registration_number': null,
  'reference_number': 'STG/001',
};

Map<String, dynamic> page(List<Map<String, dynamic>> rows,
    {bool more = false, Map<String, dynamic>? cursor}) => {
  'success': true,
  'documents': rows,
  'has_more': more,
  'next_cursor': cursor,
};

void main() {
  test('authorized metadata and empty page accepted', () {
    final result = DocumentSearchResult.fromJson(page([document(1)]));
    expect(result.entries.single.document.canPreview, isTrue);
    expect(result.entries.single.document.canDownload, isFalse);
    expect(result.entries.single.referenceNumber, 'STG/001');
    expect(result.nextCursor, isNull);
    expect(DocumentSearchResult.fromJson(page([])).entries, isEmpty);
  });

  test('rejects duplicate and unauthorized rows', () {
    expect(() => DocumentSearchResult.fromJson(page([document(1), document(1)])),
        throwsFormatException);
    final invalid = document(1)..['can_preview'] = false;
    expect(() => DocumentSearchResult.fromJson(page([invalid])),
        throwsFormatException);
  });

  test('validates cursor against last row', () {
    final rows = List.generate(25, (i) => document(i + 1));
    final cursor = {
      'id': rows.last['id'],
      'created_at': rows.last['created_at'],
    };
    final result = DocumentSearchResult.fromJson(
      page(rows, more: true, cursor: cursor),
    );
    expect(result.nextCursor?.id, rows.last['id']);
    expect(() => DocumentSearchResult.fromJson(page(rows, more: true)),
        throwsFormatException);
    expect(() => DocumentSearchResult.fromJson(
      page(rows, more: true, cursor: {...cursor, 'id': rows.first['id']}),
    ), throwsFormatException);
  });

  test('rejects oversized and malformed pages', () {
    expect(() => DocumentSearchResult.fromJson(
      page(List.generate(26, (i) => document(i + 1))),
    ), throwsFormatException);
    expect(() => DocumentSearchResult.fromJson({'success': false}),
        throwsFormatException);
  });
}
