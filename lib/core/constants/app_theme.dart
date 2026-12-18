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

    final mutedText = AppColors.parchmentText.withValues(alpha: 0.72);
    final jadeSurface = AppColors.jadeAccent.withValues(alpha: 0.18);
    final disabledSurface = AppColors.bronzeBorder.withValues(alpha: 0.25);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.inkBackground,
      cardTheme: CardThemeData(
        color: AppColors.woodCard,
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.inkBackground,
        foregroundColor: AppColors.parchmentText,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.woodCard,
        indicatorColor: AppColors.jadeAccent.withValues(alpha: 0.22),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.jadeAccent);
          }
          return IconThemeData(color: mutedText);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: AppColors.jadeAccent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return TextStyle(
            color: mutedText,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.jadeAccent,
          foregroundColor: AppColors.inkBackground,
          disabledBackgroundColor: disabledSurface,
          disabledForegroundColor: mutedText,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.parchmentText,
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.inkBackground,
        selectedColor: jadeSurface,
        disabledColor: disabledSurface,
        side: const BorderSide(color: AppColors.bronzeBorder, width: 1),
        labelStyle: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 13,
        ),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.jadeAccent,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.woodCard,
        surfaceTintColor: AppColors.woodCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1.2),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.woodCard,
        surfaceTintColor: AppColors.woodCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          side: BorderSide(color: AppColors.bronzeBorder, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.woodCard,
        contentTextStyle: const TextStyle(color: AppColors.parchmentText),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.bronzeBorder, width: 1),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.jadeAccent,
        linearTrackColor: AppColors.inkBackground,
        circularTrackColor: AppColors.bronzeBorder.withValues(alpha: 0.3),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.jadeAccent,
        unselectedLabelColor: mutedText,
        indicatorColor: AppColors.jadeAccent,
        dividerColor: AppColors.bronzeBorder,
      ),
      textTheme: TextTheme(
        headlineSmall: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
        titleLarge: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: TextStyle(
          color: mutedText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 15,
          height: 1.4,
        ),
        bodyMedium: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 14,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          color: mutedText,
          fontSize: 12,
          height: 1.35,
        ),
        labelLarge: const TextStyle(
          color: AppColors.parchmentText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: TextStyle(
          color: mutedText,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        labelSmall: TextStyle(
          color: mutedText,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerColor: AppColors.bronzeBorder,
    );
  }
}
