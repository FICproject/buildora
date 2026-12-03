import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/warehouse_models.dart';

class WarehouseVerificationBadge extends StatelessWidget {
  const WarehouseVerificationBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final WarehouseVerificationStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon) = switch (status) {
      WarehouseVerificationStatus.approved => (
          AppColors.success,
          AppColors.successSoft,
          Icons.verified_outlined,
        ),
      WarehouseVerificationStatus.pendingVerification => (
          AppColors.warning,
          AppColors.warningSoft,
          Icons.hourglass_top_rounded,
        ),
      WarehouseVerificationStatus.rejected => (
          AppColors.danger,
          AppColors.dangerSoft,
          Icons.error_outline_rounded,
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

class WarehouseOperationalBadge extends StatelessWidget {
  const WarehouseOperationalBadge({super.key, required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final fg = isActive ? AppColors.success : AppColors.textSecondary;
    final bg = isActive ? AppColors.successSoft : AppColors.surfaceSubtle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

class WarehouseKpiGrid extends StatelessWidget {
  const WarehouseKpiGrid({
    super.key,
    required this.summary,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  final WarehouseSummary summary;
  final WarehouseFilterStatus selectedStatus;
  final ValueChanged<WarehouseFilterStatus> onSelectStatus;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _WhKpiCard(
        title: 'Total Locations',
        value: '${summary.totalWarehouses}',
        subtitle: '${summary.activeWarehouses} operational',
        color: AppColors.primary,
        bgColor: AppColors.primarySoft,
        icon: Icons.warehouse_outlined,
        selected: selectedStatus == WarehouseFilterStatus.all,
        onTap: () => onSelectStatus(WarehouseFilterStatus.all),
      ),
      _WhKpiCard(
        title: 'Active Hubs',
        value: '${summary.activeWarehouses}',
        subtitle: '${summary.inactiveWarehouses} inactive',
        color: AppColors.success,
        bgColor: AppColors.successSoft,
        icon: Icons.check_circle_outline_rounded,
        selected: selectedStatus == WarehouseFilterStatus.active,
        onTap: () => onSelectStatus(WarehouseFilterStatus.active),
      ),
      _WhKpiCard(
        title: 'Approved',
        value: '${summary.approvedLocations}',
        subtitle: '${summary.pendingVerification} pending review',
        color: AppColors.info,
        bgColor: AppColors.infoSoft,
        icon: Icons.verified_outlined,
        selected: selectedStatus == WarehouseFilterStatus.approved,
        onTap: () => onSelectStatus(WarehouseFilterStatus.approved),
      ),
      if (summary.pendingVerification > 0)
        _WhKpiCard(
          title: 'Pending Review',
          value: '${summary.pendingVerification}',
          subtitle: 'Awaiting Admin check',
          color: AppColors.warning,
          bgColor: AppColors.warningSoft,
          icon: Icons.hourglass_top_rounded,
          selected: selectedStatus == WarehouseFilterStatus.pendingVerification,
          onTap: () =>
              onSelectStatus(WarehouseFilterStatus.pendingVerification),
        ),
      if (summary.rejectedLocations > 0)
        _WhKpiCard(
          title: 'Rejected',
          value: '${summary.rejectedLocations}',
          subtitle: 'Needs correction',
          color: AppColors.danger,
          bgColor: AppColors.dangerSoft,
          icon: Icons.error_outline_rounded,
          selected: selectedStatus == WarehouseFilterStatus.rejected,
          onTap: () => onSelectStatus(WarehouseFilterStatus.rejected),
        ),
    ];

    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, idx) => cards[idx],
      ),
    );
  }
}

class _WhKpiCard extends StatelessWidget {
  const _WhKpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.bgColor,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final Color bgColor;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 148,
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 15, color: color),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: AppTextStyles.headlineMedium.copyWith(color: color),
            ),
            Text(
              subtitle,
              style: AppTextStyles.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
