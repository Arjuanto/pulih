import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'app_theme.dart';
import 'report_store.dart';

Color riskColor(int danger) => switch (danger) {
  1 => Colors.green.shade800,
  2 => Colors.orange.shade900,
  _ => Colors.red.shade800,
};

// shortcut: connectivity proves a network interface, not internet reach;
// upgrade to a server probe if the chip must reflect API reachability.
bool _hasNetwork(List<ConnectivityResult> results) =>
    results.any((result) => result != ConnectivityResult.none);

/// Card shadow shared with the Beranda screen so both tabs feel identical.
const _cardShadow = [
  BoxShadow(color: Color(0x0F174B39), blurRadius: 20, offset: Offset(0, 8)),
];

/// Slightly tighter shadow used by the small controls inside the map card.
const _controlShadow = [
  BoxShadow(color: Color(0x14174B39), blurRadius: 10, offset: Offset(0, 4)),
];

abstract final class _MapAssets {
  static const hero = 'assets/images/map/hero.png';
  static const riskLow = 'assets/images/map/risk_low.png';
  static const riskMid = 'assets/images/map/risk_mid.png';
  static const riskHigh = 'assets/images/map/risk_high.png';
  static const iconFilter = 'assets/images/map/icon_filter.png';
  static const iconLayers = 'assets/images/map/icon_layers.png';
  static const iconLocate = 'assets/images/map/icon_locate.png';
  static const iconFolder = 'assets/images/map/icon_folder.png';
  static const decoSprout = 'assets/images/map/deco_sprout.png';
}

/// Artwork + tint for each risk level, mirroring the supplied sprite sheet.
({String art, String label, Color tint}) _levelStyle(int level) =>
    switch (level) {
      1 => (
        art: _MapAssets.riskLow,
        label: 'Rendah',
        tint: const Color(0xFFE9F7EF),
      ),
      2 => (
        art: _MapAssets.riskMid,
        label: 'Sedang',
        tint: const Color(0xFFFDF2E7),
      ),
      _ => (
        art: _MapAssets.riskHigh,
        label: 'Tinggi',
        tint: const Color(0xFFFCE8E9),
      ),
    };

const _detailBody = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 13.5,
  height: 1.5,
  color: AppColors.ink,
);

const _detailBodyStrong = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 13.5,
  fontWeight: FontWeight.w600,
  height: 1.35,
  color: AppColors.ink,
);

const _detailMuted = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 12,
  fontWeight: FontWeight.w500,
  height: 1.4,
  color: AppColors.muted,
);

String _detailDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year} · $hour:$minute';
}

({String label, Color accent, Color tint, Color border, IconData icon})
_detailStatusStyle(String status) => switch (status) {
  'terverifikasi' => (
    label: 'Terverifikasi',
    accent: const Color(0xFF0A7E53),
    tint: const Color(0xFFE7F7EF),
    border: const Color(0xFFCDEBDC),
    icon: Icons.verified_rounded,
  ),
  'ditolak' => (
    label: 'Ditolak',
    accent: const Color(0xFFB3403A),
    tint: const Color(0xFFFDECEC),
    border: const Color(0xFFF6D3D3),
    icon: Icons.cancel_rounded,
  ),
  _ => (
    label: 'Menunggu',
    accent: const Color(0xFFA66A12),
    tint: const Color(0xFFFDF5E3),
    border: const Color(0xFFF3E2BD),
    icon: Icons.schedule_rounded,
  ),
};

