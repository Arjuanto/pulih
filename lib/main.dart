import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'about_page.dart';
import 'admin_page.dart';
import 'app_splash.dart';
import 'app_theme.dart';
import 'background_sync.dart';
import 'demo_history.dart';
import 'history_page.dart';
import 'home_page.dart';
import 'notification_service.dart';
import 'impact_page.dart';
import 'report_form.dart';
import 'report_store.dart';
import 'risk_map.dart';
import 'sync_service.dart';

const _seedDemoHistory = bool.fromEnvironment(
  'DEMO_HISTORY',
  defaultValue: false,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], license);
  });
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(_lightStatusBar);
  if (_seedDemoHistory) {
    final store = ReportStore();
    try {
      await seedDemoHistory(store);
    } catch (error) {
      debugPrint('Riwayat demo gagal disiapkan: ');
    } finally {
      await store.close();
    }
  }
  await initNotifications();
  await initBackgroundSync();
  runApp(const PulihApp());
}

class PulihApp extends StatelessWidget {
  const PulihApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pulih',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: const SplashGate(child: ReportsPage()),
  );
}

const _lightStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const _darkStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _store = ReportStore();
  late Future<List<Report>> _reports;
  late final SyncService _sync;
  late Future<List<Report>> _mapReports;
  late Future<ImpactSummary> _impact;
  int _tab = 0;

  /// The Beranda entrance is a first-visit moment. Once it has played, coming
  /// back to the tab shows the page already settled.
  bool _homeEntrancePending = true;

  @override
  void initState() {
    super.initState();
    _reports = _store.all();
    _mapReports = _store.mapReports();
    _impact = _store.impact();
    _sync = SyncService(
      _store,
      onChanged: () {
        if (mounted) {
          setState(() {
            _reports = _store.all();
            _mapReports = _store.mapReports();
            _impact = _store.impact();
          });
        }
      },
    )..start();
  }

  @override
  void dispose() {
    _sync.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _reports = _store.all();
      _mapReports = _store.mapReports();
      _impact = _store.impact();
    });
    await _reports;
  }

  Future<void> _create() => _openForm();

  Future<void> _createWithCamera() => _openForm(autoOpenCamera: true);
  Future<bool> _deleteReport(Report report) async {
    final key = report.uploadKey;
    if (key == null) return false;
    final ok = await _sync.deleteReport(report.id, key);
    if (ok && mounted) {
      await _reload();
      if (!mounted) return ok;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Laporan dihapus.')));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan belum dapat dihapus. Coba lagi.'),
        ),
      );
    }
    return ok;
  }

  Future<void> _editReport(Report report) => _openForm(existing: report);

  Future<void> _openForm({
    bool autoOpenCamera = false,
    Report? existing,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportForm(
          store: _store,
          autoOpenCamera: autoOpenCamera,
          existing: existing,
        ),
      ),
    );
    if (saved == true && mounted) {
      _sync.sync();
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Laporan tersimpan di perangkat.'
                : 'Perubahan tersimpan di perangkat.',
          ),
        ),
      );
    }
  }

  Future<void> _refreshImpact() async {
    await _sync.sync();
    if (mounted) await _reload();
  }

  Future<void> _openAdmin() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => AdminPage(store: _store)));
    if (!mounted) return;
    _sync.sync();
    await _reload();
  }

  Future<void> _openAbout() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AboutPage()));
  }

  String get _syncMessage =>
      _sync.error ??
      (SyncService.apiUrl.isEmpty
          ? 'Mode lokal · server belum dikonfigurasi'
          : 'Data hasil sinkron · tersedia offline');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: _navigationBar(),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _tab <= 3 ? _lightStatusBar : _darkStatusBar,
        child: _tab == 0
            ? HomePage(
                summary: _impact,
                reports: _mapReports,
                syncMessage: _syncMessage,
                onRefresh: _refreshImpact,
                onImpact: () => setState(() => _tab = 3),
                onAdmin: _openAdmin,
                onAbout: _openAbout,
                animateEntrance: _homeEntrancePending,
                onEntranceStarted: () => _homeEntrancePending = false,
              )
            : _tab <= 3
            ? _tabBody()
            : SafeArea(top: true, bottom: false, child: _tabBody()),
      ),
    );
  }

  Widget _tabBody() {
    if (_tab == 3) {
      return ImpactPage(summary: _impact, onRefresh: _refreshImpact);
    }

    if (_tab == 1) {
      return FutureBuilder<List<Report>>(
        future: _mapReports,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Peta belum dapat dibaca. Coba lagi'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return RiskMap(reports: snapshot.data!, onCreate: _create);
        },
      );
    }

    return HistoryPage(
      reports: _reports,
      syncMessage: _syncMessage,
      onRefresh: _reload,
      onCreate: _create,
      onDelete: _deleteReport,
      onEdit: _editReport,
    );
  }

  Widget _navigationBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF163A2D).withValues(alpha: 0.11),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              _destination(0, Icons.home_outlined, 'Beranda'),
              _destination(1, Icons.map_outlined, 'Peta'),
              _cameraButton(),
              _destination(2, Icons.assignment_outlined, 'Riwayat'),
              _destination(3, Icons.show_chart_rounded, 'Dampak'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(int index, IconData icon, String label) {
    final selected = _tab == index;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _tab = index),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.mint : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 23,
                      color: selected
                          ? AppColors.greenDark
                          : const Color(0xFF74847C),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: selected
                            ? AppColors.greenDark
                            : const Color(0xFF74847C),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cameraButton() {
    return Expanded(
      child: Center(
        child: Tooltip(
          message: 'Ambil foto lokasi',
          child: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33065A3E),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: ClipOval(
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    image: DecorationImage(
                      image: AssetImage('assets/images/home/nav_camera.png'),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _createWithCamera,
                    child: const SizedBox(width: 52, height: 52),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
