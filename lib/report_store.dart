import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'photo_cache.dart';

class Report {
  static const categories = ['Kolong', 'Lahan gundul', 'Longsor'];

  const Report({
    required this.id,
    required this.category,
    required this.danger,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.anonymous,
    required this.photos,
    required this.createdAt,
    this.contact,
    this.uploadKey,
    this.syncStatus = 'pending',
    this.status = 'menunggu',
    this.recoveryStatus = 'Belum ada catatan pemulihan',
    this.verificationNote,
    this.activities = const [],
  });

  final String id, category, description, syncStatus, status;
  final String recoveryStatus;
  final String? verificationNote;
  final List<Map<String, dynamic>> activities;
  final int danger;
  final double latitude, longitude, accuracy;
  final bool anonymous;
  final String? contact;
  final String? uploadKey;
  final List<String> photos;
  final DateTime createdAt;

  static void validate({
    required String category,
    required int danger,
    required double latitude,
    required double longitude,
    required double accuracy,
    required int photoCount,
  }) {
    if (!categories.contains(category) ||
        danger < 1 ||
        danger > 3 ||
        !latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180 ||
        !accuracy.isFinite ||
        accuracy < 0 ||
        photoCount < 1 ||
        photoCount > 3) {
      throw ArgumentError(
        'Kategori, bahaya, koordinat, dan 1–3 foto wajib valid.',
      );
    }
  }
}

class ImpactSummary {
  const ImpactSummary({
    required this.verified,
    required this.recovered,
    required this.seedlings,
    this.updatedAt,
  });

  final int verified, recovered, seedlings;
  final String? updatedAt;

  factory ImpactSummary.fromReports(
    Iterable<Map<String, dynamic>> reports, {
    String? updatedAt,
  }) {
    final verifiedReports = {
      for (final report in reports)
        if (report['status'] == 'terverifikasi' && report['deleted_at'] == null)
          report['id'] as String: report,
    };
    final planting = <String, int>{};
    var recovered = 0;
    for (final report in verifiedReports.values) {
      if (report['recovered'] == true ||
          report['recovered'] == 1 ||
          report['recovery_status'] == 'dipulihkan') {
        recovered++;
      }
      for (final activity in (report['activities'] as List? ?? [])) {
        if (activity['type'] == 'penanaman') {
          final quantity = activity['quantity'];
          if (quantity is! int || quantity < 0) {
            throw const FormatException('Jumlah bibit tidak valid.');
          }
          planting[activity['id'] as String] = quantity;
        }
      }
    }
    return ImpactSummary(
      verified: verifiedReports.length,
      recovered: recovered,
      seedlings: planting.values.fold(0, (total, quantity) => total + quantity),
      updatedAt: updatedAt,
    );
  }
}

class ReportStore {
  ReportStore({this.databasePath, this.photoDirectory});

  final String? databasePath;
  final Directory? photoDirectory;
  Future<Database>? _opening;

  Future<Database> get _db => _opening ??= _open();

