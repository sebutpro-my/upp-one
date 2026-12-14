
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/models/app_build_identity.dart';

void main() {
  const commitSha =
      '0123456789abcdef0123456789abcdef01234567';

  const otherCommitSha =
      'abcdef0123456789abcdef0123456789abcdef01';

  const timestamp = '2026-12-14T12:10:05Z';
  const buildId = '$commitSha-123456789-1';

  AppBuildIdentity createIdentity({
    String sha = commitSha,
    String time = timestamp,
    String id = buildId,
  }) {
    return AppBuildIdentity(
      commitSha: sha,
      buildTimestamp: time,
      buildId: id,
    );
  }

  group('AppBuildIdentity', () {
    test('01 - valid build identity', () {
      final identity = createIdentity();

      expect(identity.isConfigured, isTrue);
      expect(identity.hasValidCommitSha, isTrue);
      expect(identity.hasValidBuildId, isTrue);
      expect(identity.isValid, isTrue);
      expect(identity.shortCommitSha, '0123456');
      expect(identity.displayBuildId, buildId);
      expect(
        identity.buildDateTime,
        DateTime.utc(2026, 12, 14, 12, 10, 5),
      );
    });

    test('02 - empty development identity', () {
      final identity = createIdentity(
        sha: '',
        time: '',
        id: '',
      );

      expect(identity.isConfigured, isFalse);
      expect(identity.isValid, isFalse);
      expect(identity.buildDateTime, isNull);
    });

    test('03 - partially configured identity', () {
      final identity = createIdentity(id: '');

      expect(identity.isConfigured, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('04 - short commit SHA rejected', () {
      final identity = createIdentity(
        sha: '1234567',
      );

      expect(identity.hasValidCommitSha, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('05 - uppercase commit SHA rejected', () {
      final identity = createIdentity(
        sha: commitSha.toUpperCase(),
      );

      expect(identity.hasValidCommitSha, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('06 - non hexadecimal SHA rejected', () {
      final identity = createIdentity(
        sha: 'g${commitSha.substring(1)}',
      );

      expect(identity.hasValidCommitSha, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('07 - invalid timestamp format rejected', () {
      final identity = createIdentity(
        time: '14-12-2026 12:10:05',
      );

      expect(identity.buildDateTime, isNull);
      expect(identity.isValid, isFalse);
    });

    test('08 - non UTC timestamp rejected', () {
      final identity = createIdentity(
        time: '2026-12-14T20:10:05+08:00',
      );

      expect(identity.buildDateTime, isNull);
      expect(identity.isValid, isFalse);
    });

    test('09 - invalid calendar date rejected', () {
      final identity = createIdentity(
        time: '2026-04-31T12:10:05Z',
      );

      expect(identity.buildDateTime, isNull);
      expect(identity.isValid, isFalse);
    });

    test('10 - invalid leap year date rejected', () {
      final identity = createIdentity(
        time: '2026-02-29T12:10:05Z',
      );

      expect(identity.buildDateTime, isNull);
      expect(identity.isValid, isFalse);
    });

    test('11 - valid leap year date accepted', () {
      final identity = createIdentity(
        time: '2024-02-29T12:10:05Z',
      );

      expect(
        identity.buildDateTime,
        DateTime.utc(2024, 2, 29, 12, 10, 5),
      );

      expect(identity.isValid, isTrue);
    });

    test('12 - mismatched build ID SHA rejected', () {
      final identity = createIdentity(
        id: '$otherCommitSha-123456789-1',
      );

      expect(identity.hasValidBuildId, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('13 - zero run ID rejected', () {
      final identity = createIdentity(
        id: '$commitSha-0-1',
      );

      expect(identity.hasValidBuildId, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('14 - zero run attempt rejected', () {
      final identity = createIdentity(
        id: '$commitSha-123456789-0',
      );

      expect(identity.hasValidBuildId, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('15 - missing run attempt rejected', () {
      final identity = createIdentity(
        id: '$commitSha-123456789',
      );

      expect(identity.hasValidBuildId, isFalse);
      expect(identity.isValid, isFalse);
    });

    test('16 - invalid short SHA fallback', () {
      final identity = createIdentity(sha: '');

      expect(identity.shortCommitSha, 'unknown');
    });

    test('17 - development build display fallback', () {
      final identity = createIdentity(
        sha: '',
        time: '',
        id: '',
      );

      expect(
        identity.displayBuildId,
        'Local / Development Build',
      );
    });

    test('18 - current compile time configuration', () {
      const identity = AppBuildIdentity.current;

      expect(
        identity.commitSha,
        const String.fromEnvironment(
          'APP_COMMIT_SHA',
          defaultValue: '',
        ),
      );

      expect(
        identity.buildTimestamp,
        const String.fromEnvironment(
          'APP_BUILD_TIMESTAMP',
          defaultValue: '',
        ),
      );

      expect(
        identity.buildId,
        const String.fromEnvironment(
          'APP_BUILD_ID',
          defaultValue: '',
        ),
      );
    });
  });
}
