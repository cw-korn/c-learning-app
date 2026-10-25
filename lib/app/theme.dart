import 'package:flutter/material.dart';

/// Brand colors that Material's ColorScheme has no slot for.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brand,
    required this.brandShade,
    required this.success,
    required this.successShade,
    required this.successSoft,
    required this.danger,
    required this.dangerShade,
    required this.dangerSoft,
    required this.xp,
    required this.streak,
    required this.locked,
    required this.lockedShade,
    required this.border,
    required this.muted,
    required this.card,
  });

  final Color brand;
  final Color brandShade;
  final Color success;
  final Color successShade;
  final Color successSoft;
  final Color danger;
  final Color dangerShade;
  final Color dangerSoft;
  final Color xp;
  final Color streak;
  final Color locked;
  final Color lockedShade;
  final Color border;
  final Color muted;
  final Color card;

  static const light = AppColors(
    brand: Color(0xFF6C5CE7),
    brandShade: Color(0xFF5242C9),
    success: Color(0xFF22C55E),
    successShade: Color(0xFF16A34A),
    successSoft: Color(0xFFDCFCE7),
    danger: Color(0xFFF43F5E),
    dangerShade: Color(0xFFD12A4A),
    dangerSoft: Color(0xFFFFE4E8),
    xp: Color(0xFFFFB020),
    streak: Color(0xFFFF7A1A),
    locked: Color(0xFFE5E5EF),
    lockedShade: Color(0xFFC9C9D9),
    border: Color(0xFFE6E6F0),
    muted: Color(0xFF6B6B85),
    card: Colors.white,
  );

  static const dark = AppColors(
    brand: Color(0xFF8B7CF6),
    brandShade: Color(0xFF6352D9),
    success: Color(0xFF34D06C),
    successShade: Color(0xFF1E9E4F),
    successSoft: Color(0xFF13321F),
    danger: Color(0xFFFF5A76),
    dangerShade: Color(0xFFC53452),
    dangerSoft: Color(0xFF3A1820),
    xp: Color(0xFFFFC043),
    streak: Color(0xFFFF8A33),
    locked: Color(0xFF2C2C40),
    lockedShade: Color(0xFF1F1F2E),
    border: Color(0xFF2C2C40),
    muted: Color(0xFF9A9AB5),
    card: Color(0xFF1C1C2B),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Colors for code blocks, which stay dark in both themes.
abstract final class CodeColors {
  static const background = Color(0xFF1E1E2E);
  static const header = Color(0xFF181825);
  static const text = Color(0xFFCDD6F4);
  static const lineNumber = Color(0xFF585B70);
  static const keyword = Color(0xFFCBA6F7);
  static const type = Color(0xFF89B4FA);
  static const string = Color(0xFFA6E3A1);
  static const number = Color(0xFFFAB387);
  static const comment = Color(0xFF7F849C);
  static const preprocessor = Color(0xFFF38BA8);
  static const function = Color(0xFF89DCEB);
  static const punctuation = Color(0xFF9399B2);
}

TextStyle codeStyle({double size = 14, Color color = CodeColors.text}) =>
    TextStyle(fontFamily: 'JetBrainsMono', fontSize: size, color: color, height: 1.5);

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: c.brand,
    brightness: brightness,
    primary: c.brand,
    error: c.danger,
    surface: brightness == Brightness.light ? const Color(0xFFF7F7FB) : const Color(0xFF13131F),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness, fontFamily: 'Nunito');
  final text = base.textTheme.apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.card,
      indicatorColor: c.brand.withValues(alpha: 0.16),
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.card,
      indicatorColor: c.brand.withValues(alpha: 0.16),
      selectedLabelTextStyle: text.labelLarge?.copyWith(color: c.brand, fontWeight: FontWeight.w800),
      unselectedLabelTextStyle: text.labelLarge?.copyWith(color: c.muted, fontWeight: FontWeight.w700),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 2, space: 2),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.border, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.border, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.brand, width: 2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
