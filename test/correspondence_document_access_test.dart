
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';
import 'package:upp_one/modules/correspondence/services/correspondence_document_access_service.dart';

// =====================================================
// UPP ONE
// MODULE 3.4C-3
// DOCUMENT ACCESS SERVICE VERIFICATION
// =====================================================

const String _parentId =
    '00000000-0000-0000-0000-000000000001';

const String _documentId =
    '00000000-0000-0000-0000-000000000002';

const String _groupId =
    '00000000-0000-0000-0000-000000000003';

const String _otherParentId =
    '00000000-0000-0000-0000-000000000004';

const String _origin =
    'https://example.supabase.co';

const String _signedPath =
    '/storage/v1/object/sign/upp-documents/'
    'correspondence/$_parentId/$_documentId.pdf';

Map<String, dynamic> _documentJson() {
  return {
    'id': _documentId,
    'correspondence_id': _parentId,
    'document_group_id': _groupId,
    'document_version': 1,
    'document_kind': 'original',
    'title': 'Dokumen Ujian',
    'provider': 'supabase',
    'access_level': 'restricted',
    'original_file_name': 'dokumen_ujian.pdf',
    'mime_type': 'application/pdf',
    'file_size': 1024,
    'created_at': '2026-12-17T00:00:00Z',
    'can_preview': true,
    'can_download': true,
  };
}

Map<String, dynamic> _listJson(
  List<Map<String, dynamic>> documents,
) {
  return {
    'success': true,
    'correspondence_id': _parentId,
    'documents': documents,
  };
}

Map<String, dynamic> _grantJson() {
  return {
    'success': true,
    'correspondence_id': _parentId,
    'document_id': _documentId,
    'action': 'preview',
    'signed_url':
        '$_origin$_signedPath?token=synthetic-test-token',
    'expires_in': 60,
  };
}

CorrespondenceDocumentAccessGrant _parseGrant(
  Map<String, dynamic> json, {
  DateTime? requestedAt,
}) {
  return CorrespondenceDocumentAccessGrant.fromJson(
    json,
    expectedCorrespondenceId: _parentId,
    expectedDocumentId: _documentId,
    expectedAction:
        CorrespondenceDocumentAccessAction.preview,
    requestedAt:
        requestedAt ?? DateTime.now().toUtc(),
    expectedStorageOrigin: Uri.parse(_origin),
  );
}

