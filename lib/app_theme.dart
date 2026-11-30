import 'package:flutter/material.dart';

/// Shared colour tokens and typography for the Pulih experience.
abstract final class AppColors {
  static const green = Color(0xFF0A8A5B);
  static const greenDark = Color(0xFF066844);
  static const greenDeep = Color(0xFF075239);
  static const mint = Color(0xFFE8F5EC);
  static const mintSoft = Color(0xFFF1F8F3);

  /// Bright mint used for the sprout mark on dark green surfaces (hero copy,
  /// the launcher icon and the splash). Matches `res/values/colors.xml`.
  static const mintBright = Color(0xFFC9F5DA);
  static const background = Color(0xFFF5F8F5);
  static const ink = Color(0xFF1E2F2A);
  static const muted = Color(0xFF65766F);
  static const line = Color(0xFFEDF2EF);
}

/// Shared hero geometry so Beranda and Peta line up pixel-for-pixel.
///
/// Both tabs derive the hero height from the same reference aspect ratio
/// (`assets/images/home/hero.png`, 1086 x 404) instead of each artwork's own
/// ratio, which would make the content sheet start at a different offset.
abstract final class AppHero {
  /// Reference aspect ratio for the illustrated header.
  static const aspect = 1086 / 404;

  /// Hero height for a given content width.
  static double heightFor(double width) => width / aspect;

  /// Corner radius of the content sheet.
  ///
  /// Must stay within [sheetOverlap] so the curve ends inside the artwork;
  /// otherwise the hero's faded bottom edge shows beside the corner.
  static const sheetRadius = 18.0;

  /// How far the content sheet tucks under the artwork.
  static const sheetOverlap = sheetRadius;

  /// Distance from the status-bar inset to the hero copy.
  ///
  /// Every single-line hero (Beranda, Peta, Riwayat) uses this value so the
  /// title does not jump when switching tabs.
  static const textTop = 20.0;

  /// Two-line heroes (Dampak) start higher so the taller copy keeps the same
  /// optical centre as the single-line heroes.
  static const textTopTwoLine = 12.0;

  /// Gap between the hero title and its subtitle.
  static const subtitleGap = 6.0;

  /// Scroll offset where the sheet has fully covered the status bar, so the
  /// overlay icons can switch from light to dark.
  static double statusBarSwitchOffset(double width) =>
      heightFor(width) - sheetOverlap;
}

/// Shared text styles for content that sits inside the sheet below a hero.
///
/// Keeping them in one place stops the pages from drifting apart: the section
/// title is always bold and tightly tracked, the supporting copy always muted.
abstract final class AppText {
  /// Heading for a page or a section inside a sheet.
  static const sectionTitle = TextStyle(
    color: AppColors.ink,
    fontSize: 21,
    height: 1.2,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );

  /// Heading for a smaller block, such as a form field group.
  static const blockTitle = TextStyle(
    color: AppColors.ink,
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );

  /// Body copy that explains a section.
  static const body = TextStyle(
    color: AppColors.muted,
    fontSize: 12.5,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );
}

/// Shared motion tokens.
///
/// Every entrance animation in the app draws from this list so the whole
/// experience keeps one rhythm instead of each page inventing its own timings.
/// All animations are finite (never `repeat()`), which keeps
/// `pumpAndSettle` in the widget tests from hanging.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 300);
  static const slow = Duration(milliseconds: 400);

  /// Default easing for content that slides or fades into place.
  static const curve = Curves.easeOutCubic;

  /// Slightly overshooting easing, reserved for the brand mark so it lands
  /// with a little life instead of just arriving.
  static const curvePop = Curves.easeOutBack;

  /// Whether the platform asks us to skip animations (battery saver,
  /// accessibility "remove animations", etc.).
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    surface: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      centerTitle: false,
      toolbarHeight: 76,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      filled: true,
      fillColor: Colors.white,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
