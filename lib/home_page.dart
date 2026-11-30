import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_splash.dart';
import 'app_theme.dart';
import 'report_store.dart';
import 'risk_map.dart';

abstract final class _HomeAssets {
  static const hero = 'assets/images/home/hero.png';
  static const status = 'assets/images/home/icon_status.png';
  static const verified = 'assets/images/home/icon_verified.png';
  static const recovered = 'assets/images/home/icon_recovered.png';
  static const trees = 'assets/images/home/icon_trees.png';
  static const verifiedArt = 'assets/images/home/card_docs.png';
  static const recoveredArt = 'assets/images/home/card_hills.png';
  static const seedlingsArt = 'assets/images/home/card_seedling.png';
  static const emptyClipboard = 'assets/images/home/empty_clipboard.png';
  static const sprout = 'assets/images/home/sprout.png';
  static const safetyScene = 'assets/images/home/safety_scene.png';
  static const safetyShield = 'assets/images/home/safety_shield.png';
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.summary,
    required this.reports,
    required this.syncMessage,
    required this.onRefresh,
    required this.onImpact,
    this.onAdmin,
    this.onAbout,
    this.animateEntrance = true,
    this.onEntranceStarted,
  });

  final Future<ImpactSummary> summary;
  final Future<List<Report>> reports;
  final String syncMessage;
  final Future<void> Function() onRefresh;
  final VoidCallback onImpact;
  final VoidCallback? onAdmin;
  final VoidCallback? onAbout;

  /// Whether the hero and sheet should animate in. The first visit plays the
  /// entrance; returning to the tab later shows the content already in place,
  /// so switching tabs never feels like the page is reloading.
  final bool animateEntrance;

  /// Called once, when the entrance actually begins. Lets the parent remember
  /// that the first-visit animation has been used.
  final VoidCallback? onEntranceStarted;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  /// Total length of the Beranda entrance.
  ///
  /// The splash starts fading at 700 ms and is gone at 1150 ms, and it hands the
  /// content over at the same instant. Sizing the entrance to 450 ms means the
  /// page is fully settled exactly as the overlay finishes dissolving, so the
  /// two read as a single movement.
  static const _entranceDuration = Duration(milliseconds: 450);

  final _scrollController = ScrollController();
  bool _overHero = true;

  late final AnimationController _entrance;
  late final Animation<double> _heroFade;
  late final Animation<double> _heroScale;
  late final Animation<double> _sheetSlide;
  late final Animation<double> _sheetFade;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _entrance = AnimationController(vsync: this, duration: _entranceDuration);
    _heroFade = _interval(0, 190);
    _heroScale = _interval(0, 260);
    _sheetSlide = _interval(50, 280);
    _sheetFade = _interval(30, 230);
  }

  /// A slice of the entrance timeline, expressed in milliseconds.
  Animation<double> _interval(int beginMs, int endMs, {Curve? curve}) =>
      CurvedAnimation(
        parent: _entrance,
        curve: Interval(
          beginMs / _entranceDuration.inMilliseconds,
          endMs / _entranceDuration.inMilliseconds,
          curve: curve ?? AppMotion.curve,
        ),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    if (!widget.animateEntrance) {
      // Already seen this session: show the page fully settled.
      _entranceStarted = true;
      _entrance.value = 1;
      return;
    }
    // When a SplashGate is above us the content waits for its hand-over; when
    // the page is pumped on its own (tests) AppEntrance.allowed is true at once.
    if (!AppEntrance.allowed(context)) return;
    _entranceStarted = true;
    widget.onEntranceStarted?.call();
    if (AppMotion.reduced(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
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
    _entrance.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Object>>(
    future: Future.wait<Object>([widget.summary, widget.reports]),
    builder: (context, snapshot) {
      final data = snapshot.hasData ? snapshot.data![0] as ImpactSummary : null;
      final publicReports = snapshot.hasData
          ? snapshot.data![1] as List<Report>
          : const <Report>[];

      final activities =
          [
            for (final report in publicReports)
              if (report.status == 'terverifikasi' &&
                  report.syncStatus == 'synced')
                for (final activity in report.activities)
                  if (DateTime.tryParse(activity['date'] as String? ?? '') !=
                      null)
                    (report, activity),
          ]..sort(
            (a, b) =>
                (b.$2['date'] as String).compareTo(a.$2['date'] as String),
          );

      final latest = activities.firstOrNull;
      final updated = DateTime.tryParse(data?.updatedAt ?? '')?.toLocal();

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
                          // The hero settles first, then the sheet rises into
                          // place underneath it.
                          AnimatedBuilder(
                            animation: _entrance,
                            builder: (context, child) => Opacity(
                              opacity: _heroFade.value,
                              child: Transform.scale(
                                scale: 1.02 - 0.02 * _heroScale.value,
                                alignment: Alignment.topCenter,
                                child: child,
                              ),
                            ),
                            child: _HeroHeader(
                              onAdmin: widget.onAdmin,
                              onAbout: widget.onAbout,
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _entrance,
                            builder: (context, child) => Opacity(
                              opacity: _sheetFade.value,
                              child: Transform.translate(
                                offset: Offset(0, 16 * (1 - _sheetSlide.value)),
                                child: child,
                              ),
                            ),
                            child: Transform.translate(
                              offset: const Offset(0, -18),
                              child: _Sheet(
                                child: snapshot.hasError
                                    ? _ErrorCard(onRefresh: widget.onRefresh)
                                    : data == null
                                    ? const _LoadingCard()
                                    : _HomeContent(
                                        data: data,
                                        latest: latest,
                                        updated: updated,
                                        syncMessage: widget.syncMessage,
                                        onImpact: widget.onImpact,
                                        entrance: _entrance,
                                        entranceLength:
                                            _entranceDuration.inMilliseconds,
                                      ),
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

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({this.onAdmin, this.onAbout});

  final VoidCallback? onAdmin;
  final VoidCallback? onAbout;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final heroHeight = AppHero.heightFor(constraints.maxWidth);
        return SizedBox(
          height: heroHeight,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight,
                child: Image.asset(
                  _HomeAssets.hero,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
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
                top: top + AppHero.textTop,
                left: 22,
                right: 22,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Image.asset(
                        _HomeAssets.sprout,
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
                          const Text(
                            'Halo, warga peduli',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: AppHero.subtitleGap),
                          Text(
                            'Bersama menjaga lingkungan kita',
                            style: TextStyle(
                              color: const Color(
                                0xFFE2F7EA,
                              ).withValues(alpha: 0.94),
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
              if (onAbout != null || onAdmin != null)
                Positioned(
                  top: top + 12,
                  right: 16,
                  child: _HeroMenuButton(onAbout: onAbout, onAdmin: onAdmin),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroMenuButton extends StatelessWidget {
  const _HeroMenuButton({this.onAbout, this.onAdmin});

  final VoidCallback? onAbout;
  final VoidCallback? onAdmin;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Menu beranda',
    color: Colors.white,
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    offset: const Offset(0, 8),
    borderRadius: BorderRadius.circular(21),
    onSelected: (value) {
      if (value == 'about') onAbout?.call();
      if (value == 'admin') onAdmin?.call();
    },
    itemBuilder: (context) => [
      if (onAbout != null)
        const PopupMenuItem<String>(
          value: 'about',
          child: Text('Tentang & privasi'),
        ),
      if (onAdmin != null)
        const PopupMenuItem<String>(
          value: 'admin',
          child: Text('Masuk admin desa'),
        ),
    ],
    child: const Material(
      key: Key('hero-menu-button'),
      color: Color(0x24FFFFFF),
      clipBehavior: Clip.antiAlias,
      shape: CircleBorder(side: BorderSide(color: Color(0x38FFFFFF))),
      child: SizedBox(
        width: 42,
        height: 42,
        child: Icon(Icons.more_horiz, color: Colors.white, size: 24),
      ),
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

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.data,
    required this.latest,
    required this.updated,
    required this.syncMessage,
    required this.onImpact,
    this.entrance,
    this.entranceLength,
  });

  final ImpactSummary data;
  final (Report, Map<String, dynamic>)? latest;
  final DateTime? updated;
  final String syncMessage;
  final VoidCallback onImpact;

  /// Drives the staggered reveal of the blocks below the header. Null when the
  /// content is shown without an entrance animation.
  final Animation<double>? entrance;
  final int? entranceLength;

  /// Wraps [child] so it fades and rises in at [beginMs] of the timeline.
  Widget _stagger({required int beginMs, required Widget child}) {
    final animation = entrance;
    final total = entranceLength;
    if (animation == null || total == null) return child;
    // Clamp the end: the last blocks start late enough that a full-length
    // slice would run past the end of the controller.
    final begin = beginMs / total;
    final end = ((beginMs + 180) / total).clamp(begin, 1.0);
    final progress = CurvedAnimation(
      parent: animation,
      curve: Interval(begin, end, curve: AppMotion.curve),
    );
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - progress.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final updatedLabel = updated == null
        ? 'Belum pernah tersinkron.'
        : 'Diperbarui ${updated!.day}/${updated!.month}/${updated!.year} · '
              '${updated!.hour.toString().padLeft(2, '0')}:${updated!.minute.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stagger(
          beginMs: 40,
          child: _InfoBanner(onTap: () => _showStatusInfo(context)),
        ),
        const SizedBox(height: 14),
        _stagger(
          beginMs: 90,
          child: Row(
            children: [
              const Expanded(
                child: Text('Dampak bersama', style: AppText.sectionTitle),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onImpact,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        'Lihat semua',
                        style: TextStyle(
                          color: AppColors.green,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.green,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _stagger(
                  beginMs: 140,
                  child: _ImpactCard(
                    value: data.verified,
                    valueKey: 'impact-verified-value',
                    label: 'Laporan terverifikasi',
                    iconAsset: _HomeAssets.verified,
                    colors: const [Color(0xFFEFF8F2), Color(0xFFE2F3E8)],
                    artAsset: _HomeAssets.verifiedArt,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _stagger(
                  beginMs: 180,
                  child: _ImpactCard(
                    value: data.recovered,
                    valueKey: 'impact-recovered-value',
                    label: 'Lokasi dipulihkan',
                    iconAsset: _HomeAssets.recovered,
                    colors: const [Color(0xFFEDF7FC), Color(0xFFDFF0F7)],
                    backgroundAsset: _HomeAssets.recoveredArt,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _stagger(
                  beginMs: 220,
                  child: _ImpactCard(
                    value: data.seedlings,
                    valueKey: 'impact-seedlings-value',
                    label: 'Bibit tertanam',
                    iconAsset: _HomeAssets.trees,
                    colors: const [Color(0xFFFFFAEC), Color(0xFFFCF0D9)],
                    artAsset: _HomeAssets.seedlingsArt,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _stagger(
          beginMs: 250,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MetaLine(
                icon: Icons.calendar_month_outlined,
                text: updatedLabel,
              ),
              const SizedBox(height: 6),
              _MetaLine(icon: Icons.dns_outlined, text: syncMessage),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _stagger(beginMs: 280, child: _RecoveryCard(latest: latest)),
        const SizedBox(height: 12),
        _stagger(beginMs: 310, child: const _SafetyCard()),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFE3F3E9),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFCDE7D8)),
          ),
          child: Row(
            children: [
              Image.asset(
                _HomeAssets.status,
                width: 26,
                height: 31,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Status pemulihan ditetapkan oleh admin desa.',
                  style: TextStyle(
                    color: Color(0xFF17583E),
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF0A7E53),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({
    required this.value,
    required this.valueKey,
    required this.label,
    required this.iconAsset,
    required this.colors,
    this.backgroundAsset,
    this.artAsset,
  });

  final int value;
  final String valueKey;
  final String label;
  final String iconAsset;
  final List<Color> colors;
  final String? backgroundAsset;
  final String? artAsset;

  @override
  Widget build(BuildContext context) {
    final background = backgroundAsset == null
        ? BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
          )
        : const BoxDecoration(color: Color(0xFFE9F6FB));

    return Container(
      constraints: const BoxConstraints(minHeight: 125),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174B39).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: DecoratedBox(
          decoration: background,
          child: Stack(
            children: [
              if (backgroundAsset != null)
                Positioned.fill(
                  child: Image.asset(
                    backgroundAsset!,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
              if (artAsset != null)
                Positioned(
                  right: -14,
                  bottom: -12,
                  width: 58,
                  height: 60,
                  child: Opacity(
                    opacity: 0.85,
                    child: Image.asset(
                      artAsset!,
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomRight,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 9, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 30,
                      height: 27,
                      child: Image.asset(
                        iconAsset,
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$value',
                        key: ValueKey(valueKey),
                        style: const TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 28,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF4D6359),
                        fontSize: 11,
                        height: 1.28,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: const Color(0xFF687B72)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF687B72),
              fontSize: 11.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.latest});

  final (Report, Map<String, dynamic>)? latest;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174B39).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 11, 18, 10),
            child: Text(
              'Pemulihan terbaru',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 16.5,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          Container(height: 1, color: AppColors.line),
          if (latest == null)
            const _EmptyRecovery()
          else
            _LatestRecovery(latest!),
        ],
      ),
    );
  }
}

class _EmptyRecovery extends StatelessWidget {
  const _EmptyRecovery();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset(
                  _HomeAssets.sprout,
                  width: 28,
                  height: 23,
                  fit: BoxFit.contain,
                  alignment: Alignment.centerLeft,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Belum ada aktivitas pemulihan tersinkron.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Kegiatan admin akan tampil di sini.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 140,
            height: 108,
            child: Image.asset(
              _HomeAssets.emptyClipboard,
              fit: BoxFit.contain,
              alignment: Alignment.bottomRight,
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestRecovery extends StatelessWidget {
  const _LatestRecovery(this.latest);

  final (Report, Map<String, dynamic>) latest;

  @override
  Widget build(BuildContext context) {
    final report = latest.$1;
    final activity = latest.$2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: activity['after_local'] == null
                ? const _MissingPhoto()
                : Image.file(
                    File(activity['after_local'] as String),
                    width: double.infinity,
                    height: 180,
                    cacheWidth: 900,
                    fit: BoxFit.cover,
                    semanticLabel: 'Dokumentasi pemulihan ${report.category}',
                    errorBuilder: (_, error, stack) => const _MissingPhoto(),
                  ),
          ),
          const SizedBox(height: 13),
          Text(
            '${activity['type']} · ${report.category}',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${activity['date']} · Jumlah: ${activity['quantity']}',
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showReportDetail(context, report),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Lihat detail pemulihan'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.green,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF109B62), Color(0xFF067049)],
            stops: [0.0, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -34,
              bottom: -6,
              width: 312,
              height: 156,
              child: ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.white, Colors.white],
                  stops: [0.12, 0.55, 1.0],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: Image.asset(
                  _HomeAssets.safetyScene,
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomRight,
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
                      const Color(0xFF055F40).withValues(alpha: 0.7),
                      const Color(0xFF055F40).withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.64],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Image.asset(
                        _HomeAssets.safetyShield,
                        width: 38,
                        height: 42,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 11),
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Text(
                            'Utamakan keselamatan saat melapor',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              height: 1.3,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.25,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Padding(
                    padding: EdgeInsets.only(right: 80),
                    child: Text(
                      'Foto dari tanah yang stabil. Jangan mendekati tepi kolong atau lereng rapuh.',
                      style: TextStyle(
                        color: Color(0xFFE2F6EA),
                        fontSize: 12,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: () => _showSafetyGuide(context),
                      icon: const Icon(Icons.menu_book_rounded, size: 19),
                      label: const Text('Baca panduan aman'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.greenDark,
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
    height: 420,
    child: Center(child: CircularProgressIndicator(color: AppColors.green)),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174B39).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: AppColors.muted,
            size: 34,
          ),
          const SizedBox(height: 12),
          const Text(
            'Beranda belum dapat dibaca.',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _MissingPhoto extends StatelessWidget {
  const _MissingPhoto();

  @override
  Widget build(BuildContext context) => Container(
    height: 180,
    width: double.infinity,
    color: const Color(0xFFEAF5EE),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.image_outlined, size: 38, color: AppColors.green),
        SizedBox(height: 8),
        Text(
          'Foto belum tersedia di perangkat.',
          style: TextStyle(color: AppColors.muted),
        ),
      ],
    ),
  );
}

void _showStatusInfo(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(
        Icons.verified_user_outlined,
        color: AppColors.green,
        size: 30,
      ),
      title: const Text('Status pemulihan'),
      content: const Text(
        'Status pemulihan ditetapkan oleh admin desa setelah laporan dan kegiatan '
        'pemulihan diperiksa. Ikuti perkembangannya melalui halaman Dampak.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}

void _showSafetyGuide(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(
        Icons.health_and_safety_outlined,
        color: AppColors.green,
        size: 30,
      ),
      title: const Text('Panduan melapor aman'),
      content: const Text(
        'Tetap di tanah yang stabil dan jaga jarak dari tepi kolong. '
        'Jangan memasuki area tambang atau lereng rapuh untuk mengambil foto. '
        'Jika lokasi tidak aman, jangan lanjutkan pengambilan gambar. '
        'Laporan bukan layanan darurat; hubungi petugas setempat bila ada bahaya langsung.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}
