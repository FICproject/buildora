import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

enum StatusBadgeTone { success, warning, error, info, orange, neutral }

/// Compact status pill badge for order stages, stock status, discounts, and ASAP 60-min flags.
class StatusBadge extends StatelessWidget {
  final String label;
  final StatusBadgeTone tone;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusBadgeTone.neutral,
    this.icon,
  });

  factory StatusBadge.fromStatus(String status) {
    final s = status.trim().toUpperCase();
    final tone = switch (s) {
      'DELIVERED' ||
      'COMPLETED' ||
      'PAID' ||
      'SUCCESS' ||
      'APPROVED' ||
      'ACTIVE' ||
      'VERIFIED' =>
        StatusBadgeTone.success,
      'IN_TRANSIT' ||
      'OUT_FOR_DELIVERY' ||
      'DISPATCHED' ||
      'PICKED_UP' ||
      'ASSIGNED' ||
      'ASAP_60' =>
        StatusBadgeTone.info,
      'PENDING' ||
      'CREATED' ||
      'ORDER_PLACED' ||
      'VENDOR_ACCEPTED' ||
      'PREPARING' ||
      'PICKING_IN_PROGRESS' ||
      'PACKING_IN_PROGRESS' ||
      'READY_FOR_PICKUP' ||
      'READY_FOR_DISPATCH' =>
        StatusBadgeTone.warning,
      'CANCELLED' ||
      'FAILED' ||
      'REJECTED' ||
      'OUT_OF_STOCK' =>
        StatusBadgeTone.error,
      _ => StatusBadgeTone.neutral,
    };
    return StatusBadge(
      label: status.replaceAll('_', ' '),
      tone: tone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      StatusBadgeTone.success => (AppColors.successBg, AppColors.success),
      StatusBadgeTone.warning => (
          AppColors.warningBg,
          AppColors.brandOrange700
        ),
      StatusBadgeTone.error => (AppColors.errorBg, AppColors.error),
      StatusBadgeTone.info => (AppColors.infoBg, AppColors.brandBlue700),
      StatusBadgeTone.orange => (
          AppColors.brandOrange50,
          AppColors.brandOrange600
        ),
      StatusBadgeTone.neutral => (
          AppColors.surfaceSubtle,
          AppColors.textSecondary
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