  Future<Database> _open() async {
    try {
      return await openDatabase(
        databasePath ?? p.join(await getDatabasesPath(), 'pulih.db'),
        version: 5,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) await _syncSchema(db);
          if (oldVersion < 3) await _adminSchema(db);
          if (oldVersion < 4) await _recoverySchema(db);
          if (oldVersion < 5) await _uxSchema(db);
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE reports (
              id TEXT PRIMARY KEY,
              category TEXT NOT NULL CHECK(category IN ('Kolong', 'Lahan gundul', 'Longsor')),
              danger INTEGER NOT NULL CHECK(danger BETWEEN 1 AND 3),
              description TEXT NOT NULL,
              latitude REAL NOT NULL CHECK(latitude BETWEEN -90 AND 90),
              longitude REAL NOT NULL CHECK(longitude BETWEEN -180 AND 180),
              accuracy REAL NOT NULL CHECK(accuracy >= 0),
              anonymous INTEGER NOT NULL CHECK(anonymous IN (0, 1)),
              status TEXT NOT NULL DEFAULT 'menunggu',
              sync_status TEXT NOT NULL DEFAULT 'pending',
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE report_photos (
              id TEXT PRIMARY KEY,
              report_id TEXT NOT NULL REFERENCES reports(id),
              local_path TEXT NOT NULL,
              sync_status TEXT NOT NULL DEFAULT 'pending'
            )
          ''');
          await _syncSchema(db);
          await _adminSchema(db);
          await _recoverySchema(db);
          await _uxSchema(db);
        },
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> _syncSchema(Database db) async {
    await db.execute('ALTER TABLE reports ADD COLUMN upload_key TEXT');
    await db.execute('ALTER TABLE report_photos ADD COLUMN remote_path TEXT');
    for (final row in await db.query('reports', columns: ['id'])) {
      await db.update(
        'reports',
        {'upload_key': '${const Uuid().v4()}${const Uuid().v4()}'},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await db.execute(
      'CREATE TABLE sync_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE remote_reports (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
    );
  }

  Future<void> _adminSchema(Database db) async {
    await db.execute('ALTER TABLE reports ADD COLUMN verification_note TEXT');
    await db.execute(
      'CREATE TABLE admin_reports (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE admin_decisions (id TEXT PRIMARY KEY, report_id TEXT NOT NULL UNIQUE, status TEXT NOT NULL, note TEXT NOT NULL, error TEXT)',
    );
  }

  Future<void> _recoverySchema(Database db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS recovery_queue (id TEXT PRIMARY KEY, report_id TEXT NOT NULL, payload TEXT NOT NULL, error TEXT)',
    );
  }

  Future<void> _uxSchema(Database db) async {
    try {
      await db.execute('ALTER TABLE reports ADD COLUMN contact TEXT');
    } catch (_) {
      // Column already exists on upgraded installs.
    }
  }

  Future<List<Map<String, Object?>>> recoveryQueue() async =>
      (await _db).query('recovery_queue');

  Future<void> queueRecovery(
    String reportId,
    Map<String, dynamic> activity, {
    String? before,
    String? after,
  }) async {
    final id = const Uuid().v4();
    final root = photoDirectory ?? await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(root.path, 'recovery_uploads', id));
    final data = Map<String, dynamic>.from(activity);
    if (activity['mark_recovered'] != true) {
      final quantity = activity['quantity'];
      final date = DateTime.tryParse(activity['date'] as String? ?? '');
      if (![
            'penanaman',
            'pagar pengaman',
            'kolam ikan',
            'lainnya',
          ].contains(activity['type']) ||
          quantity is! int ||
          quantity < 0 ||
          quantity > 100000000 ||
          (activity['note'] as String? ?? '').length > 2000 ||
          date == null ||
          date.isAfter(DateTime.now()) ||
          before == null ||
          after == null) {
        throw ArgumentError('Aktivitas dan dua foto wajib valid.');
      }
      await directory.create(recursive: true);
      try {
        for (final (phase, source) in [('before', before), ('after', after)]) {
          if (await File(source).length() == 0) {
            throw const FileSystemException('Foto kosong');
          }
          data['${phase}_local'] = (await File(
            source,
          ).copy(p.join(directory.path, '$phase${p.extension(source)}'))).path;
        }
      } catch (_) {
        await directory.delete(recursive: true);
        rethrow;
      }
    }
    try {
      await (await _db).insert('recovery_queue', {
        'id': id,
        'report_id': reportId,
        'payload': jsonEncode(data),
      });
    } catch (_) {
      if (await directory.exists()) await directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> removeRecovery(String id) async =>
      (await _db).delete('recovery_queue', where: 'id = ?', whereArgs: [id]);

  Future<void> conflictRecovery(String id) async => (await _db).update(
    'recovery_queue',
    {'error': 'Aktivitas ditolak server. Periksa status lokasi dan data foto.'},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<List<Map<String, Object?>>> decisions() async =>
      (await _db).query('admin_decisions');

  Future<void> queueDecision(String id, String status, String note) async {
    if (!['terverifikasi', 'ditolak'].contains(status) || note.length > 2000) {
      throw ArgumentError('Keputusan tidak valid.');
    }
    await (await _db).insert('admin_decisions', {
      'id': const Uuid().v4(),
      'report_id': id,
      'status': status,
      'note': note,
    });
  }

  Future<void> removeDecision(String id) async =>
      (await _db).delete('admin_decisions', where: 'id = ?', whereArgs: [id]);

  Future<void> conflictDecision(String id) async => (await _db).update(
    'admin_decisions',
    {
      'error':
          'Keputusan tidak diterapkan: laporan sudah diputuskan atau dihapus.',
    },
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> cacheAdminReports(
    List<Map<String, dynamic>> reports, {
    bool append = false,
  }) async {
    await (await _db).transaction((txn) async {
      if (!append) await txn.delete('admin_reports');
      for (final report in reports) {
        await txn.insert('admin_reports', {
          'id': report['id'],
          'payload': jsonEncode(report),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, dynamic>>> adminReports() async =>
      (await (await _db).query('admin_reports'))
          .map(
            (row) =>
                jsonDecode(row['payload'] as String) as Map<String, dynamic>,
          )
          .toList();

  Future<void> clearAdminData() async {
    await (await _db).transaction((txn) async {
      await txn.delete('admin_reports');
      await txn.delete('admin_decisions');
    });
  }

  Future<List<Map<String, Object?>>> syncReports() async => (await _db).query(
    'reports',
    where: 'sync_status = ?',
    whereArgs: ['pending'],
  );

  /// Reports already accepted by the server whose verification status may
  /// still change. One batch request keeps this cheap as the queue grows.
  Future<List<Map<String, Object?>>> pendingStatusReports() async =>
      (await _db).query(
        'reports',
        columns: ['id', 'upload_key', 'updated_at'],
        where: 'sync_status = ? AND status = ?',
        whereArgs: ['synced', 'menunggu'],
        orderBy: 'created_at ASC',
      );

  Future<void> reportDeleted(String id) async {
    await (await _db).update(
      'reports',
      {'sync_status': 'deleted'},
      where: 'id = ?',
      whereArgs: [id],
    );
    await (await _db).delete(
      'remote_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, Object?>>> pendingPhotos(String id) async =>
      (await _db).query(
        'report_photos',
        where: 'report_id = ? AND sync_status = ?',
        whereArgs: [id, 'pending'],
      );

  Future<void> photoSynced(String id, String path) async => (await _db).update(
    'report_photos',
    {'sync_status': 'synced', 'remote_path': path},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<bool> updateReport({
    required String id,
    required String category,
    required int danger,
    required String description,
    required bool anonymous,
    String? contact,
  }) async {
    final updated = await (await _db).update(
      'reports',
      {
        'category': category,
        'danger': danger,
        'description': description.trim(),
        'anonymous': anonymous ? 1 : 0,
        'contact': contact,
        'sync_status': 'pending',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ? AND status = ?',
      whereArgs: [id, 'menunggu'],
    );
    return updated > 0;
  }

  /// Stores the server's answer for the version that was sent ([updatedAt]).
  /// An edit saved meanwhile no longer matches, so it stays pending.
  Future<void> reportSynced(
    String id,
    String status, {
    String? note,
    required String updatedAt,
  }) async {
    if (!['menunggu', 'terverifikasi', 'ditolak'].contains(status)) {
      throw const FormatException('Status server tidak valid.');
    }
    await (await _db).update(
      'reports',
      {'status': status, 'sync_status': 'synced', 'verification_note': note},
      where: 'id = ? AND updated_at = ?',
      whereArgs: [id, updatedAt],
    );
  }

  Future<String?> pullCursor() async {
    final rows = await (await _db).query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: ['last_pull_at'],
    );
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  Future<ImpactSummary> impact() async => (await _db).transaction((txn) async {
    final rows = await txn.query('remote_reports');
    final meta = await txn.query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: ['last_pull_at'],
    );
    return ImpactSummary.fromReports(
      rows.map(
        (row) => jsonDecode(row['payload'] as String) as Map<String, dynamic>,
      ),
      updatedAt: meta.isEmpty ? null : meta.single['value'] as String,
    );
  });

  /// A null [cursor] keeps the previous one, so the same rows come again.
  Future<void> applyPull(
    List<Map<String, dynamic>> reports,
    String? cursor,
  ) async {
    await (await _db).transaction((txn) async {
      for (final report in reports) {
        final id = report['id'] as String;
        if (report['deleted_at'] != null) {
          await txn.delete('remote_reports', where: 'id = ?', whereArgs: [id]);
          if (report['visibility_only'] != true) {
            await txn.update(
              'reports',
              {'sync_status': 'deleted'},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        } else {
          await txn.insert('remote_reports', {
            'id': id,
            'payload': jsonEncode(report),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (cursor != null) {
        await txn.insert('sync_meta', {
          'key': 'last_pull_at',
          'value': cursor,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Deletes cached files that no longer belong to any cached report.
  Future<void> cleanPhotoCache(Directory cache, String table) async {
    if (!await cache.exists()) return;
    final rows = await (await _db).query(table, columns: ['payload']);
    final keep = referencedCacheFiles([
      for (final row in rows)
        jsonDecode(row['payload'] as String) as Map<String, dynamic>,
    ]);
    await for (final entity in cache.list()) {
      if (entity is! File || keep.contains(p.basename(entity.path))) continue;
      try {
        await entity.delete();
      } catch (_) {}
    }
  }

  Future<List<Report>> mapReports() async {
    final rows = await (await _db).query('remote_reports');
    final reports = <String, Report>{};
    for (final row in rows) {
      final data = jsonDecode(row['payload'] as String) as Map<String, dynamic>;
      if (data['status'] != 'terverifikasi') continue;
      final latitude = (data['latitude'] as num).toDouble();
      final longitude = (data['longitude'] as num).toDouble();
      final danger = data['danger'] as int;
      Report.validate(
        category: data['category'] as String,
        danger: danger,
        latitude: latitude,
        longitude: longitude,
        accuracy: 0,
        photoCount: 1,
      );
      reports[data['id'] as String] = Report(
        id: data['id'] as String,
        category: data['category'] as String,
        danger: danger,
        description: data['description'] as String,
        latitude: latitude,
        longitude: longitude,
        accuracy: 0,
        anonymous: true,
        photos: (data['local_photo_paths'] as List? ?? []).cast<String>(),
        createdAt: DateTime.parse(
          (data['created_at'] ?? data['updated_at']) as String,
        ),
        status: 'terverifikasi',
        syncStatus: 'synced',
        recoveryStatus:
            data['recovery_status'] as String? ?? 'Belum ada catatan pemulihan',
        activities: (data['activities'] as List? ?? [])
            .cast<Map<String, dynamic>>(),
      );
    }
    for (final report in await all()) {
      if (report.syncStatus != 'deleted' &&
          (report.status == 'menunggu' || report.status == 'terverifikasi')) {
        reports.putIfAbsent(report.id, () => report);
      }
    }
    return reports.values.toList();
  }

  Future<void> save({
    required String category,
    required int danger,
    required String description,
    required double latitude,
    required double longitude,
    required double accuracy,
    required bool anonymous,
    String? contact,
    required List<String> photoPaths,
  }) async {
    Report.validate(
      category: category,
      danger: danger,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      photoCount: photoPaths.length,
    );
    if (description.length > 2000) {
      throw ArgumentError('Deskripsi terlalu panjang.');
    }
    final db = await _db;
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final root = photoDirectory ?? await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(root.path, 'report_photos', id));
    await directory.create(recursive: true);
    final copied = <Map<String, Object?>>[];
    try {
      for (final source in photoPaths) {
        final photoId = const Uuid().v4();
        final file = File(source);
        if (await file.length() == 0) {
          throw const FileSystemException('Foto kosong.');
        }
        final destination = p.join(
          directory.path,
          '$photoId${p.extension(source)}',
        );
        await file.copy(destination);
        copied.add({'id': photoId, 'report_id': id, 'local_path': destination});
      }
      await db.transaction((txn) async {
        await txn.insert('reports', {
          'id': id,
          'category': category,
          'danger': danger,
          'description': description.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'anonymous': anonymous ? 1 : 0,
          'upload_key': '${const Uuid().v4()}${const Uuid().v4()}',
          'contact': contact,
          'created_at': now,
          'updated_at': now,
        });
        for (final photo in copied) {
          await txn.insert('report_photos', photo);
        }
      });
    } catch (_) {
      // Only this uncommitted report's UUID directory may be removed.
      try {
        await directory.delete(recursive: true);
      } on FileSystemException {
        // Keep the original save error; orphaned files are safer than data loss.
      }
      rethrow;
    }
  }

  /// Restores a report that already exists on the server under the same UUID.
  /// Only the demo seeder uses this; user reports always go through [save].
  Future<void> importSyncedReport({
    required String id,
    required String uploadKey,
    required String category,
    required int danger,
    required String description,
    required double latitude,
    required double longitude,
    required double accuracy,
    required bool anonymous,
    required String status,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? verificationNote,
    required List<({String id, String path})> photos,
  }) async {
    if (!['menunggu', 'terverifikasi', 'ditolak'].contains(status)) {
      throw ArgumentError('Status laporan tidak valid.');
    }
    Report.validate(
      category: category,
      danger: danger,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      photoCount: photos.length,
    );
    final db = await _db;
    await db.transaction((txn) async {
      final values = <String, Object?>{
        'id': id,
        'category': category,
        'danger': danger,
        'description': description,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'anonymous': anonymous ? 1 : 0,
        'status': status,
        'sync_status': 'synced',
        'verification_note': verificationNote,
        'upload_key': uploadKey,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
      final exists = await txn.query(
        'reports',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (exists.isEmpty) {
        await txn.insert('reports', values);
      } else {
        await txn.update('reports', values, where: 'id = ?', whereArgs: [id]);
      }
      for (final photo in photos) {
        final photoValues = <String, Object?>{
          'id': photo.id,
          'report_id': id,
          'local_path': photo.path,
          'sync_status': 'synced',
        };
        final photoExists = await txn.query(
          'report_photos',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [photo.id],
          limit: 1,
        );
        if (photoExists.isEmpty) {
          await txn.insert('report_photos', photoValues);
        } else {
          await txn.update(
            'report_photos',
            photoValues,
            where: 'id = ?',
            whereArgs: [photo.id],
          );
        }
      }
    });
  }

  Future<List<Report>> all() async {
    final db = await _db;
    return db.transaction((txn) async {
      final rows = await txn.query('reports', orderBy: 'created_at DESC, id');
      final photos = await txn.query('report_photos', orderBy: 'rowid');
      final remote = await txn.query('remote_reports');
      final recovery = {
        for (final row in remote)
          row['id']:
              jsonDecode(row['payload'] as String) as Map<String, dynamic>,
      };
      return rows
          .map(
            (row) => Report(
              id: row['id'] as String,
              category: row['category'] as String,
              danger: row['danger'] as int,
              description: row['description'] as String,
              latitude: (row['latitude'] as num).toDouble(),
              longitude: (row['longitude'] as num).toDouble(),
              accuracy: (row['accuracy'] as num).toDouble(),
              anonymous: row['anonymous'] == 1,
              contact: row['contact'] as String?,
              uploadKey: row['upload_key'] as String?,
              photos: photos
                  .where((photo) => photo['report_id'] == row['id'])
                  .map((photo) => photo['local_path'] as String)
                  .toList(),
              createdAt: DateTime.parse(row['created_at'] as String),
              syncStatus: row['sync_status'] as String,
              status: row['status'] as String,
              verificationNote: row['verification_note'] as String?,
              recoveryStatus:
                  recovery[row['id']]?['recovery_status'] as String? ??
                  'Belum ada catatan pemulihan',
              activities: (recovery[row['id']]?['activities'] as List? ?? [])
                  .cast<Map<String, dynamic>>(),
            ),
          )
          .toList();
    });
  }

  Future<void> close() async {
    final opening = _opening;
    if (opening != null) await (await opening).close();
    _opening = null;
  }
}
