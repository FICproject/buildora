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
    final reason = item.primaryReason;

    return AppCard(
      key: Key('history_card_${item.vendorOrderId}'),
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${item.orderNumber}',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.isMultiVendorSplit
                          ? '${item.vendorName} • Split ${item.vendorOrderId}'
                          : item.vendorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppStatusBadge(label: badgeLabel, tone: badgeTone),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            item.productSummary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 15,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${item.pickup.warehouseName} (${item.pickup.area})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 15,
                color: AppColors.brandOrange500,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.delivery.area,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (reason != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: item.historyCategory == DeliveryHistoryCategory.failed
                    ? AppColors.errorBg
                    : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Text(
                item.cancellation != null
                    ? '${item.cancellation!.cancelledByLabel} Cancelled: $reason'
                    : item.failure != null
                        ? '${item.failure!.categoryLabel}: $reason'
                        : reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                formatHistoryTimestamp(item.eventTimestamp),
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                '${item.packageCount} pkg${item.totalWeightKg != null ? ' • ${item.totalWeightKg!.toStringAsFixed(1)} kg' : ''}',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              if (item.metrics.partnerEarningConfigured &&
                  item.metrics.partnerEarning != null)
                Text(
                  '₹${item.metrics.partnerEarning!.toStringAsFixed(0)}',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.safetyGreenDark,
                    fontWeight: FontWeight.w700,
                  ),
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
