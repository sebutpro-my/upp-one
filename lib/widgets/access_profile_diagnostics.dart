import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/services/supabase_access_profile_runtime.dart';

class AccessProfileDiagnostics extends StatelessWidget {
  final SupabaseAccessProfileRuntime runtime;

  final Widget child;

  const AccessProfileDiagnostics({
    super.key,
    required this.runtime,
    required this.child,
  });

  void _showDiagnostics(BuildContext context) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) {
          return _AccessProfileDialog(
            runtime: runtime,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Theme.of(context)
              .colorScheme
              .surface,
          child: SafeArea(
            bottom: false,
            child: Center(
              child: TextButton.icon(
                key: const Key(
                  'access_profile_diagnostics',
                ),
                onPressed: () =>
                    _showDiagnostics(context),
                icon: const Icon(
                  Icons.verified_user_outlined,
                ),
                label: const Text(
                  'Diagnostik Akses',
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: child,
        ),
      ],
    );
  }
}

class _AccessProfileDialog
    extends StatelessWidget {
  final SupabaseAccessProfileRuntime runtime;

  const _AccessProfileDialog({
    required this.runtime,
  });

  @override
  Widget build(BuildContext context) {
    final controller = runtime.controller;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final result = controller.result;

        final eligible =
            runtime.allowsProtectedContent;

        final profile =
            eligible ? controller.profile : null;

        final policy = controller.policy;

        final roles = profile?.roles.toList();

        roles?.sort(
          (a, b) => a.code.compareTo(b.code),
        );

        return AlertDialog(
          title: const Text(
            'Diagnostik Akses',
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'H-C3B-3 — Integrasi Supabase',
                  ),
                  const Divider(),

                  _detail(
                    'Runtime',
                    runtime.isHealthy
                        ? 'HEALTHY'
                        : 'UNAVAILABLE',
                  ),

                  _detail(
                    'Lifecycle',
                    runtime.isForeground
                        ? 'FOREGROUND'
                        : 'BACKGROUND',
                  ),

                  _detail(
                    'Controller',
                    result.status.name
                        .toUpperCase(),
                  ),

                  _detail(
                    'Kod keputusan',
                    result.error.name,
                  ),

                  _detail(
                    'Profil disahkan',
                    eligible ? 'YA' : 'TIDAK',
                  ),

                  _detail(
                    'Status akaun',
                    profile?.status.code
                            .toUpperCase() ??
                        '-',
                  ),

                  _detail(
                    'Jumlah peranan',
                    '${roles?.length ?? 0}',
                  ),

                  const SizedBox(height: 12),

                  Text(result.message),

                  const Divider(),

                  const Text(
                    'PERANAN PENGGUNA',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  if (roles == null ||
                      roles.isEmpty)
                    const Text(
                      'Tiada profil akses '
                      'yang disahkan.',
                    )
                  else
                    for (final role in roles)
                      Padding(
                        padding:
                            const EdgeInsets.only(
                          bottom: 8,
                        ),
                        child: Text(
                          '${role.label}\n'
                          '${role.code}',
                        ),
                      ),

                  const Divider(),

                  const Text(
                    'SEMAKAN ACCESS POLICY',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  _permission(
                    'Lihat Dashboard',
                    eligible &&
                        policy.allows(
                          module:
                              AccessModule.dashboard,
                          action:
                              AccessAction.view,
                        ),
                  ),

                  _permission(
                    'Urus akaun',
                    eligible &&
                        policy.allows(
                          module:
                              AccessModule.accounts,
                          action:
                              AccessAction.manage,
                        ),
                  ),

                  _permission(
                    'Kemas kini projek',
                    eligible &&
                        policy.allows(
                          module:
                              AccessModule.projects,
                          action:
                              AccessAction.update,
                        ),
                  ),

                  _permission(
                    'Kemas kini kewangan',
                    eligible &&
                        policy.allows(
                          module:
                              AccessModule.finance,
                          action:
                              AccessAction.update,
                        ),
                  ),

                  const Divider(),

                  const Text(
                    'Paparan diagnostik sahaja. '
                    'Bukan penguatkuasaan '
                    'kebenaran pada pelayan.',
                  ),

                  if (result.isLoading)
                    const Padding(
                      padding:
                          EdgeInsets.only(
                        top: 12,
                      ),
                      child:
                          LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key(
                'access_profile_refresh',
              ),
              onPressed:
                  result.isLoading ||
                          !runtime.isHealthy ||
                          !runtime.isForeground
                      ? null
                      : () {
                          unawaited(
                            runtime.refresh(),
                          );
                        },
              child: const Text(
                'Semak Semula',
              ),
            ),
            TextButton(
              key: const Key(
                'access_profile_close',
              ),
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  Widget _detail(
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 8,
      ),
      child: Text('$label: $value'),
    );
  }

  Widget _permission(
    String label,
    bool allowed,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 8,
      ),
      child: Row(
        children: [
          Icon(
            allowed
                ? Icons.check_circle_outline
                : Icons.lock_outline,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label: '
              '${allowed ? "DIBENARKAN" : "DISEKAT"}',
            ),
          ),
        ],
      ),
    );
  }
}
