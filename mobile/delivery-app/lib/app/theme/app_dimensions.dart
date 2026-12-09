import 'package:flutter/material.dart';

/// Layout dimensions and ergonomic minimums for one-handed delivery operation.
class AppDimensions {
  AppDimensions._();

  static const double minTouchTarget = 48;
  static const double primaryButtonHeight = 52;
  static const double compactButtonHeight = 44;
  static const double smallPhoneMaxWidth = 360;
  static const double tabletMinWidth = 600;
  static const double maxContentWidth = 720;
  static const double maxFormWidth = 480;
  static const double bottomNavHeight = 68;

  static bool isSmallPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < smallPhoneMaxWidth;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletMinWidth;

  static double textScale(BuildContext context, {double maxScale = 1.5}) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, maxScale);

  static double scaledHeight(BuildContext context, double baseHeight, {double maxScale = 1.5}) =>
      baseHeight * textScale(context, maxScale: maxScale);

  static int gridColumns(BuildContext context, {int phone = 2, int tablet = 3}) =>
      isTablet(context) ? tablet : phone;
}
