import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class DeliverySummarySection extends StatelessWidget {
  final DashboardTodaySummary today;
  final DashboardDeliverySummary delivery;
  final DashboardActiveDeliverySummary? activeSummary;
  final VoidCallback onOpenDeliveriesTab;

  const DeliverySummarySection({
    super.key,
    required this.today,
    required this.delivery,
    this.activeSummary,
    required this.onOpenDeliveriesTab,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activeSummary != null) ...[
          AppCard(
            onTap: onOpenDeliveriesTab,
            backgroundColor: AppColors.brandBlue900,
            borderColor: AppColors.brandBlue900,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.brandOrange500,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.local_shipping_rounded,
                    color: AppColors.surfaceWhite,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active Delivery • #${activeSummary!.orderNumber}',
                        style: const TextStyle(
                          color: AppColors.surfaceWhite,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${activeSummary!.status} • ${activeSummary!.pickupWarehouseName} → ${activeSummary!.dropArea}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.brandBlue100,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.surfaceWhite,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: "Today's Summary",
                subtitle: today.date.isNotEmpty ? today.date : 'Today',
              ),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 300;
                  final cols = isCompact ? 1 : (constraints.maxWidth >= 560 ? 4 : 2);
                  final tScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45);
                  return GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: ((isCompact ? 3.2 : 2.1) / tScale).clamp(1.2, 3.2),
                    children: [
                      _KpiTile(
                        label: 'Today Assigned',
                        value: '${today.assignedCount}',
                        accent: AppColors.brandBlue900,
                      ),
                      _KpiTile(
                        label: 'Completed Today',
                        value: '${today.completedCount}',
                        accent: AppColors.safetyGreen,
                      ),
                      _KpiTile(
                        label: 'Pending / Active',
                        value: '${today.pendingCount}',
                        accent: AppColors.brandOrange600,
                      ),
                      _KpiTile(
                        label: 'Failed / Returned',
                        value: '${today.failedOrCancelledCount}',
                        accent: AppColors.textSecondary,
                      ),
                    ],
                  );
                },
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
              SectionHeader(
                title: 'Delivery Queue Overview',
                subtitle: 'Verified backend assignment counts',
                trailing: TextButton(
                  onPressed: onOpenDeliveriesTab,
                  child: const Text('Deliveries'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _CompactCountTile(
                      label: 'Eligible',
                      value: '${delivery.newAvailableCount}',
                      color: AppColors.brandOrange600,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _CompactCountTile(
                      label: 'Active',
                      value: '${delivery.activeCount}',
                      color: AppColors.brandBlue900,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _CompactCountTile(
                      label: 'Completed',
                      value: '${delivery.completedCount}',
                      color: AppColors.safetyGreen,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _CompactCountTile(
                      label: 'Total',
                      value: '${delivery.totalAssignedCount}',
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _CompactCountTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _CompactCountTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}
