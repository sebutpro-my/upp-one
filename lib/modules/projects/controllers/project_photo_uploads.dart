// UPP ONE — Fasa 5. Photo uploads that outlive the project screen.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../repositories/projects_repository.dart';
import '../services/project_photo_service.dart';

/// Opening the camera or gallery sends the app to the background, and the
/// access recheck then removes the project screen. The upload therefore lives
/// with the session's project navigation, not with the screen. Every step is
/// still authorised by the server and bound to the same signed-in session.
class ProjectPhotoUploads extends ChangeNotifier {
  int _generation = 0;
  String? _projectId;
  bool _busy = false;
  String? _progress;
  String? _message;
  bool _failed = false;

  bool get isBusy => _busy;
  bool get failed => _failed;
  String? progressFor(String projectId) =>
      _projectId == projectId ? _progress : null;
  String? messageFor(String projectId) =>
      _projectId == projectId ? _message : null;

  void clearMessage() {
    if (_message == null) return;
    _message = null;
    notifyListeners();
  }

  /// Leaving the module or the session stops before the next photo.
  void cancel() {
    _generation++;
    _projectId = null;
    _busy = false;
    _progress = null;
    _message = null;
    _failed = false;
  }

  Future<void> start({
    required String projectId,
    required String visitId,
    required int limit,
    required ProjectsRepository repository,
    required ProjectPhotoService photos,
  }) async {
    if (_busy) return;
    final generation = ++_generation;
    bool current() => generation == _generation;
    _projectId = projectId;
    _busy = true;
    _message = null;
    _failed = false;
    _progress = 'Menunggu gambar dipilih...';
    notifyListeners();

    var done = 0;
    var total = 0;
    String message;
    try {
      final images = await photos.pick(limit: limit);
      total = images.length;
      for (final image in images) {
        if (!current()) return;
        _progress = 'Memuat naik gambar ${done + 1} daripada $total...';
        notifyListeners();
        final photo = await repository.reservePhoto(visitId);
        await photos.upload(photo.path, image)
            .timeout(const Duration(seconds: 90));
        await repository.confirmPhoto(photo.id);
        done++;
      }
      message = total == 0 ? '' : '$total gambar dimuat naik.';
    } on RpcException catch (error) {
      message = error.failure.message;
      _failed = current();
    } on ProjectPhotoException catch (error) {
      message = error.message;
      _failed = current();
    } on StorageException catch (error) {
      message = 'Gambar ditolak oleh storan (kod ${error.statusCode ?? '-'}). '
          'Cuba lagi.';
      _failed = current();
    } catch (_) {
      message = 'Gambar tidak dapat dimuat naik. Semak sambungan dan cuba lagi.';
      _failed = current();
    }
    if (!current()) return;
    if (_failed && done > 0) {
      message = '$done daripada $total gambar dimuat naik. $message';
    }
    _busy = false;
    _progress = null;
    _message = message.isEmpty ? null : message;
    notifyListeners();
  }
}
