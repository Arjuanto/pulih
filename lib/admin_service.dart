import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'report_store.dart';
import 'sync_service.dart';

class AdminService extends ChangeNotifier {
  AdminService(this.store);
  final ReportStore store;
  final _storage = const FlutterSecureStorage();
  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: false,
    ),
  );
  String? _token;
  bool ready = false, busy = false, hasMore = false, loadingMore = false;
  int _page = 1;
  bool _disposed = false;
  String? error;
  Timer? _retry;
  bool get loggedIn => _token != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    try {
      _token = await _storage.read(key: 'admin_token');
    } catch (_) {
      error = 'Penyimpanan sesi tidak dapat dibaca. Login ulang.';
    }
    ready = true;
    _retry = Timer.periodic(const Duration(seconds: 30), (_) => sync());
    _notify();
    await sync();
  }

  void _validateUrl() {
    final uri = Uri.tryParse(SyncService.apiUrl);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' &&
            !(kDebugMode &&
                uri.scheme == 'http' &&
                ['10.0.2.2', 'localhost', '127.0.0.1'].contains(uri.host)))) {
      throw const FormatException('API_URL belum valid.');
    }
  }

  Options get _auth => Options(headers: {'Authorization': 'Bearer $_token'});

  Future<void> login(String email, String password) async {
    if (busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      _validateUrl();
      final result = await _dio.post<Map<String, dynamic>>(
        '${SyncService.apiUrl}/admin/login',
        data: {'email': email.trim(), 'password': password},
      );
      final token = result.data!['token'] as String;
      try {
        await _storage.write(key: 'admin_token', value: token);
      } catch (_) {
        error =
            'Login diterima, tetapi sesi tidak dapat disimpan di perangkat.';
        return;
      }
      _token = token;
    } on FormatException {
      error =
          'API_URL belum valid. Jalankan aplikasi dengan --dart-define=API_URL=http://10.0.2.2:8000/api pada emulator.';
    } on DioException catch (e) {
      error = switch (e.response?.statusCode) {
        422 => 'Email atau kata sandi admin tidak valid.',
        429 => 'Terlalu banyak percobaan login. Tunggu satu menit.',
        null => 'Backend tidak terjangkau. Periksa koneksi dan alamat API.',
        _ => 'Server gagal memproses login (HTTP ${e.response?.statusCode}).',
      };
    } catch (_) {
      error = 'Respons login tidak valid. Periksa konfigurasi API.';
    } finally {
      busy = false;
      _notify();
    }
    if (loggedIn) await sync();
  }

  Future<void> _cacheReports(
    List<Map<String, dynamic>> reports,
    Directory cache, {
    required bool append,
  }) async {
    for (final report in reports) {
      final paths = <String>[];
      for (final photo in report['photos'] as List) {
        if (photo is! String || !Uuid.isValidUUID(fromString: photo)) {
          throw const FormatException('Foto tidak valid');
        }
        final file = File(p.join(cache.path, photo));
        if (await downloadOnce(
          _dio,
          '${SyncService.apiUrl}/admin/photos/$photo',
          file,
          options: _auth,
        )) {
          paths.add(file.path);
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
            '${SyncService.apiUrl}/admin/recovery/$id/$phase',
            file,
            options: _auth,
          )) {
            activity['${phase}_local'] = file.path;
          }
        }
      }
    }
    await store.cacheAdminReports(reports, append: append);
    await store.cleanPhotoCache(cache, 'admin_reports');
  }

  Future<void> sync() async {
    if (!loggedIn || busy || loadingMore || _disposed) return;
    busy = true;
    _notify();
    try {
      _validateUrl();
      for (final decision in await store.decisions()) {
        if (decision['error'] != null) continue;
        try {
          await _dio.post(
            '${SyncService.apiUrl}/admin/reports/${decision['report_id']}/verify',
            options: _auth,
            data: {
              'decision_id': decision['id'],
              'status': decision['status'],
              'note': decision['note'],
            },
          );
          await store.removeDecision(decision['id'] as String);
        } on DioException catch (e) {
          if ([404, 409].contains(e.response?.statusCode)) {
            await store.conflictDecision(decision['id'] as String);
          } else {
            rethrow;
          }
        }
      }
      for (final queued in await store.recoveryQueue()) {
        if (queued['error'] != null) continue;
        final data =
            jsonDecode(queued['payload'] as String) as Map<String, dynamic>;
        try {
          final url =
              '${SyncService.apiUrl}/admin/reports/${queued['report_id']}';
          if (data['mark_recovered'] == true) {
            await _dio.post('$url/recovered', options: _auth);
          } else {
            await _dio.post(
              '$url/activities',
              options: _auth,
              data: FormData.fromMap({
                'id': queued['id'],
                for (final key in ['type', 'quantity', 'note', 'date'])
                  key: data[key],
                'before': await MultipartFile.fromFile(
                  data['before_local'] as String,
                ),
                'after': await MultipartFile.fromFile(
                  data['after_local'] as String,
                ),
              }),
            );
          }
          await store.removeRecovery(queued['id'] as String);
        } on DioException catch (e) {
          if ([404, 409, 422].contains(e.response?.statusCode)) {
            await store.conflictRecovery(queued['id'] as String);
          } else {
            rethrow;
          }
        }
      }
      final response = await _dio.get<Map<String, dynamic>>(
        '${SyncService.apiUrl}/admin/reports',
        options: _auth,
        queryParameters: {'page': 1, 'per_page': 50},
      );
      final reports = (response.data!['reports'] as List)
          .cast<Map<String, dynamic>>();
      final root =
          store.photoDirectory ?? await getApplicationDocumentsDirectory();
      final cache = await Directory(
        p.join(root.path, 'admin_photos'),
      ).create(recursive: true);
      await _cacheReports(reports, cache, append: false);
      _page = 1;
      hasMore = response.data!['has_more'] == true;
      error = null;
    } on DioException catch (e) {
      error = e.response?.statusCode == 401 || e.response?.statusCode == 403
          ? 'Sesi kedaluwarsa atau akses dicabut. Login ulang; antrean tetap tersimpan.'
          : 'Belum tersambung. Data dan keputusan offline tetap tersimpan.';
      if ([401, 403].contains(e.response?.statusCode)) {
        _token = null;
        await _storage.delete(key: 'admin_token');
      }
    } catch (_) {
      error = 'Sinkron admin gagal. Data lokal tetap tersimpan.';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> loadMore() async {
    if (!loggedIn || busy || loadingMore || !hasMore || _disposed) return;
    loadingMore = true;
    _notify();
    try {
      _validateUrl();
      final response = await _dio.get<Map<String, dynamic>>(
        '${SyncService.apiUrl}/admin/reports',
        options: _auth,
        queryParameters: {'page': _page + 1, 'per_page': 50},
      );
      final reports = (response.data!['reports'] as List)
          .cast<Map<String, dynamic>>();
      final root =
          store.photoDirectory ?? await getApplicationDocumentsDirectory();
      final cache = await Directory(
        p.join(root.path, 'admin_photos'),
      ).create(recursive: true);
      await _cacheReports(reports, cache, append: true);
      _page++;
      hasMore = response.data!['has_more'] == true;
      error = null;
    } on DioException catch (e) {
      error = e.response?.statusCode == 401 || e.response?.statusCode == 403
          ? 'Sesi kedaluwarsa atau akses dicabut. Login ulang.'
          : 'Data admin tambahan belum dapat dimuat.';
      if ([401, 403].contains(e.response?.statusCode)) {
        _token = null;
        await _storage.delete(key: 'admin_token');
      }
    } catch (_) {
      error = 'Data admin tambahan belum dapat dimuat.';
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  Future<void> logout() async {
    if (busy) return;
    busy = true;
    _notify();
    try {
      if ((await store.decisions()).isNotEmpty ||
          (await store.recoveryQueue()).isNotEmpty) {
        error = 'Selesaikan atau batalkan antrean keputusan sebelum keluar.';
        return;
      }
      await _dio.post('${SyncService.apiUrl}/admin/logout', options: _auth);
      await _storage.delete(key: 'admin_token');
      _token = null;
      await store.clearAdminData();
      final root =
          store.photoDirectory ?? await getApplicationDocumentsDirectory();
      final cache = Directory(p.join(root.path, 'admin_photos'));
      if (await cache.exists()) await cache.delete(recursive: true);
      error = null;
    } catch (_) {
      error = 'Keluar memerlukan koneksi untuk mencabut sesi. Coba lagi.';
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _dio.close(force: true);
    super.dispose();
  }
}
