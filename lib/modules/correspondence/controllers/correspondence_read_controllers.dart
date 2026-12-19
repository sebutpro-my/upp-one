// UPP ONE — Module 2.3C-1. Session-bound read controllers.
import 'package:flutter/foundation.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/services/supabase_service.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/correspondence_repository.dart';

enum CorrespondenceReadPhase { idle, loading, ready, failed }

/// One instance per authenticated screen/session. The owner must call
/// invalidate on access revocation, logout or recovery, and dispose on exit.
class CorrespondenceReadScope {
  final AccessSessionIdentity identity;
  final AccessSessionIdentity? Function() currentIdentity;
  final bool Function() allowsAccess;

  const CorrespondenceReadScope({required this.identity,
    required this.currentIdentity, required this.allowsAccess});

  factory CorrespondenceReadScope.foundation({
    required AccessSessionIdentity identity,
    required bool Function() allowsAccess,
  }) => CorrespondenceReadScope(identity: identity,
    currentIdentity: SupabaseAccessProfileService.currentIdentity,
    allowsAccess: () => SupabaseService.isInitialized &&
        !SupabaseService.recoverySession.blocksNormalAccess && allowsAccess());

  bool get isCurrent {
    try {
      final current = currentIdentity();
      return allowsAccess() && identity.isValid && current != null &&
          current.isValid && identity.matches(current);
    } catch (_) {
      return false;
    }
  }
}

abstract class ScopedCorrespondenceController extends ChangeNotifier {
  final CorrespondenceReadScope scope;
  int _generation = 0;
  bool _disposed = false;
  bool _invalidated = false;

  ScopedCorrespondenceController(this.scope);

  bool get canRead => !_disposed && !_invalidated && scope.isCurrent;
  int beginRequest() => ++_generation;
  bool accepts(int ticket) => canRead && ticket == _generation;
  bool isLatest(int ticket) => !_disposed && ticket == _generation;

  void clearState();

  /// Permanent invalidation: recreate the controller after access is restored.
  void invalidate() {
    if (_disposed || _invalidated) return;
    _invalidated = true;
    ++_generation;
    clearState();
    notifyListeners();
  }

  void checkAfterRequest(int ticket) {
    if (isLatest(ticket) && !canRead) invalidate();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ++_generation;
    clearState();
    super.dispose();
  }
}

typedef CorrespondencePageRequest = CorrespondenceRequest Function(
  CorrespondenceCursor? cursor,
);
typedef CorrespondencePageLoader<T> = Future<CorrespondencePage<T>> Function(
  CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}
);

/// A new search replaces older requests; pagination preserves the same filter.
class CorrespondencePagedController<T> extends ScopedCorrespondenceController {
  final CorrespondencePageLoader<T> _load;
  final String Function(T) _recordId;
  CorrespondencePageRequest? _request;
  List<T> _items = const [];
  CorrespondenceCursor? _cursor;
  CorrespondenceReadPhase _phase = CorrespondenceReadPhase.idle;
  CorrespondenceError? _error;
  bool _loadingMore = false;

  CorrespondencePagedController(super.scope, this._load, this._recordId);

  List<T> get items => canRead ? List<T>.unmodifiable(_items) : const [];
  CorrespondenceReadPhase get phase => canRead ? _phase : CorrespondenceReadPhase.idle;
  CorrespondenceError? get error => canRead ? _error : null;
  bool get hasMore => canRead && _cursor != null;
  bool get loadingMore => canRead && _loadingMore;

  @override
  void clearState() {
    _request = null;
    _items = const [];
    _cursor = null;
    _phase = CorrespondenceReadPhase.idle;
    _error = null;
    _loadingMore = false;
  }

  Future<void> search(CorrespondencePageRequest request) async {
    if (!canRead) { invalidate(); return; }
    final ticket = beginRequest();
    clearState();
    _request = request;
    _phase = CorrespondenceReadPhase.loading;
    notifyListeners();
    if (!accepts(ticket)) { checkAfterRequest(ticket); return; }
    await _fetch(ticket, request, null);
  }

  Future<void> refresh() async {
    final request = _request;
    if (request != null) await search(request);
  }

  Future<void> loadMore() async {
    if (!canRead) { invalidate(); return; }
    final request = _request;
    final cursor = _cursor;
    if (_phase != CorrespondenceReadPhase.ready || _loadingMore ||
        request == null || cursor == null) {
      return;
    }
    final ticket = beginRequest();
    _loadingMore = true;
    _error = null;
    notifyListeners();
    if (!accepts(ticket)) { checkAfterRequest(ticket); return; }
    await _fetch(ticket, request, cursor);
  }

