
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
          (key) => key == 'upp_update' || key == 'utm_source',
        );
  }

  @override
  State<AppUpdateGate> createState() =>
      _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  static const Duration _checkInterval =
      Duration(minutes: 15);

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

  bool get _canCheck {
    final lifecycle =
        WidgetsBinding.instance.lifecycleState;

    return mounted &&
        AppBuildIdentity.current.isValid &&
        AppUpdateGate.isSafeUpdateUri(Uri.base) &&
        (lifecycle == null ||
            lifecycle == AppLifecycleState.resumed);
  }

  @override
  void initState() {
    super.initState();

    _metadataService =
        const RemoteVersionHttpTransport()
            .createService();

    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_checkForUpdate());
      }
    });

    _timer = Timer.periodic(
      _checkInterval,
      (_) => unawaited(_checkForUpdate()),
    );
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkForUpdate());
    }
  }

  Future<void> _checkForUpdate() async {
    if (!_canCheck || _checking) {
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

    try {
      final remoteResult =
          await _metadataService.fetchLatest();

      if (!_canCheck) {
        return;
      }

      final comparison = _comparison.compare(
        localIdentity: AppBuildIdentity.current,
        remoteResult: remoteResult,
      );

      final metadata = comparison.remoteMetadata;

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
      reloadApp(uri);
    } catch (_) {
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

  @override
  Widget build(BuildContext context) {
    if (_availableUpdate == null ||
        !AppUpdateGate.isSafeUpdateUri(Uri.base)) {
      return widget.child;
    }

    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        Material(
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
                            color:
                                colors.onPrimaryContainer,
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
                                    fontWeight:
                                        FontWeight.w700,
                                    color: colors
                                        .onPrimaryContainer,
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
                                    color: colors
                                        .onPrimaryContainer,
                                  ),
                                ),
                                if (_reloadFailed)
                                  Padding(
                                    padding:
                                        const EdgeInsets
                                            .only(top: 8),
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
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
