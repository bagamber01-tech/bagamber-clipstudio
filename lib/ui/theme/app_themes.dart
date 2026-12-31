import 'package:flutter/material.dart';

/// Four original themes for Bagamber ClipStudio.
enum AppThemeId {
  midnight('Midnight'),
  emerald('Emerald'),
  gold('Royal Gold'),
  daylight('Daylight');

  const AppThemeId(this.label);
  final String label;
}

abstract final class AppThemes {
  static ThemeData byId(AppThemeId id) => switch (id) {
        AppThemeId.midnight => _build(
            brightness: Brightness.dark,
            bg: const Color(0xFF090C14),
            surface: const Color(0xFF131827),
            surfaceAlt: const Color(0xFF0E121E),
            navBg: const Color(0xFF0F1422),
            primary: const Color(0xFF7C5CFA),
            onPrimary: Colors.white,
            secondary: const Color(0xFF38BDF8),
            border: const Color(0xFF263047),
          ),
        AppThemeId.emerald => _build(
            brightness: Brightness.dark,
            bg: const Color(0xFF071211),
            surface: const Color(0xFF0F201E),
            surfaceAlt: const Color(0xFF0B1817),
            navBg: const Color(0xFF0B1A18),
            primary: const Color(0xFF10B981),
            onPrimary: Colors.white,
            secondary: const Color(0xFF2DD4BF),
            border: const Color(0xFF1F3B37),
          ),
        AppThemeId.gold => _build(
            brightness: Brightness.dark,
            bg: const Color(0xFF110D07),
            surface: const Color(0xFF1E170E),
            surfaceAlt: const Color(0xFF17120A),
            navBg: const Color(0xFF17120B),
            primary: const Color(0xFFF59E0B),
            onPrimary: const Color(0xFF1A1204),
            secondary: const Color(0xFFFB923C),
            border: const Color(0xFF3D301D),
          ),
        AppThemeId.daylight => _build(
            brightness: Brightness.light,
            bg: const Color(0xFFF3F5FA),
            surface: const Color(0xFFFFFFFF),
            surfaceAlt: const Color(0xFFF8FAFC),
            navBg: const Color(0xFFFFFFFF),
            primary: const Color(0xFF5B4FE9),
            onPrimary: Colors.white,
            secondary: const Color(0xFF0284C7),
            border: const Color(0xFFDCE2EE),
          ),
      };

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color surfaceAlt,
    required Color navBg,
    required Color primary,
    required Color onPrimary,
    required Color secondary,
    required Color border,
  }) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: secondary,
      surface: surface,
    );
    final scheme = baseScheme.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primary.withValues(alpha: isDark ? 0.24 : 0.14),
      onPrimaryContainer: isDark ? Colors.white : primary,
      secondary: secondary,
      surface: surface,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.7),
    );
    final textOnSurface = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final mutedText = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'NotoSans',
      appBarTheme: AppBarTheme(
        backgroundColor: navBg,
        foregroundColor: textOnSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: border.withValues(alpha: 0.85))),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border.withValues(alpha: isDark ? 0.9 : 0.85)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          disabledBackgroundColor: primary.withValues(alpha: 0.35),
          disabledForegroundColor: onPrimary.withValues(alpha: 0.7),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textOnSurface,
          backgroundColor: surfaceAlt,
          side: BorderSide(color: border),
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? const Color(0xFFA78BFA) : primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceAlt,
        selectedColor: primary,
        disabledColor: surfaceAlt.withValues(alpha: 0.5),
        side: BorderSide(color: border),
        checkmarkColor: onPrimary,
        labelStyle: TextStyle(color: isDark ? const Color(0xFFCBD5E1) : textOnSurface, fontSize: 12.5, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(color: onPrimary, fontSize: 12.5, fontWeight: FontWeight.w700),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        hintStyle: TextStyle(color: mutedText),
        labelStyle: TextStyle(color: mutedText),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: 0.22),
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : mutedText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? primary : mutedText, size: 22);
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: border.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      dividerTheme: DividerThemeData(color: border.withValues(alpha: 0.7), thickness: 1),
    );
  }
}
