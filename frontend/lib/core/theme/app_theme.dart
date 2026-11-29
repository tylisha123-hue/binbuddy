import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Material 3 theme with accessibility defaults:
/// large text, high contrast, and touch targets of at least 56 dp.
ThemeData buildLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.forestGreen,
    primary: AppColors.forestGreen,
    secondary: AppColors.freshGreen,
    tertiary: AppColors.lightBlue,
    error: AppColors.error,
    surface: Colors.white,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final roundedShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: base.textTheme
        .copyWith(
          bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 18),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
        )
        .apply(bodyColor: AppColors.textDark, displayColor: AppColors.textDark),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textDark,
      centerTitle: true,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: roundedShape,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 56), shape: roundedShape),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
