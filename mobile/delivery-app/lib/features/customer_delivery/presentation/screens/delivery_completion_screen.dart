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
import '../providers/customer_delivery_providers.dart';
import '../widgets/customer_location_and_contact_card.dart';
import '../widgets/customer_otp_verification_card.dart';
import '../widgets/delivery_stepper_card.dart';
import '../widgets/failed_delivery_sheet.dart';
import '../widgets/pod_capture_card.dart';

class DeliveryCompletionScreen extends ConsumerStatefulWidget {
  final String? vendorOrderId;

  const DeliveryCompletionScreen({
    super.key,
    this.vendorOrderId,
  });

  @override
  ConsumerState<DeliveryCompletionScreen> createState() =>
      _DeliveryCompletionScreenState();
}

class _DeliveryCompletionScreenState
    extends ConsumerState<DeliveryCompletionScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(customerDeliveryControllerProvider.notifier)
          .initialize(vendorOrderId: widget.vendorOrderId);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref
          .read(customerDeliveryControllerProvider.notifier)
          .refreshDelivery(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(customerDeliveryControllerProvider);
    final ctrl = ref.read(customerDeliveryControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final a = st.assignment;

    ref.listen<CustomerDeliveryState>(customerDeliveryControllerProvider,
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
        title: const Text('Customer Delivery & POD'),
        actions: [
          if (a != null)
            IconButton(
              key: const Key('delivery_open_map_btn'),
              tooltip: 'Live Map',
              onPressed: () => context.pushNamed(
                RouteNames.activeDelivery,
                queryParameters: {'id': a.vendorOrderId},
              ),
              icon: const Icon(Icons.map_outlined),
            ),
          IconButton(
            key: const Key('delivery_refresh_btn'),
            tooltip: 'Refresh Delivery',
            onPressed: st.isRefreshing ? null : () => ctrl.refreshDelivery(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying delivery access...',
            );
          }

          if (st.isLoading && a == null) {
            return const AppLoadingIndicator(
              message: 'Loading active customer delivery...',
            );
          }

          if (a == null && st.errorMessage != null) {
            return AppErrorView(
              title: 'Delivery Unavailable',
              message: st.errorMessage!,
              retryLabel: 'Retry',
              onRetry: () =>
                  ctrl.initialize(vendorOrderId: widget.vendorOrderId),
            );
          }

          if (a == null) {
            return AppEmptyView(
              title: 'No Active Customer Delivery',
              message:
                  'Accept an assignment and complete Vendor Pickup before starting customer delivery.',
              icon: Icons.local_shipping_outlined,
              actionLabel: 'Browse Requests',
              onAction: () => context.go(RoutePaths.deliveryRequests),
            );
          }

          final cancelled = a.requestStatus == DeliveryRequestStatus.cancelled;

          return RefreshIndicator(
            onRefresh: () => ctrl.refreshDelivery(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ResponsivePadding(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cancelled) ...[
                        _StatusBannerCard(
                          icon: Icons.cancel_outlined,
                          backgroundColor: AppColors.errorBg,
                          borderColor: AppColors.error.withValues(alpha: 0.4),
                          textColor: AppColors.error,
                          message: a.timing.cancellationReason ??
                              'This assignment was cancelled and cannot be completed.',
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (!a.isPickedUp && !cancelled) ...[
                        AppCard(
                          backgroundColor: AppColors.warningBg,
                          borderColor:
                              AppColors.warning.withValues(alpha: 0.45),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Vendor Pickup Required First',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      color: AppColors.brandBlue900,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Complete Vendor Pickup (Phase 7) before proceeding to customer handover.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              AppButton(
                                label: 'Go to Vendor Pickup',
                                variant: AppButtonVariant.secondary,
                                onPressed: () => context.pushNamed(
                                  RouteNames.pickup,
                                  queryParameters: {'id': a.vendorOrderId},
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      DeliveryStepperCard(assignment: a),
                      const SizedBox(height: AppSpacing.md),
                      CustomerLocationAndContactCard(
                        assignment: a,
                        isMarkingOutForDelivery: st.isMarkingOutForDelivery,
                        onStartOutForDelivery: ctrl.markOutForDelivery,
                        onNavigate: ctrl.launchNavigation,
                        onCallCustomer: ctrl.callCustomerContact,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CustomerOtpVerificationCard(
                        assignment: a,
                        otpInput: st.otpInput,
                        isVerifyingOtp: st.isVerifyingOtp,
                        onOtpChanged: ctrl.setOtpInput,
                        onVerifyOtp: ctrl.verifyOtp,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PodCaptureCard(
                        assignment: a,
                        recipientName: st.recipientName,
                        deliveryNotes: st.deliveryNotes,
                        isUploadingPodPhoto: st.isUploadingPodPhoto,
                        podPhotoEvidence: st.podPhotoEvidence,
                        podPhotoPreviewBytes: st.podPhotoPreviewBytes,
                        signaturePngBytes: st.signaturePngBytes,
                        onRecipientChanged: ctrl.setRecipientName,
                        onNotesChanged: ctrl.setDeliveryNotes,
                        onUploadPhoto: (bytes, name) => ctrl.uploadPodPhoto(
                          bytes: bytes,
                          fileName: name,
                        ),
                        onClearPhoto: ctrl.clearPodPhoto,
                        onSignatureCaptured: ctrl.setSignaturePngBytes,
                        onClearSignature: ctrl.clearSignature,
                      ),
                      if (a.deliveryIssues.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        _DeliveryIssuesCard(issues: a.deliveryIssues),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      if (a.isDelivered)
                        _DeliveredSuccessCard(
                          assignment: a,
                          onBackToDashboard: () =>
                              context.go(RoutePaths.dashboard),
                        )
                      else if (a.isDeliveryFailed)
                        _FailedDeliveryResultCard(
                          assignment: a,
                          onBackToRequests: () =>
                              context.go(RoutePaths.deliveryRequests),
                        )
                      else if (!cancelled && a.isPickedUp) ...[
                        AppButton(
                          key: const Key('delivery_confirm_btn'),
                          label: 'Confirm Delivery',
                          variant: AppButtonVariant.safety,
                          leadingIcon: Icons.verified_rounded,
                          isLoading: st.isConfirmingDelivery,
                          onPressed: (!st.canConfirmDelivery ||
                                  st.isConfirmingDelivery)
                              ? null
                              : () async {
                                  final confirmed = await AppDialog.confirm(
                                    context,
                                    title: 'Confirm Customer Delivery?',
                                    message:
                                        'Confirm handover of Order #${a.orderNumber} to ${st.recipientName.trim()} with backend-verified POD.',
                                    confirmLabel: 'Confirm Delivery',
                                    cancelLabel: 'Review Again',
                                  );
                                  if (!confirmed || !mounted) return;
                                  await ctrl.confirmDelivery();
                                },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (a.failedDeliverySupported)
                          AppButton(
                            key: const Key('failed_delivery_btn'),
                            label: 'Report Failed Delivery Attempt',
                            variant: AppButtonVariant.outlined,
                            leadingIcon: Icons.report_problem_outlined,
                            onPressed: () => FailedDeliverySheet.show(context),
                          ),
                      ],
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

class _StatusBannerCard extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final String message;

  const _StatusBannerCard({
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      child: Row(
        children: [
          Icon(icon, color: textColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryIssuesCard extends StatelessWidget {
  final List<PickupIssueSummary> issues;

  const _DeliveryIssuesCard({required this.issues});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Delivery Exception Reports (${issues.length})',
            subtitle: 'Logged with Dispatch Admin',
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
                    Text(iss.description, style: textTheme.bodySmall),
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

class _DeliveredSuccessCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final VoidCallback onBackToDashboard;

  const _DeliveredSuccessCard({
    required this.assignment,
    required this.onBackToDashboard,
  });

  @override
  Widget build(BuildContext context) {
    final d = assignment.delivery;
    return AppCard(
      backgroundColor: AppColors.successBg,
      borderColor: AppColors.safetyGreen.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.safetyGreenDark,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Delivery Confirmed (${assignment.shipmentStatus ?? 'DELIVERED'})',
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
            'Order #${assignment.orderNumber} (${assignment.vendorName}) handed over to ${d.recipientName ?? 'Customer'}. Customer tracking, Vendor portal, and Admin portal are synchronized.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.safetyGreenDark,
                ),
          ),
          if (d.hasSignature || (d.proofOfDeliveryUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'POD Recorded: ${[
                if ((d.proofOfDeliveryUrl ?? '').isNotEmpty) 'Site Photo',
                if (d.hasSignature) 'Customer Signature',
                if (assignment.deliveryVerification.otpVerified) 'OTP Verified',
              ].join(' • ')}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.safetyGreenDark,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const Key('delivery_done_dashboard_btn'),
            label: 'Back to Dashboard',
            variant: AppButtonVariant.primary,
            onPressed: onBackToDashboard,
          ),
        ],
      ),
    );
  }
}

class _FailedDeliveryResultCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final VoidCallback onBackToRequests;

  const _FailedDeliveryResultCard({
    required this.assignment,
    required this.onBackToRequests,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.errorBg,
      borderColor: AppColors.error.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Delivery Attempt Failed (${assignment.shipmentStatus ?? 'FAILED_DELIVERY'})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dispatch Admin has been notified to coordinate customer follow-up or rescheduling. This order was not cancelled automatically.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Back to Delivery Requests',
            variant: AppButtonVariant.outlined,
            onPressed: onBackToRequests,
          ),
        ],
      ),
    );
  }
}
