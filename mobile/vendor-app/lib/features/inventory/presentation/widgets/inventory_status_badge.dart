import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';

class StockHealthBadge extends StatelessWidget {
  const StockHealthBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final StockHealthStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon) = switch (status) {
      StockHealthStatus.inStock => (
          AppColors.success,
          AppColors.successSoft,
          Icons.check_circle_outline_rounded,
        ),
      StockHealthStatus.lowStock => (
          AppColors.warning,
          AppColors.warningSoft,
          Icons.warning_amber_rounded,
        ),
      StockHealthStatus.outOfStock => (
          AppColors.danger,
          AppColors.dangerSoft,
          Icons.error_outline_rounded,
        ),
      StockHealthStatus.reserved => (
          AppColors.info,
          AppColors.infoSoft,
          Icons.lock_clock_outlined,
        ),
      StockHealthStatus.all => (
          AppColors.primary,
          AppColors.primarySoft,
          Icons.inventory_2_outlined,
        ),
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

class MovementTypeBadge extends StatelessWidget {
  const MovementTypeBadge({super.key, required this.type});

  final StockMovementType type;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (type) {
      StockMovementType.inward || StockMovementType.returnStock => (
          AppColors.success,
          AppColors.successSoft
        ),
      StockMovementType.damaged => (AppColors.danger, AppColors.dangerSoft),
      StockMovementType.outward || StockMovementType.dispatch => (
          AppColors.primary,
          AppColors.primarySoft
        ),
      StockMovementType.adjustment || StockMovementType.all => (
          AppColors.info,
          AppColors.infoSoft
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        type.label,
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

class StockMovementTile extends StatelessWidget {
  const StockMovementTile({
    super.key,
    required this.movement,
    this.showProductHeader = true,
  });

  final StockMovementRecord movement;
  final bool showProductHeader;

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final isPositive = movement.quantityDelta > 0;
    final isZero = movement.quantityDelta == 0;
    final deltaText =
        isPositive ? '+${movement.quantityDelta}' : '${movement.quantityDelta}';
    final deltaColor = isZero
        ? AppColors.info
        : (isPositive ? AppColors.success : AppColors.danger);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                MovementTypeBadge(type: movement.type),
                const SizedBox(width: AppSpacing.xs),
                if (movement.referenceNumber.isNotEmpty)
                  Expanded(
                    child: Text(
                      movement.referenceNumber,
                      style: AppTextStyles.caption,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  const Spacer(),
                Text(
                  isZero ? 'Reservation Hold' : deltaText,
                  style: AppTextStyles.titleMedium.copyWith(color: deltaColor),
                ),
              ],
            ),
            if (showProductHeader &&
                movement.productName.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                movement.productName,
                style: AppTextStyles.labelLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'SKU: ${movement.sku}',
                style: AppTextStyles.caption,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              movement.reason,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: 4,
              children: <Widget>[
                Text(
                  'Location: ${movement.warehouseName}',
                  style: AppTextStyles.caption,
                ),
                Text(
                  'Balance: ${movement.quantityBefore} -> ${movement.quantityAfter}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    'By ${movement.performedBy.isNotEmpty ? movement.performedBy : 'System'} · ID: ${movement.id}',
                    style: AppTextStyles.caption,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  _formatDate(movement.createdAt),
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
