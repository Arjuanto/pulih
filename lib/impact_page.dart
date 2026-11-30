import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'report_store.dart';

abstract final class _ImpactAssets {
  static const artVerified = 'assets/images/impact/art_verified.png';
  static const artRecovered = 'assets/images/impact/art_recovered.png';
  static const artSeedlings = 'assets/images/impact/art_seedlings.png';
  static const iconLeaf = 'assets/images/impact/icon_leaf.png';
  static const iconClipboard = 'assets/images/impact/icon_clipboard.png';
  static const iconTrees = 'assets/images/impact/icon_trees.png';
  static const iconChart = 'assets/images/impact/icon_chart.png';
  static const iconRefresh = 'assets/images/impact/icon_refresh.png';
  static const iconInfo = 'assets/images/impact/icon_info.png';
  static const iconShield = 'assets/images/impact/icon_shield.png';
  static const iconClock = 'assets/images/impact/icon_clock.png';
  static const iconCloudOff = 'assets/images/impact/icon_cloud_off.png';
  static const iconRecycle = 'assets/images/impact/icon_recycle.png';
  static const decoTree = 'assets/images/impact/deco_tree.png';
  static const decoSprout = 'assets/images/impact/deco_sprout.png';
  static const decoHills = 'assets/images/impact/deco_hills.png';
  static const decoBush = 'assets/images/impact/deco_bush.png';
  static const decoCloudBig = 'assets/images/impact/deco_cloud_big.png';
  static const decoCloudSmall = 'assets/images/impact/deco_cloud_small.png';
}

const _cardShadow = [
  BoxShadow(color: Color(0x0F174B39), blurRadius: 20, offset: Offset(0, 8)),
];

const _softShadow = [
  BoxShadow(color: Color(0x0A174B39), blurRadius: 12, offset: Offset(0, 4)),
];

/// Dampak tab styled after `assets/images/assets-dampak-page.png`.
class ImpactPage extends StatefulWidget {
  const ImpactPage({super.key, required this.summary, required this.onRefresh});

  final Future<ImpactSummary> summary;
  final Future<void> Function() onRefresh;

  @override
  State<ImpactPage> createState() => _ImpactPageState();
}

class _ImpactPageState extends State<ImpactPage> {
  final _scrollController = ScrollController();
  bool _overHero = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  double _heroHeight(BuildContext context) {
    final width = math.min(MediaQuery.sizeOf(context).width, 540.0);
    // Use the shared hero geometry so the content sheet starts at the same
    // offset as Beranda, Peta, and Riwayat.
    return AppHero.heightFor(width);
  }

