import 'package:flutter/material.dart';

/// Gym Capo's palette: an energetic violet, a lime for "go" moments, and a
/// sunny gold for highlights.
abstract final class Brand {
  static const violet = Color(0xFF6C3BFF);
  static const violetBright = Color(0xFF8A63FF);
  static const violetDeep = Color(0xFF4B1FD1);
  static const lime = Color(0xFFC8F31D);
  static const sun = Color(0xFFFFC93C);
  static const coral = Color(0xFFFF5D5D);
  static const ink = Color(0xFF17132E);
  static const paper = Color(0xFFF6F4FF);
  static const night = Color(0xFF0F0D23);
  static const nightRaised = Color(0xFF1D1A3A);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7B4DFF), violetDeep],
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final raised = dark ? Brand.nightRaised : Colors.white;

  final scheme =
      ColorScheme.fromSeed(
        seedColor: Brand.violet,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
      ).copyWith(
        primary: dark ? Brand.violetBright : Brand.violet,
        onPrimary: Colors.white,
        secondary: Brand.lime,
        onSecondary: Brand.ink,
        tertiary: Brand.sun,
        onTertiary: Brand.ink,
        error: Brand.coral,
        surface: dark ? Brand.night : Brand.paper,
        onSurface: dark ? Colors.white : Brand.ink,
        surfaceContainerLowest: raised,
        surfaceContainerLow: raised,
        surfaceContainer: raised,
        surfaceContainerHigh: dark
            ? const Color(0xFF26224A)
            : const Color(0xFFECE8FF),
      );

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Urbanist',
    scaffoldBackgroundColor: scheme.surface,
  );
  final text = base.textTheme;

  return base.copyWith(
    textTheme: text.copyWith(
      displayLarge: text.displayLarge?.copyWith(fontWeight: FontWeight.w900),
      displayMedium: text.displayMedium?.copyWith(fontWeight: FontWeight.w900),
      displaySmall: text.displaySmall?.copyWith(fontWeight: FontWeight.w900),
      headlineLarge: text.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
      ),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      bodyMedium: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'Urbanist',
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.primary, width: 2),
        textStyle: const TextStyle(
          fontFamily: 'Urbanist',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'Urbanist',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: raised,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: raised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: raised,
      indicatorColor: Brand.lime,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? Brand.ink
              : scheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(
          fontFamily: 'Urbanist',
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: Brand.lime,
      labelStyle: TextStyle(
        fontFamily: 'Urbanist',
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'Urbanist',
        fontWeight: FontWeight.w800,
        color: Brand.ink,
      ),
      checkmarkColor: Brand.ink,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Brand.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Urbanist',
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
