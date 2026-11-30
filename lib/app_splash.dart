import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// Tells page content when the branded splash has started handing over.
///
/// Pages read this through [AppEntrance.allowed]. When there is no gate above
/// them — widget tests pump the pages directly — they animate in immediately,
/// so the tests keep working unchanged.
class AppEntrance extends InheritedWidget {
  const AppEntrance({super.key, required this.done, required super.child});

  /// Whether the splash has begun fading out and the content should animate in.
  final bool done;

  static bool allowed(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppEntrance>()?.done ?? true;

  @override
  bool updateShouldNotify(AppEntrance oldWidget) => done != oldWidget.done;
}

/// Total length of the branded reveal, including the fade back to Beranda.
const _splashTotal = Duration(milliseconds: 1150);

/// When the Beranda entrance may begin, in milliseconds from the start.
///
/// The overlay is fully opaque until [_splashFadeAtMs], so content animating
/// before that point would be invisible. The entrance is therefore timed to run
/// alongside the fade: the page materialises as the splash dissolves, and is
/// fully settled the moment the overlay is gone.
const _splashContentAtMs = 700;

/// When the overlay starts fading out, in milliseconds from the start.
///
/// The fade is deliberately long (450 ms) because the Beranda entrance runs
/// underneath it: the splash dissolves while the page rises into place, so the
/// two animations read as one movement instead of a cut.
const _splashFadeAtMs = 700;

/// Shows the app content with a branded reveal layered on top of it.
///
/// The content is built and laid out from the very first frame, so data
/// loading, sync and the first scroll pass all happen behind the splash. When
/// the reveal finishes the overlay is removed from the tree entirely, which
/// keeps the Beranda hit-testing and semantics clean.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// Set once the content behind the splash may start its own entrance.
  bool _contentStarted = false;

  /// Set once the overlay begins fading out.
  bool _fading = false;

  /// Set once the overlay has been removed from the tree.
  bool _finished = false;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _splashTotal)
      ..addListener(_handleTick)
      ..addStatusListener(_handleStatus);
  }

  void _handleTick() {
    final elapsedMs = _controller.value * _splashTotal.inMilliseconds;
    if (!_contentStarted && elapsedMs >= _splashContentAtMs) {
      setState(() => _contentStarted = true);
    }
    if (!_fading && elapsedMs >= _splashFadeAtMs) {
      setState(() => _fading = true);
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_finished) {
      setState(() => _finished = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _resolved = true;

    if (AppMotion.reduced(context)) {
      // Accessibility / battery saver: no splash, no waiting.
      _controller.value = 1;
      _contentStarted = true;
      _fading = true;
      _finished = true;
      return;
    }
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppEntrance(
      done: _contentStarted,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (!_finished)
            // Swallow taps while the splash is up so nothing fires behind it.
            AbsorbPointer(child: AppSplash(animation: _controller)),
        ],
      ),
    );
  }
}

/// The branded reveal: the sprout mark lands first, then the name and tagline
/// settle underneath before the whole layer fades away.
///
/// Every curve is a slice of one forward-only [AnimationController] and every
/// timing is finite — there is no `repeat()`, which is what keeps
/// `pumpAndSettle` in the widget tests from hanging.
class AppSplash extends StatelessWidget {
  const AppSplash({super.key, required this.animation});

  final Animation<double> animation;

  static const _markAsset = 'assets/images/home/sprout_splash.png';

  /// Height of the fixed block that holds the name and tagline. Reserving the
  /// space up front means the mark does not jump when the text fades in.
  static const _textBlockHeight = 62.0;

  /// The mark starts below centre and rises as the name appears, so the first
  /// frame after the native splash continues from the launcher icon's position.
  static const _markDrop = 41.0;

  /// Slices of the timeline, in milliseconds.
  static const _markFadeMs = 0;
  static const _markFadeEndMs = 220;
  static const _markScaleEndMs = 400;
  static const _wordStartMs = 120;
  static const _wordEndMs = 420;
  static const _taglineStartMs = 220;
  static const _taglineEndMs = 520;
  static const _riseEndMs = 620;

  @override
  Widget build(BuildContext context) {
    final ms = _splashTotal.inMilliseconds.toDouble();

    /// Maps a slice of the timeline onto a curve of the controller.
    CurvedAnimation slice(int beginMs, int endMs, Curve curve) =>
        CurvedAnimation(
          parent: animation,
          curve: Interval(beginMs / ms, endMs / ms, curve: curve),
        );

    final markFade = slice(_markFadeMs, _markFadeEndMs, Curves.easeOut);
    final markScale = slice(
      _markFadeMs,
      _markScaleEndMs,
      AppMotion.curvePop,
    );
    final word = slice(_wordStartMs, _wordEndMs, AppMotion.curve);
    final tagline = slice(_taglineStartMs, _taglineEndMs, AppMotion.curve);
    final rise = slice(_wordStartMs, _riseEndMs, AppMotion.curve);
    final handover = CurvedAnimation(
      parent: animation,
      curve: Interval(_splashFadeAtMs / ms, 1, curve: Curves.easeInOutCubic),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.greenDeep,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        // A Material ancestor is what gives the text the app's font and colour
        // instead of the framework's red-on-yellow "missing style" fallback.
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            return Opacity(
              opacity: 1 - handover.value,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.greenDeep, AppColors.green],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Soft highlight behind the mark so the flat gradient has
                    // some depth without needing another asset.
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, -0.15),
                          radius: 0.7,
                          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                    Center(
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          _markDrop * (1 - rise.value) - 10 * handover.value,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Opacity(
                              opacity: markFade.value,
                              child: Transform.scale(
                                scale: 0.86 + 0.14 * markScale.value,
                                child: Image.asset(
                                  _markAsset,
                                  width: 112,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              height: _textBlockHeight,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _FadeSlide(
                                    progress: word,
                                    offset: 8,
                                    child: const Text(
                                      'Pulih',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 34,
                                        height: 1.1,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _FadeSlide(
                                    progress: tagline,
                                    offset: 6,
                                    child: Text(
                                      'Bersama menjaga lingkungan kita',
                                      style: TextStyle(
                                        color: AppColors.mintBright.withValues(
                                          alpha: 0.85,
                                        ),
                                        fontSize: 13,
                                        height: 1.3,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Fades a child in while sliding it up by [offset] logical pixels.
class _FadeSlide extends StatelessWidget {
  const _FadeSlide({
    required this.progress,
    required this.offset,
    required this.child,
  });

  final Animation<double> progress;
  final double offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - progress.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
