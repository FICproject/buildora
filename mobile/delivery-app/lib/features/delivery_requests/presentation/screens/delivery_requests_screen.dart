import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../../domain/entities/delivery_request_entities.dart';
import '../providers/delivery_requests_providers.dart';
import '../widgets/delivery_request_card.dart';
import '../widgets/reject_request_dialog.dart';

class DeliveryRequestsScreen extends ConsumerStatefulWidget {
  const DeliveryRequestsScreen({super.key});

  @override
  ConsumerState<DeliveryRequestsScreen> createState() =>
      _DeliveryRequestsScreenState();
}

class _DeliveryRequestsScreenState extends ConsumerState<DeliveryRequestsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(deliveryRequestsControllerProvider.notifier).initialize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref
          .read(deliveryRequestsControllerProvider.notifier)
          .refreshRequests(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reqState = ref.watch(deliveryRequestsControllerProvider);
    final controller = ref.read(deliveryRequestsControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final feed = reqState.feed;

    ref.listen<DeliveryRequestsState>(deliveryRequestsControllerProvider,
        (prev, next) {
      if (!mounted) return;
      if (next.actionErrorMessage != null &&
          next.actionErrorMessage != prev?.actionErrorMessage) {
        AppSnackBar.showError(context, next.actionErrorMessage!);
      } else if (next.actionSuccessMessage != null &&
          next.actionSuccessMessage != prev?.actionSuccessMessage) {
        AppSnackBar.showSuccess(context, next.actionSuccessMessage!);
      }
    });

    return AppScaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BuildoraDeliveryLogo(markSize: 26, showPartnerBadge: true),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(
              child: _SocketSyncDot(state: reqState.socketState),
            ),
          ),
          IconButton(
            key: const Key('requests_refresh_btn'),
            tooltip: 'Refresh Requests',
            onPressed: reqState.isRefreshing
                ? null
                : () => controller.refreshRequests(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner eligibility...',
            );
          }

          if (reqState.isLoading && feed == null) {
            return const SingleChildScrollView(
              child: ResponsivePadding(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSkeletonBox(height: 52),
                    SizedBox(height: AppSpacing.md),
                    AppSkeletonBox(height: 180),
                    SizedBox(height: AppSpacing.md),
                    AppSkeletonBox(height: 180),
                  ],
                ),
              ),
            );
          }

          if (feed == null) {
            return AppErrorView(
              title: 'Unable to Load Delivery Requests',
              message: reqState.errorMessage ??
                  'Check your internet connection and retry.',
              retryLabel: 'Retry',
              onRetry: () => controller.initialize(),
            );
          }

          final sections = <_RequestSectionMeta>[
            _RequestSectionMeta(
              key: 'pending',
              label: 'New Requests',
              items: feed.pendingRequests,
            ),
            _RequestSectionMeta(
              key: 'accepted',
              label: 'Accepted',
              items: feed.acceptedAssignments,
            ),
            _RequestSectionMeta(
              key: 'rejected',
              label: 'Rejected',
              items: feed.rejectedRequests,
            ),
            _RequestSectionMeta(
              key: 'expired',
              label: 'Expired',
              items: feed.expiredRequests,
            ),
            _RequestSectionMeta(
              key: 'cancelled',
              label: 'Cancelled',
              items: feed.cancelledAssignments,
            ),
          ];

          final activeIdx = reqState.selectedSectionIndex.clamp(
            0,
            sections.length - 1,
          );
          final currentSection = sections[activeIdx];

          return RefreshIndicator(
            onRefresh: () => controller.refreshRequests(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ResponsivePadding(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!feed.eligibleForNewRequests &&
                          feed.eligibilityBlockReason != null) ...[
                        _EligibilityBanner(
                          message: feed.eligibilityBlockReason!,
                          isOffline: feed.partnerAvailability.name == 'offline',
                          onGoDashboard: () => context.go(RoutePaths.dashboard),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (reqState.errorMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            reqState.errorMessage!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ),
                      ],
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(sections.length, (i) {
                            final sec = sections[i];
                            final selected = i == activeIdx;
                            return Padding(
                              padding: EdgeInsets.only(
                                right: i == sections.length - 1 ? 0 : 8,
                              ),
                              child: ChoiceChip(
                                key: Key('requests_tab_${sec.key}'),
                                selected: selected,
                                label:
                                    Text('${sec.label} (${sec.items.length})'),
                                selectedColor: AppColors.brandBlue900,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? AppColors.surfaceWhite
                                      : AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                                onSelected: (_) =>
                                    controller.setSectionIndex(i),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (currentSection.items.isEmpty)
                        _buildSectionEmpty(currentSection, feed)
                      else
                        ...currentSection.items.map(
                          (item) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: DeliveryRequestCard(
                              request: item,
                              isSubmitting:
                                  reqState.isSubmitting(item.vendorOrderId),
                              onOpenDetails: () => context.pushNamed(
                                RouteNames.deliveryRequestDetail,
                                pathParameters: {'id': item.vendorOrderId},
                              ),
                              onAccept: () => controller.acceptRequest(item),
                              onReject: () async {
                                final (confirmed, reason) =
                                    await RejectRequestDialog.show(
                                  context,
                                  orderNumber: item.orderNumber,
                                );
                                if (!confirmed || !mounted) return;
                                await controller.rejectRequest(
                                  item,
                                  reason: reason,
                                );
                              },
                              onCountdownExpired: () =>
                                  controller.handleCountdownExpired(
                                item.vendorOrderId,
                              ),
                            ),
                          ),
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

  Widget _buildSectionEmpty(
    _RequestSectionMeta section,
    DeliveryRequestsFeedSnapshot feed,
  ) {
    final (title, msg, icon) = switch (section.key) {
      'pending' => (
          feed.eligibleForNewRequests
              ? 'No New Delivery Requests'
              : 'Request Queue Paused',
          feed.eligibleForNewRequests
              ? 'Eligible Ready-for-Pickup loads from nearby vendor warehouses will appear here automatically.'
              : (feed.eligibilityBlockReason ??
                  'Go Online on the Dashboard when ready to accept deliveries.'),
          Icons.local_shipping_outlined,
        ),
      'accepted' => (
          'No Accepted Assignments',
          'Accepted delivery assignments awaiting vendor pickup appear here.',
          Icons.assignment_turned_in_outlined,
        ),
      'rejected' => (
          'No Declined Requests',
          'Delivery requests you decline appear here cleanly.',
          Icons.block_outlined,
        ),
      'expired' => (
          'No Expired Requests',
          'Requests whose response countdown ended before acceptance appear here.',
          Icons.timer_off_outlined,
        ),
      _ => (
          'No Cancelled Assignments',
          'Requests cancelled prior to delivery appear here.',
          Icons.cancel_outlined,
        ),
    };

    return AppEmptyView(
      title: title,
      message: msg,
      icon: icon,
    );
  }
}

class _RequestSectionMeta {
  final String key;
  final String label;
  final List<DeliveryRequestEntity> items;

  const _RequestSectionMeta({
    required this.key,
    required this.label,
    required this.items,
  });
}

class _EligibilityBanner extends StatelessWidget {
  final String message;
  final bool isOffline;
  final VoidCallback onGoDashboard;

  const _EligibilityBanner({
    required this.message,
    required this.isOffline,
    required this.onGoDashboard,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.warningBg,
      borderColor: AppColors.warning.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  color: AppColors.warning, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          if (isOffline) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Go Online on Dashboard',
              variant: AppButtonVariant.secondary,
              onPressed: onGoDashboard,
            ),
          ],
        ],
      ),
    );
  }
}

class _SocketSyncDot extends StatelessWidget {
  final SocketConnectionState state;

  const _SocketSyncDot({required this.state});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      SocketConnectionState.connected => ('LIVE', AppColors.safetyGreen),
      SocketConnectionState.connecting ||
      SocketConnectionState.reconnecting =>
        ('SYNC', AppColors.brandOrange500),
      SocketConnectionState.disconnected || SocketConnectionState.error => (
          'POLL',
          AppColors.textMuted
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
