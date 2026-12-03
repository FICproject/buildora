import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_providers.dart';
import '../../core/routing/route_names.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';

class VendorShellScaffold extends ConsumerWidget {
  const VendorShellScaffold({
    super.key,
    required this.currentRoute,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.pendingOrdersBadge = 0,
  });

  final String currentRoute;
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final int pendingOrdersBadge;

  int get _selectedIndex {
    if (currentRoute.startsWith(RoutePaths.orders)) return 1;
    if (currentRoute.startsWith(RoutePaths.products)) return 2;
    if (currentRoute.startsWith(RoutePaths.inventory)) return 3;
    if (currentRoute == RoutePaths.dashboard) return 0;
    return 4;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: appBar,
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primarySoft,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go(RoutePaths.dashboard);
              break;
            case 1:
              context.go(RoutePaths.orders);
              break;
            case 2:
              context.go(RoutePaths.products);
              break;
            case 3:
              context.go(RoutePaths.inventory);
              break;
            case 4:
              _showMoreSheet(context, ref);
              break;
          }
        },
        destinations: <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon:
                Icon(Icons.dashboard_rounded, color: AppColors.primary),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: _badgedIcon(Icons.shopping_bag_outlined, pendingOrdersBadge),
            selectedIcon: _badgedIcon(
              Icons.shopping_bag_rounded,
              pendingOrdersBadge,
              color: AppColors.primary,
            ),
            label: 'Orders',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon:
                Icon(Icons.inventory_2_rounded, color: AppColors.primary),
            label: 'Products',
          ),
          const NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon:
                Icon(Icons.fact_check_rounded, color: AppColors.primary),
            label: 'Inventory',
          ),
          const NavigationDestination(
            icon: Icon(Icons.menu_rounded),
            selectedIcon:
                Icon(Icons.menu_open_rounded, color: AppColors.primary),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget _badgedIcon(IconData icon, int count, {Color? color}) {
    if (count <= 0) return Icon(icon, color: color);
    return Badge(
      label: Text(count > 99 ? '99+' : '$count'),
      backgroundColor: AppColors.gold,
      textColor: AppColors.textPrimary,
      child: Icon(icon, color: color),
    );
  }

  Future<void> _showMoreSheet(BuildContext context, WidgetRef ref) {
    final items = <_MoreMenuItem>[
      const _MoreMenuItem(
        'Warehouses & Dispatch',
        Icons.warehouse_outlined,
        RoutePaths.warehouses,
      ),
      const _MoreMenuItem(
        'Pricing & Offers',
        Icons.local_offer_outlined,
        RoutePaths.pricingOffers,
      ),
      const _MoreMenuItem(
        'New Launches',
        Icons.new_releases_outlined,
        RoutePaths.newLaunches,
      ),
      const _MoreMenuItem(
        'Delivery & Pickup SLA',
        Icons.local_shipping_outlined,
        RoutePaths.delivery,
      ),
      const _MoreMenuItem(
        'Returns & Exchanges',
        Icons.assignment_return_outlined,
        RoutePaths.returns,
      ),
      const _MoreMenuItem(
        'Customers & Reviews',
        Icons.people_outline_rounded,
        RoutePaths.customers,
      ),
      const _MoreMenuItem(
        'Payments & Settlements',
        Icons.account_balance_wallet_outlined,
        RoutePaths.earnings,
      ),
      const _MoreMenuItem(
        'GST Tax Invoices',
        Icons.receipt_long_outlined,
        RoutePaths.invoices,
      ),
      const _MoreMenuItem(
        'Reports & Analytics',
        Icons.bar_chart_rounded,
        RoutePaths.reports,
      ),
      const _MoreMenuItem(
        'Notifications',
        Icons.notifications_none_rounded,
        RoutePaths.notifications,
      ),
      const _MoreMenuItem(
        'Business Profile & KYC',
        Icons.business_outlined,
        RoutePaths.businessProfile,
      ),
      const _MoreMenuItem(
        'Settings & Security',
        Icons.settings_outlined,
        RoutePaths.settings,
      ),
      const _MoreMenuItem(
        'Support & Helpline',
        Icons.support_agent_outlined,
        RoutePaths.support,
      ),
    ];

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'BUILDORA 60 Vendor Modules',
                      style: AppTextStyles.titleLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: <Widget>[
                  ...items.map(
                    (it) => ListTile(
                      leading: Icon(it.icon, color: AppColors.primary),
                      title: Text(it.label, style: AppTextStyles.bodyLarge),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go(it.route);
                      },
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: AppColors.danger,
                    ),
                    title: Text(
                      'Sign Out',
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ref.read(authSessionProvider.notifier).signOut();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreMenuItem {
  const _MoreMenuItem(this.label, this.icon, this.route);

  final String label;
  final IconData icon;
  final String route;
}