  void _handleScroll() {
    final threshold = _heroHeight(context) - AppHero.sheetOverlap;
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

  @override
  Widget build(BuildContext context) => FutureBuilder<ImpactSummary>(
    future: widget.summary,
    builder: (context, snapshot) {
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
                          _ImpactHero(
                            height: _heroHeight(context),
                            scroll: _scrollController,
                          ),
                          Transform.translate(
                            offset: const Offset(0, -AppHero.sheetOverlap),
                            child: _Sheet(
                              child: snapshot.hasError
                                  ? _ErrorContent(onRetry: widget.onRefresh)
                                  : !snapshot.hasData
                                  ? const _LoadingContent()
                                  : _ImpactContent(
                                      summary: snapshot.data!,
                                      onRefresh: widget.onRefresh,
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

/// Layered hero assembled from the decorations on the Dampak sheet.
///
/// The composition is designed on a 411dp reference width; every offset and
/// size is multiplied by [scale] so the artwork keeps its proportions on wider
/// screens. Bottom-anchored pieces stay planted at the sheet edge.
class _ImpactHero extends StatelessWidget {
  const _ImpactHero({required this.height, required this.scroll});

  final double height;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / 411;
          final textWidth = math.min(constraints.maxWidth * 0.62, 300.0);

          Widget art(
            String asset, {
            double? left,
            double? top,
            double? bottom,
            required double width,
            double opacity = 1,
          }) => Positioned(
            left: left == null ? null : left * scale,
            top: top == null ? null : top * scale,
            bottom: bottom == null ? null : bottom * scale,
            width: width * scale,
            child: Opacity(
              opacity: opacity,
              child: Image.asset(asset, fit: BoxFit.contain),
            ),
          );

          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF046B44),
                      Color(0xFF0A8459),
                      Color(0xFF0C8C5B),
                    ],
                  ),
                ),
              ),
              art(
                _ImpactAssets.decoHills,
                left: -60,
                bottom: 4,
                width: 525,
                opacity: 0.45,
              ),
              art(_ImpactAssets.decoHills, left: -20, bottom: -8, width: 470),
              art(
                _ImpactAssets.decoBush,
                left: -15,
                bottom: -3,
                width: 110,
                opacity: 0.9,
              ),
              art(
                _ImpactAssets.decoCloudBig,
                left: 125,
                top: 24,
                width: 95,
                opacity: 0.5,
              ),
              art(
                _ImpactAssets.decoCloudSmall,
                left: 305,
                top: 16,
                width: 58,
                opacity: 0.4,
              ),
              Positioned(
                left: 268 * scale,
                top: 12 * scale,
                width: 70 * scale,
                height: 70 * scale,
                child: Opacity(
                  opacity: 0.28,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                    child: Image.asset(
                      _ImpactAssets.iconRecycle,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              art(_ImpactAssets.decoTree, left: 298, bottom: -10, width: 109),
              art(_ImpactAssets.decoSprout, left: 266, bottom: -8, width: 66),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        const Color(0xFF00301F).withValues(alpha: 0.55),
                        const Color(0xFF00301F).withValues(alpha: 0.24),
                        const Color(0xFF00301F).withValues(alpha: 0),
                      ],
                      stops: const [0, 0.45, 0.78],
                    ),
                  ),
                ),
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
              Positioned(
                top: top + AppHero.textTopTwoLine,
                left: 22,
                child: AnimatedBuilder(
                  animation: scroll,
                  builder: (context, child) {
                    // Fade the copy as it slides under the status bar; otherwise
                    // white text collides with the white status bar icons.
                    final offset = scroll.hasClients ? scroll.offset : 0.0;
                    final fade = (1 - offset / 24).clamp(0.0, 1.0);
                    return Opacity(opacity: fade, child: child);
                  },
                  child: SizedBox(
                    width: textWidth,
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dampak yang\ntercatat',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: AppHero.subtitleGap),
                        Text(
                          'Dihitung dari data terverifikasi.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFFDDF6E7),
                            fontSize: 12.3,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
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
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: child,
  );
}

class _ImpactContent extends StatelessWidget {
  const _ImpactContent({required this.summary, required this.onRefresh});

  final ImpactSummary summary;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SyncBanner(message: _syncMessage(summary), onRefresh: onRefresh),
        const SizedBox(height: 11),
        _MetricCard(
          id: 'verified',
          value: summary.verified,
          label: 'Laporan terverifikasi',
          description: 'Laporan yang sudah divalidasi oleh admin.',
          icon: _ImpactAssets.iconClipboard,
          art: _ImpactAssets.artVerified,
          gradient: const [Color(0xFFF3FBF6), Color(0xFFE3F6EA)],
        ),
        const SizedBox(height: 9),
        _MetricCard(
          id: 'recovered',
          value: summary.recovered,
          label: 'Lokasi dipulihkan',
          description: 'Titik lahan yang telah berhasil dipulihkan.',
          icon: _ImpactAssets.iconTrees,
          art: _ImpactAssets.artRecovered,
          gradient: const [Color(0xFFF3FBFD), Color(0xFFDFF3FC)],
        ),
        const SizedBox(height: 9),
        _MetricCard(
          id: 'seedlings',
          value: summary.seedlings,
          label: 'Bibit tertanam',
          description:
              'Jumlah bibit yang telah ditanam dari kegiatan pemulihan.',
          icon: _ImpactAssets.iconLeaf,
          art: _ImpactAssets.artSeedlings,
          gradient: const [Color(0xFFFFFCF3), Color(0xFFFDF2D9)],
        ),
        const SizedBox(height: 12),
        _SummaryCard(summary: summary),
        const SizedBox(height: 20),
      ],
    );
  }
}

String _syncMessage(ImpactSummary summary) {
  final updated = DateTime.tryParse(summary.updatedAt ?? '')?.toLocal();
  if (updated == null) return 'Belum pernah tersinkron.';
  final hour = updated.hour.toString().padLeft(2, '0');
  final minute = updated.minute.toString().padLeft(2, '0');
  return 'Data per ${updated.day}/${updated.month}/${updated.year} · $hour:$minute';
}

class _SyncBanner extends StatelessWidget {
  const _SyncBanner({required this.message, required this.onRefresh});

