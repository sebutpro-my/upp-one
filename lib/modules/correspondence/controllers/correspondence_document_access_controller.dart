import 'package:flutter/foundation.dart';

import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';
import 'package:upp_one/modules/correspondence/services/correspondence_document_access_service.dart';

// UPP ONE - Module 3.4D-4
// Document access controller with isolated simulation support.

enum CorrespondenceDocumentListState {
  idle,
  loading,
  empty,
  ready,
  error,
  unavailable,
}

class CorrespondenceDocumentAccessController extends ChangeNotifier {
  factory CorrespondenceDocumentAccessController({
    required CorrespondenceDocumentAccessService service,
    required bool Function() isContextActive,
    required bool Function() canViewDocuments,
    required bool Function() canDownloadDocuments,
  }) => CorrespondenceDocumentAccessController._live(
    service, isContextActive, canViewDocuments, canDownloadDocuments,
  );

  CorrespondenceDocumentAccessController._live(
    this._service,
    this._isContextActive,
    this._canViewDocuments,
    this._canDownloadDocuments,
  );

  // No Supabase client or network service is constructed in simulation.
  CorrespondenceDocumentAccessController.simulation({
    required this._isContextActive,
    required this._canViewDocuments,
  }) : _service = null,
       _canDownloadDocuments = _denyDownload;

  static bool _denyDownload() => false;

  final CorrespondenceDocumentAccessService? _service;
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
  List<CorrespondenceDocument> _documents = const [];
  String? _listErrorMessage;
  String? _actionErrorMessage;
  String? _activeDocumentId;
  CorrespondenceDocumentAccessAction? _activeAction;

  String? get correspondenceId => _correspondenceId;

  bool get _canReadCurrentContext =>
      !_disposed && _isContextActive() && _canViewDocuments();

  CorrespondenceDocumentListState get state => _canReadCurrentContext
      ? _state
      : CorrespondenceDocumentListState.unavailable;

  List<CorrespondenceDocument> get documents =>
      _canReadCurrentContext ? _documents : const [];

