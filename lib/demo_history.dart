import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'report_store.dart';

/// Isi tab Riwayat untuk demo. Laporan ini memakai UUID dan kunci unggah yang
/// sama dengan data demo di server, jadi sinkronisasi tetap idempoten.
const _reports = <_DemoHistoryReport>[
  _DemoHistoryReport(
    key: 'kolong-belakang-kebun',
    category: 'Kolong',
    danger: 3,
    description:
        'Kolong bekas tambang timah di belakang kebun warga. Tebing setinggi '
        'kurang lebih 8 meter tanpa pagar, anak-anak sering bermain di tepinya.',
    latitude: -2.28741,
    longitude: 106.18132,
    accuracy: 8.5,
    anonymous: false,
    status: 'terverifikasi',
    note:
        'Sudah dicek bersama perangkat desa. Papan peringatan dipasang minggu depan.',
    daysAgo: 34,
    photos: ['kolong-1.jpg', 'kolong-2.jpg', 'kolong-3.jpg'],
  ),
  _DemoHistoryReport(
    key: 'lahan-gundul-bukit',
    category: 'Lahan gundul',
    danger: 2,
    description:
        'Lahan gundul bekas penambangan di bukit kecil. Saat hujan tanahnya '
        'terbawa ke saluran air warga.',
    latitude: -2.28312,
    longitude: 106.17985,
    accuracy: 11.4,
    anonymous: true,
    status: 'terverifikasi',
    note: 'Diverifikasi dari foto dan kunjungan lapangan.',
    daysAgo: 41,
    photos: ['gundul-1.jpg', 'gundul-2.jpg'],
  ),
  _DemoHistoryReport(
    key: 'kolong-baru',
    category: 'Kolong',
    danger: 3,
    description:
        'Kolong baru dibuka tanpa izin. Masih ada aktivitas alat berat saat '
        'laporan dibuat.',
    latitude: -2.29245,
    longitude: 106.17655,
    accuracy: 6.9,
    anonymous: true,
    status: 'menunggu',
    daysAgo: 2,
    photos: ['kolong-2.jpg', 'kolong-3.jpg'],
  ),
  _DemoHistoryReport(
    key: 'kolong-hoaks',
    category: 'Kolong',
    danger: 1,
    description:
        'Laporan menyebut kolong besar, tetapi setelah dicek lokasinya hanya '
        'genangan air hujan di lahan kosong.',
    latitude: -2.28693,
    longitude: 106.17844,
    accuracy: 22.5,
    anonymous: true,
    status: 'ditolak',
    note: 'Bukan kolong tambang. Titik sudah diperiksa petugas desa.',
    daysAgo: 8,
    photos: ['kolong-1.jpg'],
  ),
];

const _uuid = Uuid();

String _reportId(String key) =>
    _uuid.v5(Namespace.url.value, 'pulih.demo.report.$key');

String _photoId(String key, int index) =>
    _uuid.v5(Namespace.url.value, 'pulih.demo.photo.$key.$index');

String _uploadKey(String key) =>
    _uuid.v5(Namespace.url.value, 'pulih.demo.upload.$key.a') +
    _uuid.v5(Namespace.url.value, 'pulih.demo.upload.$key.b');

/// Menyalin foto demo ke direktori dokumen dan mengembalikan laporan ke
/// Riwayat bila belum ada. Aman dipanggil setiap aplikasi dibuka.
Future<void> seedDemoHistory(ReportStore store) async {
  final existing = {for (final report in await store.all()) report.id};
  if (_reports.every((report) => existing.contains(_reportId(report.key)))) {
    return;
  }

  final root = await getApplicationDocumentsDirectory();
  final now = DateTime.now();
  for (final report in _reports) {
    final id = _reportId(report.key);
    final directory = Directory(p.join(root.path, 'report_photos', id));
    await directory.create(recursive: true);
    final photos = <({String id, String path})>[];
    for (var index = 0; index < report.photos.length; index++) {
      final photoId = _photoId(report.key, index + 1);
      final file = File(p.join(directory.path, '$photoId.jpg'));
      if (!await file.exists()) {
        final data = await rootBundle.load(
          'assets/images/demo/${report.photos[index]}',
        );
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      photos.add((id: photoId, path: file.path));
    }
    await store.importSyncedReport(
      id: id,
      uploadKey: _uploadKey(report.key),
      category: report.category,
      danger: report.danger,
      description: report.description,
      latitude: report.latitude,
      longitude: report.longitude,
      accuracy: report.accuracy,
      anonymous: report.anonymous,
      status: report.status,
      createdAt: now.subtract(Duration(days: report.daysAgo, hours: 2)),
      updatedAt: now,
      verificationNote: report.note,
      photos: photos,
    );
  }
}

class _DemoHistoryReport {
  const _DemoHistoryReport({
    required this.key,
    required this.category,
    required this.danger,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.anonymous,
    required this.status,
    required this.daysAgo,
    required this.photos,
    this.note,
  });

  final String key, category, description, status;
  final String? note;
  final int danger, daysAgo;
  final double latitude, longitude, accuracy;
  final bool anonymous;
  final List<String> photos;
}
