import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/dashboard_models.dart';

class DashboardQuickActionsGrid extends StatelessWidget {
  const DashboardQuickActionsGrid({
    super.key,
    required this.onNavigate,
  });

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    const actions = <_QuickActionItem>[
      _QuickActionItem(
        label: 'Add Product',
        icon: Icons.add_box_outlined,
        route: '${RoutePaths.products}?action=new',
      ),
      _QuickActionItem(
        label: 'Manage Products',
        icon: Icons.inventory_2_outlined,
        route: RoutePaths.products,
      ),
      _QuickActionItem(
        label: 'Manage Inventory',
        icon: Icons.fact_check_outlined,
        route: RoutePaths.inventory,
      ),
      _QuickActionItem(
        label: 'Manage Orders',
        icon: Icons.shopping_bag_outlined,
        route: RoutePaths.orders,
      ),
      _QuickActionItem(
        label: 'Dispatch Hubs',
        icon: Icons.warehouse_outlined,
        route: RoutePaths.warehouses,
      ),
      _QuickActionItem(
        label: 'Settlements',
        icon: Icons.account_balance_wallet_outlined,
        route: RoutePaths.earnings,
      ),
    ];

    final columns = MediaQuery.of(context).size.width >= 720 ? 3 : 2;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Quick Actions',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.sm),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: actions.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: AppSpacing.xs,
              mainAxisSpacing: AppSpacing.xs,
              mainAxisExtent: 50 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4),
            ),
            itemBuilder: (_, index) {
              final act = actions[index];
              return OutlinedButton.icon(
                onPressed: () => onNavigate(act.route),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                ),
                icon: Icon(act.icon, size: 18, color: AppColors.primary),
                label: Text(
                  act.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class RecentOrdersSection extends StatelessWidget {
  const RecentOrdersSection({
    super.key,
    required this.orders,
    required this.onViewAllTap,
    required this.onOrderTap,
  });

  final List<RecentOrderSummary> orders;
  final VoidCallback onViewAllTap;
  final ValueChanged<String> onOrderTap;

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Recent Orders',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                child: const Text('View All'),
              ),
            ],
          ),
          if (orders.isEmpty)
            Text(
              'No recent orders placed yet.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            ...orders.map((ord) {
              final dateText = ord.createdAt != null
                  ? DateFormat('dd MMM, hh:mm a').format(ord.createdAt!)
                  : 'Recent';
              return InkWell(
                onTap: () => onOrderTap(ord.orderNumber),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.border, width: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              ord.orderNumber,
                              style: AppTextStyles.labelLarge,
                            ),
                          ),
                          Text(
                            _inr.format(ord.totalAmount),
                            style: AppTextStyles.labelLarge.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${ord.customerName} · $dateText',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        ord.itemsSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: 4,
                        children: <Widget>[
                          StatusBadge(
                            label: ord.status.replaceAll('_', ' '),
                            tone: _orderTone(ord.status),
                          ),
                          StatusBadge(
                            label: 'Payment: ${ord.paymentStatus}',
                            tone: ord.paymentStatus == 'PAID'
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  StatusTone _orderTone(String status) {
    return switch (status) {
      'DELIVERED' || 'COMPLETED' => StatusTone.success,
      'NEW' => StatusTone.brand,
      'CANCELLED' || 'REJECTED' || 'RETURNED' => StatusTone.danger,
      'ACCEPTED' ||
      'VENDOR_ACCEPTED' ||
      'PROCESSING' ||
      'PREPARING' ||
      'PACKED' ||
      'READY_FOR_PICKUP' ||
      'READY_FOR_DISPATCH' =>
        StatusTone.warning,
      _ => StatusTone.info,
    };
  }
}

class RecentProductActivitySection extends StatelessWidget {
  const RecentProductActivitySection({
    super.key,
    required this.products,
    required this.onViewAllTap,
    required this.onProductTap,
  });

  final List<RecentProductActivityItem> products;
  final VoidCallback onViewAllTap;
  final ValueChanged<RecentProductActivityItem> onProductTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Recent Product Activity',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                child: const Text('View All'),
              ),
            ],
          ),
          if (products.isEmpty)
            Text(
              'No products added to your catalog yet.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            ...products.map((prod) {
              return InkWell(
                onTap: () => onProductTap(prod),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.border, width: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              prod.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelLarge,
                            ),
                          ),
                          StatusBadge(
                            label: prod.approvalStatus.replaceAll('_', ' '),
                            tone: _approvalTone(prod.approvalStatus),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${prod.brand} · SKU: ${prod.sku} · Stock: ${prod.stockCount}',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (prod.approvalStatus == 'REJECTED' &&
                          (prod.rejectionReason?.isNotEmpty ?? false))
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Action Required: ${prod.rejectionReason!}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (prod.isLowStock)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: StatusBadge(
                            label: prod.stockCount <= 0
                                ? 'Out of Stock'
                                : 'Low Stock (${prod.stockCount} left)',
                            tone: StatusTone.warning,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  StatusTone _approvalTone(String status) {
    return switch (status) {
      'APPROVED' => StatusTone.success,
      'PENDING_APPROVAL' => StatusTone.warning,
      'REJECTED' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
  }
}

class RecentSettlementsSection extends StatelessWidget {
  const RecentSettlementsSection({
    super.key,
    required this.settlements,
    required this.onViewAllTap,
  });

  final List<RecentSettlementItem> settlements;
  final VoidCallback onViewAllTap;

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Recent Settlements',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                child: const Text('View All'),
              ),
            ],
          ),
          if (settlements.isEmpty)
            Text(
              'No settlement payouts processed yet.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            ...settlements.map((stl) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        stl.settlementNumber,
                        style: AppTextStyles.labelLarge,
                      ),
                    ),
                    Text(
                      _inr.format(stl.netAmount),
                      style: AppTextStyles.labelLarge,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    StatusBadge(
                      label: stl.status,
                      tone: stl.status == 'PAID'
                          ? StatusTone.success
                          : StatusTone.warning,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _QuickActionItem {
  const _QuickActionItem({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}
