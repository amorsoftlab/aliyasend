import 'package:flutter/material.dart';

class AethericColors {
  static const background = Color(0xFFF3F4F6); // Light grey background
  static const sidebar = Color(0xFFFFFFFF);    // White for cards
  static const card = Color(0xFFFFFFFF);       // White for cards
  static const accentBlue = Color(0xFF1A73E8); // Google blue
  static const accentPurple = Color(0xFF8B5CF6);
  static const textPrimary = Color(0xFF1F2937); // Dark grey text
  static const textSecondary = Color(0xFF6B7280); // Medium grey
   static const success = Color(0xFF10B981);
  static const accentRed = Color(0xFFE53935); // Vibrant red for active states
  static const activeBackground = Color(0xFFF9FAFB); // Very light grey for active background
}

ThemeData getAethericTheme() {
  return ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: AethericColors.background,
    cardColor: AethericColors.card,
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      titleTextStyle: const TextStyle(
        color: Color(0xFF0F172A),
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),
      contentTextStyle: const TextStyle(
        color: Color(0xFF64748B),
        fontSize: 16,
      ),
    ),
    colorScheme: const ColorScheme.light(
      primary: AethericColors.accentBlue,
      secondary: AethericColors.accentPurple,
      surface: AethericColors.card,
      onSurface: AethericColors.textPrimary,
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        color: AethericColors.textPrimary,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
      bodyLarge: TextStyle(color: AethericColors.textPrimary),
      bodyMedium: TextStyle(color: AethericColors.textSecondary),
    ),
    useMaterial3: true,
  );
}
