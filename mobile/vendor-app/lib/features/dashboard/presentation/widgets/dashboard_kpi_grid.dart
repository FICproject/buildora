import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/models/dashboard_models.dart';

class DashboardKpiGrid extends StatelessWidget {
  const DashboardKpiGrid({
    super.key,
    required this.kpis,
    required this.isLoading,
    required this.metricsPeriod,
    required this.onMetricsPeriodChanged,
    required this.onNavigate,
  });

  final DashboardKpis kpis;
  final bool isLoading;
  final String metricsPeriod;
  final ValueChanged<String> onMetricsPeriodChanged;
  final ValueChanged<String> onNavigate;

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );
  static final NumberFormat _intFormat = NumberFormat.decimalPattern('en_IN');

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return _buildSkeletonGrid(context);
    }

    final heroCards = <_KpiCardItem>[
      _KpiCardItem(
        title: 'Total Orders',
        value: _intFormat.format(kpis.totalOrders),
        growthPct: kpis.ordersGrowthPct,
        icon: Icons.shopping_cart_outlined,
        iconColor: AppColors.primary,
        iconBg: AppColors.primarySoft,
        destinationRoute: '/orders',
      ),
      _KpiCardItem(
        title: 'Total Sales',
        value: _inrFormat.format(kpis.totalSales),
        growthPct: kpis.salesGrowthPct,
        icon: Icons.currency_rupee_rounded,
        iconColor: AppColors.primary,
        iconBg: AppColors.primarySoft,
        destinationRoute: '/reports',
      ),
      _KpiCardItem(
        title: 'Total Products',
        value: _intFormat.format(kpis.totalProducts),
        growthPct: kpis.productsGrowthPct,
        icon: Icons.inventory_2_outlined,
        iconColor: AppColors.primary,
        iconBg: AppColors.primarySoft,
        destinationRoute: '/products',
      ),
      _KpiCardItem(
        title: 'Total Brands',
        value: _intFormat.format(kpis.totalBrands),
        icon: Icons.layers_outlined,
        iconColor: AppColors.warning,
        iconBg: AppColors.goldSoft,
        highlightBorderColor: AppColors.gold,
        destinationRoute: '/reports?tab=BRANDS',
      ),
      _KpiCardItem(
        title: 'Active Products',
        value: _intFormat.format(kpis.activeProducts),
        icon: Icons.check_circle_outline_rounded,
        iconColor: AppColors.success,
        iconBg: AppColors.successSoft,
        destinationRoute: '/products?status=ACTIVE',
      ),
      _KpiCardItem(
        title: 'Low Stock Alerts',
        value: _intFormat.format(kpis.lowStockCount),
        icon: Icons.warning_amber_rounded,
        iconColor: AppColors.danger,
        iconBg: AppColors.dangerSoft,
        destinationRoute: '/inventory?status=LOW_STOCK',
      ),
    ];

    final pipelineChips = <_PipelineMetric>[
      _PipelineMetric(
        label: 'Pending Approvals',
        value: _intFormat.format(kpis.pendingApprovalProducts),
        accent: AppColors.warning,
        route: '/products?status=PENDING_APPROVAL',
      ),
      _PipelineMetric(
        label: 'Rejected Products',
        value: _intFormat.format(kpis.rejectedProducts),
        accent: AppColors.danger,
        route: '/products?status=REJECTED',
      ),
      _PipelineMetric(
        label: 'Pending Orders',
        value: _intFormat.format(kpis.newOrders),
        accent: AppColors.primary,
        route: '/orders?status=NEW',
      ),
      _PipelineMetric(
        label: 'Processing Orders',
        value: _intFormat.format(kpis.processingOrders),
        accent: AppColors.info,
        route: '/orders?status=PREPARING',
      ),
      _PipelineMetric(
        label: 'Completed Orders',
        value: _intFormat.format(kpis.deliveredOrders),
        accent: AppColors.success,
        route: '/orders?status=DELIVERED',
      ),
      _PipelineMetric(
        label: 'Cancelled Orders',
        value: _intFormat.format(kpis.cancelledOrders),
        accent: AppColors.danger,
        route: '/orders?status=REJECTED_CANCELLED',
      ),
      _PipelineMetric(
        label: 'Pending Settlement',
        value: _inrFormat.format(kpis.pendingSettlement),
        accent: AppColors.primary,
        route: '/earnings',
      ),
    ];

    final width = MediaQuery.of(context).size.width;
    final columns = width >= 720 ? 3 : 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: heroCards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            mainAxisExtent: 126 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45),
          ),
          itemBuilder: (context, index) => _KpiCardWidget(
            item: heroCards[index],
            onTap: () => onNavigate(heroCards[index].destinationRoute),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Catalog & Order Operations Breakdown',
                      style: AppTextStyles.titleMedium,
                    ),
                  ),
                  _PeriodChips(
                    selected: metricsPeriod,
                    onChanged: onMetricsPeriodChanged,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: pipelineChips
                    .map(
                      (m) => InkWell(
                        onTap: () => onNavigate(m.route),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusMd,
                            ),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                m.label,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                m.value,
                                style: AppTextStyles.titleMedium.copyWith(
                                  color: m.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSkeletonGrid(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final columns = width >= 720 ? 3 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
        mainAxisExtent: 126,
      ),
      itemBuilder: (_, __) => const _KpiSkeletonCard(),
    );
  }
}

class _KpiCardItem {
  const _KpiCardItem({
    required this.title,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.destinationRoute,
    this.growthPct,
    this.highlightBorderColor,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String destinationRoute;
  final double? growthPct;
  final Color? highlightBorderColor;
}

class _KpiCardWidget extends StatelessWidget {
  const _KpiCardWidget({
    required this.item,
    required this.onTap,
  });

  final _KpiCardItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final growth = item.growthPct;
    final isPositive = (growth ?? 0) >= 0;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm + 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: item.highlightBorderColor ?? AppColors.border,
              width: item.highlightBorderColor != null ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: item.iconBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, size: 18, color: item.iconColor),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item.value,
                      style: AppTextStyles.headlineMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (growth != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          isPositive
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          size: 13,
                          color:
                              isPositive ? AppColors.success : AppColors.danger,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${isPositive ? '+' : ''}${growth.toStringAsFixed(1)}%',
                          style: AppTextStyles.caption.copyWith(
                            color: isPositive
                                ? AppColors.success
                                : AppColors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PipelineMetric {
  const _PipelineMetric({
    required this.label,
    required this.value,
    required this.accent,
    required this.route,
  });

  final String label;
  final String value;
  final Color accent;
  final String route;
}

class _PeriodChips extends StatelessWidget {
  const _PeriodChips({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const options = <MapEntry<String, String>>[
      MapEntry<String, String>('all', 'All'),
      MapEntry<String, String>('today', 'Today'),
      MapEntry<String, String>('7d', '7D'),
      MapEntry<String, String>('30d', '30D'),
    ];

    return Wrap(
      spacing: 4,
      children: options.map((opt) {
        final active = selected == opt.key;
        return ChoiceChip(
          label: Text(opt.value),
          selected: active,
          visualDensity: VisualDensity.compact,
          selectedColor: AppColors.primarySoft,
          labelStyle: AppTextStyles.caption.copyWith(
            color: active ? AppColors.primary : AppColors.textSecondary,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
          onSelected: (_) => onChanged(opt.key),
        );
      }).toList(growable: false),
    );
  }
}

class _KpiSkeletonCard extends StatelessWidget {
  const _KpiSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ],
          ),
          Container(
            width: 72,
            height: 22,
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    );
  }
}
