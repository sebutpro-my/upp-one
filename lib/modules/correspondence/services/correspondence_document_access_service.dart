
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/correspondence_document.dart';

// =====================================================
// UPP ONE
// MODULE 3.4C-2
// SECURE DOCUMENT ACCESS SERVICE
// Version: 1.0
// =====================================================

enum CorrespondenceDocumentAccessError {
  sessionUnavailable,
  sessionChanged,
  permissionDenied,
  invalidRequest,
  documentUnavailable,
  accessDisabled,
  serviceUnavailable,
  requestTimeout,
  invalidResponse,
  unexpectedError,
}

// =====================================================
// 01. SAFE SERVICE EXCEPTION
// =====================================================

class CorrespondenceDocumentAccessException
    implements Exception {
  const CorrespondenceDocumentAccessException(
    this.error,
  );

  final CorrespondenceDocumentAccessError error;

  String get message {
    switch (error) {
      case CorrespondenceDocumentAccessError
            .sessionUnavailable:
        return 'Sesi pengguna tidak tersedia. '
            'Sila log masuk semula.';

      case CorrespondenceDocumentAccessError
            .sessionChanged:
        return 'Sesi atau konteks akses telah berubah. '
            'Sila cuba semula.';

      case CorrespondenceDocumentAccessError
            .permissionDenied:
        return 'Anda tidak mempunyai kebenaran '
            'untuk mengakses dokumen ini.';

      case CorrespondenceDocumentAccessError
            .invalidRequest:
        return 'Permintaan akses dokumen tidak sah.';

      case CorrespondenceDocumentAccessError
            .documentUnavailable:
        return 'Dokumen atau rekod surat '
            'tidak tersedia.';

      case CorrespondenceDocumentAccessError
            .accessDisabled:
        return 'Fungsi akses PDF belum diaktifkan.';

      case CorrespondenceDocumentAccessError
            .serviceUnavailable:
        return 'Perkhidmatan dokumen tidak tersedia '
            'buat masa ini.';

      case CorrespondenceDocumentAccessError
            .requestTimeout:
        return 'Permintaan akses dokumen '
            'melebihi tempoh masa.';

      case CorrespondenceDocumentAccessError
            .invalidResponse:
        return 'Respons perkhidmatan dokumen '
            'tidak dapat disahkan.';

      case CorrespondenceDocumentAccessError
            .unexpectedError:
        return 'Permintaan dokumen tidak dapat '
            'diselesaikan.';
    }
  }

  @override
  String toString() {
    return 'CorrespondenceDocumentAccessException'
        '(${error.name})';
  }
}

// =====================================================
// 02. SESSION SNAPSHOT
// =====================================================

// This object remains local to an active request.
// Never persist or log its contents.

class _DocumentSessionSnapshot {
  const _DocumentSessionSnapshot({
    required this.userId,
    required this.accessToken,
  });

  final String userId;

  final String accessToken;

  @override
  String toString() {
    return '_DocumentSessionSnapshot(redacted)';
  }
}

// =====================================================
// 03. SECURE ACCESS SERVICE
// =====================================================

