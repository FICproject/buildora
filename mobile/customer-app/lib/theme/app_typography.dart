import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Material 3 typography hierarchy using Inter to match BUILDORA Customer Web.
class AppTypography {
  AppTypography._();

  static TextTheme get textTheme => _build(
        primary: AppColors.textPrimary,
        body: AppColors.textBody,
        secondary: AppColors.textSecondary,
      );

  static TextTheme get darkTextTheme => _build(
        primary: const Color(0xFFF8FAFC),
        body: const Color(0xFFE2E8F0),
        secondary: const Color(0xFF94A3B8),
      );

  static TextTheme _build({
    required Color primary,
    required Color body,
    required Color secondary,
  }) {
    final interFamily = GoogleFonts.inter().fontFamily;
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: body,
      ),
      bodyLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: body,
      ),
      bodyMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: body,
      ),
      bodySmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: secondary,
      ),
      labelLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: secondary,
      ),
      labelSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: secondary,
      ),
    );
  }
}
