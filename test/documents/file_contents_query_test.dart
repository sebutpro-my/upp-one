import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/documents/models/file_contents_query.dart';

const id = '10000000-0000-4000-8000-000000000001';
const otherId = '10000000-0000-4000-8000-000000000002';
const letterId = '10000000-0000-4000-8000-000000000003';
const stamp = '2026-12-01T01:00:00Z';
const query = FileContentsQuery(id, 'UJIAN/001');

FileReference file(String value, String number) => FileReference.fromJson({
  'id': value, 'file_number': number, 'title': 'Fail ujian',
  'is_active': false, 'created_at': stamp, 'updated_at': stamp, 'version': 1,
});

CorrespondenceRecord letter(String? parent) => CorrespondenceRecord.fromJson({
  'id': letterId, 'file_reference_id': parent, 'direction': 'outgoing',
  'subject': 'Surat ujian', 'reference_number': 'UJIAN/001',
  'priority': 'normal', 'visibility': 'restricted', 'status': 'draft',
  'created_at': stamp, 'updated_at': stamp, 'version': 1,
});

void main() {
  test('file verification requires exact ID and number, permits inactive file', () {
    expect(query.matchesFile(file(id, 'UJIAN/001')), isTrue);
    expect(query.matchesFile(file(otherId, 'UJIAN/001')), isFalse);
    expect(query.matchesFile(file(id, 'UJIAN/0010')), isFalse);
    final request = query.verifyRequest(null);
    expect(request.rpcName, 'list_file_references');
    expect(request.params['p_search'], 'UJIAN/001');
    expect(request.params['p_active_only'], isFalse);
  });

  test('file contents use exact foreign key and preserve it during pagination', () {
    final cursor = CorrespondenceCursor.fromJson({
      'created_at': stamp, 'id': letterId,
    });
    final request = query.lettersRequest(cursor);
    expect(request.rpcName, 'list_correspondence');
    expect(request.params['p_file_reference_id'], id);
    expect(request.params['p_search'], isNull);
    expect(request.params['p_archive_filter'], 'all');
    expect(request.params['p_before_id'], letterId);
  });

  test('same textual reference does not establish membership', () {
    expect(query.includesLetter(letter(id)), isTrue);
    expect(query.includesLetter(letter(otherId)), isFalse);
    expect(query.includesLetter(letter(null)), isFalse);
  });
}
