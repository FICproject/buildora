import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class EarningsAndPerformanceSection extends StatelessWidget {
  final DashboardEarningsSummary earnings;
  final DashboardPerformanceSummary performance;
  final VoidCallback onOpenEarningsTab;

  const EarningsAndPerformanceSection({
    super.key,
    required this.earnings,
    required this.performance,
    required this.onOpenEarningsTab,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: 'Earnings Summary',
                subtitle: earnings.configured
                    ? 'Verified ledger balances'
                    : 'Scheduled for Phase 11',
                trailing: TextButton(
                  onPressed: onOpenEarningsTab,
                  child: const Text('Details'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (!earnings.configured)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 20,
                        color: AppColors.brandBlue900,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          earnings.unavailableReason ??
                              'Earnings & settlement ledger is not configured yet.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (earnings.todayEarnings != null)
                      _MetricPill(
                        label: 'Today',
                        value: '₹${earnings.todayEarnings!.toStringAsFixed(0)}',
                      ),
                    if (earnings.weeklyEarnings != null)
                      _MetricPill(
                        label: 'Weekly',
                        value:
                            '₹${earnings.weeklyEarnings!.toStringAsFixed(0)}',
                      ),
                    if (earnings.availableBalance != null)
                      _MetricPill(
                        label: 'Available',
                        value:
                            '₹${earnings.availableBalance!.toStringAsFixed(0)}',
                      ),
                    if (earnings.settlementStatus != null)
                      _MetricPill(
                        label: 'Settlement',
                        value: earnings.settlementStatus!,
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Performance Metrics',
                subtitle: 'Calculated from verified backend trip records',
              ),
              const SizedBox(height: AppSpacing.md),
              _PerfRow(
                label: 'Completed Deliveries',
                value: '${performance.completedDeliveries}',
              ),
              _PerfRow(
                label: 'Delivery Success Rate',
                value: performance.deliverySuccessRate != null
                    ? '${performance.deliverySuccessRate!.toStringAsFixed(1)}%'
                    : 'No closed deliveries yet',
              ),
              _PerfRow(
                label: 'Acceptance Rate',
                value: performance.acceptanceRate != null
                    ? '${performance.acceptanceRate!.toStringAsFixed(1)}%'
                    : 'Not tracked yet (Phase 6)',
              ),
              _PerfRow(
                label: 'Customer Rating',
                value: performance.customerRating != null
                    ? '${performance.customerRating!.toStringAsFixed(1)} / 5'
                    : 'Not configured',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;

  const _MetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue900,
                  fontSize: 11,
                ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.brandBlue900,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}

class _PerfRow extends StatelessWidget {
  final String label;
  final String value;

  const _PerfRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
