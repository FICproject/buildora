import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';

class InventoryKpiGrid extends StatelessWidget {
  const InventoryKpiGrid({
    super.key,
    required this.summary,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  final InventorySummary summary;
  final StockHealthStatus selectedStatus;
  final ValueChanged<StockHealthStatus> onSelectStatus;

  static final NumberFormat _intFmt = NumberFormat.decimalPattern('en_IN');

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _KpiMiniCard(
        title: 'Total SKUs',
        value: _intFmt.format(summary.totalProducts),
        subtitle: '${_intFmt.format(summary.totalStockUnits)} total units',
        color: AppColors.primary,
        bgColor: AppColors.primarySoft,
        icon: Icons.inventory_2_outlined,
        selected: selectedStatus == StockHealthStatus.all,
        onTap: () => onSelectStatus(StockHealthStatus.all),
      ),
      _KpiMiniCard(
        title: 'Available Stock',
        value: _intFmt.format(summary.totalAvailableUnits),
        subtitle: '${_intFmt.format(summary.inStockCount)} in-stock SKUs',
        color: AppColors.success,
        bgColor: AppColors.successSoft,
        icon: Icons.check_circle_outline_rounded,
        selected: selectedStatus == StockHealthStatus.inStock,
        onTap: () => onSelectStatus(StockHealthStatus.inStock),
      ),
      _KpiMiniCard(
        title: 'Reserved Stock',
        value: _intFmt.format(summary.totalReservedUnits),
        subtitle: '${summary.reservedProductsCount} open-order SKUs',
        color: AppColors.info,
        bgColor: AppColors.infoSoft,
        icon: Icons.lock_clock_outlined,
        selected: selectedStatus == StockHealthStatus.reserved,
        onTap: () => onSelectStatus(StockHealthStatus.reserved),
      ),
      _KpiMiniCard(
        title: 'Low Stock Alerts',
        value: _intFmt.format(summary.lowStockCount),
        subtitle: 'At or below threshold',
        color: AppColors.warning,
        bgColor: AppColors.warningSoft,
        icon: Icons.warning_amber_rounded,
        selected: selectedStatus == StockHealthStatus.lowStock,
        onTap: () => onSelectStatus(StockHealthStatus.lowStock),
      ),
      _KpiMiniCard(
        title: 'Out of Stock',
        value: _intFmt.format(summary.outOfStockCount),
        subtitle: '0 available units',
        color: AppColors.danger,
        bgColor: AppColors.dangerSoft,
        icon: Icons.error_outline_rounded,
        selected: selectedStatus == StockHealthStatus.outOfStock,
        onTap: () => onSelectStatus(StockHealthStatus.outOfStock),
      ),
    ];

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, index) => cards[index],
      ),
    );
  }
}

class _KpiMiniCard extends StatelessWidget {
  const _KpiMiniCard({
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
        width: 158,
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
