import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pulih/risk_map.dart';
import 'package:pulih/report_store.dart';
import 'package:pulih/sync_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'R2 antrean Flutter terkirim ke API; retry tidak menggandakan foto',
    (tester) async {
      final root = await (await getTemporaryDirectory()).createTemp(
        'pulih_r2_test',
      );
      final store = ReportStore(
        databasePath: p.join(root.path, 'test.db'),
        photoDirectory: root,
      );
      final service = SyncService(store, onChanged: () {});
      try {
        final image = File(p.join(root.path, 'test.png'));
        await image.writeAsBytes(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
          ),
        );
        await store.save(
          category: 'Kolong',
          danger: 3,
          description: 'Uji integrasi R2',
          latitude: -2.1,
          longitude: 106.1,
          accuracy: 20,
          anonymous: true,
          photoPaths: [image.path],
        );
        expect((await store.all()).single.syncStatus, 'pending');
        await service.start();
        expect(service.error, isNull);
        expect((await store.all()).single.syncStatus, 'synced');
        final id = (await store.all()).single.id;
        expect(await store.pendingPhotos(id), isEmpty);
        await service.sync();
        expect(service.error, isNull);
        expect(await store.pullCursor(), isNotNull);
        await store.close();
        expect((await store.all()).single.syncStatus, 'synced');
      } finally {
        service.dispose();
        await store.close();
        await root.delete(recursive: true);
      }
    },
    skip: SyncService.apiUrl.isEmpty,
  );

  testWidgets('R1 SQLite tahan buka ulang; foto permanen; gagal simpan atomik', (
    tester,
  ) async {
    final root = await (await getTemporaryDirectory()).createTemp(
      'pulih_r1_test',
    );
    final store = ReportStore(
      databasePath: p.join(root.path, 'test.db'),
      photoDirectory: root,
    );
    final source = File(p.join(root.path, 'camera.jpg'));
    await source.writeAsBytes([255, 216, 255, 217], flush: true);

    Future<void> save(List<String> photos) => store.save(
      category: 'Kolong',
      danger: 3,
      description: 'Kolong uji',
      latitude: -2.1,
      longitude: 106.1,
      accuracy: 80,
      anonymous: true,
      photoPaths: photos,
    );

    try {
      await save([source.path]);
      await store.close();
      await source.delete();
      final reports = await store.all();
      expect(reports, hasLength(1));
      expect(reports.single.syncStatus, 'pending');
      expect(reports.single.status, 'menunggu');
      expect(reports.single.anonymous, isTrue);
      expect(reports.single.accuracy, 80);
      expect(
        reports.single.id,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      final durablePhoto = File(reports.single.photos.single);
      expect(await durablePhoto.readAsBytes(), [255, 216, 255, 217]);

      await expectLater(
        save([durablePhoto.path, source.path]),
        throwsA(isA<FileSystemException>()),
      );
      expect(await store.all(), hasLength(1));
      expect(await durablePhoto.exists(), isTrue);

      await store.queueDecision(
        reports.single.id,
        'terverifikasi',
        'Uji offline',
      );
      await store.close();
      final decision = (await store.decisions()).single;
      expect(decision['note'], 'Uji offline');
      expect((await store.all()).single.status, 'menunggu');
      await store.conflictDecision(decision['id'] as String);
      expect((await store.decisions()).single['error'], isNotNull);
      await store.removeDecision(decision['id'] as String);
      expect(await store.decisions(), isEmpty);
      await store.queueRecovery(
        reports.single.id,
        {
          'type': 'penanaman',
          'quantity': 200,
          'note': 'Bibit lokal',
          'date': '2026-01-01',
        },
        before: durablePhoto.path,
        after: durablePhoto.path,
      );
      await store.close();
      final recovery = (await store.recoveryQueue()).single;
      final payload =
          jsonDecode(recovery['payload'] as String) as Map<String, dynamic>;
      expect(payload['quantity'], 200);
      expect(await File(payload['before_local'] as String).exists(), isTrue);
      expect(await File(payload['after_local'] as String).exists(), isTrue);
      await store.removeRecovery(recovery['id'] as String);
      expect(await store.recoveryQueue(), isEmpty);

      final publicReport = <String, dynamic>{
        'id': 'public-report',
        'category': 'Longsor',
        'danger': 2,
        'description': 'Uji pin publik',
        'latitude': -2.2,
        'longitude': 106.2,
        'status': 'terverifikasi',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'deleted_at': null,
        'local_photo_paths': [durablePhoto.path],
        'recovered': true,
        'activities': [
          {
            'id': 'test-plant',
            'type': 'penanaman',
            'quantity': 200,
            'date': '2026-01-01',
            'note': '',
          },
          {
            'id': 'test-fence',
            'type': 'pagar pengaman',
            'quantity': 50,
            'date': '2026-01-02',
            'note': '',
          },
        ],
      };
      await store.applyPull([
        publicReport,
        {...publicReport, 'id': 'other-pending', 'status': 'menunggu'},
      ], '2026-01-01T00:00:00Z');
      await store.close();
      final pins = await store.mapReports();
      final impact = await store.impact();
      expect(impact.verified, 1);
      expect(impact.recovered, 1);
      expect(impact.seedlings, 200);
      expect(impact.updatedAt, '2026-01-01T00:00:00Z');
      expect(
        pins.map((r) => r.id),
        containsAll([reports.single.id, 'public-report']),
      );
      expect(pins.any((r) => r.id == 'other-pending'), isFalse);
      expect(pins.singleWhere((r) => r.id == 'public-report').photos, [
        durablePhoto.path,
      ]);
      await store.applyPull([
        {'id': 'public-report', 'deleted_at': '2026-01-02'},
      ], '2026-01-02T00:00:00Z');
      expect((await store.mapReports()).map((r) => r.id), [reports.single.id]);
      expect((await store.impact()).verified, 0);
      expect((await store.impact()).seedlings, 0);
      await store.applyPull([
        {
          'id': reports.single.id,
          'deleted_at': '2026-01-03',
          'visibility_only': true,
        },
      ], '2026-01-03T00:00:00Z');
      expect(await store.mapReports(), hasLength(1));
      await store.applyPull([
        {
          'id': reports.single.id,
          'deleted_at': '2026-01-04',
          'visibility_only': false,
        },
      ], '2026-01-04T00:00:00Z');
      expect(await store.mapReports(), isEmpty);
      expect(await store.syncReports(), isEmpty);
      expect(await durablePhoto.exists(), isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RiskMap(reports: pins, loadTiles: false)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-public-report')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pin-public-report')));
      await tester.pumpAndSettle();
      expect(find.text('Tingkat bahaya 2 · terverifikasi'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      await store.close();
      await root.delete(recursive: true);
    }
  });

  testWidgets('Edit laporan menunggu memperbarui isian dan mengantre ulang', (
    tester,
  ) async {
    final root = await (await getTemporaryDirectory()).createTemp(
      'pulih_edit_test',
    );
    final store = ReportStore(
      databasePath: p.join(root.path, 'test.db'),
      photoDirectory: root,
    );
    final source = File(p.join(root.path, 'camera.jpg'));
    await source.writeAsBytes([255, 216, 255, 217], flush: true);
    try {
      await store.save(
        category: 'Kolong',
        danger: 1,
        description: 'Awal',
        latitude: -2.1,
        longitude: 106.1,
        accuracy: 10,
        anonymous: true,
        photoPaths: [source.path],
      );
      final id = (await store.all()).single.id;
      final sentAt = (await store.syncReports()).single['updated_at'] as String;
      expect(
        await store.updateReport(
          id: id,
          category: 'Longsor',
          danger: 3,
          description: ' Diperbarui ',
          anonymous: false,
          contact: '0812',
        ),
        isTrue,
      );
      final edited = (await store.all()).single;
      expect(edited.category, 'Longsor');
      expect(edited.danger, 3);
      expect(edited.description, 'Diperbarui');
      expect(edited.anonymous, isFalse);
      expect(edited.contact, '0812');
      expect(edited.syncStatus, 'pending');
      expect(await store.syncReports(), hasLength(1));

      // Server answer for the version sent before the edit: edit stays queued.
      await store.reportSynced(id, 'menunggu', updatedAt: sentAt);
      expect((await store.all()).single.syncStatus, 'pending');
      final current =
          (await store.syncReports()).single['updated_at'] as String;
      await store.reportSynced(id, 'menunggu', updatedAt: current);
      expect((await store.all()).single.syncStatus, 'synced');
    } finally {
      await store.close();
      await root.delete(recursive: true);
    }
  });
}
