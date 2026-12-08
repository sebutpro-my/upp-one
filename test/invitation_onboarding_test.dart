import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/security/access_profile_parser.dart';
import 'package:upp_one/core/services/recovery_link_parser.dart';
import 'package:upp_one/core/services/recovery_session_guard.dart';
import 'package:upp_one/core/services/recovery_url_cleanup.dart';

const _base = 'https://sebutpro-my.github.io/upp-one/';
const _token = 'sample_invitation_token_12345678';
const _fragment = 'invitation=true&invitation_token=$_token';

void main() {
  test('Official invitation fragment is recognized and restricted', () {
    final uri = Uri.parse('$_base#$_fragment');
    final result = RecoveryLinkParser.parse(uri);
    expect(result.canVerify, isTrue);
    expect(result.isInvitation, isTrue);
    expect(result.tokenHash, _token);
    expect(RecoverySessionGuard.hasRecoveryLink(uri), isTrue);
    final guard = RecoverySessionGuard()..inspectStartupUri(uri);
    expect(guard.blocksNormalAccess, isTrue);
    expect(guard.allowsPasswordUpdate(
      currentSessionId: 'unverified', sessionIsValid: true,
    ), isFalse);
    expect(RecoveryUrlCleanup.requiresCleanup(uri), isTrue);
  });

  test('Invitation links with unsafe location or ambiguous fields fail closed', () {
    for (final link in [
      'https://wrong.example/upp-one/#$_fragment',
      'http://sebutpro-my.github.io/upp-one/#$_fragment',
      'https://sebutpro-my.github.io/other/#$_fragment',
      '$_base?$_fragment',
      '$_base?recovery=true&recovery_token=$_token#$_fragment',
      '$_base#$_fragment&invitation_token=$_token',
      '$_base#invitation=true',
      '$_base#invitation=false&invitation_token=$_token',
      '$_base#$_fragment&extra=true',
    ]) {
      final parsed = RecoveryLinkParser.parse(Uri.parse(link));
      expect(parsed.requiresRestriction, isTrue, reason: link);
      expect(parsed.canVerify, isFalse, reason: link);
    }
  });

  test('Legacy invite callback cannot grant normal access', () {
    final uri = Uri.parse('$_base#type=invite&access_token=untrusted');
    final guard = RecoverySessionGuard()..inspectStartupUri(uri);
    expect(guard.blocksNormalAccess, isTrue);
    expect(RecoveryLinkParser.parse(uri).canVerify, isFalse);
  });

  test('Recovery still uses its original query link', () {
    final result = RecoveryLinkParser.parse(Uri.parse(
      '$_base?recovery=true&recovery_token=$_token',
    ));
    expect(result.canVerify, isTrue);
    expect(result.isInvitation, isFalse);
  });

  test('Pending status is distinguished without granting access', () {
    final result = AccessProfileParser.parse(
      expectedUserId: 'staff-test',
      data: <String, dynamic>{
        'user_id': 'staff-test',
        'status': 'pending',
        'user_role_assignments': [<String, dynamic>{
          'role_code': 'technical_officer',
        }],
      },
    );
    expect(result.isDenied, isTrue);
    expect(result.isReady, isFalse);
    expect(result.profile, isNull);
    expect(result.error, AccessProfileError.inactiveAccount);
    expect(result.isPendingActivation, isTrue);
  });

  test('Inactive or suspended accounts are not shown as pending', () {
    for (final status in ['inactive', 'suspended']) {
      final result = AccessProfileParser.parse(
        expectedUserId: 'staff-test',
        data: <String, dynamic>{
          'user_id': 'staff-test',
          'status': status,
          'user_role_assignments': [],
        },
      );
      expect(result.isDenied, isTrue);
      expect(result.isPendingActivation, isFalse);
    }
  });
}
