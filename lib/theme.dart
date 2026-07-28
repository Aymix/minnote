import 'package:flutter/material.dart';

/// A single, carefully-tuned light theme — warm paper background, near-black
/// ink, one restrained accent. Deliberately the only theme (max minimalism).
class AppColors {
  static const paper = Color(0xFFFBFBFA); // app background
  static const surface = Color(0xFFFFFFFF); // editor surface
  static const sidebar = Color(0xFFF4F4F2); // sidebar background
  static const ink = Color(0xFF1F1F1D); // primary text
  static const inkSoft = Color(0xFF6B6B67); // secondary text
  static const inkFaint = Color(0xFFA6A6A1); // hints / icons
  static const line = Color(0xFFE7E7E3); // dividers / borders
  static const accent = Color(0xFF2F6F63); // muted teal accent
  static const accentSoft = Color(0xFFE6F0ED);
  static const codeBg = Color(0xFFF2F2EF);
  static const calloutBg = Color(0xFFF6F3EC);
  static const hover = Color(0xFFECECE8);
}

ThemeData buildTheme() {
  final base = ThemeData.light(useMaterial3: true);
  const accent = AppColors.accent;

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.paper,
    colorScheme: base.colorScheme.copyWith(
      primary: accent,
      secondary: accent,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
    ),
    dividerColor: AppColors.line,
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: accent,
      selectionColor: AppColors.accentSoft,
      selectionHandleColor: accent,
    ),
    iconTheme: const IconThemeData(color: AppColors.inkSoft, size: 18),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}

