import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/product_models.dart';

final NumberFormat _inrFormat = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String formatProductInr(double amount) => _inrFormat.format(amount.round());

class ProductStatusBadge extends StatelessWidget {
  const ProductStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final ProductDisplayStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon) = switch (status) {
      ProductDisplayStatus.active || ProductDisplayStatus.approved => (
          AppColors.success,
          AppColors.successSoft,
          Icons.check_circle_outline
        ),
      ProductDisplayStatus.pendingApproval => (
          AppColors.warning,
          AppColors.warningSoft,
          Icons.hourglass_top_rounded,
        ),
      ProductDisplayStatus.rejected => (
          AppColors.danger,
          AppColors.dangerSoft,
          Icons.error_outline_rounded,
        ),
      ProductDisplayStatus.suspended => (
          AppColors.danger,
          AppColors.dangerSoft,
          Icons.block_rounded,
        ),
      ProductDisplayStatus.outOfStock => (
          AppColors.warning,
          AppColors.warningSoft,
          Icons.inventory_2_outlined,
        ),
      ProductDisplayStatus.inactive => (
          AppColors.textSecondary,
          AppColors.surfaceSubtle,
          Icons.visibility_off_outlined,
        ),
      ProductDisplayStatus.draft ||
      ProductDisplayStatus.lowStock ||
      ProductDisplayStatus.all =>
        (AppColors.info, AppColors.infoSoft, Icons.edit_note_rounded),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: compact ? 12 : 14, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: AppTextStyles.caption.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 11 : 12,
            ),
          ),
        ],
      ),
    );
  }
}

class ProductTagChip extends StatelessWidget {
  const ProductTagChip({
    super.key,
    required this.label,
    required this.color,
    required this.backgroundColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
