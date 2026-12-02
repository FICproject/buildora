import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';

/// Official BUILDORA 60 Vendor mark aligned with `VendorLoginPage.tsx` and `VendorSidebar.tsx`.
///
/// Features the Terracotta `#943D24` badge, bold wordmark, Construction Gold `#F6C453`
/// `60` pill badge, and optional tagline (`VENDOR PORTAL` / `Build Smart. Supply Better.`).
class VendorLogo extends StatelessWidget {
  const VendorLogo({
    super.key,
    this.size = 44,
    this.showWordmark = true,
    this.showPortalSubtitle = true,
    this.subtitle = 'VENDOR PORTAL',
    this.compact = false,
  });

  final double size;
  final bool showWordmark;
  final bool showPortalSubtitle;
  final String subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(size * 0.28);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: borderRadius,
            boxShadow: AppShadows.goldGlow,
          ),
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Text(
                'B',
                style: TextStyle(
                  fontSize: size * 0.56,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: Colors.white,
                ),
              ),
              Positioned(
                top: size * 0.14,
                right: size * 0.14,
                child: Container(
                  width: size * 0.16,
                  height: size * 0.16,
                  decoration: const BoxDecoration(
                    color: AppColors.gold,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showWordmark) ...<Widget>[
          SizedBox(width: size * 0.26),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        'BUILDORA',
                        style: TextStyle(
                          fontSize: size * 0.44,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                          height: 1.05,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: size * 0.14),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: size * 0.16,
                          vertical: size * 0.05,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusXs),
                        ),
                        child: Text(
                          '60',
                          style: TextStyle(
                            fontSize: size * 0.34,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (showPortalSubtitle && !compact) ...<Widget>[
                  SizedBox(height: size * 0.06),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: size * 0.23,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
