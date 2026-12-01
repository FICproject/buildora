import 'package:flutter/material.dart';

/// BUILDORA 60 Customer App color palette synchronized with `apps/customer-web`.
class AppColors {
  AppColors._();

  // Brand Primary Blues
  static const Color brandBlue950 = Color(0xFF172554);
  static const Color brandBlue900 = Color(0xFF1E3A8A);
  static const Color brandBlue800 = Color(0xFF1E40AF);
  static const Color brandBlue700 = Color(0xFF1D4ED8);
  static const Color brandBlue600 = Color(0xFF2563EB);
  static const Color brandBlue500 = Color(0xFF3B82F6);
  static const Color brandBlue100 = Color(0xFFDBEAFE);
  static const Color brandBlue50 = Color(0xFFEFF6FF);

  // Brand Accent Orange
  static const Color brandOrange700 = Color(0xFFC2410C);
  static const Color brandOrange600 = Color(0xFFEA580C);
  static const Color brandOrange500 = Color(0xFFF97316);
  static const Color brandOrange100 = Color(0xFFFFEDD5);
  static const Color brandOrange50 = Color(0xFFFFF7ED);

  // Brand Secondary Cyan
  static const Color brandCyan600 = Color(0xFF0891B2);
  static const Color brandCyan500 = Color(0xFF06B6D4);

  // Commerce Action Green (Add to Cart, Checkout, Razorpay)
  static const Color actionGreen = Color(0xFF1E7E34);
  static const Color actionGreenDark = Color(0xFF166527);
  static const Color checkoutGreen = Color(0xFF15803D);
  static const Color mapGreen = Color(0xFF1B5E20);

  // Neutral Surfaces & Borders (slate palette from customer-web)
  static const Color scaffoldBg = Color(0xFFF8FAFC); // slate-50
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F5F9); // slate-100
  static const Color border = Color(0xFFE2E8F0); // slate-200
  static const Color borderStrong = Color(0xFFCBD5E1); // slate-300

  // Typography Colors
  static const Color textPrimary = Color(0xFF0F172A); // slate-900
  static const Color textBody = Color(0xFF1E293B); // slate-800
  static const Color textSecondary = Color(0xFF64748B); // slate-500
  static const Color textMuted = Color(0xFF94A3B8); // slate-400

  // Semantic Status Tokens
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBorder = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFEF9C3);
  static const Color warmBeigeBg = Color(0xFFFAF6EE);
  static const Color error = Color(0xFFDC2626);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFDBEAFE);
}
