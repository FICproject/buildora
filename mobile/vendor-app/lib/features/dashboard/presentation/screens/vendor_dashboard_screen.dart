import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/vendor_app_bar.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../../notifications/presentation/providers/notifications_providers.dart';
import '../../data/models/dashboard_models.dart';
import '../providers/dashboard_controller.dart';
import '../widgets/dashboard_activity_and_actions.dart';
import '../widgets/dashboard_analytics_charts.dart';
import '../widgets/dashboard_header_card.dart';
import '../widgets/dashboard_kpi_grid.dart';

class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  ConsumerState<VendorDashboardScreen> createState() =>
      _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  StreamSubscription<bool>? _connectivitySub;
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(dashboardControllerProvider.notifier).loadInitial();
      _initConnectivity();
    });
  }

  Future<void> _initConnectivity() async {
    try {
      final networkInfo = ref.read(networkInfoProvider);
      final connected = await networkInfo.isConnected;
      if (mounted) {
        setState(() => _isOffline = !connected);
      }
      _connectivitySub = networkInfo.onConnectivityChanged.listen((online) {
        if (mounted) {
          setState(() => _isOffline = !online);
          if (online &&
              ref.read(dashboardControllerProvider).errorKind ==
                  AppErrorKind.network) {
            ref.read(dashboardControllerProvider.notifier).refresh();
          }
        }
      });
    } catch (_) {
      // Safe fallback in isolated widget tests.
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _pickCustomDateRange({required bool isOrders}) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(
        start: DateTime.now().subtract(const Duration(days: 14)),
        end: DateTime.now(),
      ),
    );
    if (picked == null || !mounted) return;
    final startStr = DateFormat('yyyy-MM-dd').format(picked.start);
    final endStr = DateFormat('yyyy-MM-dd').format(picked.end);
    final ctrl = ref.read(dashboardControllerProvider.notifier);
    if (isOrders) {
      await ctrl.updateOrdersFilter(startDate: startStr, endDate: endStr);
    } else {
      await ctrl.updateSalesFilter(startDate: startStr, endDate: endStr);
    }
  }

  void _openDrilldownSheet(BucketTarget target) {
    final ctrl = ref.read(dashboardControllerProvider.notifier);
    ctrl.openDrilldown(target);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => Consumer(
        builder: (ctx, sheetRef, __) {
          final state = sheetRef.watch(dashboardControllerProvider);
          return AnalyticsDrilldownSheet(
            target: state.activeDrilldown ?? target,
            isLoading: state.isDrilldownLoading,
            pageData: state.drilldownPage,
            error: state.drilldownError,
            onPageChange: ctrl.loadDrilldownPage,
            onOrderTap: (orderNumber) =>
                context.go('${RoutePaths.orders}?search=$orderNumber'),
          );
        },
      ),
    ).whenComplete(ctrl.closeDrilldown);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authSessionProvider);
    final vendor = authState.vendor;
    final dashState = ref.watch(dashboardControllerProvider);
    final controller = ref.read(dashboardControllerProvider.notifier);

    if (vendor == null) {
      return const SizedBox.shrink();
    }

    final bundle = dashState.bundle;
    final kpis = bundle?.kpis ?? const DashboardKpis();
    final analytics = bundle?.analytics ?? const AnalyticsOverviewData();
    final pendingOrdersCount = kpis.newOrders + kpis.processingOrders;

    return VendorShellScaffold(
      currentRoute: RoutePaths.dashboard,
      pendingOrdersBadge: pendingOrdersCount,
      appBar: VendorAppBar(
        title: 'Vendor Dashboard',
        subtitle: 'Business Overview',
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh Dashboard',
            onPressed: dashState.isRefreshing ? null : controller.refresh,
            icon: dashState.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: controller.refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  DashboardHeaderCard(
                    vendor: vendor,
                    unreadNotifications: ref.watch(
                      notificationsControllerProvider.select(
                        (s) => s.hasInitialized
                            ? s.unreadCount
                            : (bundle?.unreadNotificationsCount ?? 0),
                      ),
                    ),
                    lastUpdatedAt: bundle?.fetchedAt,
                    onNotificationsTap: () =>
                        context.go(RoutePaths.notifications),
                    onProfileTap: () => context.go(RoutePaths.businessProfile),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_isOffline) ...<Widget>[
                    _BannerAlert(
                      message:
                          'You are currently offline. Showing last available data — reconnect and pull down to refresh.',
                      isError: false,
                      onRetry: controller.refresh,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (dashState.errorMessage != null) ...<Widget>[
                    _BannerAlert(
                      message: dashState.errorMessage!,
                      isError: true,
                      onRetry: controller.refresh,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  DashboardKpiGrid(
                    kpis: kpis,
                    isLoading: dashState.isLoading && !dashState.hasData,
                    metricsPeriod: dashState.filters.metricsPeriod,
                    onMetricsPeriodChanged: controller.updateMetricsPeriod,
                    onNavigate: context.go,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (bundle != null && bundle.isEmptyStore) ...<Widget>[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Your BUILDORA 60 Supplier Store is Live',
                            style: AppTextStyles.titleMedium.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Add your first construction or building materials SKU to start receiving hyperlocal contractor & customer orders.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  DashboardQuickActionsGrid(onNavigate: context.go),
                  const SizedBox(height: AppSpacing.md),
                  OrdersOverviewChartCard(
                    overview: analytics.ordersOverview,
                    filters: dashState.filters,
                    isLoading:
                        dashState.isLoading || dashState.isFilteringAnalytics,
                    onGranularityChanged: (g) => controller.updateOrdersFilter(
                      granularity: g,
                      startDate: '',
                      endDate: '',
                    ),
                    onPickCustomRange: () =>
                        _pickCustomDateRange(isOrders: true),
                    onClearCustomRange: () => controller.updateOrdersFilter(
                      startDate: '',
                      endDate: '',
                    ),
                    onBucketTap: _openDrilldownSheet,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SalesOverviewChartCard(
                    overview: analytics.salesOverview,
                    filters: dashState.filters,
                    isLoading:
                        dashState.isLoading || dashState.isFilteringAnalytics,
                    onGranularityChanged: (g) => controller.updateSalesFilter(
                      granularity: g,
                      startDate: '',
                      endDate: '',
                    ),
                    onPickCustomRange: () =>
                        _pickCustomDateRange(isOrders: false),
                    onClearCustomRange: () => controller.updateSalesFilter(
                      startDate: '',
                      endDate: '',
                    ),
                    onBucketTap: _openDrilldownSheet,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ProductBrandDonutCard(
                    productsSplit: analytics.productsSplit,
                    brandsSplit: analytics.brandsSplit,
                    onNavigate: context.go,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TopBrandsCard(
                    brands: analytics.topBrandsBySales,
                    onBrandTap: (brand) => context.go(
                      '${RoutePaths.products}?brand=${Uri.encodeComponent(brand)}',
                    ),
                    onViewAllTap: () =>
                        context.go('${RoutePaths.reports}?tab=BRANDS'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RecentOrdersSection(
                    orders:
                        bundle?.recentOrders ?? const <RecentOrderSummary>[],
                    onViewAllTap: () => context.go(RoutePaths.orders),
                    onOrderTap: (orderNumber) => context.go(
                      RoutePaths.orderDetail.replaceFirst(
                        ':orderId',
                        Uri.encodeComponent(orderNumber),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RecentProductActivitySection(
                    products: bundle?.recentProducts ??
                        const <RecentProductActivityItem>[],
                    onViewAllTap: () => context.go(RoutePaths.products),
                    onProductTap: (_) => context.go(RoutePaths.products),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RecentSettlementsSection(
                    settlements: bundle?.recentSettlements ??
                        const <RecentSettlementItem>[],
                    onViewAllTap: () => context.go(RoutePaths.earnings),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'Vendor Session',
                          style: AppTextStyles.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Signed in as ${vendor.email ?? vendor.phone ?? vendor.vendorId}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: 'Sign Out',
                          variant: AppButtonVariant.danger,
                          icon: Icons.logout_rounded,
                          onPressed: () =>
                              ref.read(authSessionProvider.notifier).signOut(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BannerAlert extends StatelessWidget {
  const _BannerAlert({
    required this.message,
    required this.isError,
    required this.onRetry,
  });

  final String message;
  final bool isError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final bg = isError ? AppColors.dangerSoft : AppColors.warningSoft;
    final fg = isError ? AppColors.danger : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isError ? Icons.error_outline_rounded : Icons.wifi_off_rounded,
            size: 20,
            color: fg,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
