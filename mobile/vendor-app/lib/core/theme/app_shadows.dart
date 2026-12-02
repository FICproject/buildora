import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Elevation and brand accent shadows aligned with `apps/vendor-web`.
abstract final class AppShadows {
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A292524),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> elevated = <BoxShadow>[
    BoxShadow(
      color: Color(0x14292524),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];

  static List<BoxShadow> brandGlow = <BoxShadow>[
    BoxShadow(
      color: AppColors.primary.withValues(alpha: 0.22),
      blurRadius: 14,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> goldGlow = <BoxShadow>[
    BoxShadow(
      color: AppColors.gold.withValues(alpha: 0.25),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];
}
