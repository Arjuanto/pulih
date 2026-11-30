import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'report_store.dart';
import 'risk_map.dart';

abstract final class _HistoryAssets {
  static const hero = 'assets/images/history/hero.png';
  static const empty = 'assets/images/history/empty.png';
  static const iconOffline = 'assets/images/history/icon_offline.png';
  static const iconList = 'assets/images/history/icon_list.png';
  static const iconClock = 'assets/images/history/icon_clock.png';
  static const iconVerified = 'assets/images/history/icon_verified.png';
  static const iconRejected = 'assets/images/history/icon_rejected.png';
  static const iconDocument = 'assets/images/history/icon_document.png';
  static const iconCalendar = 'assets/images/history/icon_calendar.png';
  static const iconPin = 'assets/images/history/icon_pin.png';
  static const iconCamera = 'assets/images/history/icon_camera.png';
}

const _cardShadow = [
  BoxShadow(color: Color(0x0F174B39), blurRadius: 20, offset: Offset(0, 8)),
];

/// Riwayat tab styled after the supplied `assets-riwayat-page.png` sheet.
class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    required this.reports,
    required this.syncMessage,
    required this.onRefresh,
    this.onCreate,
    this.onDelete,
    this.onEdit,
  });

  final Future<List<Report>> reports;
  final String syncMessage;
  final Future<void> Function() onRefresh;
  final VoidCallback? onCreate;
  final Future<bool> Function(Report)? onDelete;
  final void Function(Report)? onEdit;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _scrollController = ScrollController();
  String? _filter;
  bool _overHero = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    final width = MediaQuery.sizeOf(context).width;
    final threshold = AppHero.statusBarSwitchOffset(width > 540 ? 540 : width);
    final overHero = _scrollController.offset < threshold;
    if (overHero != _overHero) {
      setState(() => _overHero = overHero);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleFilter(String status) {
    setState(() => _filter = _filter == status ? null : status);
  }

  void _resetFilter() => setState(() => _filter = null);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Report>>(
    future: widget.reports,
    builder: (context, snapshot) {
      final reports = snapshot.data ?? const <Report>[];
      final visible = reports.where((r) => r.syncStatus != 'deleted').toList();
      final filtered = _filter == null
          ? visible
          : [
              for (final report in visible)
                if (report.status == _filter) report,
            ];
      final countLabel = snapshot.hasError
          ? 'Gagal memuat'
          : snapshot.hasData
          ? '${visible.length} laporan'
          : 'Memuat';

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value:
            (_overHero ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.white,
                  systemNavigationBarIconBrightness: Brightness.dark,
                ),
        child: Container(
          color: AppColors.background,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: RefreshIndicator(
                color: AppColors.green,
                backgroundColor: Colors.white,
                onRefresh: widget.onRefresh,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _HistoryHero(countLabel: countLabel),
                          Transform.translate(
                            offset: const Offset(0, -18),
                            child: _Sheet(
                              child: snapshot.hasError
                                  ? _ErrorCard(onRetry: widget.onRefresh)
                                  : !snapshot.hasData
                                  ? const _LoadingCard()
                                  : _HistoryContent(
                                      reports: visible,
                                      filtered: filtered,
                                      filter: _filter,
                                      syncMessage: widget.syncMessage,
                                      onFilter: _toggleFilter,
                                      onResetFilter: _resetFilter,
                                      onCreate: widget.onCreate,
                                      onDelete: widget.onDelete,
                                      onEdit: widget.onEdit,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HistoryHero extends StatelessWidget {
  const _HistoryHero({required this.countLabel});

  final String countLabel;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final heroHeight = AppHero.heightFor(constraints.maxWidth);
        return SizedBox(
          height: heroHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF067A4C)),
              Image.asset(
                _HistoryAssets.hero,
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [
                        const Color(0xFF00301F).withValues(alpha: 0.24),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        const Color(0xFF00301F).withValues(alpha: 0.34),
                        const Color(0xFF00301F).withValues(alpha: 0),
                      ],
                      stops: const [0, 0.62],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top + 12,
                right: 16,
                child: _CountChip(label: countLabel),
              ),
              Positioned(
                top: top + AppHero.textTop,
                left: 22,
                right: 22,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Image.asset(
                        _HistoryAssets.iconList,
                        width: 29,
                        height: 24,
                        fit: BoxFit.contain,
                        color: const Color(0xFFC9F5DA),
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Riwayat laporan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          SizedBox(height: AppHero.subtitleGap),
                          Text(
                            'Semua laporan Anda',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFE2F7EA),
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
          ),
        );
      },
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white),
      boxShadow: const [
        BoxShadow(
          color: Color(0x26003A25),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          _HistoryAssets.iconList,
          width: 15,
          height: 15,
          fit: BoxFit.contain,
          color: AppColors.greenDark,
          colorBlendMode: BlendMode.srcIn,
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.greenDark,
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppHero.sheetRadius),
      ),
    ),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
    child: child,
  );
}

class _HistoryContent extends StatelessWidget {
  const _HistoryContent({
    required this.reports,
    required this.filtered,
    required this.filter,
    required this.syncMessage,
    required this.onFilter,
    required this.onResetFilter,
    required this.onCreate,
    this.onDelete,
    this.onEdit,
  });

  final List<Report> reports;
  final List<Report> filtered;
  final String? filter;
  final String syncMessage;
  final ValueChanged<String> onFilter;
  final VoidCallback onResetFilter;
  final VoidCallback? onCreate;
  final Future<bool> Function(Report)? onDelete;
  final void Function(Report)? onEdit;

  int _countOf(String status) =>
      reports.where((report) => report.status == status).length;

  @override
  Widget build(BuildContext context) {
    final allEmpty = reports.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SyncBanner(message: syncMessage),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text('Laporan saya', style: AppText.sectionTitle),
            ),
            if (filter != null)
              TextButton(
                key: const ValueKey('history-filter-all'),
                onPressed: onResetFilter,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.green,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Tampilkan semua'),
              )
            else
              Text(
                '${reports.length} total',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatusPill(
                key: const ValueKey('history-filter-terverifikasi'),
                status: 'terverifikasi',
                count: _countOf('terverifikasi'),
                selected: filter == 'terverifikasi',
                onTap: () => onFilter('terverifikasi'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatusPill(
                key: const ValueKey('history-filter-menunggu'),
                status: 'menunggu',
                count: _countOf('menunggu'),
                selected: filter == 'menunggu',
                onTap: () => onFilter('menunggu'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatusPill(
                key: const ValueKey('history-filter-ditolak'),
                status: 'ditolak',
                count: _countOf('ditolak'),
                selected: filter == 'ditolak',
                onTap: () => onFilter('ditolak'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (allEmpty)
          _EmptyHistory(onCreate: onCreate)
        else if (filtered.isEmpty)
          _FilteredEmpty(filter: filter!, onReset: onResetFilter)
        else
          for (var i = 0; i < filtered.length; i++) ...[
            _ReportCard(
              report: filtered[i],
              onDelete: onDelete,
              onEdit: onEdit,
            ),
            if (i < filtered.length - 1) const SizedBox(height: 10),
          ],
        const SizedBox(height: 20),
      ],
    );
  }
}

class _SyncBanner extends StatelessWidget {
  const _SyncBanner({required this.message});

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
        Image.asset(
          _HistoryAssets.iconOffline,
          width: 19,
          height: 19,
          fit: BoxFit.contain,
        ),
        const SizedBox(width: 9),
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

class _StatusStyle {
  const _StatusStyle({
    required this.label,
    required this.accent,
    required this.tint,
    required this.border,
    required this.icon,
  });

  final String label;
  final Color accent;
  final Color tint;
  final Color border;
  final String icon;
}

_StatusStyle _statusStyle(String status) => switch (status) {
  'terverifikasi' => const _StatusStyle(
    label: 'Terverifikasi',
    accent: Color(0xFF0A7E53),
    tint: Color(0xFFE7F7EF),
    border: Color(0xFFCDEBDC),
    icon: _HistoryAssets.iconVerified,
  ),
  'ditolak' => const _StatusStyle(
    label: 'Ditolak',
    accent: Color(0xFFB3403A),
    tint: Color(0xFFFDECEC),
    border: Color(0xFFF6D3D3),
    icon: _HistoryAssets.iconRejected,
  ),
  _ => const _StatusStyle(
    label: 'Menunggu',
    accent: Color(0xFFA66A12),
    tint: Color(0xFFFDF5E3),
    border: Color(0xFFF3E2BD),
    icon: _HistoryAssets.iconClock,
  ),
};

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    super.key,
    required this.status,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String status;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(status);
    return Semantics(
      button: true,
      selected: selected,
      label: '${style.label}, $count laporan',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: style.tint,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? style.accent
                  : Colors.white.withValues(alpha: 0.95),
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: style.accent.withValues(alpha: 0.24),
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
                Image.asset(
                  style.icon,
                  width: 16,
                  height: 16,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 5),
                Text(
                  '$count ${style.label}',
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 11.5,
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

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      boxShadow: _cardShadow,
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 200,
            child: Image.asset(
              _HistoryAssets.empty,
              fit: BoxFit.contain,
              semanticLabel:
                  'Ilustrasi papan laporan dengan kaca pembesar di hutan',
            ),
          ),
          const Text(
            'Belum ada laporan',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 17,
              height: 1.25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Laporan yang Anda kirim akan tersimpan di sini, bahkan saat offline.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (onCreate != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Buat laporan'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.greenDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _FilteredEmpty extends StatelessWidget {
  const _FilteredEmpty({required this.filter, required this.onReset});

  final String filter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(filter);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: _cardShadow,
      ),
      child: Column(
        children: [
          Image.asset(
            _HistoryAssets.iconDocument,
            width: 34,
            height: 34,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 10),
          Text(
            'Belum ada laporan ${style.label.toLowerCase()}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Laporan dengan status ini akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 11.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            key: const ValueKey('history-filter-empty-reset'),
            onPressed: onReset,
            child: const Text('Tampilkan semua'),
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, this.onDelete, this.onEdit});

  final Report report;
  final Future<bool> Function(Report)? onDelete;
  final void Function(Report)? onEdit;

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus laporan?'),
        content: const Text(
          'Laporan ini akan dihapus dan tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) await onDelete!(report);
  }

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(report.status);
    return Container(
      key: ValueKey('history-report-${report.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: _cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showReportDetail(context, report),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 14, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        report.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 15.5,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusBadge(style: style),
                    if (onEdit != null && report.status == 'menunggu')
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        tooltip: 'Edit laporan',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        onPressed: () => onEdit!(report),
                      ),
                    if (onDelete != null && report.status == 'menunggu')
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        tooltip: 'Hapus laporan',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        onPressed: () => _confirmDelete(context),
                      ),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Image.asset(
                      _HistoryAssets.iconCalendar,
                      width: 14,
                      height: 14,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _formatDate(report.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF687B72),
                          fontSize: 11,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Image.asset(
                      _HistoryAssets.iconCamera,
                      width: 15,
                      height: 15,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${report.photos.length} foto',
                      style: const TextStyle(
                        color: Color(0xFF687B72),
                        fontSize: 11,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (report.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    report.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 9),
                Container(height: 1, color: AppColors.line),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Image.asset(
                      _HistoryAssets.iconPin,
                      width: 14,
                      height: 14,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${report.latitude.toStringAsFixed(5)}, '
                        '${report.longitude.toStringAsFixed(5)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF687B72),
                          fontSize: 10.5,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SyncChip(syncStatus: report.syncStatus),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF9AA8A1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.style});

  final _StatusStyle style;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: style.tint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(style.icon, width: 13, height: 13, fit: BoxFit.contain),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              color: style.accent,
              fontSize: 10.5,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SyncChip extends StatelessWidget {
  const _SyncChip({required this.syncStatus});

  final String syncStatus;

  @override
  Widget build(BuildContext context) {
    final (label, color, tint, icon, asset) = switch (syncStatus) {
      'synced' => (
        'Tersinkron',
        const Color(0xFF0A7E53),
        const Color(0xFFE7F7EF),
        Icons.cloud_done_outlined,
        null,
      ),
      'deleted' => (
        'Dihapus di server',
        const Color(0xFFB3403A),
        const Color(0xFFFDECEC),
        Icons.cloud_off_outlined,
        null,
      ),
      _ => (
        'Tersimpan lokal',
        const Color(0xFFA66A12),
        const Color(0xFFFDF5E3),
        null,
        _HistoryAssets.iconOffline,
      ),
    };
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (asset != null)
              Image.asset(
                asset,
                width: 12,
                height: 12,
                fit: BoxFit.contain,
                color: color,
                colorBlendMode: BlendMode.srcIn,
              )
            else
              Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 9.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 320,
    child: Center(child: CircularProgressIndicator(color: AppColors.green)),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: _cardShadow,
    ),
    child: Column(
      children: [
        Image.asset(
          _HistoryAssets.iconOffline,
          width: 40,
          height: 40,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 12),
        const Text(
          'Riwayat belum dapat dibaca.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Data tidak dihapus. Periksa penyimpanan lalu coba lagi.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 11.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime value) {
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
  final date = value.toLocal();
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.day} ${months[date.month - 1]} ${date.year} · $hour:$minute';
}
