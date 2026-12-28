import 'package:flutter/material.dart';

class LioniaPalette {
  final String name;
  final Brightness brightness;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgCard;
  final Color bgInput;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color gold;
  final Color goldText;
  final Color blue;
  final Color danger;
  final Color success;
  final Color warning;

  const LioniaPalette({
    required this.name,
    required this.brightness,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgCard,
    required this.bgInput,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.gold,
    required this.goldText,
    required this.blue,
    required this.danger,
    required this.success,
    required this.warning,
  });

  static const dark = LioniaPalette(
    name: 'dark',
    brightness: Brightness.dark,
    bgPrimary: Color(0xFF0B0D12),
    bgSecondary: Color(0xFF111622),
    bgCard: Color(0xFF161C2C),
    bgInput: Color(0xFF0F1420),
    border: Color(0xFF253047),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    gold: Color(0xFFD4AF37),
    goldText: Color(0xFF0B0D12),
    blue: Color(0xFF2563EB),
    danger: Color(0xFFDC2626),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
  );

  static const light = LioniaPalette(
    name: 'light',
    brightness: Brightness.light,
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF4F6FA),
    bgCard: Color(0xFFFFFFFF),
    bgInput: Color(0xFFF8FAFC),
    border: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    gold: Color(0xFFC59B27),
    goldText: Color(0xFF0F172A),
    blue: Color(0xFF1D4ED8),
    danger: Color(0xFFDC2626),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
  );

  static LioniaPalette of(String themeName) =>
      themeName == 'light' ? light : dark;
}

ThemeData buildLioniaTheme(String themeName) {
  final p = LioniaPalette.of(themeName);
  final isDark = p.brightness == Brightness.dark;

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    scaffoldBackgroundColor: p.bgPrimary,
    colorScheme: ColorScheme(
      brightness: p.brightness,
      primary: p.gold,
      onPrimary: p.goldText,
      secondary: p.blue,
      onSecondary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.bgCard,
      onSurface: p.textPrimary,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bgSecondary,
      foregroundColor: p.textPrimary,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardTheme(
      color: p.bgCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.bgInput,
      labelStyle: TextStyle(color: p.textSecondary),
      hintStyle: TextStyle(color: p.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.gold, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.bgSecondary,
      indicatorColor: p.gold.withValues(alpha: isDark ? 0.22 : 0.25),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? p.gold : p.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(color: selected ? p.gold : p.textSecondary);
      }),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.gold,
        foregroundColor: p.goldText,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    dividerColor: p.border,
  );
}
