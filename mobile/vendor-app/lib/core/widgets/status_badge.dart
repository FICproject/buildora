import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum StatusTone {
  neutral,
  brand,
  success,
  warning,
  danger,
  info,
}

/// Semantic pill badge for orders, product approval, KYC, and settlement statuses.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: colors.foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: colors.foreground),
            const SizedBox(width: AppSpacing.xxs),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.foreground,
            ),
          ),
        ],
      ),
    );
  }

  ({Color background, Color foreground}) _resolveColors(StatusTone tone) {
    return switch (tone) {
      StatusTone.neutral => (
          background: AppColors.surfaceSubtle,
          foreground: AppColors.textSecondary,
        ),
      StatusTone.brand => (
          background: AppColors.primarySoft,
          foreground: AppColors.primary,
        ),
      StatusTone.success => (
          background: AppColors.successSoft,
          foreground: AppColors.success,
        ),
      StatusTone.warning => (
          background: AppColors.warningSoft,
          foreground: AppColors.warning,
        ),
      StatusTone.danger => (
          background: AppColors.dangerSoft,
          foreground: AppColors.danger,
        ),
      StatusTone.info => (
          background: AppColors.infoSoft,
          foreground: AppColors.info,
        ),
    };
  }
}
