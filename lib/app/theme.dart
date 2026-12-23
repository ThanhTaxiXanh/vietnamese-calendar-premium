import 'package:flutter/material.dart';

/// Palette "Truyền thống hiện đại": jade green (xanh ngọc), ivory (trắng ngà)
/// and champagne gold (vàng champagne).
class AppColors {
  AppColors._();
  static const Color jade = Color(0xFF0F6E5C);
  static const Color jadeLight = Color(0xFF1F8A75);
  static const Color jadeDark = Color(0xFF0B3B32);
  static const Color ivory = Color(0xFFFAF6EC);
  static const Color ivorySurface = Color(0xFFFFFDF8);
  static const Color champagne = Color(0xFFC9A44C);
  static const Color champagneLight = Color(0xFFE6CF95);
  static const Color ink = Color(0xFF1C2A27);
  static const Color darkSurface = Color(0xFF10201C);
  static const Color darkCard = Color(0xFF17302A);
  static const Color darkBackground = Color(0xFF0B1613);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.jade,
      primary: AppColors.jade,
      secondary: AppColors.champagne,
      surface: AppColors.ivorySurface,
      brightness: Brightness.light,
    ).copyWith(
      tertiary: AppColors.champagne,
      surfaceContainerHighest: const Color(0xFFF0EADB),
    );
    return _base(scheme, scaffold: AppColors.ivory);
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.jade,
      primary: const Color(0xFF6FD3BC),
      secondary: AppColors.champagneLight,
      surface: AppColors.darkCard,
      brightness: Brightness.dark,
    ).copyWith(
      surfaceContainerHighest: const Color(0xFF1E3A33),
      tertiary: AppColors.champagneLight,
    );
    return _base(scheme, scaffold: AppColors.darkBackground);
  }

  static ThemeData _base(ColorScheme scheme, {required Color scaffold}) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      visualDensity: VisualDensity.standard,
    );
    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
          letterSpacing: 0.1,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
