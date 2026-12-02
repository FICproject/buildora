import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';

/// BUILDORA 60 Delivery Partner lockup derived directly from the BUILDORA brand mark
/// (`B` icon + `BUILDORA 60`) with a dedicated Delivery Partner operational badge.
class BuildoraDeliveryLogo extends StatelessWidget {
  final bool darkBackground;
  final double markSize;
  final bool showPartnerBadge;

  const BuildoraDeliveryLogo({
    super.key,
    this.darkBackground = false,
    this.markSize = 36,
    this.showPartnerBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = darkBackground ? Colors.white : AppColors.brandBlue900;
    final markBg =
        darkBackground ? AppColors.brandBlue600 : AppColors.brandBlue900;

    return Semantics(
      container: true,
      label: 'BUILDORA 60 Delivery Partner',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: markSize,
              height: markSize,
              decoration: BoxDecoration(
                color: markBg,
                borderRadius: BorderRadius.circular(markSize * 0.28),
                border: Border.all(
                  color: AppColors.brandOrange500.withValues(alpha: 0.7),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                'B',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: markSize * 0.54,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  maxLines: 1,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: markSize * 0.48,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                      color: textColor,
                    ),
                    children: const [
                      TextSpan(text: 'BUILDORA '),
                      TextSpan(
                        text: '60',
                        style: TextStyle(color: AppColors.brandOrange500),
                      ),
                    ],
                  ),
                ),
                if (showPartnerBadge)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: darkBackground
                          ? AppColors.brandOrange500.withValues(alpha: 0.22)
                          : AppColors.brandOrange50,
                      borderRadius: AppRadius.smAll,
                      border: Border.all(
                        color: AppColors.brandOrange500.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'DELIVERY PARTNER',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: darkBackground
                            ? AppColors.brandOrange100
                            : AppColors.brandOrange600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
