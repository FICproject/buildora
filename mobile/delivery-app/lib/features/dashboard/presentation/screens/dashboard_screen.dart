import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../providers/dashboard_providers.dart';
import '../widgets/availability_card.dart';
import '../widgets/dashboard_header_card.dart';
import '../widgets/delivery_summary_section.dart';
import '../widgets/device_readiness_card.dart';
import '../widgets/earnings_and_performance_section.dart';
import '../widgets/recent_activity_and_alerts_section.dart';

/// Phase 5 Delivery Partner Home Dashboard & Shift Availability Screen.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(dashboardControllerProvider.notifier).initialize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref
          .read(dashboardControllerProvider.notifier)
          .refreshDashboard(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardControllerProvider);
    final controller = ref.read(dashboardControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final snap = dash.snapshot;
    final unread = snap?.unreadNotificationsCount ?? 0;

    return AppScaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
        ),
        actions: [
          IconButton(
            key: const Key('dashboard_refresh_btn'),
            tooltip: 'Refresh Dashboard',
            onPressed:
                dash.isRefreshing ? null : () => controller.refreshDashboard(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                key: const Key('dashboard_notifications_btn'),
                tooltip: 'Notifications',
                onPressed: () => context.push(RoutePaths.notifications),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
              if (unread > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.brandOrange500,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        color: AppColors.surfaceWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            key: const Key('dashboard_profile_btn'),
            tooltip: 'Profile',
            onPressed: () => context.go(RoutePaths.profile),
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner access...',
            );
          }

          if (dash.isLoading && snap == null) {
            return const _DashboardLoadingSkeleton();
          }

          if (snap == null) {
            return AppErrorView(
              title: 'Unable to Load Dashboard',
              message: dash.errorMessage ??
                  'Check your connection and retry loading your partner dashboard.',
              retryLabel: 'Retry',
              onRetry: () => controller.initialize(),
            );
          }

          return RefreshIndicator(
            onRefresh: () => controller.refreshDashboard(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ResponsivePadding(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dash.errorMessage != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.errorBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          dash.errorMessage!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                    DashboardHeaderCard(
                      partner: snap.partner,
                      onProfileTap: () => context.go(RoutePaths.profile),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AvailabilityCard(
                      availability: snap.availability,
                      readiness: dash.readiness,
                      isToggling: dash.isTogglingAvailability,
                      availabilityError: dash.availabilityError,
                      availabilitySuccessMessage:
                          dash.availabilitySuccessMessage,
                      onToggleRequested: controller.toggleAvailability,
                      onOpenLocationSettings: controller.openLocationSettings,
                      onOpenAppSettings: controller.openAppSettings,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DeviceReadinessCard(
                      readiness: dash.readiness,
                      socketState: dash.socketState,
                      onRequestLocationPermission:
                          controller.requestLocationPermission,
                      onOpenLocationSettings: controller.openLocationSettings,
                      onOpenAppSettings: controller.openAppSettings,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DeliverySummarySection(
                      today: snap.todaySummary,
                      delivery: snap.deliverySummary,
                      activeSummary: snap.activeDeliverySummary,
                      onOpenDeliveriesTab: () =>
                          context.go(RoutePaths.deliveryRequests),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    EarningsAndPerformanceSection(
                      earnings: snap.earnings,
                      performance: snap.performance,
                      onOpenEarningsTab: () => context.go(RoutePaths.earnings),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    RecentActivityAndAlertsSection(
                      alerts: snap.alerts,
                      recentActivity: snap.recentActivity,
                      onOpenNotifications: () =>
                          context.push(RoutePaths.notifications),
                      onOpenHistory: () => context.go(RoutePaths.history),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DashboardLoadingSkeleton extends StatelessWidget {
  const _DashboardLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      child: ResponsivePadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSkeletonBox(height: 84),
            SizedBox(height: AppSpacing.md),
            AppSkeletonBox(height: 140),
            SizedBox(height: AppSpacing.md),
            AppSkeletonBox(height: 120),
            SizedBox(height: AppSpacing.md),
            AppSkeletonBox(height: 180),
          ],
        ),
      ),
    );
  }
}
