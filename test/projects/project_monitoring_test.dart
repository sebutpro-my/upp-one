// Fasa 5. Checklist, visits and photos with offline doubles.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/guarded_rpc_client.dart';
import 'package:upp_one/modules/projects/controllers/project_photo_uploads.dart';
import 'package:upp_one/modules/projects/models/project_models.dart';
import 'package:upp_one/modules/projects/models/project_monitoring_models.dart';
import 'package:upp_one/modules/projects/pages/project_monitoring_section.dart';

import 'project_fixtures.dart';

void main() {
  Future<void> show(WidgetTester tester, RpcRunner run,
      FakePhotoService photos, {ProjectPhotoUploads? uploads}) async {
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: ProjectMonitoringSection(
        projectId: projectId,
        refreshToken: 1,
        repository: fakeRepository(run),
        photos: photos,
        uploads: uploads ?? ProjectPhotoUploads(),
        allowsAccess: () => true,
      )),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  test('Nombor sebut harga menjadi nombor utama', () {
    expect(ProjectRecord.fromJson(projectJson()).displayNo, 'UPP/2026/001');
    expect(ProjectRecord.fromJson(
        {...projectJson(), 'quotation_no': 'JAINJ/SH/01'}).displayNo,
        'JAINJ/SH/01');
  });

  test('Kiraan senarai semak dan laluan gambar disahkan', () {
    final data = ProjectMonitoring.fromJson(monitoringJson(award: true));
    expect(data.completeDocuments, 1);
    expect(data.completeStages, 1);
    expect(() => ProjectPhoto.fromJson({'id': photoId, 'path': '../x.jpg'}),
        throwsFormatException);
  });

  test('Nombor berulang ialah penolakan pasti, bukan simpanan tidak pasti',
      () async {
    final repository = fakeRepository((name, params) async =>
        throw const PostgrestException(message: 'x', code: '23505'));
    await expectLater(repository.create(ProjectDraft(requestId, 2026)),
        throwsA(isA<RpcException>().having((item) => item.failure, 'failure',
            RpcFailure.duplicate)));
  });

  testWidgets('Pengguna lihat sahaja tiada kawalan suntingan', (tester) async {
    final log = <String>[];
    await show(tester, (name, params) async => monitoringJson(photo: true),
        FakePhotoService(log));
    expect(find.text('0 daripada 3 lengkap'), findsOneWidget);
    expect(find.text('1 daripada 5 peringkat direkodkan'), findsOneWidget);
    expect(find.byKey(const Key('project_visit_add')), findsNothing);
    expect(find.byTooltip('Buang gambar'), findsNothing);
    expect(tester.widget<CheckboxListTile>(find.byKey(
        const ValueKey('project_document_award'))).onChanged, isNull);
    expect(log, ['download:$photoPath']);
  });

  testWidgets('PIC menanda dokumen', (tester) async {
    var award = false;
    final sent = <Object?>[];
    await show(tester, (name, params) async {
      if (name == 'get_project_monitoring') {
        return monitoringJson(canEdit: true, award: award);
      }
      sent.add([name, params]);
      award = true;
      return {'status': 'updated', 'id': projectId, 'version': 1};
    }, const FakePhotoService([]));
    await tester.tap(find.text('SST dan Surat Tawaran'));
    await tester.pumpAndSettle();
    expect(sent, [
      ['set_project_document', {
        'p_id': projectId, 'p_code': 'award', 'p_expected_version': 0,
        'p_complete': true, 'p_note': null,
      }],
    ]);
    expect(find.text('1 daripada 3 lengkap'), findsOneWidget);
  });

  testWidgets('Lawatan memerlukan jenis sebelum disimpan', (tester) async {
    final sent = <String>[];
    await show(tester, (name, params) async {
      if (name == 'get_project_monitoring') return monitoringJson(canEdit: true);
      sent.add(name);
      return {'status': 'created', 'id': visitId, 'version': 1};
    }, const FakePhotoService([]));
    await tester.tap(find.byKey(const Key('project_visit_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project_visit_save')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Jenis wajib dipilih.'), findsOneWidget);
    await tester.tap(find.text('Pilih jenis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Penyerahan projek').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project_visit_save')));
    await tester.pumpAndSettle();
    expect(sent, ['add_project_visit']);
    expect(find.byKey(const Key('project_visit_save')), findsNothing);
  });

  testWidgets('Gambar: tempah, muat naik, kemudian sahkan', (tester) async {
    final log = <String>[];
    await show(tester, (name, params) async {
      if (name == 'get_project_monitoring') return monitoringJson(canEdit: true);
      log.add(name);
      return name == 'reserve_project_photo'
          ? {'id': photoId, 'path': photoPath}
          : {'status': 'updated', 'id': photoId, 'version': 1};
    }, FakePhotoService(log));
    await tester.tap(find.byKey(const ValueKey('project_visit_photo_$visitId')));
    await tester.pumpAndSettle();
    expect(log, ['pick:12', 'reserve_project_photo', 'upload:$photoPath',
      'confirm_project_photo']);
    expect(find.text('1 gambar dimuat naik.'), findsOneWidget);
  });

  testWidgets('Muat naik gagal tidak disahkan sebagai berjaya', (tester) async {
    final log = <String>[];
    await show(tester, (name, params) async {
      if (name == 'get_project_monitoring') return monitoringJson(canEdit: true);
      log.add(name);
      return {'id': photoId, 'path': photoPath};
    }, FakePhotoService(log, failUpload: true));
    await tester.tap(find.byKey(const ValueKey('project_visit_photo_$visitId')));
    await tester.pumpAndSettle();
    expect(log, ['pick:12', 'reserve_project_photo']);
    expect(find.textContaining('tidak dapat dimuat naik'), findsOneWidget);
  });

  testWidgets('Gambar kekal dimuat naik walaupun skrin dibuang oleh kamera',
      (tester) async {
    final log = <String>[];
    final gate = Completer<void>();
    final uploads = ProjectPhotoUploads();
    var saved = false;
    Future<Object?> run(String name, Map<String, Object?> params) async {
      if (name == 'get_project_monitoring') {
        return monitoringJson(canEdit: true, photo: saved);
      }
      log.add(name);
      if (name == 'confirm_project_photo') saved = true;
      return name == 'reserve_project_photo'
          ? {'id': photoId, 'path': photoPath}
          : {'status': 'updated', 'id': photoId, 'version': 1};
    }

    await show(tester, run, FakePhotoService(log, pickGate: gate.future),
        uploads: uploads);
    await tester.tap(find.byKey(const ValueKey('project_visit_photo_$visitId')));
    await tester.pump();
    // The access recheck removes the whole screen while the camera is open.
    await tester.pumpWidget(const SizedBox.shrink());
    gate.complete();
    await tester.pumpAndSettle();
    expect(log, ['pick:12', 'reserve_project_photo', 'upload:$photoPath',
      'confirm_project_photo']);

    await show(tester, run, FakePhotoService(log), uploads: uploads);
    expect(find.text('1 gambar dimuat naik.'), findsOneWidget);
    expect(find.text('Tambah gambar (1/12)'), findsOneWidget);
  });

  test('Keluar daripada modul menghentikan gambar yang belum dihantar',
      () async {
    final log = <String>[];
    final gate = Completer<void>();
    final navigation = ProjectModuleNavigation();
    final upload = navigation.photoUploads.start(
      projectId: projectId, visitId: visitId, limit: 12,
      repository: fakeRepository((name, params) async {
        log.add(name);
        return null;
      }),
      photos: FakePhotoService(log, pickGate: gate.future),
    );
    navigation.clear();
    gate.complete();
    await upload;
    expect(log, ['pick:12']);
    expect(navigation.photoUploads.isBusy, isFalse);
  });
}
