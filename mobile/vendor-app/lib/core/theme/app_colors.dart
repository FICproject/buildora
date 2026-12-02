import 'package:flutter/material.dart';

/// Official BUILDORA 60 Vendor color tokens verified against
/// `apps/vendor-web/tailwind.config.js` and `apps/vendor-web/src/index.css`.
abstract final class AppColors {
  // Primary Brand — Terracotta Brick
  static const Color primary = Color(0xFF943D24);
  static const Color primaryHover = Color(0xFF7D331E);
  static const Color primaryDarkMode = Color(0xFFA6482D);
  static const Color primarySoft = Color(0xFFFBF3F0);

  // Secondary Brand — Gold Accent
  static const Color gold = Color(0xFFF6C453);
  static const Color goldHover = Color(0xFFE5B342);
  static const Color goldSoft = Color(0xFFFEF9EB);

  // Neutrals — Warm Sand & Stone (Light)
  static const Color background = Color(0xFFF8F7F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF3F1ED);
  static const Color textPrimary = Color(0xFF292524);
  static const Color textSecondary = Color(0xFF78716C);
  static const Color textMuted = Color(0xFFA8A29E);
  static const Color border = Color(0xFFE7E5E4);

  // Neutrals — Dark Mode
  static const Color darkBackground = Color(0xFF171412);
  static const Color darkSurface = Color(0xFF211D1B);
  static const Color darkSurfaceElevated = Color(0xFF2B2623);
  static const Color darkTextPrimary = Color(0xFFF5F5F4);
  static const Color darkTextSecondary = Color(0xFFA8A29E);
  static const Color darkBorder = Color(0xFF3A3330);

  // Semantic Status Colors
  static const Color success = Color(0xFF15966B);
  static const Color successSoft = Color(0xFFE8F8F2);
  static const Color warning = Color(0xFFD99B16);
  static const Color warningSoft = Color(0xFFFEF6E4);
  static const Color danger = Color(0xFFDC4545);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0xFFEFF6FF);
}