void main() {
  group('Document metadata validation', () {
    test('SV01 - valid document metadata', () {
      final document =
          CorrespondenceDocument.fromJson(
        _documentJson(),
      );

      expect(document.id, _documentId);
      expect(document.correspondenceId, _parentId);
      expect(document.isRestricted, isTrue);
      expect(document.isSupportedPdf, isTrue);
      expect(document.formattedFileSize, '1.0 KiB');
    });

    test('SV02 - invalid UUID rejected', () {
      final json = _documentJson()
        ..['id'] = 'invalid-uuid';

      expect(
        () => CorrespondenceDocument.fromJson(json),
        throwsFormatException,
      );
    });

    test('SV03 - unsupported provider rejected', () {
      final json = _documentJson()
        ..['provider'] = 'onedrive';

      expect(
        () => CorrespondenceDocument.fromJson(json),
        throwsFormatException,
      );
    });

    test('SV04 - invalid MIME type rejected', () {
      final json = _documentJson()
        ..['mime_type'] = 'image/png';

      expect(
        () => CorrespondenceDocument.fromJson(json),
        throwsFormatException,
      );
    });

    test('SV05 - oversized PDF rejected', () {
      final json = _documentJson()
        ..['file_size'] =
            correspondenceDocumentMaxFileSize + 1;

      expect(
        () => CorrespondenceDocument.fromJson(json),
        throwsFormatException,
      );
    });

    test('SV06 - invalid file name rejected', () {
      final json = _documentJson()
        ..['original_file_name'] = '../unsafe.pdf';

      expect(
        () => CorrespondenceDocument.fromJson(json),
        throwsFormatException,
      );
    });

    test('SV07 - preview and download permissions', () {
      final json = _documentJson()
        ..['can_download'] = false;

      final document =
          CorrespondenceDocument.fromJson(json);

      expect(
        document.allows(
          CorrespondenceDocumentAccessAction.preview,
        ),
        isTrue,
      );

      expect(
        document.allows(
          CorrespondenceDocumentAccessAction.download,
        ),
        isFalse,
      );

      final invalid = _documentJson()
        ..['can_preview'] = false
        ..['can_download'] = true;

      expect(
        () => CorrespondenceDocument.fromJson(
          invalid,
        ),
        throwsFormatException,
      );
    });
  });

  group('Document list validation', () {
    test('SV08 - valid empty document list', () {
      final result =
          CorrespondenceDocumentList.fromJson(
        _listJson([]),
        expectedCorrespondenceId: _parentId,
      );

      expect(result.isEmpty, isTrue);
      expect(result.count, 0);
      expect(result.correspondenceId, _parentId);
    });

    test('SV09 - cross-correspondence rejected', () {
      final document = _documentJson()
        ..['correspondence_id'] = _otherParentId;

      expect(
        () => CorrespondenceDocumentList.fromJson(
          _listJson([document]),
          expectedCorrespondenceId: _parentId,
        ),
        throwsFormatException,
      );
    });

    test('SV10 - duplicate document rejected', () {
      expect(
        () => CorrespondenceDocumentList.fromJson(
          _listJson([
            _documentJson(),
            _documentJson(),
          ]),
          expectedCorrespondenceId: _parentId,
        ),
        throwsFormatException,
      );
    });
  });

  group('Temporary document access validation', () {
    test('SV11 - valid signed URL accepted', () {
      final grant = _parseGrant(
        _grantJson(),
      );

      expect(grant.isExpired, isFalse);
      expect(grant.usableUri, isNotNull);
      expect(grant.documentId, _documentId);
      expect(grant.usableUri?.path, _signedPath);
    });

    test('SV12 - untrusted URL origin rejected', () {
      final json = _grantJson()
        ..['signed_url'] =
            'https://untrusted.example'
            '$_signedPath?token=synthetic-token';

      expect(
        () => _parseGrant(json),
        throwsFormatException,
      );
    });

    test('SV13 - incorrect storage path rejected', () {
      final json = _grantJson()
        ..['signed_url'] =
            '$_origin/storage/v1/object/sign/'
            'upp-documents/incorrect.pdf'
            '?token=synthetic-token';

      expect(
        () => _parseGrant(json),
        throwsFormatException,
      );
    });

    test('SV14 - expired access grant rejected', () {
      final requestedAt =
          DateTime.now().toUtc().subtract(
        const Duration(seconds: 61),
      );

      expect(
        () => _parseGrant(
          _grantJson(),
          requestedAt: requestedAt,
        ),
        throwsFormatException,
      );
    });

    test('SV15 - invalid expiry rejected', () {
      final json = _grantJson()
        ..['expires_in'] = 3600;

      expect(
        () => _parseGrant(json),
        throwsFormatException,
      );

      final zeroExpiry = _grantJson()
        ..['expires_in'] = 0;

      expect(
        () => _parseGrant(zeroExpiry),
        throwsFormatException,
      );
    });

    test('SV16 - document action mismatch rejected', () {
      final json = _grantJson()
        ..['action'] = 'download';

      expect(
        () => _parseGrant(json),
        throwsFormatException,
      );
    });

    test('SV17 - signed URL diagnostics redacted', () {
      final grant = _parseGrant(
        _grantJson(),
      );

      expect(
        grant.toString(),
        isNot(contains('synthetic-test-token')),
      );

      expect(
        grant.toString(),
        isNot(contains(_origin)),
      );

      expect(
        grant.toString(),
        'CorrespondenceDocumentAccessGrant(redacted)',
      );
    });
  });

  group('Safe service errors', () {
    test('SV18 - safe error message available', () {
      for (final error
          in CorrespondenceDocumentAccessError.values) {
        final exception =
            CorrespondenceDocumentAccessException(
          error,
        );

        expect(
          exception.message.trim(),
          isNotEmpty,
        );

        expect(
          exception.toString(),
          contains(error.name),
        );

        expect(
          exception.toString(),
          isNot(contains('Bearer ')),
        );
      }
    });
  });
}
