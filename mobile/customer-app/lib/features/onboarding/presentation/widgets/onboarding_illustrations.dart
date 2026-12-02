import 'package:flutter/material.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';

/// Custom lightweight vector illustrations aligned with BUILDORA 60 brand
/// identity and Vendor-Direct Fulfilment rules (no dark stores / warehouses).
class OnboardingIllustration extends StatelessWidget {
  final int index;
  final double parallaxOffset;

  const OnboardingIllustration({
    super.key,
    required this.index,
    this.parallaxOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shift = reduceMotion ? 0.0 : parallaxOffset * 18;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: switch (index) {
            0 => [AppColors.brandBlue50, Colors.white],
            1 => [AppColors.brandOrange50, Colors.white],
            _ => [
                AppColors.brandBlue50,
                AppColors.brandOrange50.withValues(alpha: 0.45)
              ],
          },
        ),
        borderRadius: AppRadius.xxlAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _BackdropCirclesPainter(index: index),
            ),
          ),
          Transform.translate(
            offset: Offset(shift, 0),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: switch (index) {
                  0 => const _MaterialsMosaicIllustration(),
                  1 => const _TrustedVendorsIllustration(),
                  _ => const _VendorDirectDeliveryIllustration(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialsMosaicIllustration extends StatelessWidget {
  const _MaterialsMosaicIllustration();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _MaterialTile(
              icon: Icons.layers_rounded,
              label: 'Cement & Aggregates',
              bgColor: AppColors.brandBlue900,
              iconColor: Colors.white,
              textColor: Colors.white,
            ),
            SizedBox(width: AppSpacing.md),
            _MaterialTile(
              icon: Icons.hardware_rounded,
              label: 'Hardware & Tools',
              bgColor: Colors.white,
              iconColor: AppColors.brandOrange600,
              textColor: AppColors.textPrimary,
            ),
          ],
        ),
        SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _MaterialTile(
              icon: Icons.electrical_services_rounded,
              label: 'Electricals',
              bgColor: Colors.white,
              iconColor: AppColors.brandBlue700,
              textColor: AppColors.textPrimary,
            ),
            SizedBox(width: AppSpacing.md),
            _MaterialTile(
              icon: Icons.plumbing_rounded,
              label: 'Plumbing & Fittings',
              bgColor: AppColors.brandOrange500,
              iconColor: Colors.white,
              textColor: Colors.white,
            ),
          ],
        ),
      ],
    );
  }
}

class _MaterialTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final Color textColor;

  const _MaterialTile({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 124,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: iconColor),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: textColor,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrustedVendorsIllustration extends StatelessWidget {
  const _TrustedVendorsIllustration();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 248,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.brandBlue100, width: 1.4),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.brandBlue900,
                  borderRadius: AppRadius.mdAll,
                ),
                child:
                    const Icon(Icons.storefront_rounded, color: Colors.white),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verified Suppliers',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'KYC & Quality Checked',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.verified_rounded,
                color: AppColors.actionGreen,
                size: 22,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          width: 248,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.brandOrange100, width: 1.4),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.brandOrange500,
                  borderRadius: AppRadius.mdAll,
                ),
                child: const Icon(Icons.compare_arrows_rounded,
                    color: Colors.white),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Compare Specifications',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Transparent GST & Pack Sizing',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VendorDirectDeliveryIllustration extends StatelessWidget {
  const _VendorDirectDeliveryIllustration();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 380,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _JourneyNode(
                icon: Icons.storefront_rounded,
                label: 'Vendor Pickup',
                color: AppColors.brandBlue900,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Divider(
                    color: AppColors.brandOrange500,
                    thickness: 2,
                  ),
                ),
              ),
              _JourneyNode(
                icon: Icons.local_shipping_rounded,
                label: 'Partner',
                color: AppColors.brandOrange500,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Divider(
                    color: AppColors.actionGreen,
                    thickness: 2,
                  ),
                ),
              ),
              _JourneyNode(
                icon: Icons.home_work_rounded,
                label: 'Doorstep',
                color: AppColors.actionGreen,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.brandBlue50,
              borderRadius: AppRadius.mdAll,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.route_rounded,
                  size: 16,
                  color: AppColors.brandBlue800,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Direct Vendor-to-Doorstep Tracking',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JourneyNode extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _JourneyNode({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.5),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _BackdropCirclesPainter extends CustomPainter {
  final int index;

  _BackdropCirclesPainter({required this.index});

  @override
  void paint(Canvas canvas, Size size) {
    final c1 = Paint()
      ..color = (index == 1 ? AppColors.brandOrange500 : AppColors.brandBlue600)
          .withValues(alpha: 0.06);
    final c2 = Paint()
      ..color = (index == 1 ? AppColors.brandBlue600 : AppColors.brandOrange500)
          .withValues(alpha: 0.05);

    canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.22), 54, c1);
    canvas.drawCircle(Offset(size.width * 0.84, size.height * 0.78), 66, c2);
  }

  @override
  bool shouldRepaint(covariant _BackdropCirclesPainter oldDelegate) =>
      oldDelegate.index != index;
}