  final String message;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.textScalerOf(context).scale(12.2) > 17;
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 6, 8, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F7EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCFEAD9)),
      ),
      child: Row(
        children: [
          Image.asset(
            _ImpactAssets.iconInfo,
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
                fontSize: 12.2,
                height: 1.35,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (compact)
            IconButton(
              tooltip: 'Perbarui data',
              onPressed: onRefresh,
              icon: Image.asset(
                _ImpactAssets.iconRefresh,
                width: 18,
                height: 18,
                fit: BoxFit.contain,
              ),
            )
          else
            TextButton.icon(
              onPressed: onRefresh,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.greenDark,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
              icon: Image.asset(
                _ImpactAssets.iconRefresh,
                width: 15,
                height: 15,
                fit: BoxFit.contain,
              ),
              label: const Text('Perbarui data'),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.id,
    required this.value,
    required this.label,
    required this.description,
    required this.icon,
    required this.art,
    required this.gradient,
  });

  final String id;
  final int value;
  final String label;
  final String description;
  final String icon;
  final String art;
  final List<Color> gradient;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
      boxShadow: _cardShadow,
    ),
    padding: const EdgeInsets.fromLTRB(12, 13, 10, 13),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final artWidth = math.min(140.0, constraints.maxWidth * 0.34);
        return Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
                boxShadow: _softShadow,
              ),
              child: Center(
                child: Image.asset(
                  icon,
                  width: 25,
                  height: 25,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$value',
                    key: ValueKey('impact-page-$id-value'),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 30,
                      height: 1.02,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10.7,
                      height: 1.42,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: artWidth,
              height: 76,
              child: Image.asset(art, fit: BoxFit.contain),
            ),
          ],
        );
      },
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final ImpactSummary summary;

  bool get _hasData =>
      summary.verified > 0 || summary.recovered > 0 || summary.seedlings > 0;

  String get _summaryText {
    if (!_hasData) {
      return 'Belum ada data dampak yang dapat ditampilkan.';
    }
    return '${summary.verified} laporan terverifikasi · '
        '${summary.recovered} lokasi pulih · '
        '${summary.seedlings} bibit.';
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white),
      boxShadow: _cardShadow,
    ),
    padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Image.asset(
              _ImpactAssets.iconChart,
              width: 20,
              height: 20,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Ringkasan Dampak',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 5,
              child: SizedBox(
                height: 72,
                child: CustomPaint(
                  painter: _SparklinePainter(active: _hasData),
                ),
              ),
            ),
            Container(width: 1, height: 64, color: AppColors.line),
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  _summaryText,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.4,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        _LearnButton(summary: summary),
      ],
    ),
  );
}

class _LearnButton extends StatelessWidget {
  const _LearnButton({required this.summary});

  final ImpactSummary summary;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: () => _showLearnSheet(context),
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F7EE),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD5EEDF)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.menu_book_rounded, size: 19, color: AppColors.greenDark),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Pelajari dampak pemulihan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.greenDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: AppColors.greenDark,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showLearnSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => const _LearnSheet(),
    );

class _LearnSheet extends StatelessWidget {
  const _LearnSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                _ImpactAssets.iconLeaf,
                width: 26,
                height: 26,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Dampak pemulihan',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Ringkasan hanya menghitung dampak yang sudah terverifikasi dan '
            'tersinkron, sehingga angkanya bisa berbeda dari jumlah laporan '
            'yang tersimpan di perangkat.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          const _LearnRow(
            icon: _ImpactAssets.iconShield,
            title: 'Laporan terverifikasi',
            description: 'Laporan yang sudah divalidasi oleh admin.',
          ),
          const _LearnRow(
            icon: _ImpactAssets.iconTrees,
            title: 'Lokasi dipulihkan',
            description: 'Titik lahan yang ditandai berhasil pulih oleh admin.',
          ),
          const _LearnRow(
            icon: _ImpactAssets.iconLeaf,
            title: 'Bibit tertanam',
            description:
                'Jumlah bibit dari kegiatan penanaman yang sudah tersinkron.',
          ),
          const _LearnRow(
            icon: _ImpactAssets.iconClock,
            title: 'Tidak dihitung',
            description:
                'Laporan menunggu, ditolak, terhapus, dan antrean offline.',
          ),
          const _LearnRow(
            icon: _ImpactAssets.iconCloudOff,
            title: 'Saat offline',
            description:
                'Angka yang tampil adalah hasil sinkron terakhir yang tersimpan.',
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.greenDark,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    ),
  );
}

class _LearnRow extends StatelessWidget {
  const _LearnRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final String icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: Image.asset(
              icon,
              width: 19,
              height: 19,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 12.8,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.active});

  final bool active;

  static const _points = [
    Offset(0.02, 0.82),
    Offset(0.15, 0.62),
    Offset(0.3, 0.68),
    Offset(0.44, 0.4),
    Offset(0.58, 0.52),
    Offset(0.72, 0.27),
    Offset(0.84, 0.34),
    Offset(0.97, 0.1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final points = [
      for (final point in _points)
        Offset(
          4 + point.dx * (size.width - 8),
          4 + point.dy * (size.height - 8),
        ),
    ];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      line.lineTo(points[i].dx, points[i].dy);
    }

    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    final strength = active ? 1.0 : 0.62;
    final green = const Color(0xFF0A8F52);
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            green.withValues(alpha: 0.24 * strength),
            green.withValues(alpha: 0.02 * strength),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    final stroke = Paint()
      ..color = green.withValues(alpha: active ? 0.95 : 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, stroke);

    for (final point in points) {
      canvas.drawCircle(
        point,
        3,
        Paint()..color = green.withValues(alpha: active ? 1 : 0.68),
      );
      canvas.drawCircle(
        point,
        1.3,
        Paint()..color = Colors.white.withValues(alpha: active ? 1 : 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.active != active;
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 320,
    child: Center(child: CircularProgressIndicator(color: AppColors.green)),
  );
}

class _ErrorContent extends StatelessWidget {
  const _ErrorContent({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 2),
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: _cardShadow,
    ),
    child: Column(
      children: [
        Image.asset(
          _ImpactAssets.iconCloudOff,
          width: 42,
          height: 42,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 12),
        const Text(
          'Ringkasan belum dapat dihitung.',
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
