import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/entities/live_tracking_entities.dart';
import '../providers/live_tracking_providers.dart';
import '../widgets/live_tracking_map_widget.dart';
import '../widgets/live_tracking_status_panel.dart';

final liveTrackingEnableOsmTilesProvider = Provider<bool>((ref) => true);

class LiveMapScreen extends ConsumerStatefulWidget {
  final String? vendorOrderId;

  const LiveMapScreen({super.key, this.vendorOrderId});

  @override
  ConsumerState<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends ConsumerState<LiveMapScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(liveTrackingControllerProvider.notifier)
          .initialize(vendorOrderId: widget.vendorOrderId);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref
          .read(liveTrackingControllerProvider.notifier)
          .refreshTracking(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(liveTrackingControllerProvider);
    final ctrl = ref.read(liveTrackingControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final enableTiles = ref.watch(liveTrackingEnableOsmTilesProvider);
    final a = st.assignment;

    ref.listen<LiveTrackingState>(liveTrackingControllerProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionErrorMessage != null &&
          next.actionErrorMessage != prev?.actionErrorMessage) {
        AppSnackBar.showError(context, next.actionErrorMessage!);
      }
    });

    return AppScaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RoutePaths.dashboard);
            }
          },
        ),
        title: const Text('Live Delivery Map'),
        actions: [
          IconButton(
            key: const Key('live_map_refresh_btn'),
            tooltip: 'Refresh Live Map',
            onPressed: st.isRefreshing ? null : () => ctrl.refreshTracking(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying live tracking access...',
            );
          }

          if (st.isLoading && a == null) {
            return const AppLoadingIndicator(
              message: 'Loading live delivery map...',
            );
          }

          if (a == null && st.errorMessage != null) {
            return AppErrorView(
              title: 'Live Map Unavailable',
              message: st.errorMessage!,
              retryLabel: 'Retry',
              onRetry: () =>
                  ctrl.initialize(vendorOrderId: widget.vendorOrderId),
            );
          }

          if (a == null) {
            return AppEmptyView(
              title: 'No Active Delivery to Track',
              message:
                  'Live GPS tracking and route maps activate automatically once you accept a delivery assignment.',
              icon: Icons.map_outlined,
              actionLabel: 'Browse Requests',
              onAction: () => context.go(RoutePaths.deliveryRequests),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ctrl.refreshTracking(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ResponsivePadding(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LiveTrackingMapWidget(
                        assignment: a,
                        stage: st.stage,
                        currentFix: st.currentFix,
                        isTrackingActive: st.isTrackingActive,
                        enableOsmNetworkTiles: enableTiles,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      LiveTrackingStatusPanel(
                        assignment: a,
                        stage: st.stage,
                        permissionStatus: st.permissionStatus,
                        currentFix: st.currentFix,
                        lastTransmittedAt: st.lastTransmittedAt,
                        trackingAuthorized: st.trackingAuthorized,
                        isTrackingActive: st.isTrackingActive,
                        isPausedByPartner: st.isPausedByPartner,
                        trackingNotice: st.trackingNotice,
                        onRequestPermission: () =>
                            ctrl.requestLocationPermission(background: false),
                        onRequestBackgroundPermission: () =>
                            ctrl.requestLocationPermission(background: true),
                        onOpenLocationSettings: ctrl.openLocationSettings,
                        onOpenAppSettings: ctrl.openDeviceAppSettings,
                        onNavigateExternal: ctrl.launchExternalNavigation,
                        onTogglePause: ctrl.togglePauseTracking,
                        onOpenStageWorkflow: () {
                          final routeName =
                              st.stage == ActiveTrackingStage.toCustomer
                                  ? RouteNames.deliveryCompletion
                                  : RouteNames.pickup;
                          context.pushNamed(
                            routeName,
                            queryParameters: {'id': a.vendorOrderId},
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
