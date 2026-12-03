import 'package:flutter/material.dart';

/// Calm, warm, Arabic-first. One deep emerald accent, a soft gold for the
/// single positive highlight, and surfaces that stay quiet so the habits are
/// the only thing asking for attention.
class AppColors {
  AppColors._();

  static const emerald = Color(0xFF0F6B5C);
  static const emeraldDark = Color(0xFF0A4A40);
  static const gold = Color(0xFFC9A24B);
  static const goldDeep = Color(0xFF8A6D2F);
  static const lightBg = Color(0xFFF7F5EF);
  static const darkBg = Color(0xFF0B1512);
  static const darkSurface = Color(0xFF132420);
  static const onDarkMuted = Color(0xFFB9C7C2);

  /// Avatar palette — flat, distinguishable, no gender or hierarchy implied.
  static const avatars = <Color>[
    Color(0xFF0F6B5C),
    Color(0xFF3A6EA5),
    Color(0xFF8A5A9E),
    Color(0xFFB5654A),
    Color(0xFF4E7A3A),
    Color(0xFF8A6D2F),
  ];

  static Color avatarOf(int index) => avatars[index % avatars.length];
}

class AppTheme {
  AppTheme._();

  static const _radius = 20.0;

  static ThemeData light() => _build(
    brightness: Brightness.light,
    bg: AppColors.lightBg,
    surface: Colors.white,
    onSurface: const Color(0xFF12201C),
    muted: const Color(0xFF5E6B66),
    outline: const Color(0xFFE3DED1),
  );

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    bg: AppColors.darkBg,
    surface: AppColors.darkSurface,
    onSurface: const Color(0xFFEFF3F1),
    muted: AppColors.onDarkMuted,
    outline: const Color(0xFF24382F),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color onSurface,
    required Color muted,
    required Color outline,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? const Color(0xFF6FC0AE) : AppColors.emerald,
      onPrimary: isDark ? AppColors.darkBg : Colors.white,
      primaryContainer: isDark
          ? const Color(0xFF17403A)
          : const Color(0xFFDCEFE9),
      onPrimaryContainer: isDark
          ? const Color(0xFFD9F2EA)
          : AppColors.emeraldDark,
      secondary: AppColors.gold,
      onSecondary: const Color(0xFF2A2000),
      secondaryContainer: isDark
          ? const Color(0xFF3A3116)
          : const Color(0xFFF7EFD8),
      onSecondaryContainer: isDark
          ? const Color(0xFFF4E4B8)
          : const Color(0xFF6B5216),
      error: const Color(0xFFB3261E),
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: isDark
          ? const Color(0xFF1B2E28)
          : const Color(0xFFF0ECE2),
      outline: outline,
      outlineVariant: outline,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'IBMPlexSansArabic',
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: _textTheme(base.textTheme, onSurface, muted),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: onSurface,
        titleTextStyle: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius),
          side: BorderSide(color: outline.withValues(alpha: 0.7)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        hintStyle: TextStyle(color: muted, fontSize: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outline.withValues(alpha: 0.7),
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.22 : 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : muted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? surface : const Color(0xFF1C2B26),
        contentTextStyle: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, Color onSurface, Color muted) {
    TextStyle t(double size, FontWeight weight, [Color? color]) => TextStyle(
      fontFamily: 'IBMPlexSansArabic',
      fontSize: size,
      fontWeight: weight,
      height: 1.5,
      color: color ?? onSurface,
    );

    return base.copyWith(
      displaySmall: t(30, FontWeight.w700),
      headlineMedium: t(26, FontWeight.w700),
      headlineSmall: t(22, FontWeight.w600),
      titleLarge: t(20, FontWeight.w600),
      titleMedium: t(17, FontWeight.w600),
      bodyLarge: t(16, FontWeight.w400),
      bodyMedium: t(15, FontWeight.w400),
      bodySmall: t(13, FontWeight.w400, muted),
      labelLarge: t(16, FontWeight.w600),
      labelMedium: t(14, FontWeight.w500),
      labelSmall: t(12, FontWeight.w500, muted),
    );
  }
}
