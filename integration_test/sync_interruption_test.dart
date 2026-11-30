import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pulih/report_store.dart';
import 'package:pulih/sync_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Upload putus setelah diterima server; retry setelah buka ulang tetap idempoten',
    (tester) async {
      expect(SyncService.apiUrl, 'http://127.0.0.1:18080/api');
      final root = await (await getTemporaryDirectory()).createTemp(
        'pulih_disconnect_',
      );
      final store = ReportStore(
        databasePath: p.join(root.path, 'test.db'),
        photoDirectory: root,
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18080);
      final reportIds = <String>{}, photoIds = <String>{};
      var uploads = 0;
      final subscription = server.listen((request) async {
        if (request.uri.path == '/api/sync/push') {
          final data =
              jsonDecode(await utf8.decoder.bind(request).join())
                  as Map<String, dynamic>;
          reportIds.add(data['id'] as String);
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({'status': 'menunggu', 'deleted_at': null}),
          );
        } else if (request.uri.path.endsWith('/photos')) {
          final body = await latin1.decoder.bind(request).join();
          final id = RegExp(
            r'name="id"\r\n\r\n([^\r]+)',
          ).firstMatch(body)!.group(1)!;
          photoIds.add(id);
          uploads++;
          if (uploads == 1) {
            final socket = await request.response.detachSocket(
              writeHeaders: false,
            );
            socket.destroy();
            return;
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'path': 'reports/test.jpg'}));
        } else {
          await request.drain<void>();
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({'reports': [], 'cursor': '2026-01-01T00:00:00Z'}),
          );
        }
        await request.response.close();
      });
      var service = SyncService(store, onChanged: () {});
      try {
        final photo = File(p.join(root.path, 'camera.jpg'));
        await photo.writeAsBytes([255, 216, 255, 217], flush: true);
        await store.save(
          category: 'Kolong',
          danger: 3,
          description: 'Uji koneksi putus',
          latitude: -2,
          longitude: 106,
          accuracy: 80,
          anonymous: true,
          photoPaths: [photo.path],
        );
        await service.start();
        expect(service.error, isNotNull);
        final report = (await store.all()).single;
        expect(report.syncStatus, 'pending');
        expect(await store.pendingPhotos(report.id), hasLength(1));
        service.dispose();
        await store.close();
        service = SyncService(store, onChanged: () {});
        await service.start();
        expect(service.error, isNull);
        expect((await store.all()).single.syncStatus, 'synced');
        expect(await store.pendingPhotos(report.id), isEmpty);
        expect(reportIds, hasLength(1));
        expect(photoIds, hasLength(1));
        expect(uploads, 2);
        expect(await File(report.photos.single).exists(), isTrue);
      } finally {
        service.dispose();
        await subscription.cancel();
        await server.close(force: true);
        await store.close();
        await root.delete(recursive: true);
      }
    },
  );

  testWidgets('Laporan ditolak dan foto hilang tidak menghentikan sinkron', (
    tester,
  ) async {
    final root = await (await getTemporaryDirectory()).createTemp(
      'pulih_reject_',
    );
    final store = ReportStore(
      databasePath: p.join(root.path, 'test.db'),
      photoDirectory: root,
    );
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18080);
    String? rejectedId;
    final subscription = server.listen((request) async {
      final path = request.uri.path;
      final response = request.response..headers.contentType = ContentType.json;
      if (path == '/api/sync/push') {
        final data =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        rejectedId ??= data['id'] as String;
        if (data['id'] == rejectedId) {
          response.statusCode = 422;
          response.write('{}');
        } else {
          response.write(
            jsonEncode({'status': 'menunggu', 'deleted_at': null}),
          );
        }
      } else if (path.startsWith('/api/photos/') ||
          request.method == 'DELETE') {
        response.statusCode = 404;
        response.write('{}');
      } else if (path == '/api/sync/pull') {
        response.write(
          jsonEncode({
            'reports': [
              {
                'id': 'public-report',
                'category': 'Kolong',
                'danger': 2,
                'description': '',
                'latitude': -2.1,
                'longitude': 106.1,
                'status': 'terverifikasi',
                'updated_at': '2026-01-01T00:00:00Z',
                'deleted_at': null,
                'photos': ['00000000-0000-4000-8000-000000000000'],
                'activities': [],
              },
            ],
            'cursor': '2026-01-01T00:00:00Z',
            'next': null,
          }),
        );
      } else {
        await request.drain<void>();
        response.write(
          path.endsWith('/photos')
              ? jsonEncode({'path': 'reports/test.jpg'})
              : jsonEncode({'reports': []}),
        );
      }
      await response.close();
    });
    final service = SyncService(store, onChanged: () {});
    try {
      final photo = File(p.join(root.path, 'camera.jpg'));
      await photo.writeAsBytes([255, 216, 255, 217], flush: true);
      for (final description in ['Pertama', 'Kedua']) {
        await store.save(
          category: 'Kolong',
          danger: 3,
          description: description,
          latitude: -2,
          longitude: 106,
          accuracy: 80,
          anonymous: true,
          photoPaths: [photo.path],
        );
      }
      await service.start();
      final reports = await store.all();
      expect(
        reports.singleWhere((r) => r.id == rejectedId).syncStatus,
        'pending',
      );
      expect(
        reports.singleWhere((r) => r.id != rejectedId).syncStatus,
        'synced',
      );
      expect(service.error, contains('ditolak'));
      expect(
        (await store.mapReports()).any((r) => r.id == 'public-report'),
        isTrue,
      );
      // The 404 photo keeps the old cursor so the next sync retries it.
      expect(await store.pullCursor(), isNull);

      // The server never accepted this report (404), so it is deleted here.
      final rejected = reports.singleWhere((r) => r.id == rejectedId);
      expect(
        await service.deleteReport(rejected.id, rejected.uploadKey),
        isTrue,
      );
      expect(
        (await store.all()).singleWhere((r) => r.id == rejectedId).syncStatus,
        'deleted',
      );
    } finally {
      service.dispose();
      await subscription.cancel();
      await server.close(force: true);
      await store.close();
      await root.delete(recursive: true);
    }
  });
}
