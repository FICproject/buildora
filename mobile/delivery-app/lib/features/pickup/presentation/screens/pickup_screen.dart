import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../providers/pickup_providers.dart';
import '../widgets/pickup_checklist_card.dart';
import '../widgets/pickup_location_and_nav_card.dart';
import '../widgets/pickup_stepper_card.dart';
import '../widgets/pickup_verification_status_card.dart';
import '../widgets/report_pickup_issue_sheet.dart';

class PickupScreen extends ConsumerStatefulWidget {
  final String? vendorOrderId;

  const PickupScreen({
    super.key,
    this.vendorOrderId,
  });

  @override
  ConsumerState<PickupScreen> createState() => _PickupScreenState();
}

class _PickupScreenState extends ConsumerState<PickupScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(pickupControllerProvider.notifier)
          .initialize(vendorOrderId: widget.vendorOrderId);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(pickupControllerProvider.notifier).refreshPickup(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(pickupControllerProvider);
    final ctrl = ref.read(pickupControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final a = st.assignment;

    ref.listen<PickupState>(pickupControllerProvider, (prev, next) {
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RoutePaths.deliveryRequests);
            }
          },
        ),
        title: const Text('Vendor Pickup'),
        actions: [
          if (a != null)
            IconButton(
              key: const Key('pickup_open_map_btn'),
              tooltip: 'Live Map',
              onPressed: () => context.pushNamed(
                RouteNames.activeDelivery,
                queryParameters: {'id': a.vendorOrderId},
              ),
              icon: const Icon(Icons.map_outlined),
            ),
          IconButton(
            key: const Key('pickup_refresh_btn'),
            tooltip: 'Refresh Pickup',
            onPressed: st.isRefreshing ? null : () => ctrl.refreshPickup(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying assignment access...',
            );
          }

          if (st.isLoading && a == null) {
            return const AppLoadingIndicator(
              message: 'Loading vendor pickup details...',
            );
          }

          if (a == null && st.errorMessage != null) {
            return AppErrorView(
              title: 'Pickup Unavailable',
              message: st.errorMessage!,
              retryLabel: 'Retry',
              onRetry: () =>
                  ctrl.initialize(vendorOrderId: widget.vendorOrderId),
            );
          }

          if (a == null) {
            return AppEmptyView(
              title: 'No Active Pickup Assignment',
              message:
                  'Accept an eligible delivery request before starting vendor pickup.',
              icon: Icons.warehouse_outlined,
              actionLabel: 'Browse Requests',
              onAction: () => context.go(RoutePaths.deliveryRequests),
            );
          }

          final cancelled = a.requestStatus == DeliveryRequestStatus.cancelled;

          return RefreshIndicator(
            onRefresh: () => ctrl.refreshPickup(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ResponsivePadding(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cancelled) ...[
                        AppCard(
                          backgroundColor: AppColors.errorBg,
                          borderColor: AppColors.error.withValues(alpha: 0.4),
                          child: Row(
                            children: [
                              const Icon(Icons.cancel_outlined,
                                  color: AppColors.error),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  a.timing.cancellationReason ??
                                      'This assignment was cancelled prior to pickup.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.error,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      PickupStepperCard(assignment: a),
                      const SizedBox(height: AppSpacing.md),
                      PickupLocationAndNavCard(
                        assignment: a,
                        isMarkingArrival: st.isMarkingArrival,
                        onNavigate: ctrl.launchNavigation,
                        onMarkArrived: ctrl.markArrived,
                        onCallVendor: ctrl.callVendorContact,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PickupVerificationStatusCard(assignment: a),
                      const SizedBox(height: AppSpacing.md),
                      PickupChecklistCard(
                        assignment: a,
                        checkedItemKeys: st.checkedItemKeys,
                        packageCountVerified: st.packageCountVerified,
                        itemKeyFor: ctrl.itemKeyFor,
                        onToggleItem: ctrl.toggleChecklistItem,
                        onTogglePackageCount: ctrl.togglePackageCountVerified,
                        onReportIssue: () =>
                            ReportPickupIssueSheet.show(context),
                      ),
                      if (a.pickupIssues.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        _SubmittedIssuesCard(issues: a.pickupIssues),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      if (a.isPickedUp)
                        _PickedUpSuccessCard(
                          assignment: a,
                          onOpenPhase8Delivery: () => context.pushNamed(
                            RouteNames.deliveryCompletion,
                            queryParameters: {'id': a.vendorOrderId},
                          ),
                        )
                      else if (!cancelled)
                        AppButton(
                          key: const Key('pickup_confirm_btn'),
                          label: 'Confirm Goods Pickup',
                          variant: AppButtonVariant.safety,
                          leadingIcon: Icons.inventory_rounded,
                          isLoading: st.isConfirmingPickup,
                          onPressed:
                              (!st.isChecklistComplete || st.isConfirmingPickup)
                                  ? null
                                  : () async {
                                      final confirmed = await AppDialog.confirm(
                                        context,
                                        title: 'Confirm Goods Collection?',
                                        message:
                                            'Confirm all ${a.items.length} ordered item(s) and packages at ${a.pickup.warehouseName} are loaded safely.',
                                        confirmLabel: 'Confirm Pickup',
                                        cancelLabel: 'Review Again',
                                      );
                                      if (!confirmed || !mounted) return;
                                      await ctrl.confirmPickup();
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

class _SubmittedIssuesCard extends StatelessWidget {
  final List<PickupIssueSummary> issues;

  const _SubmittedIssuesCard({required this.issues});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Reported Pickup Issues (${issues.length})',
            subtitle: 'Logged against this vendor fulfilment',
          ),
          const SizedBox(height: AppSpacing.sm),
          ...issues.map(
            (iss) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${iss.ticketNumber} • ${iss.category}',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandBlue900,
                            ),
                          ),
                        ),
                        AppStatusBadge(
                          label: iss.status,
                          tone: AppStatusTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      iss.description,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (iss.evidenceFileNames.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Evidence: ${iss.evidenceFileNames.join(', ')}',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickedUpSuccessCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final VoidCallback onOpenPhase8Delivery;

  const _PickedUpSuccessCard({
    required this.assignment,
    required this.onOpenPhase8Delivery,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.successBg,
      borderColor: AppColors.safetyGreen.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.safetyGreenDark),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Goods Collected (${assignment.shipmentStatus ?? 'PICKED_UP'})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.safetyGreenDark,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Order #${assignment.orderNumber} from ${assignment.pickup.warehouseName} is marked Picked Up across Customer, Vendor, and Admin. Customer handover OTP & Proof of Delivery belong to Phase 8.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.safetyGreenDark,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Next: Customer Delivery (Phase 8)',
            variant: AppButtonVariant.secondary,
            leadingIcon: Icons.fact_check_outlined,
            onPressed: onOpenPhase8Delivery,
          ),
        ],
      ),
    );
  }
}