void showReportDetail(BuildContext context, Report report) {
  final level = _levelStyle(report.danger);
  final status = _detailStatusStyle(report.status);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      minChildSize: .4,
      maxChildSize: .94,
      builder: (context, controller) => ListView(
        controller: controller,
        cacheExtent: 1200,
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 36),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DetailPill(
                icon: Icons.warning_amber_rounded,
                label: 'Bahaya ${level.label.toLowerCase()}',
                accent: riskColor(report.danger),
                tint: level.tint,
                border: riskColor(report.danger).withValues(alpha: .3),
              ),
              _DetailPill(
                icon: status.icon,
                label: status.label,
                accent: status.accent,
                tint: status.tint,
                border: status.border,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            report.category,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.1,
              letterSpacing: -.4,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: AppColors.muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _detailDate(report.createdAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _detailMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.mintSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              children: [
                _DetailInfoRow(
                  icon: Icons.place_outlined,
                  label: 'Lokasi',
                  child: SelectableText(
                    '${report.latitude.toStringAsFixed(6)}, ${report.longitude.toStringAsFixed(6)}',
                    style: _detailBodyStrong,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppColors.line),
                ),
                _DetailInfoRow(
                  icon: Icons.eco_outlined,
                  label: 'Pemulihan',
                  child: Text(report.recoveryStatus, style: _detailBodyStrong),
                ),
              ],
            ),
          ),
          if (report.verificationNote?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: status.tint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: status.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(status.icon, size: 20, color: status.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Catatan admin',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: status.accent,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(report.verificationNote!, style: _detailBody),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (report.description.isNotEmpty) ...[
            const SizedBox(height: 24),
            const _DetailSectionTitle('Deskripsi laporan'),
            const SizedBox(height: 8),
            Text(report.description, style: _detailBody),
          ],
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: _DetailSectionTitle('Foto laporan')),
              if (report.photos.isNotEmpty)
                Text('${report.photos.length} foto', style: _detailMuted),
            ],
          ),
          const SizedBox(height: 12),
          if (report.photos.isEmpty)
            const _DetailEmpty(
              icon: Icons.photo_library_outlined,
              text:
                  'Foto belum tersedia di perangkat. Hubungkan internet untuk sinkronisasi.',
            )
          else
            for (final photo in report.photos)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(
                    File(photo),
                    height: 220,
                    width: double.infinity,
                    cacheWidth: 900,
                    fit: BoxFit.cover,
                    semanticLabel: 'Foto ${report.category}',
                    errorBuilder: (_, error, stack) => const _DetailEmpty(
                      icon: Icons.broken_image_outlined,
                      text: 'Foto tidak tersedia di perangkat.',
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: _DetailSectionTitle('Linimasa pemulihan')),
              if (report.activities.isNotEmpty)
                Text(
                  '${report.activities.length} kegiatan',
                  style: _detailMuted,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (report.activities.isEmpty)
            const _DetailEmpty(
              icon: Icons.eco_outlined,
              text: 'Belum ada aktivitas pemulihan.',
            )
          else
            for (final activity
                in ([...report.activities]..sort(
                  (a, b) => (a['date'] as String? ?? '').compareTo(
                    b['date'] as String? ?? '',
                  ),
                )))
              _DetailActivityCard(activity: activity),
        ],
      ),
    ),
  );
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({
    required this.icon,
    required this.label,
    required this.accent,
    required this.tint,
    required this.border,
  });

  final IconData icon;
  final String label;
  final Color accent, tint, border;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ),
      ],
    ),
  );
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: AppColors.green),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _detailMuted),
            const SizedBox(height: 3),
            child,
          ],
        ),
      ),
    ],
  );
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: -.1,
      color: AppColors.ink,
    ),
  );
}

class _DetailEmpty extends StatelessWidget {
  const _DetailEmpty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.mintSoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.line),
    ),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.green),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: _detailBody)),
      ],
    ),
  );
}

class _DetailActivityCard extends StatelessWidget {
  const _DetailActivityCard({required this.activity});

  final Map<String, dynamic> activity;

