import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/pages/access_status_page.dart';

const loadingKey = Key(
  'access_status_loading',
);

const retryKey = Key(
  'access_status_retry',
);

const logoutKey = Key(
  'access_status_logout',
);

const deniedResult =
    AccessProfileResult.denied(
  error: AccessProfileError.inactiveAccount,
);

const failedResult =
    AccessProfileResult.failed(
  error: AccessProfileError.requestFailed,
);

AccessProfileResult readyProfile() {
  return AccessProfileResult.ready(
    UserAccessProfile(
      userId: 'access-status-test-user',
      roles: const {
        UserRole.technicalOfficer,
      },
      status: UserAccessStatus.active,
    ),
  );
}

Widget buildPage({
  required AccessProfileResult result,
  bool runtimeAvailable = true,
  bool isProcessing = false,
  VoidCallback? onRetry,
  VoidCallback? onLogout,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MaterialApp(
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    themeMode: themeMode,
    home: AccessStatusPage(
      result: result,
      runtimeAvailable: runtimeAvailable,
      isProcessing: isProcessing,
      onRetry: onRetry,
      onLogout: onLogout,
    ),
  );
}

Future<void> tapAction(
  WidgetTester tester,
  Key key,
) async {
  final finder = find.byKey(key);

  await tester.ensureVisible(finder);

  await tester.pump();

  await tester.tap(finder);

  await tester.pump();
}

void main() {
  group('Access Status Page', () {
    testWidgets(
      'Idle profile shows loading state',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result:
                const AccessProfileResult.idle(),
          ),
        );

        expect(
          find.text('Menyemak Akses'),
          findsOneWidget,
        );

        expect(
          find.byKey(loadingKey),
          findsOneWidget,
        );

        expect(
          find.byKey(retryKey),
          findsNothing,
        );

        expect(
          find.byKey(logoutKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Loading state allows logout action',
      (tester) async {
        int logoutCalls = 0;

        await tester.pumpWidget(
          buildPage(
            result:
                const AccessProfileResult.loading(),
            onLogout: () {
              logoutCalls++;
            },
          ),
        );

        expect(
          find.byKey(loadingKey),
          findsOneWidget,
        );

        await tapAction(
          tester,
          logoutKey,
        );

        expect(logoutCalls, 1);
      },
    );

    testWidgets(
      'Inactive account displays denied message',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: deniedResult,
          ),
        );

        expect(
          find.text('Akses Tidak Dibenarkan'),
          findsOneWidget,
        );

        expect(
          find.text(deniedResult.message),
          findsOneWidget,
        );

        expect(
          find.byKey(loadingKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Failed request displays unavailable state',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: failedResult,
          ),
        );

        expect(
          find.text(
            'Akses Tidak Dapat Disahkan',
          ),
          findsOneWidget,
        );

        expect(
          find.text(failedResult.message),
          findsOneWidget,
        );

        expect(
          find.byKey(retryKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Ready profile can show permission denial',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: readyProfile(),
          ),
        );

        expect(
          find.text('Akses Tidak Dibenarkan'),
          findsOneWidget,
        );

        expect(
          find.text(
            'Anda tidak mempunyai '
            'kebenaran untuk mengakses '
            'bahagian ini.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Unavailable runtime overrides loading',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result:
                const AccessProfileResult.loading(),
            runtimeAvailable: false,
          ),
        );

        expect(
          find.text(
            'Akses Tidak Dapat Disahkan',
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(loadingKey),
          findsNothing,
        );

        expect(
          find.byKey(retryKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Retry invokes supplied callback',
      (tester) async {
        int retryCalls = 0;

        await tester.pumpWidget(
          buildPage(
            result: failedResult,
            onRetry: () {
              retryCalls++;
            },
          ),
        );

        await tapAction(
          tester,
          retryKey,
        );

        expect(retryCalls, 1);
      },
    );

    testWidgets(
      'Denied state allows logout',
      (tester) async {
        int logoutCalls = 0;

        await tester.pumpWidget(
          buildPage(
            result: deniedResult,
            onLogout: () {
              logoutCalls++;
            },
          ),
        );

        await tapAction(
          tester,
          logoutKey,
        );

        expect(logoutCalls, 1);
      },
    );

    testWidgets(
      'Processing disables retry and logout',
      (tester) async {
        int retryCalls = 0;
        int logoutCalls = 0;

        await tester.pumpWidget(
          buildPage(
            result: failedResult,
            isProcessing: true,
            onRetry: () {
              retryCalls++;
            },
            onLogout: () {
              logoutCalls++;
            },
          ),
        );

        await tapAction(
          tester,
          retryKey,
        );

        await tapAction(
          tester,
          logoutKey,
        );

        expect(retryCalls, 0);
        expect(logoutCalls, 0);
      },
    );

    testWidgets(
      'Missing callbacks remain safe',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: deniedResult,
          ),
        );

        await tapAction(
          tester,
          retryKey,
        );

        await tapAction(
          tester,
          logoutKey,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Light mode renders without exceptions',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: deniedResult,
          ),
        );

        expect(
          find.byType(AccessStatusPage),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Dark mode renders without exceptions',
      (tester) async {
        await tester.pumpWidget(
          buildPage(
            result: failedResult,
            themeMode: ThemeMode.dark,
          ),
        );

        expect(
          find.byType(AccessStatusPage),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });
}
