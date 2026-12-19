// UPP ONE — Module 3.5D-2B-2. Read-only, record-bound history.
import '../models/correspondence_history_models.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/correspondence_history_repository.dart';
import 'correspondence_read_controllers.dart';

/// Each instance belongs to one detail controller. A detail reload or record
/// change clears history; callers explicitly reopen it after detail is ready.
class CorrespondenceHistoryController<T extends CorrespondenceHistoryEvent>
    extends ScopedCorrespondenceController {
  final CorrespondenceDetailController _detail;
  final CorrespondencePageLoader<T> _load;
  final CorrespondenceRequest Function(String, CorrespondenceCursor?) _request;
  final bool Function() _allowsHistory;
  final bool Function() _allowsActor;
  final T Function(T, bool) _filter;
  bool? _actorAllowed;
  String? _id;
  int? _version;
  List<T> _items = const [];
  CorrespondenceCursor? _cursor;
  CorrespondenceReadPhase _phase = CorrespondenceReadPhase.idle;
  CorrespondenceError? _error;
  bool _loadingMore = false;

  CorrespondenceHistoryController._(
    CorrespondenceDetailController detail, this._load, this._request,
    this._allowsHistory, this._allowsActor, this._filter,
  ) : _detail = detail, super(detail.scope) {
    _detail.addListener(_detailChanged);
  }

  bool get _allowed {
    try {
      return canRead && _allowsHistory() &&
          _detail.phase == CorrespondenceReadPhase.ready;
    } catch (_) {
      return false;
    }
  }

  bool get _actorAccess {
    try {
      return _allowsActor();
    } catch (_) {
      return false;
    }
  }

  bool get _bound => _allowed && _id != null &&
      _actorAllowed == _actorAccess &&
      _detail.record?.id == _id && _detail.record?.version == _version;

  List<T> get items => _bound ? _items : const [];
  CorrespondenceReadPhase get phase =>
      _bound ? _phase : CorrespondenceReadPhase.idle;
  CorrespondenceError? get error => _bound ? _error : null;
  bool get hasMore => _bound && _cursor != null;
  bool get loadingMore => _bound && _loadingMore;

  @override
  void clearState() {
    _actorAllowed = null;
    _id = null;
    _version = null;
    _items = const [];
    _cursor = null;
    _phase = CorrespondenceReadPhase.idle;
    _error = null;
    _loadingMore = false;
  }

  void close() {
    if (!canRead) {
      invalidate();
      return;
    }
    beginRequest();
    clearState();
    notifyListeners();
  }

  void _detailChanged() {
    if (_id != null && !_bound) {
      close();
    }
  }

  /// The owner invokes this when live permissions change, including audit
  /// permission changes that do not remove general correspondence access.
  void synchronizeAccess() => _detailChanged();

  Future<void> open() async {
    if (!_allowed) {
      close();
      return;
    }
    final record = _detail.record;
    if (record == null) {
      close();
      return;
    }
    final ticket = beginRequest();
    clearState();
    _actorAllowed = _actorAccess;
    _id = record.id;
    _version = record.version;
    _phase = CorrespondenceReadPhase.loading;
    notifyListeners();
    await _fetch(ticket, null);
  }

  Future<void> loadMore() async {
    if (!_bound) {
      close();
      return;
    }
    final cursor = _cursor;
    if (_phase != CorrespondenceReadPhase.ready ||
        _loadingMore || cursor == null) {
      return;
    }
    final ticket = beginRequest();
    _loadingMore = true;
    _error = null;
    notifyListeners();
    await _fetch(ticket, cursor);
  }

  bool _accept(int ticket) => accepts(ticket) && _bound;

  Future<void> _fetch(int ticket, CorrespondenceCursor? cursor) async {
    try {
      if (!_accept(ticket)) {
        return;
      }
      final page = await _load(_request(_id!, cursor),
          expectedIdentity: scope.identity);
      if (!_accept(ticket)) {
        return;
      }
      final next = page.nextCursor;
      if (cursor != null && next != null &&
          cursor.id == next.id && cursor.createdAt == next.createdAt) {
        throw const CorrespondenceException(CorrespondenceError.invalidData);
      }
      final unique = <String, T>{
        if (cursor != null) for (final item in _items) item.id: item,
        for (final item in page.items) item.id: _filter(item, _actorAllowed!),
      };
      _items = List<T>.unmodifiable(unique.values);
      _cursor = next;
      _phase = CorrespondenceReadPhase.ready;
      _error = null;
    } on CorrespondenceException catch (error) {
      if (_accept(ticket)) {
        _fail(error.error);
      }
    } catch (_) {
      if (_accept(ticket)) {
        _fail(CorrespondenceError.requestFailed);
      }
    } finally {
      if (_accept(ticket)) {
        _loadingMore = false;
        notifyListeners();
      } else if (isLatest(ticket)) {
        if (!canRead) {
          invalidate();
        } else {
          close();
        }
      }
    }
  }

  void _fail(CorrespondenceError error) {
    // Fail closed: even a pagination failure clears cached history.
    _items = const [];
    _cursor = null;
    _error = error;
    _phase = CorrespondenceReadPhase.failed;
    if (error == CorrespondenceError.sessionChanged ||
        error == CorrespondenceError.unauthenticated ||
        error == CorrespondenceError.recoveryRestricted) {
      invalidate();
    }
  }

  @override
  void dispose() {
    _detail.removeListener(_detailChanged);
    super.dispose();
  }
}

class CorrespondenceStatusHistoryController
    extends CorrespondenceHistoryController<CorrespondenceStatusEvent> {
  CorrespondenceStatusHistoryController(
    CorrespondenceDetailController detail,
    CorrespondenceHistoryRepository repository, {
    bool Function()? allowsActor,
  }) : super._(detail, repository.statusHistory,
          (id, cursor) => CorrespondenceRequest.statusHistory(
            id: id, cursor: cursor), () => true,
          allowsActor ?? () => false, _filterActor);

  static CorrespondenceStatusEvent _filterActor(
    CorrespondenceStatusEvent event, bool allowed,
  ) => allowed || event.actorUserId == null ? event :
      CorrespondenceStatusEvent.fromJson({
        'id': event.id,
        'old_status': event.oldStatus == null ? null : rpcEnumValue(event.oldStatus!),
        'new_status': rpcEnumValue(event.newStatus),
        'record_version': event.recordVersion,
        'created_at': event.createdAt,
      });
}

class CorrespondenceAuditHistoryController
    extends CorrespondenceHistoryController<CorrespondenceAuditEvent> {
  CorrespondenceAuditHistoryController(
    CorrespondenceDetailController detail,
    CorrespondenceHistoryRepository repository, {
    required bool Function() allowsAudit,
  }) : super._(detail, repository.auditHistory,
          (id, cursor) => CorrespondenceRequest.auditHistory(
            id: id, cursor: cursor), allowsAudit, allowsAudit,
          (event, _) => event);
}
