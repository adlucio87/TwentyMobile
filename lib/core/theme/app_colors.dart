import 'package:flutter/material.dart';

/// Twenty CRM-inspired color tokens for Dark and Light themes.
/// Focuses on crisp neutral surfaces, 1px hairline borders, high-contrast
/// typography, and semantic accent colors.
class AppColors {
  // ── Dark theme (Twenty / Linear graphite dark) ──
  static const darkBackground    = Color(0xFF111113); // Main canvas
  static const darkSurface       = Color(0xFF18181B); // Cards, nav bar, sheets
  static const darkSurfaceHigh   = Color(0xFF222226); // Inputs, chips, subtle fills
  static const darkBorder        = Color(0xFF2A2A2F); // 1px hairline borders
  static const darkPrimary       = Color(0xFF5E9EFF); // Crisp sapphire accent
  static const darkPrimaryDark   = Color(0xFF3B82F6); // Pressed state
  static const darkOnPrimary     = Color(0xFFFFFFFF);
  static const darkTextPrimary   = Color(0xFFF4F4F5); // Primary text (zinc-100)
  static const darkTextSecondary = Color(0xFFA1A1AA); // Secondary text (zinc-400)
  static const darkTextTertiary  = Color(0xFF71717A); // Muted text / captions (zinc-500)
  static const darkError         = Color(0xFFF87171); // Overdue, destructive
  static const darkErrorBg       = Color(0xFF2A1517); // Subtle error container
  static const darkErrorBorder   = Color(0xFF5C2327); // Error border
  static const darkSuccess       = Color(0xFF4ADE80); // Completed, positive
  static const darkWarning       = Color(0xFFFBBF24); // Due soon, warnings

  // ── Light theme (Twenty crisp monochrome + sapphire accent) ──
  static const lightBackground    = Color(0xFFF7F7F8); // Subtle warm-neutral canvas
  static const lightSurface       = Color(0xFFFFFFFF); // Pure white cards & nav
  static const lightSurfaceHigh   = Color(0xFFF1F1F4); // Inputs, chips, subtle fills
  static const lightBorder        = Color(0xFFE4E4E7); // 1px hairline borders (zinc-200)
  static const lightPrimary       = Color(0xFF2563EB); // Twenty blue accent
  static const lightPrimaryDark   = Color(0xFF1D4ED8); // Pressed state
  static const lightOnPrimary     = Color(0xFFFFFFFF);
  static const lightTextPrimary   = Color(0xFF141417); // Near-black crisp text
  static const lightTextSecondary = Color(0xFF63636B); // Readable secondary text
  static const lightTextTertiary  = Color(0xFF94949E); // Muted text / captions
  static const lightError         = Color(0xFFDC2626); // Overdue, destructive
  static const lightErrorBg       = Color(0xFFFEF2F2); // Subtle error container
  static const lightErrorBorder   = Color(0xFFFECACA); // Error border
  static const lightSuccess       = Color(0xFF16A34A); // Completed, positive
  static const lightWarning       = Color(0xFFD97706); // Due soon, warnings
}
