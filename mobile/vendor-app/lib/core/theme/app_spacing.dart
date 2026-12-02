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

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(md);

  static bool isCompactHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 680;

  static bool isSmallWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360;
}
