import 'package:material_ui/material_ui.dart';

/// Thủy Mặc Cổ Phong color palette per SRS v1.1 and Code Agent rules.
class AppColors {
  const AppColors._();

  static const Color inkBackground = Color(0xFF121417);
  static const Color woodCard = Color(0xFF1E1C1A);
  static const Color bronzeBorder = Color(0xFF8C734B);
  static const Color jadeAccent = Color(0xFF3AAFA9);
  static const Color cinnabarAccent = Color(0xFFC84B31);
  static const Color parchmentText = Color(0xFFEAE0D5);
}

/// Application theme implementing the Thủy Mặc Cổ Phong visual identity.
class AppTheme {
  const AppTheme._();

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      surface: AppColors.woodCard,
      primary: AppColors.jadeAccent,
      secondary: AppColors.bronzeBorder,
      error: AppColors.cinnabarAccent,
      onSurface: AppColors.parchmentText,
      onPrimary: AppColors.inkBackground,
      onSecondary: AppColors.parchmentText,
      onError: AppColors.parchmentText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.inkBackground,
      cardTheme: CardThemeData(
        color: AppColors.woodCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.inkBackground,
        foregroundColor: AppColors.parchmentText,
        elevation: 0,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: AppColors.parchmentText),
        bodyMedium: TextStyle(color: AppColors.parchmentText),
        titleLarge: TextStyle(
          color: AppColors.parchmentText,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerColor: AppColors.bronzeBorder,
    );
  }
}
