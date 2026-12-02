import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class RecentActivityAndAlertsSection extends StatelessWidget {
  final List<DashboardAlertItem> alerts;
  final List<DashboardActivityItem> recentActivity;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenHistory;

  const RecentActivityAndAlertsSection({
    super.key,
    required this.alerts,
    required this.recentActivity,
    required this.onOpenNotifications,
    required this.onOpenHistory,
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
                title: 'Alerts & Updates',
                trailing: TextButton(
                  onPressed: onOpenNotifications,
                  child: const Text('View All'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (alerts.isEmpty)
                Text(
                  'No account or dispatch alerts right now.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                )
              else
                ...alerts.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm + 2),
                      decoration: BoxDecoration(
                        color: a.read
                            ? AppColors.surfaceSubtle
                            : AppColors.brandBlue50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  a.title,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              AppStatusBadge(
                                label: a.severity,
                                tone: _severityTone(a.severity),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            a.message,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                title: 'Recent Delivery Activity',
                trailing: TextButton(
                  onPressed: onOpenHistory,
                  child: const Text('History'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (recentActivity.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text(
                      'No deliveries assigned yet. Switch Online when ready to receive dispatches.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                )
              else
                ...recentActivity.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: AppColors.brandBlue900,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '#${item.orderNumber}',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '${item.pickupWarehouseName} → ${item.dropArea}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (item.updatedAt != null &&
                                  item.updatedAt!.isNotEmpty)
                                Text(
                                  _shortTs(item.updatedAt!),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        AppStatusBadge(
                          label: item.status,
                          tone: _shipmentTone(item.status),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  AppStatusTone _severityTone(String severity) {
    return switch (severity.toUpperCase()) {
      'SUCCESS' => AppStatusTone.success,
      'WARNING' => AppStatusTone.warning,
      'CRITICAL' => AppStatusTone.error,
      _ => AppStatusTone.info,
    };
  }

  AppStatusTone _shipmentTone(String status) {
    return switch (status.toUpperCase()) {
      'DELIVERED' => AppStatusTone.success,
      'FAILED_DELIVERY' || 'RETURNED' => AppStatusTone.error,
      'OUT_FOR_DELIVERY' || 'IN_TRANSIT' || 'PICKED_UP' => AppStatusTone.info,
      _ => AppStatusTone.warning,
    };
  }

  String _shortTs(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
