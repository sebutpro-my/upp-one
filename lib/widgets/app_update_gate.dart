
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/app_build_identity.dart';
import '../core/services/app_version_comparison_service.dart';
import '../core/services/remote_version_http_transport.dart';
import '../core/services/remote_version_metadata_service.dart';
import '../core/services/app_update_reload_stub.dart'
    if (dart.library.js_interop)
        '../core/services/app_update_reload_web.dart';

class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({
    super.key,
    required this.child,
  });

  final Widget child;

  static bool isSafeUpdateUri(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == 'sebutpro-my.github.io' &&
        uri.port == 443 &&
        uri.path == '/upp-one/' &&
        uri.userInfo.isEmpty &&
        (uri.fragment.isEmpty || uri.fragment == '/') &&
        uri.queryParameters.keys.every(
          (key) =>
              key == 'upp_update' ||
              key == 'utm_source',
        );
  }

  @override
  State<AppUpdateGate> createState() =>
      _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  static const Duration _checkInterval =
      Duration(minutes: 5);

  static const Duration _minimumCheckInterval =
      Duration(seconds: 60);

  final AppVersionComparisonService _comparison =
      const AppVersionComparisonService();

  late final RemoteVersionMetadataService
      _metadataService;

  Timer? _timer;
  DateTime? _lastCheck;

  RemoteDeploymentMetadata? _availableUpdate;

  String? _dismissedBuildId;

  bool _checking = false;
  bool _reloadFailed = false;

  void _log(String message) {
    debugPrint('[UPP ONE UPDATE] $message');
  }

  bool get _canCheck =>
      mounted &&
      AppBuildIdentity.current.isValid &&
      AppUpdateGate.isSafeUpdateUri(Uri.base);

  @override
  void initState() {
    super.initState();

    _metadataService =
        const RemoteVersionHttpTransport()
            .createService();

    WidgetsBinding.instance.addObserver(this);

    _log('Runtime initialized.');
    _log(
      'Local build: '
      '${AppBuildIdentity.current.displayBuildId}',
    );
    _log(
      'Build identity valid: '
      '${AppBuildIdentity.current.isValid}',
    );
    _log(
      'Safe update URL: '
      '${AppUpdateGate.isSafeUpdateUri(Uri.base)}',
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          _checkForUpdate(reason: 'startup'),
        );
      }
    });

    _timer = Timer.periodic(
      _checkInterval,
      (_) => unawaited(
        _checkForUpdate(reason: 'periodic'),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _checkForUpdate(reason: 'resumed'),
      );
    }
  }

  Future<void> _checkForUpdate({
    required String reason,
  }) async {
    if (!_canCheck) {
      _log(
        'Check skipped: invalid identity '
        'or restricted URL.',
      );
      return;
    }

    if (_checking) {
      return;
    }

    final now = DateTime.now();
    final lastCheck = _lastCheck;

    if (lastCheck != null &&
        now.difference(lastCheck) <
            _minimumCheckInterval) {
      return;
    }

    _checking = true;
    _lastCheck = now;

    _log('Checking deployment: $reason');

    try {
      final remoteResult =
          await _metadataService.fetchLatest();

      if (!_canCheck) {
        return;
      }

      _log(
        'Metadata result: '
        '${remoteResult.status.name}',
      );

      final comparison = _comparison.compare(
        localIdentity: AppBuildIdentity.current,
        remoteResult: remoteResult,
      );

      _log(
        'Comparison result: '
        '${comparison.status.name}',
      );

      final metadata = comparison.remoteMetadata;

      if (metadata != null) {
        _log(
          'Remote build: '
          '${metadata.identity.buildId}',
        );
      }

      final nextUpdate =
          comparison.isUpdateAvailable &&
                  metadata != null &&
                  metadata.identity.buildId !=
                      _dismissedBuildId
              ? metadata
              : null;

      if (_availableUpdate?.identity.buildId !=
          nextUpdate?.identity.buildId) {
        setState(() {
          _availableUpdate = nextUpdate;
          _reloadFailed = false;
        });
      }

      if (nextUpdate != null) {
        _log('Update available.');
      }
    } catch (_) {
      _log('Unexpected update check failure.');
    } finally {
      _checking = false;
    }
  }

  void _dismissUpdate() {
    setState(() {
      _dismissedBuildId =
          _availableUpdate?.identity.buildId;

      _availableUpdate = null;
      _reloadFailed = false;
    });

    _log('Update dismissed by user.');
  }

  void _applyUpdate() {
    if (_availableUpdate == null ||
        !AppUpdateGate.isSafeUpdateUri(Uri.base)) {
      return;
    }

    final uri = Uri.https(
      'sebutpro-my.github.io',
      '/upp-one/',
      {
        'upp_update': DateTime.now()
            .microsecondsSinceEpoch
            .toString(),
      },
    );

    try {
      _log('User requested application reload.');
      reloadApp(uri);
    } catch (_) {
      _log('Application reload failed.');

      if (mounted) {
        setState(() {
          _reloadFailed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    super.dispose();
  }

  Widget _buildUpdateBanner(
    BuildContext context,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 1200,
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.system_update_alt,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kemas kini tersedia',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color:
                                    colors.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Versi baharu UPP ONE '
                              'telah tersedia. '
                              'Sila pastikan kerja '
                              'anda telah disimpan '
                              'sebelum mengemas kini.',
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                    colors.onPrimaryContainer,
                              ),
                            ),
                            if (_reloadFailed)
                              Padding(
                                padding:
                                    const EdgeInsets.only(
                                  top: 8,
                                ),
                                child: Text(
                                  'Kemas kini tidak '
                                  'dapat dimulakan. '
                                  'Sila cuba semula.',
                                  style: TextStyle(
                                    color: colors
                                        .onPrimaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        key: const Key(
                          'dismiss_app_update',
                        ),
                        onPressed: _dismissUpdate,
                        child: const Text('Kemudian'),
                      ),
                      ElevatedButton(
                        key: const Key(
                          'apply_app_update',
                        ),
                        onPressed: _applyUpdate,
                        child: const Text('Kemas Kini'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showBanner =
        _availableUpdate != null &&
        AppUpdateGate.isSafeUpdateUri(Uri.base);

    return Column(
      children: [
        showBanner
            ? _buildUpdateBanner(context)
            : const SizedBox.shrink(),
        Expanded(
          child: widget.child,
        ),
      ],
    );
  }
}
