import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pulih/report_store.dart';
import 'package:pulih/risk_map.dart';
import 'package:pulih/impact_page.dart';
import 'package:pulih/home_page.dart';
import 'package:pulih/history_page.dart';
import 'package:pulih/photo_cache.dart';

Report _historyReport({
  required String id,
  required String category,
  required String status,
  String syncStatus = 'synced',
  int danger = 2,
  String description = '',
}) => Report(
  id: id,
  category: category,
  danger: danger,
  description: description,
  latitude: -2.13,
  longitude: 106.11,
  accuracy: 10,
  anonymous: true,
  photos: const [],
  createdAt: DateTime.utc(2026, 11, 8, 9, 15),
  status: status,
  syncStatus: syncStatus,
);

void main() {
  test('cache foto hanya menyimpan file yang masih dirujuk', () {
    final keep = referencedCacheFiles([
      {
        'photos': ['a', 'b'],
        'activities': [
          {'id': 'act'},
        ],
      },
      {'photos': null},
    ]);
    expect(keep, {'a', 'b', 'act-before', 'act-after'});
  });
  test(
    'R6 hitung manual; abaikan duplikasi, status nonpublik, kegiatan selain penanaman',
    () {
      final first = <String, dynamic>{
        'id': 'a',
        'status': 'terverifikasi',
        'recovered': true,
        'activities': [
          {'id': 'plant-a', 'type': 'penanaman', 'quantity': 200},
          {'id': 'fence', 'type': 'pagar pengaman', 'quantity': 1000},
        ],
      };
      final second = <String, dynamic>{
        'id': 'b',
        'status': 'terverifikasi',
        'activities': [
          {'id': 'plant-b', 'type': 'penanaman', 'quantity': 50},
        ],
      };
      final summary = ImpactSummary.fromReports([
        first,
        first,
        second,
        {...first, 'id': 'pending', 'status': 'menunggu'},
        {...first, 'id': 'rejected', 'status': 'ditolak'},
        {...first, 'id': 'deleted', 'deleted_at': '2026-01-01'},
      ]);
      expect(summary.verified, 2);
      expect(summary.recovered, 1);
      expect(summary.seedlings, 250);
      expect(ImpactSummary.fromReports([]).seedlings, 0);
    },
  );
  for (final width in [375.0, 768.0, 1280.0]) {
    testWidgets('Beranda responsif, data nyata, panduan pada lebar $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var impactOpened = false;
      var refreshed = false;
      final report = Report(
        id: 'home',
        category: 'Kolong',
        danger: 3,
        description: '',
        latitude: -2,
        longitude: 106,
        accuracy: 20,
        anonymous: true,
        photos: [],
        createdAt: DateTime.utc(2026),
        status: 'terverifikasi',
        syncStatus: 'synced',
        activities: [
          {
            'id': 'new',
            'type': 'penanaman',
            'date': '2026-02-01',
            'quantity': 200,
          },
          {
            'id': 'old',
            'type': 'pagar pengaman',
            'date': '2026-01-01',
            'quantity': 40,
          },
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              summary: Future.value(
                const ImpactSummary(
                  verified: 3,
                  recovered: 1,
                  seedlings: 200,
                  updatedAt: '2026-02-02T00:00:00Z',
                ),
              ),
              reports: Future.value([report]),
              syncMessage: 'Data perangkat',
              onRefresh: () async {
                refreshed = true;
              },
              onImpact: () {
                impactOpened = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('impact-verified-value')))
            .data,
        '3',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('impact-recovered-value')))
            .data,
        '1',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('impact-seedlings-value')))
            .data,
        '200',
      );
      expect(find.text('penanaman · Kolong'), findsOneWidget);
      expect(find.text('pagar pengaman · Kolong'), findsNothing);
      await tester.tap(find.text('Lihat semua'));
      expect(impactOpened, isTrue);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(refreshed, isTrue);
      await tester.scrollUntilVisible(find.text('Baca panduan aman'), 200);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Baca panduan aman'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baca panduan aman'));
      await tester.pumpAndSettle();
      expect(find.text('Panduan melapor aman'), findsOneWidget);
      await tester.tap(find.text('Mengerti'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
    testWidgets('R6 dasbor responsif pada lebar $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var refreshed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImpactPage(
              summary: Future.value(
                const ImpactSummary(verified: 2, recovered: 1, seedlings: 250),
              ),
              onRefresh: () async {
                refreshed = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('250'), findsOneWidget);
      expect(find.text('Belum pernah tersinkron.'), findsOneWidget);
      await tester.tap(find.text('Perbarui data'));
      await tester.pumpAndSettle();
      expect(refreshed, isTrue);
      expect(tester.takeException(), isNull);
    });
    testWidgets('R3 pin dan detail tanpa ubin pada lebar $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final report = Report(
        id: 'test',
        category: 'Kolong',
        danger: 3,
        description: 'Area uji',
        latitude: -2.1,
        longitude: 106.1,
        accuracy: 20,
        anonymous: true,
        photos: [],
        createdAt: DateTime.utc(2026),
        activities: [
          {
            'id': 'later',
            'type': 'penanaman',
            'quantity': 200,
            'note': '',
            'date': '2026-02-01',
          },
          {
            'id': 'earlier',
            'type': 'pagar pengaman',
            'quantity': 1,
            'note': '',
            'date': '2026-01-01',
          },
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RiskMap(reports: [report], loadTiles: false)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-test')), findsOneWidget);
      expect(riskColor(1), Colors.green.shade800);
      expect(riskColor(2), Colors.orange.shade900);
      expect(riskColor(3), Colors.red.shade800);
      await tester.tap(find.byKey(const ValueKey('pin-test')));
      await tester.pumpAndSettle();
      expect(find.text('Bahaya tinggi'), findsOneWidget);
      expect(find.text('Menunggu'), findsOneWidget);
      expect(find.text('Belum ada catatan pemulihan'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).last, const Offset(0, -260));
      await tester.pumpAndSettle();
      // The detail sheet keeps nearby timeline cards built so their layout
      // order can be verified even before they scroll fully into view.
      expect(find.text('Sebelum', skipOffstage: false), findsWidgets);
      expect(find.text('Sesudah', skipOffstage: false), findsWidgets);
      expect(
        tester.getTopLeft(find.text('pagar pengaman', skipOffstage: false)).dy,
        lessThan(
          tester.getTopLeft(find.text('penanaman', skipOffstage: false)).dy,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Beranda kosong tidak mengarang progres atau aktivitas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            summary: Future.value(
              const ImpactSummary(verified: 0, recovered: 0, seedlings: 0),
            ),
            reports: Future.value([]),
            syncMessage: 'Mode lokal',
            onRefresh: () async {},
            onImpact: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      'impact-verified-value',
      'impact-recovered-value',
      'impact-seedlings-value',
    ]) {
      expect(tester.widget<Text>(find.byKey(ValueKey(key))).data, '0');
    }
    await tester.scrollUntilVisible(
      find.text('Belum ada aktivitas pemulihan tersinkron.'),
      200,
    );
    expect(find.text('Belum pernah tersinkron.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final width in [375.0, 768.0, 1280.0]) {
    testWidgets('Riwayat kosong responsif pada lebar $width', (tester) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var created = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryPage(
              reports: Future.value([]),
              syncMessage: 'Mode lokal',
              onRefresh: () async {},
              onCreate: () {
                created = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum ada laporan'), findsOneWidget);
      expect(find.text('0 Terverifikasi'), findsOneWidget);
      expect(find.text('0 Menunggu'), findsOneWidget);
      expect(find.text('0 Ditolak'), findsOneWidget);
      await tester.tap(find.text('Buat laporan'));
      expect(created, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
  for (final scale in [1.3, 2.0]) {
    testWidgets('Halaman utama bebas overflow pada skala teks $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget app(Widget child) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: child),
      );
      final report = _historyReport(
        id: 'home',
        category: 'Kolong',
        status: 'terverifikasi',
      );
      await tester.pumpWidget(
        app(
          HomePage(
            summary: Future.value(
              const ImpactSummary(verified: 3, recovered: 1, seedlings: 200),
            ),
            reports: Future.value([report]),
            syncMessage: 'Mode lokal',
            onRefresh: () async {},
            onImpact: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(
          HistoryPage(
            reports: Future.value([
              _historyReport(
                id: 'waiting',
                category: 'Lahan gundul',
                status: 'menunggu',
              ),
              report,
            ]),
            syncMessage: 'Mode lokal',
            onRefresh: () async {},
            onCreate: () {},
            onDelete: (_) async => false,
            onEdit: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(
          ImpactPage(
            summary: Future.value(
              const ImpactSummary(verified: 2, recovered: 1, seedlings: 250),
            ),
            onRefresh: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(RiskMap(reports: [report], loadTiles: false)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pin-home')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Riwayat memfilter status, menyegarkan, dan membuka detail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var refreshed = false;
    final verified = _historyReport(
      id: 'verified',
      category: 'Kolong',
      status: 'terverifikasi',
      danger: 3,
      description: 'Area uji',
    );
    final waiting = _historyReport(
      id: 'waiting',
      category: 'Lahan gundul',
      status: 'menunggu',
      syncStatus: 'pending',
    );
    final rejected = _historyReport(
      id: 'rejected',
      category: 'Longsor',
      status: 'ditolak',
      danger: 3,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryPage(
            reports: Future.value([verified, waiting, rejected]),
            syncMessage: 'Data perangkat',
            onRefresh: () async {
              refreshed = true;
            },
            onCreate: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('history-report-verified')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('history-report-waiting')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('history-report-rejected')),
      findsOneWidget,
    );
    expect(find.text('1 Menunggu'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
    await tester.tap(find.byKey(const ValueKey('history-filter-menunggu')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('history-report-waiting')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('history-report-verified')), findsNothing);
    expect(find.byKey(const ValueKey('history-filter-all')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('history-filter-all')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('history-report-verified')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('history-report-verified')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(DraggableScrollableSheet),
        matching: find.text('Terverifikasi'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('Dampak menampilkan angka, ringkasan, dan panduan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImpactPage(
            summary: Future.value(
              const ImpactSummary(
                verified: 3,
                recovered: 1,
                seedlings: 200,
                updatedAt: '2026-11-08T09:15:00Z',
              ),
            ),
            onRefresh: () async {
              refreshed = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('impact-page-verified-value')),
          )
          .data,
      '3',
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('impact-page-recovered-value')),
          )
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('impact-page-seedlings-value')),
          )
          .data,
      '200',
    );
    expect(
      find.text('3 laporan terverifikasi · 1 lokasi pulih · 200 bibit.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Perbarui data'));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
    await tester.scrollUntilVisible(
      find.text('Pelajari dampak pemulihan'),
      200,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pelajari dampak pemulihan'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak dihitung'), findsOneWidget);
    expect(find.text('Saat offline'), findsOneWidget);
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('Dampak kosong tidak mengarang data dampak', (tester) async {
    tester.view.physicalSize = const Size(411, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImpactPage(
            summary: Future.value(
              const ImpactSummary(verified: 0, recovered: 0, seedlings: 0),
            ),
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Belum pernah tersinkron.'), findsOneWidget);
    expect(
      find.text('Belum ada data dampak yang dapat ditampilkan.'),
      findsOneWidget,
    );
    for (final key in [
      'impact-page-verified-value',
      'impact-page-recovered-value',
      'impact-page-seedlings-value',
    ]) {
      expect(tester.widget<Text>(find.byKey(ValueKey(key))).data, '0');
    }
    expect(tester.takeException(), isNull);
  });
  test(
    'R1 menolak kategori, bahaya, koordinat, atau jumlah foto tidak valid',
    () {
      void validate({
        String category = 'Kolong',
        int danger = 1,
        double latitude = -2.1,
        double longitude = 106.1,
        double accuracy = 20,
        int photos = 1,
      }) {
        Report.validate(
          category: category,
          danger: danger,
          latitude: latitude,
          longitude: longitude,
          accuracy: accuracy,
          photoCount: photos,
        );
      }

      expect(() => validate(), returnsNormally);
      expect(() => validate(photos: 3), returnsNormally);
      expect(() => validate(category: ''), throwsArgumentError);
      expect(() => validate(danger: 0), throwsArgumentError);
      expect(() => validate(danger: 4), throwsArgumentError);
      expect(() => validate(latitude: double.nan), throwsArgumentError);
      expect(() => validate(latitude: -91), throwsArgumentError);
      expect(() => validate(longitude: 181), throwsArgumentError);
      expect(() => validate(accuracy: -1), throwsArgumentError);
      expect(() => validate(photos: 0), throwsArgumentError);
      expect(() => validate(photos: 4), throwsArgumentError);
    },
  );
  testWidgets('Menu beranda tidak menutup logo dan membuka tentang', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var aboutOpened = false;
    var adminOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            summary: Future.value(
              const ImpactSummary(verified: 0, recovered: 0, seedlings: 0),
            ),
            reports: Future.value([]),
            syncMessage: 'Mode lokal',
            onRefresh: () async {},
            onImpact: () {},
            onAbout: () => aboutOpened = true,
            onAdmin: () => adminOpened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final logo = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName.endsWith('sprout.png'),
    );
    expect(logo, findsWidgets);
    final menu = find.byKey(const Key('hero-menu-button'));
    expect(menu, findsOneWidget);
    expect(find.byTooltip('Menu beranda'), findsOneWidget);
    expect(tester.getRect(menu).overlaps(tester.getRect(logo.first)), isFalse);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Tentang & privasi'), findsOneWidget);
    expect(find.text('Masuk admin desa'), findsOneWidget);
    await tester.tap(find.text('Tentang & privasi'));
    await tester.pumpAndSettle();
    expect(aboutOpened, isTrue);
    expect(adminOpened, isFalse);
  });
  testWidgets('Riwayat tidak menghitung laporan yang sudah dihapus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> show(List<Report> reports) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryPage(
              reports: Future.value(reports),
              syncMessage: 'Data perangkat',
              onRefresh: () async {},
              onCreate: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final deleted = _historyReport(
      id: 'deleted',
      category: 'Kolong',
      status: 'menunggu',
      syncStatus: 'deleted',
    );
    await show([
      deleted,
      _historyReport(id: 'kept', category: 'Longsor', status: 'menunggu'),
    ]);
    expect(find.text('1 total'), findsOneWidget);
    expect(find.text('1 Menunggu'), findsOneWidget);
    expect(find.byKey(const ValueKey('history-report-deleted')), findsNothing);

    // Only deleted reports left: the empty state shows instead of a crash.
    await show([deleted]);
    expect(tester.takeException(), isNull);
    expect(find.text('0 total'), findsOneWidget);
    expect(find.text('Buat laporan'), findsOneWidget);
  });
  testWidgets('Hapus laporan meminta konfirmasi dulu', (tester) async {
    tester.view.physicalSize = const Size(411, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final deleted = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryPage(
            reports: Future.value([
              _historyReport(
                id: 'waiting',
                category: 'Kolong',
                status: 'menunggu',
              ),
            ]),
            syncMessage: 'Data perangkat',
            onRefresh: () async {},
            onDelete: (report) async {
              deleted.add(report.id);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus laporan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);
    await tester.tap(find.byTooltip('Hapus laporan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(deleted, ['waiting']);
  });
  testWidgets('Menutup pilihan filter peta tidak mereset filter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Report pin(String id, int danger, double latitude) => Report(
      id: id,
      category: 'Kolong',
      danger: danger,
      description: '',
      latitude: latitude,
      longitude: 106.1,
      accuracy: 10,
      anonymous: true,
      photos: const [],
      createdAt: DateTime.utc(2026),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RiskMap(
            reports: [pin('low', 1, -2.1), pin('high', 3, -2.2)],
            loadTiles: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final filterButton = find.image(
      const AssetImage('assets/images/map/icon_filter.png'),
    );
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tinggi · 1 lokasi'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-low')), findsNothing);
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-low')), findsNothing);
    expect(find.byKey(const ValueKey('pin-high')), findsOneWidget);
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua tingkat'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-low')), findsOneWidget);
  });
}