  Future<void> _fetch(int ticket, CorrespondencePageRequest request,
      CorrespondenceCursor? cursor) async {
    try {
      final page = await _load(request(cursor), expectedIdentity: scope.identity);
      if (!accepts(ticket)) return;
      final next = page.nextCursor;
      if (cursor != null && next != null && next.id == cursor.id &&
          next.createdAt == cursor.createdAt) {
        throw const CorrespondenceException(CorrespondenceError.invalidData);
      }
      final unique = <String, T>{
        if (cursor != null) for (final item in _items) _recordId(item): item,
        for (final item in page.items) _recordId(item): item,
      };
      _items = List<T>.unmodifiable(unique.values);
      _cursor = next;
      _phase = CorrespondenceReadPhase.ready;
      _error = null;
    } on CorrespondenceException catch (error) {
      if (accepts(ticket)) _recordError(error.error, cursor != null);
    } catch (_) {
      if (accepts(ticket)) _recordError(CorrespondenceError.requestFailed, cursor != null);
    } finally {
      if (accepts(ticket)) {
        _loadingMore = false;
        notifyListeners();
      } else {
        checkAfterRequest(ticket);
      }
    }
  }

  void _recordError(CorrespondenceError error, bool append) {
    if (error == CorrespondenceError.accessDenied ||
        error == CorrespondenceError.unauthenticated ||
        error == CorrespondenceError.sessionChanged ||
        error == CorrespondenceError.recoveryRestricted) {
      invalidate();
      return;
    }
    _error = error;
    _phase = append ? CorrespondenceReadPhase.ready : CorrespondenceReadPhase.failed;
  }
}

class CorrespondenceListController extends CorrespondencePagedController<CorrespondenceRecord> {
  CorrespondenceListController(CorrespondenceReadScope scope, CorrespondenceRepository repository)
      : super(scope, repository.list, (record) => record.id);
}

class FileReferenceController extends CorrespondencePagedController<FileReference> {
  FileReferenceController(CorrespondenceReadScope scope, CorrespondenceRepository repository)
      : super(scope, repository.listFiles, (record) => record.id);
}

class CorrespondenceDetailController extends ScopedCorrespondenceController {
  final CorrespondenceRepository _repository;
  CorrespondenceRecord? _record;
  CorrespondenceWorkflow? _workflow;
  CorrespondenceReadPhase _phase = CorrespondenceReadPhase.idle;
  CorrespondenceError? _error;

  CorrespondenceDetailController(super.scope, this._repository);

  CorrespondenceRecord? get record => canRead ? _record : null;
  CorrespondenceWorkflow? get workflow => canRead ? _workflow : null;
  CorrespondenceReadPhase get phase => canRead ? _phase : CorrespondenceReadPhase.idle;
  CorrespondenceError? get error => canRead ? _error : null;

  @override
  void clearState() {
    _record = null;
    _workflow = null;
    _phase = CorrespondenceReadPhase.idle;
    _error = null;
  }

  Future<void> open(String id) async {
    if (!canRead) { invalidate(); return; }
    final ticket = beginRequest();
    clearState();
    _phase = CorrespondenceReadPhase.loading;
    notifyListeners();
    if (!accepts(ticket)) { checkAfterRequest(ticket); return; }
    try {
      final record = await _repository.get(CorrespondenceRequest.get(id),
          expectedIdentity: scope.identity);
      if (!accepts(ticket)) return;
      final workflow = await _repository.workflow(CorrespondenceRequest.workflow(id),
          expectedIdentity: scope.identity);
      if (!accepts(ticket)) return;
      if (record.id.toLowerCase() != id.toLowerCase() ||
          workflow.id.toLowerCase() != id.toLowerCase() ||
          record.version != workflow.version ||
          record.status != workflow.status) {
        throw const CorrespondenceException(CorrespondenceError.invalidData);
      }
      _record = record;
      _workflow = workflow;
      _phase = CorrespondenceReadPhase.ready;
    } on CorrespondenceException catch (error) {
      if (accepts(ticket)) {
        _error = error.error;
        _phase = CorrespondenceReadPhase.failed;
      }
    } catch (_) {
      if (accepts(ticket)) {
        _error = CorrespondenceError.requestFailed;
        _phase = CorrespondenceReadPhase.failed;
      }
    } finally {
      if (accepts(ticket)) { notifyListeners(); }
      else { checkAfterRequest(ticket); }
    }
  }
}
