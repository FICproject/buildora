import 'package:flutter/material.dart';

/// 4pt spacing, radius, and responsive breakpoint tokens matching BUILDORA Vendor UI guidelines.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  static const double radiusXs = 6;
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusFull = 999;

  static const double touchTargetMin = 48;
  static const double maxContentWidth = 560;
  static const double tabletMinWidth = 600;
  static const double tabletMaxContentWidth = 920;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(md);

  static bool isCompactHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 680;

  static bool isSmallWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletMinWidth;

  static double responsiveContentWidth(BuildContext context) =>
      isTablet(context) ? tabletMaxContentWidth : maxContentWidth;

  static double textScale(BuildContext context, {double maxScale = 1.5}) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, maxScale);

  static double scaledHeight(BuildContext context, double baseHeight, {double maxScale = 1.5}) =>
      baseHeight * textScale(context, maxScale: maxScale);

  static int gridColumns(BuildContext context, {int phone = 2, int tablet = 3}) =>
      isTablet(context) ? tablet : phone;
}
