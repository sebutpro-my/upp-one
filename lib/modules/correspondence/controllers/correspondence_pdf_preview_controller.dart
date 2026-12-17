import 'package:material_ui/material_ui.dart';

import '../services/correspondence_pdf_picker_service.dart';
import '../services/correspondence_pdf_upload_service.dart';

/// Session-owned, memory-only PDF preview state.
///
/// This controller must be owned by the managed session,
/// not by an individual correspondence detail widget.
///
/// No upload, browser storage or database operation is
/// performed by this controller.
class CorrespondencePdfPreviewController
    extends ChangeNotifier {
  final bool Function() isSameSession;

  CorrespondencePdfPreviewController({
    required this.isSameSession,
  });

  final _picker =
      const CorrespondencePdfPickerService();

  bool _disposed = false;

  int _generation = 0;

  String? _recordId;

  CorrespondenceSelectedPdf? _selectedPdf;

  CorrespondenceDocumentKind _kind =
      CorrespondenceDocumentKind.original;

  String _title = '';

  String? _error;

  String? _message;

  bool _picking = false;

  String? get recordId => _recordId;

  CorrespondenceSelectedPdf? get selectedPdf =>
      _selectedPdf;

  CorrespondenceDocumentKind get kind => _kind;

  String get title => _title;

  String? get error => _error;

  String? get message => _message;

  bool get isPicking => _picking;

  bool get hasSelection => _selectedPdf != null;

  bool get _sessionValid {
    if (_disposed) {
      return false;
    }

    try {
      return isSameSession();
    } catch (_) {
      return false;
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool _matchesRecord(String recordId) {
    return _sessionValid &&
        _recordId == recordId;
  }

  bool openRecord(String recordId) {
    if (!_sessionValid ||
        recordId.trim().isEmpty) {
      return false;
    }

    if (_recordId == recordId) {
      return true;
    }

    _resetState();

    _recordId = recordId;

    return true;
  }

  void updateTitle({
    required String recordId,
    required String value,
  }) {
    if (!_matchesRecord(recordId) ||
        _picking) {
      return;
    }

    _title = value;

    _error = null;

    _notify();
  }

  void updateKind({
    required String recordId,
    required CorrespondenceDocumentKind value,
  }) {
    if (!_matchesRecord(recordId) ||
        _picking) {
      return;
    }

    _kind = value;

    _notify();
  }

  Future<void> pickPdf({
    required String recordId,
    required bool Function() allowsAccess,
  }) async {
    if (!_matchesRecord(recordId) ||
        _picking) {
      return;
    }

    try {
      if (!allowsAccess()) {
        return;
      }
    } catch (_) {
      return;
    }

    final generation = _generation;

    _picking = true;

    _error = null;

    _message = null;

    _notify();

    try {
      final result = await _picker.pickPdf();

      if (!_matchesRecord(recordId) ||
          generation != _generation) {
        return;
      }

      if (result == null) {
        return;
      }

      _selectedPdf = result;

      if (_title.trim().isEmpty) {
        _title = result.fileName.substring(
          0,
          result.fileName.length - 4,
        );
      }

      _message = 'Fail PDF dipilih.';
    } on CorrespondencePdfException catch (error) {
      if (!_matchesRecord(recordId) ||
          generation != _generation) {
        return;
      }

      _error = error.message;
    } catch (_) {
      if (!_matchesRecord(recordId) ||
          generation != _generation) {
        return;
      }

      _error =
          'Pemilihan fail tidak dapat diselesaikan.';
    } finally {
      if (!_disposed &&
          generation == _generation) {
        if (!_sessionValid) {
          clear();
        } else {
          _picking = false;

          _notify();
        }
      }
    }
  }

  void clearSelection({
    required String recordId,
  }) {
    if (!_matchesRecord(recordId) ||
        _picking) {
      return;
    }

    _resetState();

    _recordId = recordId;

    _notify();
  }

  void _resetState() {
    _generation++;

    _recordId = null;

    _selectedPdf = null;

    _kind =
        CorrespondenceDocumentKind.original;

    _title = '';

    _error = null;

    _message = null;

    _picking = false;
  }

  /// Called when the user explicitly leaves the record,
  /// loses permission, changes account or ends the session.
  void clear() {
    if (_disposed) {
      return;
    }

    _resetState();

    _notify();
  }

  @override
  void dispose() {
    _disposed = true;

    _resetState();

    super.dispose();
  }
}
