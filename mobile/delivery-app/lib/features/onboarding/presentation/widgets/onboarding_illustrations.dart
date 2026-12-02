import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';

/// Original vector-style Flutter illustrations for the 3 BUILDORA 60 Delivery Partner
/// onboarding steps using Navy (`#1E3A8A`) and Orange (`#F97316`) brand accents on clean
/// light surfaces without external copyrighted assets or fabricated metrics.
class OnboardingSlideVisual extends StatelessWidget {
  final int slideIndex;

  const OnboardingSlideVisual({
    super.key,
    required this.slideIndex,
  });

  @override
  Widget build(BuildContext context) {
    final compactHeight = MediaQuery.sizeOf(context).height < 640;
    final boxHeight = compactHeight ? 172.0 : 220.0;

    return Container(
      height: boxHeight,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.brandBlue100),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue900.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: switch (slideIndex) {
        0 => const _NetworkDeliveryArt(),
        1 => const _VendorPickupArt(),
        _ => const _CustomerCompletionArt(),
      },
    );
  }
}

class _NetworkDeliveryArt extends StatelessWidget {
  const _NetworkDeliveryArt();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Positioned(
          top: 16,
          left: 16,
          child: _TagPill(
            icon: Icons.apartment_rounded,
            label: 'Site Supplies',
            bgColor: AppColors.surfaceWhite,
            fgColor: AppColors.brandBlue900,
          ),
        ),
        const Positioned(
          bottom: 16,
          right: 16,
          child: _TagPill(
            icon: Icons.inventory_2_outlined,
            label: 'Multi-Category Loads',
            bgColor: AppColors.brandOrange50,
            fgColor: AppColors.brandOrange600,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.brandBlue100, width: 2),
              ),
              child: const Icon(
                Icons.local_shipping_rounded,
                size: 42,
                color: AppColors.brandBlue900,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: 104,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.brandOrange500,
                borderRadius: AppRadius.pillAll,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VendorPickupArt extends StatelessWidget {
  const _VendorPickupArt();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HubTile(
              icon: Icons.warehouse_rounded,
              caption: 'Vendor Hub',
              color: AppColors.brandBlue900,
              bgColor: AppColors.surfaceWhite,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.brandOrange500,
                size: 28,
              ),
            ),
            _HubTile(
              icon: Icons.fact_check_rounded,
              caption: 'Verify & Collect',
              color: AppColors.brandOrange600,
              bgColor: AppColors.brandOrange50,
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerCompletionArt extends StatelessWidget {
  const _CustomerCompletionArt();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.brandOrange500, width: 2),
              ),
              child: const Icon(
                Icons.verified_rounded,
                size: 40,
                color: AppColors.brandOrange500,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.center,
              children: [
                _TagPill(
                  icon: Icons.location_on_outlined,
                  label: 'Customer Handover',
                  bgColor: AppColors.surfaceWhite,
                  fgColor: AppColors.brandBlue900,
                ),
                _TagPill(
                  icon: Icons.history_rounded,
                  label: 'Activity Log',
                  bgColor: AppColors.surfaceWhite,
                  fgColor: AppColors.brandBlue900,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final String caption;
  final Color color;
  final Color bgColor;

  const _HubTile({
    required this.icon,
    required this.caption,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 108,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: color),
          const SizedBox(height: AppSpacing.xs),
          Text(
            caption,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;

  const _TagPill({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}