  @override
  Widget build(BuildContext context) {
    final date = activity['date'] as String? ?? '';
    final type = activity['type'] as String? ?? 'Pemulihan';
    final note = activity['note'] as String? ?? '';
    final quantity = activity['quantity'];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  size: 19,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(date, style: _detailMuted),
                  ],
                ),
              ),
              if (quantity != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mintSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$quantity',
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(note, style: _detailBody),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (phase, label) in [
                ('before', 'Sebelum'),
                ('after', 'Sesudah'),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: phase == 'after' ? 5 : 0,
                      right: phase == 'before' ? 5 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: activity['${phase}_local'] != null
                              ? Image.file(
                                  File(activity['${phase}_local'] as String),
                                  height: 120,
                                  width: double.infinity,
                                  cacheWidth: 600,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Foto $label pemulihan',
                                  errorBuilder: (_, error, stack) =>
                                      _DetailPhotoPlaceholder(label: label),
                                )
                              : _DetailPhotoPlaceholder(label: label),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailPhotoPlaceholder extends StatelessWidget {
  const _DetailPhotoPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: 120,
    decoration: BoxDecoration(
      color: AppColors.mintSoft,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.line),
    ),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.image_outlined, size: 20, color: AppColors.muted),
          const SizedBox(height: 4),
          Text(
            'Foto $label\nbelum tersedia',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 10.5,
              height: 1.35,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class RiskMap extends StatefulWidget {
  const RiskMap({
    super.key,
    required this.reports,
    this.loadTiles = true,
    this.onCreate,
  });

  final List<Report> reports;
  final bool loadTiles;
  final VoidCallback? onCreate;

  @override
  State<RiskMap> createState() => _RiskMapState();
}

class _RiskMapState extends State<RiskMap> {
  final _controller = MapController();
  int? _levelFilter;
  String? _selectedId;
  late bool _tilesOn = widget.loadTiles;
  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _connection;

  @override
  void initState() {
    super.initState();
    try {
      Connectivity().checkConnectivity().then((results) {
        if (mounted) setState(() => _online = _hasNetwork(results));
      }, onError: (_) {});
      _connection = Connectivity().onConnectivityChanged.listen((results) {
        if (mounted) setState(() => _online = _hasNetwork(results));
      }, onError: (_) {});
    } catch (_) {
      // Keep the last known status if the platform channel is unavailable.
    }
  }

  List<Report> get _visibleReports => _levelFilter == null
      ? widget.reports
      : [
          for (final report in widget.reports)
            if (report.danger == _levelFilter) report,
        ];

  int _countOf(int level) =>
      widget.reports.where((report) => report.danger == level).length;

  void _fitAll() {
    final visible = _visibleReports;
    if (visible.isEmpty) return;
    try {
      _controller.fitCamera(
        CameraFit.coordinates(
          coordinates: [
            for (final report in visible)
              LatLng(report.latitude, report.longitude),
          ],
          padding: const EdgeInsets.all(64),
          maxZoom: 15,
        ),
      );
    } catch (_) {
      // The map may not be attached yet; the initial fit already covers it.
    }
  }

  void _zoomBy(double delta) {
    try {
      final camera = _controller.camera;
      _controller.move(camera.center, (camera.zoom + delta).clamp(3.0, 18.0));
    } catch (_) {
      // Ignore taps fired before the map is ready.
    }
  }

  void _selectLevel(int? level) {
    setState(() {
      _levelFilter = level;
      _selectedId = null;
    });
    _fitAll();
  }

  void _open(Report report) {
    setState(() => _selectedId = report.id);
    showReportDetail(context, report);
  }

  Future<void> _showFilterSheet() async {
    final picked = await showModalBottomSheet<int?>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Saring tingkat risiko',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final level in const <int?>[null, 1, 2, 3])
              ListTile(
                leading: level == null
                    ? const Icon(Icons.layers_outlined, color: AppColors.muted)
                    : Icon(Icons.location_on, color: riskColor(level)),
                title: Text(
                  level == null
                      ? 'Semua tingkat'
                      : '${_levelStyle(level).label} · ${_countOf(level)} lokasi',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: _levelFilter == level
                    ? const Icon(Icons.check_rounded, color: AppColors.green)
                    : null,
                onTap: () => Navigator.of(context).pop(level ?? 0),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    // Null means the sheet was dismissed; "Semua tingkat" returns 0.
    if (!mounted || picked == null) return;
    _selectLevel(picked == 0 ? null : picked);
  }

  @override
  void dispose() {
    _connection?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final top = MediaQuery.paddingOf(context).top;
              final heroHeight = AppHero.heightFor(constraints.maxWidth);
              final sheetTop = heroHeight - AppHero.sheetOverlap;
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: heroHeight,
                    child: _MapHero(
                      topInset: top,
                      count: widget.reports.length,
                      online: _online,
                    ),
                  ),
                  Positioned(
                    top: sheetTop,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _sheet(context),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppHero.sheetRadius),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _InfoBanner(
                leading: const _InfoGlyph(),
                message: _tilesOn
                    ? 'Latar peta butuh internet. Saat offline, pin tetap tampil.'
                    : 'Latar peta disembunyikan. Pin tetap tampil dan bisa dibuka.',
              ),
              const SizedBox(height: 14),
              _LegendRow(
                countOf: _countOf,
                selected: _levelFilter,
                onSelect: _selectLevel,
              ),
              if (widget.reports.isEmpty) ...[
                const SizedBox(height: 12),
                _InfoBanner(
                  leading: Image.asset(
                    _MapAssets.iconFolder,
                    width: 17,
                    height: 17,
                    fit: BoxFit.contain,
                  ),
                  message:
                      'Belum ada lokasi tersimpan. Buat laporan atau tunggu sinkronisasi.',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _mapCard(context),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _ActionRow(
            filterActive: _levelFilter != null,
            filterLabel: _levelFilter == null
                ? 'Filter'
                : _levelStyle(_levelFilter!).label,
            onFilter: _showFilterSheet,
            onCreate: widget.onCreate,
          ),
        ),
        const SizedBox(height: 14),
      ],
    ),
  );

  Widget _mapCard(BuildContext context) {
    final visible = _visibleReports;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: _cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: widget.reports.isEmpty
                      ? const LatLng(-2.1316, 106.1169)
                      : LatLng(
                          widget.reports.first.latitude,
                          widget.reports.first.longitude,
                        ),
                  initialZoom: 12,
                  initialCameraFit: widget.reports.length > 1
                      ? CameraFit.coordinates(
                          coordinates: [
                            for (final report in widget.reports)
                              LatLng(report.latitude, report.longitude),
                          ],
                          padding: const EdgeInsets.all(56),
                          maxZoom: 14,
                        )
                      : null,
                  backgroundColor: const Color(0xFFE7EDE6),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  if (_tilesOn && widget.loadTiles)
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.pulih.app',
                    ),
                  MarkerLayer(
                    markers: [
                      for (final report in visible)
                        Marker(
                          point: LatLng(report.latitude, report.longitude),
                          width: 48,
                          height: 56,
                          alignment: Alignment.topCenter,
                          child: _RiskPin(
                            report: report,
                            selected: _selectedId == report.id,
                            onTap: () => _open(report),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: Column(
                children: [
                  if (widget.loadTiles) ...[
                    _MapButton(
                      asset: _MapAssets.iconLayers,
                      label: _tilesOn
                          ? 'Sembunyikan latar peta'
                          : 'Tampilkan latar peta',
                      active: _tilesOn,
                      onTap: () => setState(() => _tilesOn = !_tilesOn),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _MapButton(
                    asset: _MapAssets.iconLocate,
                    label: 'Pusatkan ke semua laporan',
                    onTap: _fitAll,
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: 36,
              child: _ZoomButtons(
                onIn: () => _zoomBy(1),
                onOut: () => _zoomBy(-1),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    '© OpenStreetMap contributors · openstreetmap.org/copyright',
                    style: TextStyle(fontSize: 8.5, color: AppColors.muted),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapHero extends StatelessWidget {
  const _MapHero({
    required this.topInset,
    required this.count,
    required this.online,
  });

  final double topInset;
  final int count;
  final bool online;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(_MapAssets.hero, fit: BoxFit.cover),
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [
                const Color(0xFF00301F).withValues(alpha: 0.22),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
      Positioned(
        top: topInset + 12,
        right: 16,
        child: _ConnectionChip(online: online),
      ),
      Positioned(
        left: 22,
        right: 22,
        top: topInset + AppHero.textTop,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Image.asset(
                _MapAssets.decoSprout,
                width: 31,
                height: 25,
                fit: BoxFit.contain,
                color: const Color(0xFFC9F5DA),
                colorBlendMode: BlendMode.srcIn,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peta risiko · $count lokasi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: AppHero.subtitleGap),
                  Text(
                    'Laporan terverifikasi & menunggu.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFFE2F7EA).withValues(alpha: 0.94),
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ConnectionChip extends StatelessWidget {
  const _ConnectionChip({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) => Semantics(
    label: online ? 'Status: online' : 'Status: offline',
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            size: 14,
            color: online ? AppColors.greenDark : AppColors.muted,
          ),
          const SizedBox(width: 5),
          Text(
            online ? 'Online' : 'Offline',
            style: TextStyle(
              color: online ? AppColors.greenDark : AppColors.muted,
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.leading, required this.message});

  final Widget leading;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(13, 10, 12, 10),
    decoration: BoxDecoration(
      color: const Color(0xFFE3F3E9),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFCDE7D8)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 17, height: 17, child: Center(child: leading)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFF17583E),
              fontSize: 12.5,
              height: 1.4,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ],
    ),
  );
}

class _InfoGlyph extends StatelessWidget {
  const _InfoGlyph();

  @override
  Widget build(BuildContext context) => Container(
    width: 17,
    height: 17,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xFF0A7E53), width: 1.4),
    ),
    child: const Text(
      'i',
      style: TextStyle(
        color: Color(0xFF0A7E53),
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.countOf,
    required this.selected,
    required this.onSelect,
  });

  final int Function(int level) countOf;
  final int? selected;
  final void Function(int? level) onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final level in const [1, 2, 3]) ...[
        if (level != 1) const SizedBox(width: 9),
        Expanded(
          child: _RiskPill(
            level: level,
            count: countOf(level),
            selected: selected == level,
            onTap: () => onSelect(selected == level ? null : level),
          ),
        ),
      ],
    ],
  );
}

class _RiskPill extends StatelessWidget {
  const _RiskPill({
    required this.level,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final int level;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _levelStyle(level);
    final accent = riskColor(level);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Risiko ${style.label}, $count lokasi',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: style.tint,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? accent : Colors.white.withValues(alpha: 0.95),
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.24),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : _cardShadow,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on, color: accent, size: 17),
                const SizedBox(width: 5),
                Text(
                  '$count ${style.label}',
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RiskPin extends StatelessWidget {
  const _RiskPin({
    required this.report,
    required this.selected,
    required this.onTap,
  });

  final Report report;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = riskColor(report.danger);
    return Semantics(
      button: true,
      label: '${report.category}, bahaya ${report.danger}, ${report.status}',
      child: Tooltip(
        message: '${report.category} · Bahaya ${report.danger}',
        child: InkResponse(
          key: ValueKey('pin-${report.id}'),
          onTap: onTap,
          radius: 28,
          containedInkWell: false,
          child: Transform.scale(
            scale: selected ? 1.12 : 1.0,
            alignment: Alignment.bottomCenter,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Icon(
                  Icons.place_rounded,
                  size: 50,
                  color: accent,
                  shadows: const [
                    Shadow(
                      color: Color(0x4D00291B),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                Positioned(
                  top: 10,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      '${report.danger}',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.asset,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String asset;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: active ? AppColors.mint : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? AppColors.green.withValues(alpha: 0.35)
                  : AppColors.line,
            ),
            boxShadow: _controlShadow,
          ),
          child: Center(
            child: Image.asset(
              asset,
              width: 19,
              height: 19,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    ),
  );
}

class _ZoomButtons extends StatelessWidget {
  const _ZoomButtons({required this.onIn, required this.onOut});

  final VoidCallback onIn;
  final VoidCallback onOut;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: _controlShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ZoomButton(icon: Icons.add, label: 'Perbesar peta', onTap: onIn),
          Container(width: 40, height: 1, color: AppColors.line),
          _ZoomButton(icon: Icons.remove, label: 'Perkecil peta', onTap: onOut),
        ],
      ),
    ),
  );
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 19, color: AppColors.ink),
        ),
      ),
    ),
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.filterActive,
    required this.filterLabel,
    required this.onFilter,
    required this.onCreate,
  });

  final bool filterActive;
  final String filterLabel;
  final VoidCallback onFilter;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Material(
          color: Colors.white,
          shape: StadiumBorder(
            side: BorderSide(
              color: filterActive ? AppColors.green : AppColors.line,
              width: filterActive ? 1.4 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onFilter,
            child: SizedBox(
              height: 46,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    _MapAssets.iconFilter,
                    width: 16,
                    height: 16,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      filterLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (onCreate != null) ...[
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: Material(
            color: AppColors.greenDark,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onCreate,
              child: const SizedBox(
                height: 46,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 19),
                    SizedBox(width: 6),
                    Text(
                      'Buat Laporan',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