  int get documentCount => documents.length;
  String? get listErrorMessage =>
      _canReadCurrentContext ? _listErrorMessage : null;
  String? get actionErrorMessage =>
      _canReadCurrentContext ? _actionErrorMessage : null;
  bool get isLoading => state == CorrespondenceDocumentListState.loading;
  bool get isEmpty => state == CorrespondenceDocumentListState.empty;
  bool get hasDocuments => documents.isNotEmpty;
  bool get isActionBusy => !_disposed && _activeAction != null;
  String? get activeDocumentId =>
      _canReadCurrentContext ? _activeDocumentId : null;
  CorrespondenceDocumentAccessAction? get activeAction =>
      _canReadCurrentContext ? _activeAction : null;
  bool get canRefresh => _canReadCurrentContext &&
      _correspondenceId != null && !isLoading && !isActionBusy;

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _invalidateRequests() {
    _generation++;
    _service?.invalidatePendingRequests();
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

  bool _isSelectionCurrent({
    required int generation,
    required String correspondenceId,
  }) => !_disposed && _generation == generation &&
      _correspondenceId == correspondenceId;

  bool _isRequestCurrent({
    required int generation,
    required String correspondenceId,
  }) => _isSelectionCurrent(
        generation: generation,
        correspondenceId: correspondenceId,
      ) && _canReadCurrentContext;

  void selectCorrespondence(String correspondenceId) {
    if (_disposed) {
      return;
    }
    final normalizedId = correspondenceId.toLowerCase();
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

  void clearContext() {
    if (_disposed) {
      return;
    }
    _invalidateRequests();
    _clearDocumentState();
    _correspondenceId = null;
    _state = CorrespondenceDocumentListState.idle;
    _notifySafely();
  }

  void synchronizeAccess() {
    if (_disposed) {
      return;
    }
    if (!_canReadCurrentContext) {
      _invalidateRequests();
      _clearDocumentState();
      _state = CorrespondenceDocumentListState.unavailable;
      _notifySafely();
      return;
    }
    if (_activeAction == CorrespondenceDocumentAccessAction.download &&
        !_canDownloadDocuments()) {
      _invalidateRequests();
      _clearActionState();
    }
    if (_state == CorrespondenceDocumentListState.unavailable) {
      _state = CorrespondenceDocumentListState.idle;
    }
    _notifySafely();
  }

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
    _clearDocumentState();
    final service = _service;
    if (service == null) {
      // Simulation: intentionally empty, no live RPC or synthetic metadata.
      _state = CorrespondenceDocumentListState.empty;
      _notifySafely();
      return;
    }
    _state = CorrespondenceDocumentListState.loading;
    _notifySafely();
    try {
      final result = await service.listDocuments(correspondenceId: parentId);
      if (!_isRequestCurrent(
        generation: generation, correspondenceId: parentId,
      )) {
        if (_isSelectionCurrent(
          generation: generation, correspondenceId: parentId,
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
      _documents = List<CorrespondenceDocument>.unmodifiable(result.documents);
      _state = _documents.isEmpty
          ? CorrespondenceDocumentListState.empty
          : CorrespondenceDocumentListState.ready;
      _listErrorMessage = null;
      _notifySafely();
    } on CorrespondenceDocumentAccessException catch (error) {
      _handleListError(error: error, generation: generation,
          correspondenceId: parentId);
    } catch (_) {
      _handleListError(
        error: const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.unexpectedError,
        ),
        generation: generation, correspondenceId: parentId,
      );
    }
  }

  void _handleListError({
    required CorrespondenceDocumentAccessException error,
    required int generation,
    required String correspondenceId,
  }) {
    if (!_isSelectionCurrent(
      generation: generation, correspondenceId: correspondenceId,
    )) {
      return;
    }
    if (!_canReadCurrentContext) {
      synchronizeAccess();
      return;
    }
    _documents = const [];
    _state = CorrespondenceDocumentListState.error;
    _listErrorMessage = error.message;
    _notifySafely();
  }

  Future<void> refresh() async {
    if (!canRefresh) {
      return;
    }
    await loadDocuments();
  }

  CorrespondenceDocument? _findDocument(String documentId) {
    for (final document in _documents) {
      if (document.id == documentId &&
          document.correspondenceId == _correspondenceId) {
        return document;
      }
    }
    return null;
  }

  bool canRequestAccess({
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
  }) {
    if (_service == null || !_canReadCurrentContext ||
        _correspondenceId == null ||
        _state != CorrespondenceDocumentListState.ready ||
        isLoading || isActionBusy) {
      return false;
    }
    final document = _findDocument(documentId.toLowerCase());
    if (document == null || !document.allows(action)) {
      return false;
    }
    if (action == CorrespondenceDocumentAccessAction.download &&
        !_canDownloadDocuments()) {
      return false;
    }
    return true;
  }

  Future<bool> requestAccess({
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
    required bool Function(CorrespondenceDocumentAccessGrant grant) onGranted,
  }) async {
    final service = _service;
    if (_disposed || service == null) {
      return false;
    }
    final parentId = _correspondenceId;
    final normalizedId = documentId.toLowerCase();
    if (parentId == null || !canRequestAccess(
      documentId: normalizedId, action: action,
    )) {
      return false;
    }
    final document = _findDocument(normalizedId);
    if (document == null) {
      return false;
    }
    final generation = _generation;
    _activeDocumentId = normalizedId;
    _activeAction = action;
    _actionErrorMessage = null;
    _notifySafely();
    try {
      final grant = await service.requestAccess(
        correspondenceId: parentId, document: document, action: action,
      );
      if (!_isRequestCurrent(
        generation: generation, correspondenceId: parentId,
      )) {
        return false;
      }
      if (_activeDocumentId != normalizedId || _activeAction != action) {
        return false;
      }
      if (action == CorrespondenceDocumentAccessAction.download &&
          !_canDownloadDocuments()) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );
      }
      final currentDocument = _findDocument(normalizedId);
      if (currentDocument == null || !currentDocument.allows(action)) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.permissionDenied,
        );
      }
      if (grant.correspondenceId != parentId ||
          grant.documentId != normalizedId || grant.action != action ||
          grant.isExpired || grant.usableUri == null) {
        throw const CorrespondenceDocumentAccessException(
          CorrespondenceDocumentAccessError.invalidResponse,
        );
      }
      final accepted = onGranted(grant);
      if (!accepted) {
        _actionErrorMessage = 'PDF tidak dapat dibuka. Sila cuba semula.';
      }
      return accepted;
    } on CorrespondenceDocumentAccessException catch (error) {
      if (_isRequestCurrent(
        generation: generation, correspondenceId: parentId,
      )) {
        _actionErrorMessage = error.message;
      }
      return false;
    } catch (_) {
      if (_isRequestCurrent(
        generation: generation, correspondenceId: parentId,
      )) {
        _actionErrorMessage = 'Permintaan akses PDF tidak dapat diselesaikan.';
      }
      return false;
    } finally {
      if (_isSelectionCurrent(
        generation: generation, correspondenceId: parentId,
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

  void dismissActionError() {
    if (_disposed || _actionErrorMessage == null) {
      return;
    }
    _actionErrorMessage = null;
    _notifySafely();
  }

  // A live controller owns its dedicated service.
  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _invalidateRequests();
    _clearDocumentState();
    _correspondenceId = null;
    _state = CorrespondenceDocumentListState.idle;
    _service?.dispose();
    super.dispose();
  }
}
