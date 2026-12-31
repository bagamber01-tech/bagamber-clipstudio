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
            bg: const Color(0xFF0A0D16),
            surface: const Color(0xFF131826),
            primary: const Color(0xFF7C5CFF),
            secondary: const Color(0xFF38BDF8),
          ),
        AppThemeId.emerald => _build(
            brightness: Brightness.dark,
            bg: const Color(0xFF071312),
            surface: const Color(0xFF0F211F),
            primary: const Color(0xFF10B981),
            secondary: const Color(0xFF2DD4BF),
          ),
        AppThemeId.gold => _build(
            brightness: Brightness.dark,
            bg: const Color(0xFF120E08),
            surface: const Color(0xFF1E180E),
            primary: const Color(0xFFF59E0B),
            secondary: const Color(0xFFFB923C),
          ),
        AppThemeId.daylight => _build(
            brightness: Brightness.light,
            bg: const Color(0xFFF4F6FB),
            surface: const Color(0xFFFFFFFF),
            primary: const Color(0xFF4F46E5),
            secondary: const Color(0xFF0284C7),
          ),
      };

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color primary,
    required Color secondary,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: secondary,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'NotoSans',
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: brightness == Brightness.dark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.08),
          ),
        ),
      ),
    );
  }
}
