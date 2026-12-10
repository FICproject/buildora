import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/delivery_history_entities.dart';

class HistorySummaryCard extends StatelessWidget {
  final DeliveryHistoryItem item;
  final VoidCallback onTap;

  const HistorySummaryCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (badgeLabel, badgeTone) = categoryBadgeMeta(item.historyCategory);

    return AppCard(
      key: Key('history_card_${item.vendorOrderId}'),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${item.orderNumber}',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              AppStatusBadge(label: badgeLabel, tone: badgeTone),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item.pickup.warehouseName} → ${item.delivery.area}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatHistoryTimestamp(item.eventTimestamp),
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Row(
                children: [
                  Text(
                    '${item.packageCount} pkg${item.totalWeightKg != null ? ' • ${item.totalWeightKg!.toStringAsFixed(1)} kg' : ''}',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.metrics.partnerEarningConfigured &&
                      item.metrics.partnerEarning != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '₹${item.metrics.partnerEarning!.toStringAsFixed(0)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.safetyGreenDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

(String, AppStatusTone) categoryBadgeMeta(DeliveryHistoryCategory category) {
  return switch (category) {
    DeliveryHistoryCategory.completed => ('Completed', AppStatusTone.success),
    DeliveryHistoryCategory.cancelled => ('Cancelled', AppStatusTone.warning),
    DeliveryHistoryCategory.failed => ('Failed Attempt', AppStatusTone.error),
    DeliveryHistoryCategory.rejected => ('Rejected', AppStatusTone.neutral),
    DeliveryHistoryCategory.expired => ('Expired', AppStatusTone.neutral),
    DeliveryHistoryCategory.all => ('All', AppStatusTone.info),
  };
}

String formatHistoryTimestamp(DateTime? dt) {
  if (dt == null) return 'Timestamp unavailable';
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final y = local.year;
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$d/$m/$y • $hh:$mm';
}
