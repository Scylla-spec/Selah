import 'package:material_ui/material_ui.dart';

class SelahColors {
  static const forest = Color(0xFF203C32);
  static const cream = Color(0xFFF5F0E5);
  static const gold = Color(0xFFC5A36A);
  static const slate = Color(0xFF4F5B57);
  static const warmWhite = Color(0xFFFFFCF7);
}

ThemeData buildSelahTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final colorScheme = ColorScheme.fromSeed(
    seedColor: SelahColors.forest,
    brightness: brightness,
    primary: SelahColors.forest,
    secondary: SelahColors.gold,
    surface: isDark ? const Color(0xFF16251F) : SelahColors.cream,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colorScheme.surface,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontFamily: 'serif',
        fontWeight: FontWeight.w600,
        height: 1.15,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'serif',
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      titleLarge: TextStyle(fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(height: 1.45),
      bodyMedium: TextStyle(height: 1.4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: isDark ? const Color(0xFF1D3028) : SelahColors.warmWhite,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SelahColors.forest,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}
