import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/earnings_entities.dart';

class DeliveryEarningTile extends StatelessWidget {
  final DeliveryEarningRecord item;
  final VoidCallback onOpenHistoryDetail;

  const DeliveryEarningTile({
    super.key,
    required this.item,
    required this.onOpenHistoryDetail,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = switch (item.financialStatus.toUpperCase()) {
      'SETTLED' || 'PAID' => AppStatusTone.success,
      'AVAILABLE' || 'CONFIRMED' => AppStatusTone.info,
      'PENDING' => AppStatusTone.warning,
      _ => AppStatusTone.neutral,
    };

    return AppCard(
      key: Key('delivery_earning_${item.vendorOrderId}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${item.orderNumber}',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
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
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppStatusBadge(
                label: item.financialStatus.replaceAll('_', ' '),
                tone: tone,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!item.configured)
            Text(
              item.unavailableReason ??
                  'Tariff calculation pending backend setup.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            )
          else ...[
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                if (item.baseEarning != null)
                  _LineStat(
                    label: 'Base',
                    value: formatInr(item.baseEarning, currency: item.currency),
                  ),
                if (item.incentive != null)
                  _LineStat(
                    label: 'Incentive',
                    value: formatInr(item.incentive, currency: item.currency),
                  ),
                if (item.bonus != null)
                  _LineStat(
                    label: 'Bonus',
                    value: formatInr(item.bonus, currency: item.currency),
                  ),
                if (item.deduction != null && item.deduction! > 0)
                  _LineStat(
                    label: 'Deduction',
                    value:
                        '-${formatInr(item.deduction, currency: item.currency)}',
                  ),
                _LineStat(
                  label: 'Final Net',
                  value: formatInr(item.netEarning, currency: item.currency),
                  emphasize: true,
                ),
              ],
            ),
            if (item.breakdown.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.xs),
              ...item.breakdown.map(
                (b) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.description != null
                              ? '${b.name} (${b.description})'
                              : b.name,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        formatInr(b.amount, currency: item.currency),
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: Key('delivery_earning_open_${item.vendorOrderId}'),
              onPressed: onOpenHistoryDetail,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('View Delivery Record'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LineStat extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;

  const _LineStat({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: AppColors.textMuted),
        ),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
            color:
                emphasize ? AppColors.safetyGreenDark : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
