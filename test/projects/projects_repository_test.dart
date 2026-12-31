// Fasa 5 Projek. Offline tests; no Supabase connection.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/config/projects_release_config.dart';
import 'package:upp_one/core/models/app_navigation_item.dart';
import 'package:upp_one/core/services/guarded_rpc_client.dart';
import 'package:upp_one/modules/projects/models/project_models.dart';

import 'project_fixtures.dart';

Matcher _fails(RpcFailure failure) => throwsA(
    isA<RpcException>().having((item) => item.failure, 'failure', failure));

void main() {
  test('Menu Projek mengikut suis pelepasan dan kebenaran', () {
    const released = bool.fromEnvironment('UPP_ONE_PROJECTS_RELEASE');
    expect(projectsReleaseEnabled, released);
    final item = AppNavigationItem.visibleItems(
        (code) => code == 'projects.view').single;
    expect(item.available, released);
  });

  test('Amaun kekal tepat sebagai teks', () {
    expect(ProjectMoney.normalize('RM 1,250,000.50'), '1250000.50');
    expect(ProjectMoney.normalize('250000'), '250000');
    for (final bad in ['', 'abc', '-1', '1.234', '1e5']) {
      expect(ProjectMoney.normalize(bad), isNull, reason: bad);
    }
    expect(ProjectMoney.display('114765000'), 'RM 114,765,000.00');
    expect(ProjectMoney.display('0.5'), 'RM 0.50');
    expect(ProjectMoney.sen('0.10') + ProjectMoney.sen('0.20'),
        ProjectMoney.sen('0.30'));
  });

  test('Butiran projek dibaca dan data tidak sah ditolak', () {
    final detail = ProjectDetail.fromJson(projectDetailJson());
    expect(detail.record.phase, ProjectPhase.inProgress);
    expect(detail.fundings.first.source, FundingSource.p73);
    expect(detail.procurementMethod, ProcurementMethod.quotation);
    expect(detail.phaseOptions, contains(ProjectPhase.onHold));
    for (final bad in [
      {'phase': 'x'}, {'progress': 101}, {'ceiling_cost': null},
      {'ceiling_cost': '1,000'}, {'version': 0},
    ]) {
      expect(() => ProjectRecord.fromJson({...projectJson(), ...bad}),
          throwsFormatException, reason: '$bad');
    }
  });

  test('Tarikh siap semasa menerangkan lewat dan EOT', () {
    String? label(Map<String, Object?> changes) => ProjectDetail.fromJson(
        {...projectDetailJson(), ...changes}).deadlineLabel('2026-12-31');
    expect(label({'end_date': '2026-12-29'}), '29/12/2026 · lewat 2 hari');
    expect(label({'end_date': '2026-12-31'}), '31/12/2026 · hari ini');
    expect(label({'end_date': '2027-01-14', 'extended_end_date': '2027-01-14'}),
        '14/01/2027 selepas EOT · 14 hari lagi');
    expect(label({'end_date': '2026-12-29', 'phase': 'on_hold'}), '29/12/2026');
    expect(label({'end_date': null}), isNull);
  });

  test('Borang menghantar setiap medan dan mengesan sumber berulang', () {
    final draft = ProjectDraft(requestId, 2026)
      ..title = ' Projek '
      ..implementer = ProjectDraft.otherImplementerCode
      ..otherImplementer = 'BPENJ'
      ..district = 'Muar'
      ..ceilingCost = '1,000';
    draft.fundings.first
      ..source = FundingSource.pmb
      ..amount = '600.50';
    final payload = draft.toPayload();
    expect(payload.keys, unorderedEquals([
      'title', 'quotation_no', 'budget_code', 'kind', 'category', 'owner_agency',
      'implementer', 'district', 'parliament', 'location', 'scope',
      'ceiling_cost', 'fundings',
    ]));
    expect(payload['title'], 'Projek');
    expect(payload['implementer'], 'BPENJ');
    expect(payload['fundings'], [
      {'year': 2026, 'source': 'PMB', 'amount': '600.50'},
    ]);
    expect(draft.fundingTotal, BigInt.from(60050));
    expect(draft.hasDuplicateFunding, isFalse);
    draft.fundings.add(FundingDraft(year: 2026, source: FundingSource.pmb));
    expect(draft.hasDuplicateFunding, isTrue);
    expect(draft.fundingTotal, isNull);
  });

  test('Menyunting tidak menghilangkan pelaksana atau peruntukan', () {
    final json = projectDetailJson()..['implementer'] = 'BPENJ';
    final draft = ProjectDraft.fromDetail(
        requestId, ProjectDetail.fromJson(json));
    expect(draft.toPayload()['implementer'], 'BPENJ');
    expect(draft.toPayload()['fundings'], json['fundings']);
    expect(draft.toPayload()['ceiling_cost'], '1250000.50');
  });

  test('Ralat pelayan dipetakan dan sesi lama tidak menerima data', () async {
    final denied = fakeRepository((name, params) async =>
        throw const PostgrestException(message: 'x', code: '42501'));
    await expectLater(denied.summary(), _fails(RpcFailure.accessDenied));
    final offline = fakeRepository(
        (name, params) async => throw TimeoutException('x'));
    final project = ProjectRecord.fromJson(projectJson());
    await expectLater(offline.addNote(project, 'x'),
        _fails(RpcFailure.outcomeUnknown));
    await expectLater(offline.get(projectId),
        _fails(RpcFailure.requestFailed));
    var current = true;
    final client = GuardedRpcClient.withDependencies(
      identity: identity,
      currentIdentity: () => current ? identity : null,
      isAvailable: () => true,
      run: (name, params) async {
        current = false;
        return summaryJson;
      },
    );
    await expectLater(client.call('x', const {}, ProjectSummary.fromJson),
        _fails(RpcFailure.sessionChanged));
  });
}