class CorrespondenceDocumentAccessService {
  CorrespondenceDocumentAccessService({
    required SupabaseClient client,
    required Uri storageOrigin,
    required bool Function() isSessionActive,
    required bool Function() canViewDocuments,
    required bool Function() canDownloadDocuments,
  })  : _client = client,
        _storageOrigin = storageOrigin,
        _isSessionActive = isSessionActive,
        _canViewDocuments = canViewDocuments,
        _canDownloadDocuments = canDownloadDocuments {
    if (_storageOrigin.scheme != 'https' ||
        !_storageOrigin.hasAuthority ||
        _storageOrigin.userInfo.isNotEmpty ||
        _storageOrigin.hasQuery ||
        _storageOrigin.hasFragment ||
        (_storageOrigin.path.isNotEmpty &&
            _storageOrigin.path != '/')) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.invalidRequest,
      );
    }
  }

  static const String _listRpc =
      'list_correspondence_documents';

  static const String _accessFunction =
      'access-correspondence-document';

  static const Duration _requestTimeout =
      Duration(seconds: 20);

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  final SupabaseClient _client;

  final Uri _storageOrigin;

  final bool Function() _isSessionActive;

  final bool Function() _canViewDocuments;

  final bool Function() _canDownloadDocuments;

  // A disposed service must never return new data.
  bool _disposed = false;

  int _generation = 0;

  // ===================================================
  // 04. INVALIDATE PENDING REQUESTS
  // ===================================================

  void invalidatePendingRequests() {
    _generation++;
  }

  void dispose() {
    _disposed = true;

    invalidatePendingRequests();
  }

  // ===================================================
  // 05. VALIDATE UUID
  // ===================================================

  String _validateUuid(String value) {
    if (!_uuidPattern.hasMatch(value)) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.invalidRequest,
      );
    }

    return value.toLowerCase();
  }

  // ===================================================
  // 06. SESSION AND PERMISSION VALIDATION
  // ===================================================

  void _requirePermission({
    required bool download,
  }) {
    if (_disposed || !_isSessionActive()) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError
            .sessionUnavailable,
      );
    }

    if (!_canViewDocuments()) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError
            .permissionDenied,
      );
    }

    if (download && !_canDownloadDocuments()) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError
            .permissionDenied,
      );
    }
  }

  _DocumentSessionSnapshot _captureSession({
    required bool download,
  }) {
    _requirePermission(download: download);

    final session = _client.auth.currentSession;

    final currentUser = _client.auth.currentUser;

    if (session == null ||
        currentUser == null ||
        session.accessToken.isEmpty ||
        session.user.id != currentUser.id) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError
            .sessionUnavailable,
      );
    }

    final expiresAt = session.expiresAt;

    if (expiresAt == null ||
        expiresAt <=
            DateTime.now().millisecondsSinceEpoch ~/ 1000) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError
            .sessionUnavailable,
      );
    }

    return _DocumentSessionSnapshot(
      userId: session.user.id,
      accessToken: session.accessToken,
    );
  }

  // ===================================================
  // 07. REVALIDATE REQUEST CONTEXT
  // ===================================================

  void _requireSameContext({
    required _DocumentSessionSnapshot snapshot,
    required int generation,
    required bool download,
  }) {
    if (_disposed || generation != _generation) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.sessionChanged,
      );
    }

    final current = _captureSession(
      download: download,
    );

    if (current.userId != snapshot.userId ||
        current.accessToken != snapshot.accessToken) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.sessionChanged,
      );
    }
  }

  // ===================================================
  // 08. STRICT RESPONSE VALIDATION
  // ===================================================

  Map<String, dynamic> _requireJsonObject(
    Object? data,
  ) {
    if (data is! Map<String, dynamic>) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.invalidResponse,
      );
    }

    return data;
  }

  // ===================================================
  // 09. GET AUTHORIZED DOCUMENT LIST
  // ===================================================

  Future<CorrespondenceDocumentList> listDocuments({
    required String correspondenceId,
  }) async {
    try {
      final parentId = _validateUuid(
        correspondenceId,
      );

      final generation = _generation;

      final snapshot = _captureSession(
        download: false,
      );

      final response = await _client.rpc(
        _listRpc,
        params: {
          'p_correspondence_id': parentId,
        },
      ).timeout(_requestTimeout);

      _requireSameContext(
        snapshot: snapshot,
        generation: generation,
        download: false,
      );

      final data = _requireJsonObject(response);

      final documents =
          CorrespondenceDocumentList.fromJson(
        data,
        expectedCorrespondenceId: parentId,
      );

      // Never return metadata after session,
      // permission or context invalidation.

      _requireSameContext(
        snapshot: snapshot,
        generation: generation,
        download: false,
      );

      return documents;
    } on CorrespondenceDocumentAccessException {
      rethrow;
    } on TimeoutException {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.requestTimeout,
      );
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error);
    } on FormatException {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.invalidResponse,
      );
    } catch (_) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.unexpectedError,
      );
    }
  }

  // ===================================================
  // 10. REQUEST TEMPORARY PDF ACCESS
  // ===================================================

  Future<CorrespondenceDocumentAccessGrant>
      requestAccess({
    required String correspondenceId,
    required CorrespondenceDocument document,
    required CorrespondenceDocumentAccessAction action,
  }) async {
    try {
      final parentId = _validateUuid(
        correspondenceId,
      );

      final documentId = _validateUuid(
        document.id,
      );

      if (document.correspondenceId != parentId) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidRequest,
        );
      }

      if (!document.allows(action)) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );
      }

      final download =
          action ==
          CorrespondenceDocumentAccessAction.download;

      final generation = _generation;

      final snapshot = _captureSession(
        download: download,
      );

      final requestedAt = DateTime.now().toUtc();

      // Send only verified identities and action.
      // Never send a client-selected storage path,
      // bucket name or signed URL expiry.

      final response = await _client.functions
          .invoke(
        _accessFunction,
        headers: {
          'Authorization':
              'Bearer ${snapshot.accessToken}',
          'Content-Type': 'application/json',
        },
        body: {
          'correspondence_id': parentId,
          'document_id': documentId,
          'action': action.code,
        },
      ).timeout(_requestTimeout);

      _requireSameContext(
        snapshot: snapshot,
        generation: generation,
        download: download,
      );

      if (response.status != 200) {
        throw _mapFunctionError(
          response.status,
          response.data,
        );
      }

      final data = _requireJsonObject(
        response.data,
      );

      final grant =
          CorrespondenceDocumentAccessGrant.fromJson(
        data,
        expectedCorrespondenceId: parentId,
        expectedDocumentId: documentId,
        expectedAction: action,
        requestedAt: requestedAt,
        expectedStorageOrigin: _storageOrigin,
      );

      _requireSameContext(
        snapshot: snapshot,
        generation: generation,
        download: download,
      );

      if (grant.isExpired) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidResponse,
        );
      }

      // Return a memory-only access grant.
      // Do not automatically open the URL here.
      // The UI must revalidate context before use.

      return grant;
    } on CorrespondenceDocumentAccessException {
      rethrow;
    } on TimeoutException {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.requestTimeout,
      );
    } on FunctionException catch (error) {
      throw _mapFunctionError(
        error.status,
        error.details,
      );
    } on FormatException {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.invalidResponse,
      );
    } catch (_) {
      throw const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.unexpectedError,
      );
    }
  }

  // ===================================================
  // 11. SAFE DATABASE ERROR MAPPING
  // ===================================================

  CorrespondenceDocumentAccessException
      _mapDatabaseError(
    PostgrestException error,
  ) {
    switch (error.code) {
      case '42501':
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );

      case 'P0002':
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.documentUnavailable,
        );

      case '22023':
      case '22P02':
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidRequest,
        );

      default:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.serviceUnavailable,
        );
    }
  }

  // ===================================================
  // 12. SAFE EDGE FUNCTION ERROR MAPPING
  // ===================================================

  CorrespondenceDocumentAccessException
      _mapFunctionError(
    int status,
    Object? details,
  ) {
    final Object? code =
        details is Map ? details['code'] : null;

    if (status == 503 &&
        code == 'DOCUMENT_ACCESS_DISABLED') {
      return const CorrespondenceDocumentAccessException(
        CorrespondenceDocumentAccessError.accessDisabled,
      );
    }

    switch (status) {
      case 400:
      case 405:
      case 413:
      case 415:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidRequest,
        );

      case 401:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.sessionUnavailable,
        );

      case 403:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );

      case 404:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.documentUnavailable,
        );

      default:
        return const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.serviceUnavailable,
        );
    }
  }
}
