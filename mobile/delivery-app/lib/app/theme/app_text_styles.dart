import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// High-contrast `Inter` typography aligned across BUILDORA 60 Web, Customer, and Delivery Partner apps.
class AppTextStyles {
  AppTextStyles._();

  static String? get fontFamily => GoogleFonts.inter().fontFamily;

  static TextTheme buildTextTheme({bool isDark = false}) {
    final interFamily = fontFamily;
    final primary = isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final body = isDark ? AppColors.textDarkPrimary : AppColors.textBody;
    final secondary =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: primary,
        height: 1.15,
      ),
      headlineMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: primary,
        height: 1.2,
      ),
      headlineSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
        height: 1.25,
      ),
      titleLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: primary,
        height: 1.3,
      ),
      titleMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: primary,
        height: 1.35,
      ),
      titleSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: primary,
        height: 1.35,
      ),
      bodyLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: body,
        height: 1.45,
      ),
      bodyMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: body,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: secondary,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontFamily: interFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: primary,
        height: 1.2,
      ),
      labelMedium: TextStyle(
        fontFamily: interFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: secondary,
        height: 1.2,
      ),
      labelSmall: TextStyle(
        fontFamily: interFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: secondary,
        height: 1.2,
      ),
    );
  }
}
