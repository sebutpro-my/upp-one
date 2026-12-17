
import 'package:flutter/foundation.dart';

import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';
import 'package:upp_one/modules/correspondence/services/correspondence_document_access_service.dart';

// =====================================================
// UPP ONE
// MODULE 3.4D-1
// DOCUMENT LIST & ACCESS CONTROLLER
// Smart Development Protocol V1.2
// =====================================================

// =====================================================
// 01. DOCUMENT LIST STATE
// =====================================================

enum CorrespondenceDocumentListState {
  idle,
  loading,
  empty,
  ready,
  error,
  unavailable,
}

// =====================================================
// 02. DOCUMENT ACCESS CONTROLLER
// =====================================================

class CorrespondenceDocumentAccessController
    extends ChangeNotifier {
  CorrespondenceDocumentAccessController({
    required this._service,
    required this._isContextActive,
    required this._canViewDocuments,
    required this._canDownloadDocuments,
  });

  final CorrespondenceDocumentAccessService _service;

  final bool Function() _isContextActive;

  final bool Function() _canViewDocuments;

  final bool Function() _canDownloadDocuments;

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  bool _disposed = false;

  int _generation = 0;

  String? _correspondenceId;

  CorrespondenceDocumentListState _state =
      CorrespondenceDocumentListState.idle;

  List<CorrespondenceDocument> _documents =
      const [];

  String? _listErrorMessage;

  String? _actionErrorMessage;

  String? _activeDocumentId;

  CorrespondenceDocumentAccessAction?
      _activeAction;

  // ===================================================
  // 03. PUBLIC READ-ONLY STATE
  // ===================================================

  String? get correspondenceId =>
      _correspondenceId;

  bool get _canReadCurrentContext =>
      !_disposed &&
      _isContextActive() &&
      _canViewDocuments();

  CorrespondenceDocumentListState get state {
    if (!_canReadCurrentContext) {
      return CorrespondenceDocumentListState.unavailable;
    }

    return _state;
  }

  List<CorrespondenceDocument> get documents {
    if (!_canReadCurrentContext) {
      return const [];
    }

    return _documents;
  }

  int get documentCount =>
      documents.length;

  String? get listErrorMessage =>
      _canReadCurrentContext
          ? _listErrorMessage
          : null;

  String? get actionErrorMessage =>
      _canReadCurrentContext
          ? _actionErrorMessage
          : null;

  bool get isLoading =>
      state ==
      CorrespondenceDocumentListState.loading;

  bool get isEmpty =>
      state ==
      CorrespondenceDocumentListState.empty;

  bool get hasDocuments =>
      documents.isNotEmpty;

  bool get isActionBusy =>
      !_disposed &&
      _activeAction != null;

  String? get activeDocumentId =>
      _canReadCurrentContext
          ? _activeDocumentId
          : null;

  CorrespondenceDocumentAccessAction?
      get activeAction =>
          _canReadCurrentContext
              ? _activeAction
              : null;

  bool get canRefresh =>
      _canReadCurrentContext &&
      _correspondenceId != null &&
      !isLoading &&
      !isActionBusy;

  // ===================================================
  // 04. SAFE NOTIFICATION
  // ===================================================

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  // ===================================================
  // 05. REQUEST INVALIDATION
  // ===================================================

  void _invalidateRequests() {
    _generation++;

    _service.invalidatePendingRequests();
  }

  void _clearActionState() {
    _activeDocumentId = null;

    _activeAction = null;

    _actionErrorMessage = null;
  }

  void _clearDocumentState() {
    _documents = const [];

    _listErrorMessage = null;

    _clearActionState();
  }

  // ===================================================
  // 06. REQUEST CONTEXT VALIDATION
  // ===================================================

  bool _isRequestCurrent({
    required int generation,
    required String correspondenceId,
  }) {
    return !_disposed &&
        _generation == generation &&
        _correspondenceId == correspondenceId &&
        _canReadCurrentContext;
  }

  bool _isSelectionCurrent({
    required int generation,
    required String correspondenceId,
  }) {
    return !_disposed &&
        _generation == generation &&
        _correspondenceId == correspondenceId;
  }

  // ===================================================
  // 07. SELECT CORRESPONDENCE RECORD
  // ===================================================

  void selectCorrespondence(
    String correspondenceId,
  ) {
    if (_disposed) {
      return;
    }

    final normalizedId =
        correspondenceId.toLowerCase();

    if (!_uuidPattern.hasMatch(normalizedId)) {
      clearContext();

      return;
    }

    if (_correspondenceId == normalizedId) {
      synchronizeAccess();

      return;
    }

    _invalidateRequests();

    _clearDocumentState();

    _correspondenceId = normalizedId;

    _state = _canReadCurrentContext
        ? CorrespondenceDocumentListState.idle
        : CorrespondenceDocumentListState.unavailable;

    _notifySafely();
  }

  // ===================================================
  // 08. CLEAR CORRESPONDENCE CONTEXT
  // ===================================================

  void clearContext() {
    if (_disposed) {
      return;
    }

    _invalidateRequests();

    _clearDocumentState();

    _correspondenceId = null;

    _state =
        CorrespondenceDocumentListState.idle;

    _notifySafely();
  }

  // ===================================================
  // 09. SYNCHRONIZE LIVE ACCESS
  // ===================================================

  // The owning UI must call this when session,
  // permission or lifecycle state changes.

  void synchronizeAccess() {
    if (_disposed) {
      return;
    }

    if (!_canReadCurrentContext) {
      _invalidateRequests();

      _clearDocumentState();

      _state =
          CorrespondenceDocumentListState.unavailable;

      _notifySafely();

      return;
    }

    if (_activeAction ==
            CorrespondenceDocumentAccessAction.download &&
        !_canDownloadDocuments()) {
      _invalidateRequests();

      _clearActionState();
    }

    if (_state ==
        CorrespondenceDocumentListState.unavailable) {
      _state =
          CorrespondenceDocumentListState.idle;
    }

    _notifySafely();
  }

  // ===================================================
  // 10. LOAD AUTHORIZED DOCUMENTS
  // ===================================================

  Future<void> loadDocuments() async {
    if (_disposed) {
      return;
    }

    final parentId = _correspondenceId;

    if (parentId == null) {
      return;
    }

    if (!_canReadCurrentContext) {
      synchronizeAccess();

      return;
    }

    if (isLoading || isActionBusy) {
      return;
    }

    _invalidateRequests();

    final generation = _generation;

    // Clear old metadata before obtaining fresh
    // authorization from the backend.

    _clearDocumentState();

    _state =
        CorrespondenceDocumentListState.loading;

    _notifySafely();

    try {
      final result =
          await _service.listDocuments(
        correspondenceId: parentId,
      );

      if (!_isRequestCurrent(
        generation: generation,
        correspondenceId: parentId,
      )) {
        if (_isSelectionCurrent(
          generation: generation,
          correspondenceId: parentId,
        )) {
          synchronizeAccess();
        }

        return;
      }

      if (result.correspondenceId != parentId) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidResponse,
        );
      }

      _documents =
          List<CorrespondenceDocument>.unmodifiable(
        result.documents,
      );

      _state = _documents.isEmpty
          ? CorrespondenceDocumentListState.empty
          : CorrespondenceDocumentListState.ready;

      _listErrorMessage = null;

      _notifySafely();
    } on CorrespondenceDocumentAccessException catch (
        error) {
      _handleListError(
        error: error,
        generation: generation,
        correspondenceId: parentId,
      );
    } catch (_) {
      _handleListError(
        error:
            const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.unexpectedError,
        ),
        generation: generation,
        correspondenceId: parentId,
      );
    }
  }

  // ===================================================
  // 11. HANDLE SAFE LIST ERROR
  // ===================================================

  void _handleListError({
    required CorrespondenceDocumentAccessException error,
    required int generation,
    required String correspondenceId,
  }) {
    if (!_isSelectionCurrent(
      generation: generation,
      correspondenceId: correspondenceId,
    )) {
      return;
    }

    if (!_canReadCurrentContext) {
      synchronizeAccess();

      return;
    }

    _documents = const [];

    _state =
        CorrespondenceDocumentListState.error;

    _listErrorMessage = error.message;

    _notifySafely();
  }

  // ===================================================
  // 12. REFRESH DOCUMENT LIST
  // ===================================================

  Future<void> refresh() async {
    if (!canRefresh) {
      return;
    }

    await loadDocuments();
  }

  // ===================================================
  // 13. RESOLVE CURRENT DOCUMENT
  // ===================================================

  CorrespondenceDocument? _findDocument(
    String documentId,
  ) {
    for (final document in _documents) {
      if (document.id == documentId &&
          document.correspondenceId ==
              _correspondenceId) {
        return document;
      }
    }

    return null;
  }

  // ===================================================
  // 14. CHECK ACTION AVAILABILITY
  // ===================================================

  bool canRequestAccess({
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
  }) {
    if (!_canReadCurrentContext ||
        _correspondenceId == null ||
        _state !=
            CorrespondenceDocumentListState.ready ||
        isLoading ||
        isActionBusy) {
      return false;
    }

    final document = _findDocument(
      documentId.toLowerCase(),
    );

    if (document == null ||
        !document.allows(action)) {
      return false;
    }

    if (action ==
            CorrespondenceDocumentAccessAction.download &&
        !_canDownloadDocuments()) {
      return false;
    }

    return true;
  }

  // ===================================================
  // 15. REQUEST TEMPORARY PDF ACCESS
  // ===================================================

  // The grant is delivered through a synchronous
  // callback only after the context is revalidated.
  //
  // Never retain the grant in controller state.
  // The browser launcher must independently
  // validate the grant before opening the URL.

  Future<bool> requestAccess({
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
    required bool Function(
      CorrespondenceDocumentAccessGrant grant,
    ) onGranted,
  }) async {
    if (_disposed) {
      return false;
    }

    final parentId = _correspondenceId;

    final normalizedId =
        documentId.toLowerCase();

    if (parentId == null ||
        !canRequestAccess(
          documentId: normalizedId,
          action: action,
        )) {
      return false;
    }

    final document =
        _findDocument(normalizedId);

    if (document == null) {
      return false;
    }

    final generation = _generation;

    _activeDocumentId = normalizedId;

    _activeAction = action;

    _actionErrorMessage = null;

    _notifySafely();

    try {
      final grant =
          await _service.requestAccess(
        correspondenceId: parentId,
        document: document,
        action: action,
      );

      if (!_isRequestCurrent(
        generation: generation,
        correspondenceId: parentId,
      )) {
        return false;
      }

      if (_activeDocumentId != normalizedId ||
          _activeAction != action) {
        return false;
      }

      if (action ==
              CorrespondenceDocumentAccessAction.download &&
          !_canDownloadDocuments()) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );
      }

      final currentDocument =
          _findDocument(normalizedId);

      if (currentDocument == null ||
          !currentDocument.allows(action)) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );
      }

      if (grant.correspondenceId != parentId ||
          grant.documentId != normalizedId ||
          grant.action != action ||
          grant.isExpired ||
          grant.usableUri == null) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidResponse,
        );
      }

      // Consume the access grant immediately.
      // Do not persist or cache the signed URL.

      final accepted = onGranted(grant);

      if (!accepted) {
        _actionErrorMessage =
            'PDF tidak dapat dibuka. '
            'Sila cuba semula.';
      }

      return accepted;
    } on CorrespondenceDocumentAccessException catch (
        error) {
      if (_isRequestCurrent(
        generation: generation,
        correspondenceId: parentId,
      )) {
        _actionErrorMessage = error.message;
      }

      return false;
    } catch (_) {
      if (_isRequestCurrent(
        generation: generation,
        correspondenceId: parentId,
      )) {
        _actionErrorMessage =
            'Permintaan akses PDF tidak dapat '
            'diselesaikan.';
      }

      return false;
    } finally {
      if (_isSelectionCurrent(
        generation: generation,
        correspondenceId: parentId,
      )) {
        if (!_canReadCurrentContext) {
          synchronizeAccess();
        } else {
          _activeDocumentId = null;

          _activeAction = null;

          _notifySafely();
        }
      }
    }
  }

  // ===================================================
  // 16. DISMISS ACTION MESSAGE
  // ===================================================

  void dismissActionError() {
    if (_disposed ||
        _actionErrorMessage == null) {
      return;
    }

    _actionErrorMessage = null;

    _notifySafely();
  }

  // ===================================================
  // 17. DISPOSE CONTROLLER
  // ===================================================

  // The controller owns its dedicated service.
  // Do not share this service instance with
  // another controller or independent widget.

  @override
  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _invalidateRequests();

    _clearDocumentState();

    _correspondenceId = null;

    _state =
        CorrespondenceDocumentListState.idle;

    _service.dispose();

    super.dispose();
  }
}
