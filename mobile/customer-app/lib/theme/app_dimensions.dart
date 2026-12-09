import 'package:flutter/material.dart';
import 'app_spacing.dart';

/// Responsive breakpoint & dimension utilities across small phones, large phones, and tablets.
class AppDimensions {
  AppDimensions._();

  static const double smallPhoneMaxWidth = 375;
  static const double tabletMinWidth = 600;
  static const double largeTabletMinWidth = 900;
  static const double minTouchTarget = 48;
  static const double maxFormWidth = 520;
  static const double maxContentWidth = 1040;

  static bool isSmallPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < smallPhoneMaxWidth;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletMinWidth;

  static bool isLargeTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= largeTabletMinWidth;

  /// Returns a clamped text scale multiplier so fixed-height cards/carousels
  /// expand cleanly when accessibility font scaling is enabled.
  static double textScale(BuildContext context, {double maxScale = 1.5}) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, maxScale);

  static double scaledHeight(BuildContext context, double baseHeight, {double maxScale = 1.5}) =>
      baseHeight * textScale(context, maxScale: maxScale);

  static double horizontalPadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= largeTabletMinWidth) return AppSpacing.xxxl;
    if (width >= tabletMinWidth) return AppSpacing.xxl;
    if (width < smallPhoneMaxWidth) return AppSpacing.md;
    return AppSpacing.lg;
  }

  static int productGridCrossAxisCount(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= largeTabletMinWidth) return 4;
    if (width >= tabletMinWidth) return 3;
    return 2;
  }
}

/// Centers content on tablets while applying responsive horizontal margins on phones.
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = AppDimensions.maxContentWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ??
              EdgeInsets.symmetric(
                horizontal: AppDimensions.horizontalPadding(context),
              ),
          child: child,
        ),
      ),
    );
  }
}
