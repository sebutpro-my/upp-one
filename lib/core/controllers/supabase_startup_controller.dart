import 'package:material_ui/material_ui.dart';

import '../models/supabase_startup_result.dart';
import '../services/supabase_startup_service.dart';

class SupabaseStartupController
    extends ChangeNotifier {
  final Future<SupabaseStartupResult> Function()
      _initializer;

  SupabaseStartupController({
    Future<SupabaseStartupResult> Function()?
        initializer,
  }) : _initializer = initializer ??
            (() => SupabaseStartupService.initialize());

  SupabaseStartupResult _result =
      const SupabaseStartupResult.idle();

  bool _isDisposed = false;

  bool _isRunning = false;

  int _attemptCount = 0;

  SupabaseStartupResult get result => _result;

  bool get isReady => _result.isReady;

  bool get isInitializing =>
      _result.isInitializing;

  bool get hasError => _result.hasError;

  int get attemptCount => _attemptCount;

  bool get canRetry =>
      !_isDisposed &&
      !_isRunning &&
      _result.canRetry;

  Future<void> start() async {
    if (_isDisposed ||
        _isRunning ||
        _result.status !=
            SupabaseStartupStatus.idle) {
      return;
    }

    await _runInitialization();
  }

  Future<void> retry() async {
    if (!canRetry) {
      return;
    }

    await _runInitialization();
  }

  Future<void> _runInitialization() async {
    if (_isDisposed || _isRunning) {
      return;
    }

    _isRunning = true;
    _attemptCount++;

    _result =
        const SupabaseStartupResult.initializing();

    notifyListeners();

    SupabaseStartupResult nextResult;

    try {
      nextResult = await _initializer();

      if (!nextResult.isReady &&
          !nextResult.hasError) {
        nextResult =
            const SupabaseStartupResult.failed(
          error: SupabaseStartupError.unknown,
        );
      }
    } catch (_) {
      nextResult =
          const SupabaseStartupResult.failed(
        error: SupabaseStartupError.unknown,
      );
    }

    _isRunning = false;

    if (_isDisposed) {
      return;
    }

    _result = nextResult;

    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;

    super.dispose();
  }
}
