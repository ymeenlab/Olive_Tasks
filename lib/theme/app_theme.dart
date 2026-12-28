import 'package:flutter/material.dart';

class AppColors {
  static const olive = Color(0xFF556B2F);
  static const oliveLight = Color(0xFF6B7F4E);
  static const beige = Color(0xFFF5F0E6);
  static const sand = Color(0xFFEAE3D2);
  static const charcoal = Color(0xFF23261E);
  static const sage = Color(0xFF8FA072);
  static const danger = Color(0xFF9C4A32);
}

class AppTheme {
  static final ThemeData light = _build();

  static ThemeData _build() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.olive).copyWith(
      primary: AppColors.olive,
      onPrimary: Colors.white,
      primaryContainer: AppColors.sand,
      onPrimaryContainer: AppColors.charcoal,
      secondary: AppColors.oliveLight,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.sage,
      onSecondaryContainer: AppColors.charcoal,
      surface: AppColors.beige,
      onSurface: AppColors.charcoal,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.beige,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w700, color: AppColors.olive),
        titleMedium: TextStyle(fontWeight: FontWeight.w600, color: AppColors.charcoal),
        bodyMedium: TextStyle(height: 1.4, color: AppColors.charcoal),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.olive,
        foregroundColor: Colors.white,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.sand,
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 5),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.olive,
        foregroundColor: Colors.white,
      ),
    );
  }
}
