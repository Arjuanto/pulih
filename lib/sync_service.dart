import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'report_store.dart';
import 'notification_service.dart';

class SyncService {
  SyncService(this.store, {required this.onChanged});

  final ReportStore store;
  final VoidCallback onChanged;
  static const apiUrl = String.fromEnvironment('API_URL');
  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 60),
      followRedirects: false,
    ),
  );
  StreamSubscription<List<ConnectivityResult>>? _connection;
  Timer? _retry;
  bool _running = false, _disposed = false;
  String? error;

  Future<void> start() async {
    if (apiUrl.isEmpty) return;
    final uri = Uri.tryParse(apiUrl);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' &&
            !(kDebugMode &&
                uri.scheme == 'http' &&
                ['10.0.2.2', 'localhost', '127.0.0.1'].contains(uri.host)))) {
      error = 'API_URL wajib HTTPS (HTTP hanya untuk debug lokal).';
      return;
    }
    _connection = Connectivity().onConnectivityChanged.listen((_) => sync());
    _retry = Timer.periodic(const Duration(seconds: 30), (_) => sync());
    await sync();
  }

  Future<void> sync() async {
    if (_disposed || _running || apiUrl.isEmpty || _retry == null) return;
    _running = true;
    try {
      var rejected = false;
      for (final report in await store.syncReports()) {
        try {
          await _push(report);
        } on DioException catch (e) {
          // The server refused this one report: keep it queued, sync the rest.
          if (![403, 409, 410, 422].contains(e.response?.statusCode)) rethrow;
          rejected = true;
        }
      }
      await _refreshStatuses();
      final root =
          store.photoDirectory ?? await getApplicationDocumentsDirectory();
      final cache = await Directory(
        p.join(root.path, 'map_photos'),
      ).create(recursive: true);
      final pulled = <Map<String, dynamic>>[];
      var photosMissing = false;
      final since = await store.pullCursor();
      String? after, cursor;
      for (var page = 0; ; page++) {
        if (page >= 1000) {
          throw const FormatException('Sinkronisasi terlalu panjang.');
        }
        final response = await _dio.get<Map<String, dynamic>>(
          '$apiUrl/sync/pull',
          queryParameters: {
            'limit': 100,
            'after': ?after,
            if (after == null && since != null) 'since': since,
          },
        );
        final reports = (response.data!['reports'] as List)
            .cast<Map<String, dynamic>>();
        cursor = response.data!['cursor'] as String;
        if (reports.isEmpty) break;
        for (final report in reports) {
          if (report['deleted_at'] != null) continue;
          final paths = <String>[];
          for (final photo in (report['photos'] as List? ?? [])) {
            if (photo is! String || !Uuid.isValidUUID(fromString: photo)) {
              throw const FormatException('UUID foto tidak valid.');
            }
            final file = File(p.join(cache.path, photo));
            if (await downloadOnce(_dio, '$apiUrl/photos/$photo', file)) {
              paths.add(file.path);
            } else {
              photosMissing = true;
            }
          }
          report['local_photo_paths'] = paths;
          for (final activity in (report['activities'] as List? ?? [])) {
            final id = activity['id'] as String;
            if (!Uuid.isValidUUID(fromString: id)) {
              throw const FormatException('Aktivitas tidak valid');
            }
            for (final phase in ['before', 'after']) {
              final file = File(p.join(cache.path, '$id-$phase'));
              if (await downloadOnce(
                _dio,
                '$apiUrl/recovery/$id/$phase',
                file,
              )) {
                activity['${phase}_local'] = file.path;
              } else {
                photosMissing = true;
              }
            }
          }
        }
        pulled.addAll(reports);
        after = response.data!['next'] as String?;
        if (after == null) break;
      }
      // shortcut: a missing photo keeps the old cursor so the next sync retries
      // it; one lost for good re-pulls rows since then each sync (fine for one village).
      await store.applyPull(pulled, photosMissing ? null : cursor);
      await store.cleanPhotoCache(cache, 'remote_reports');
      error = rejected
          ? 'Sebagian laporan ditolak server dan tetap di antrean.'
          : null;
    } on DioException {
      error =
          'Server belum terjangkau atau menolak data. Antrean lokal tetap aman.';
    } on IOException {
      error = 'Foto lokal belum dapat dibaca. Antrean dipertahankan.';
    } catch (_) {
      error = 'Sinkronisasi belum selesai. Data lokal dipertahankan.';
    } finally {
      _running = false;
      if (!_disposed) onChanged();
    }
  }

  /// Sends one queued report and its pending photos.
  Future<void> _push(Map<String, Object?> report) async {
    final id = report['id'] as String;
    final headers = Options(headers: {'X-Report-Key': report['upload_key']});
    final response = await _dio.post<Map<String, dynamic>>(
      '$apiUrl/sync/push',
      options: headers,
      data: {
        for (final key in [
          'id',
          'category',
          'danger',
          'description',
          'latitude',
          'longitude',
          'accuracy',
          'updated_at',
        ])
          key: report[key],
        'anonymous': report['anonymous'] == 1,
        'contact': report['contact'],
      },
    );
    final status = response.data!['status'] as String;
    if (response.data!['deleted_at'] != null) {
      await store.reportDeleted(id);
      return;
    }
    for (final photo in await store.pendingPhotos(id)) {
      final result = await _dio.post<Map<String, dynamic>>(
        '$apiUrl/reports/$id/photos',
        options: headers,
        data: FormData.fromMap({
          'id': photo['id'],
          'photo': await MultipartFile.fromFile(photo['local_path'] as String),
        }),
      );
      await store.photoSynced(
        photo['id'] as String,
        result.data!['path'] as String,
      );
    }
    await store.reportSynced(
      id,
      status,
      note: response.data!['verification_note'] as String?,
      updatedAt: report['updated_at'] as String,
    );
  }

  Future<void> _refreshStatuses() async {
    final reports = await store.pendingStatusReports();
    for (var start = 0; start < reports.length; start += 100) {
      final chunk = reports.skip(start).take(100).toList();
      final sentAt = {
        for (final report in chunk)
          report['id']: report['updated_at'] as String,
      };
      final response = await _dio.post<Map<String, dynamic>>(
        '$apiUrl/sync/status',
        data: {
          'reports': [
            for (final report in chunk)
              {'id': report['id'], 'key': report['upload_key']},
          ],
        },
      );
      for (final entry
          in (response.data!['reports'] as List).cast<Map<String, dynamic>>()) {
        final id = entry['id'] as String;
        if (entry['deleted_at'] != null) {
          await store.reportDeleted(id);
          continue;
        }
        final status = entry['status'] as String;
        await store.reportSynced(
          id,
          status,
          note: entry['verification_note'] as String?,
          updatedAt: sentAt[id]!,
        );
        if (status == 'terverifikasi') {
          try {
            await showVerificationNotification(id);
          } catch (_) {}
        }
      }
    }
  }

  /// Deletes a waiting report. A report the server never received (404), or
  /// any report in local mode, only lives on this phone, so it goes here.
  Future<bool> deleteReport(String id, String? uploadKey) async {
    if (uploadKey == null) return false;
    try {
      if (apiUrl.isNotEmpty) {
        await _dio.delete(
          '$apiUrl/reports/$id',
          options: Options(
            headers: {'X-Report-Key': uploadKey},
            validateStatus: (status) =>
                status == 404 || (status != null && status ~/ 100 == 2),
          ),
        );
      }
      await store.reportDeleted(id);
      return true;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    _connection?.cancel();
    _retry?.cancel();
    _dio.close(force: true);
  }
}

/// Caches [url] in [file] once, via a `.part` file so a cut-off download is
/// never used. Returns false when the server no longer has the file (404), so
/// one lost photo cannot stop a whole sync.
Future<bool> downloadOnce(
  Dio dio,
  String url,
  File file, {
  Options? options,
}) async {
  if (await file.exists()) return true;
  try {
    await dio.download(url, '${file.path}.part', options: options);
  } on DioException catch (e) {
    if (e.response?.statusCode == 404) return false;
    rethrow;
  }
  await File('${file.path}.part').rename(file.path);
  return true;
}
