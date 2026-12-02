import 'package:flutter/material.dart';

/// BUILDORA 60 Delivery Partner color tokens.
///
/// Shares the BUILDORA 60 brand family (`brandBlue900`, `brandOrange500`, `Inter`)
/// with the Customer App while introducing high-contrast outdoor operational tones
/// (`safetyGreen`, `charcoalSlate`, daylight crisp cards) tailored to drivers.
class AppColors {
  AppColors._();

  // Brand Family Tokens (aligned with BUILDORA Customer Web & Mobile)
  static const Color brandBlue950 = Color(0xFF172554);
  static const Color brandBlue900 = Color(0xFF1E3A8A);
  static const Color brandBlue800 = Color(0xFF1E40AF);
  static const Color brandBlue700 = Color(0xFF1D4ED8);
  static const Color brandBlue600 = Color(0xFF2563EB);
  static const Color brandBlue100 = Color(0xFFDBEAFE);
  static const Color brandBlue50 = Color(0xFFEFF6FF);

  // Delivery Partner Distinct High-Visibility Accents
  static const Color brandOrange600 = Color(0xFFEA580C);
  static const Color brandOrange500 = Color(0xFFF97316);
  static const Color brandOrange100 = Color(0xFFFFEDD5);
  static const Color brandOrange50 = Color(0xFFFFF7ED);

  static const Color safetyGreen = Color(0xFF15803D);
  static const Color safetyGreenDark = Color(0xFF166534);
  static const Color safetyGreenBg = Color(0xFFDCFCE7);

  static const Color charcoalSlate = Color(0xFF0F172A);
  static const Color charcoalElevated = Color(0xFF1E293B);

  // Daylight Surfaces & Borders (Default High-Contrast Light Theme)
  static const Color scaffoldLight = Color(0xFFF8FAFC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);

  // Dark Cab / Night-Shift Surfaces
  static const Color scaffoldDark = Color(0xFF0B1120);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color borderDark = Color(0xFF334155);

  // Typography Ink Tokens
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textBody = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  static const Color textDarkPrimary = Color(0xFFF8FAFC);
  static const Color textDarkSecondary = Color(0xFFCBD5E1);

  // Semantic Status Tokens
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFDBEAFE);
}
