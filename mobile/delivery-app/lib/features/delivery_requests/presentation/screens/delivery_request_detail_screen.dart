import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/entities/delivery_request_entities.dart';
import '../providers/delivery_requests_providers.dart';
import '../widgets/reject_request_dialog.dart';
import '../widgets/request_countdown_badge.dart';

class DeliveryRequestDetailScreen extends ConsumerStatefulWidget {
  final String requestId;

  const DeliveryRequestDetailScreen({
    super.key,
    required this.requestId,
  });

  @override
  ConsumerState<DeliveryRequestDetailScreen> createState() =>
      _DeliveryRequestDetailScreenState();
}

class _DeliveryRequestDetailScreenState
    extends ConsumerState<DeliveryRequestDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(deliveryRequestsControllerProvider.notifier)
          .loadRequestDetail(widget.requestId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reqState = ref.watch(deliveryRequestsControllerProvider);
    final controller = ref.read(deliveryRequestsControllerProvider.notifier);
    final detail =
        reqState.selectedDetail ?? reqState.feed?.findById(widget.requestId);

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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(
          detail != null
              ? 'Request #${detail.orderNumber}'
              : 'Delivery Request Details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Details',
            onPressed: reqState.isLoadingDetail
                ? null
                : () => controller.loadRequestDetail(widget.requestId),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (reqState.isLoadingDetail && detail == null) {
            return const AppLoadingIndicator(
              message: 'Loading assignment details...',
            );
          }

          if (detail == null) {
            return AppErrorView(
              title: 'Request Unavailable',
              message: reqState.detailErrorMessage ??
                  'This delivery request could not be loaded.',
              retryLabel: 'Retry',
              onRetry: () => controller.loadRequestDetail(widget.requestId),
            );
          }

          final expiredNow =
              detail.isEffectivelyExpired(DateTime.now().toUtc());
          final isSubmitting = reqState.isSubmitting(detail.vendorOrderId);
          final showActionBar =
              detail.requestStatus == DeliveryRequestStatus.pendingResponse &&
                  !expiredNow;

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatusHeaderCard(
                    detail: detail,
                    expiredNow: expiredNow,
                    onExpired: () =>
                        controller.handleCountdownExpired(detail.vendorOrderId),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _OrderInfoCard(detail: detail),
                  const SizedBox(height: AppSpacing.md),
                  _VendorPickupCard(detail: detail),
                  const SizedBox(height: AppSpacing.md),
                  _CustomerDeliveryCard(detail: detail),
                  const SizedBox(height: AppSpacing.md),
                  _DeliveryMetricsAndVehicleCard(detail: detail),
                  const SizedBox(height: AppSpacing.lg),
                  if (showActionBar) ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final acceptBtn = AppButton(
                          key: const Key('detail_accept_btn'),
                          label: detail.canAccept
                              ? 'Accept Assignment'
                              : 'Vehicle / State Ineligible',
                          variant: AppButtonVariant.safety,
                          isLoading: isSubmitting,
                          onPressed: (!detail.canAccept || isSubmitting)
                              ? null
                              : () => controller.acceptRequest(detail),
                        );
                        final rejectBtn = AppButton(
                          key: const Key('detail_reject_btn'),
                          label: 'Decline',
                          variant: AppButtonVariant.outlined,
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final (confirmed, reason) =
                                      await RejectRequestDialog.show(
                                    context,
                                    orderNumber: detail.orderNumber,
                                  );
                                  if (!confirmed || !mounted) return;
                                  final ok = await controller.rejectRequest(
                                    detail,
                                    reason: reason,
                                  );
                                  if (ok && context.mounted) {
                                    context.pop();
                                  }
                                },
                        );

                        if (constraints.maxWidth < 310 && detail.canReject) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              acceptBtn,
                              const SizedBox(height: AppSpacing.sm),
                              rejectBtn,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            if (detail.canReject) ...[
                              Expanded(flex: 2, child: rejectBtn),
                              const SizedBox(width: AppSpacing.md),
                            ],
                            Expanded(flex: 3, child: acceptBtn),
                          ],
                        );
                      },
                    ),
                  ] else if (detail.requestStatus ==
                      DeliveryRequestStatus.accepted) ...[
                    AppCard(
                      backgroundColor: AppColors.successBg,
                      borderColor: AppColors.safetyGreen.withValues(alpha: 0.4),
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
                                  detail.isPickedUp
                                      ? 'Goods Collected (${detail.shipmentStatus ?? 'PICKED_UP'}) — Customer delivery continues in Phase 8.'
                                      : 'Assignment confirmed (${detail.shipmentStatus ?? 'ASSIGNED'}). Proceed to Vendor Pickup (Phase 7).',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.safetyGreenDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppButton(
                            key: const Key('detail_open_live_map_btn'),
                            label: 'Open Live Map',
                            variant: AppButtonVariant.outlined,
                            leadingIcon: Icons.map_outlined,
                            onPressed: () => context.pushNamed(
                              RouteNames.activeDelivery,
                              queryParameters: {'id': detail.vendorOrderId},
                            ),
                          ),
                          if (!detail.isPickedUp) ...[
                            const SizedBox(height: AppSpacing.md),
                            AppButton(
                              key: const Key('detail_start_pickup_btn'),
                              label: 'Start Vendor Pickup',
                              variant: AppButtonVariant.secondary,
                              leadingIcon: Icons.warehouse_outlined,
                              onPressed: () => context.pushNamed(
                                RouteNames.pickup,
                                queryParameters: {'id': detail.vendorOrderId},
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: AppSpacing.md),
                            AppButton(
                              key: const Key('detail_open_delivery_btn'),
                              label: 'Open Customer Delivery',
                              variant: AppButtonVariant.primary,
                              leadingIcon: Icons.local_shipping_outlined,
                              onPressed: () => context.pushNamed(
                                RouteNames.deliveryCompletion,
                                queryParameters: {'id': detail.vendorOrderId},
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatusHeaderCard extends StatelessWidget {
  final DeliveryRequestEntity detail;
  final bool expiredNow;
  final VoidCallback onExpired;

  const _StatusHeaderCard({
    required this.detail,
    required this.expiredNow,
    required this.onExpired,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final effectiveStatus = expiredNow &&
            detail.requestStatus == DeliveryRequestStatus.pendingResponse
        ? DeliveryRequestStatus.expired
        : detail.requestStatus;

    final tone = switch (effectiveStatus) {
      DeliveryRequestStatus.pendingResponse => AppStatusTone.info,
      DeliveryRequestStatus.accepted => AppStatusTone.success,
      DeliveryRequestStatus.rejected => AppStatusTone.neutral,
      DeliveryRequestStatus.expired => AppStatusTone.warning,
      DeliveryRequestStatus.cancelled => AppStatusTone.error,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${detail.orderNumber}',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fulfilment Ref: ${detail.vendorOrderId}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppStatusBadge(label: effectiveStatus.label, tone: tone),
            ],
          ),
          if (detail.timing.expiresAt != null &&
              detail.requestStatus ==
                  DeliveryRequestStatus.pendingResponse) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Text(
                  'Response Window:',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                RequestCountdownBadge(
                  expiresAtIso: detail.timing.expiresAt,
                  onExpired: onExpired,
                ),
              ],
            ),
          ],
          if (detail.timing.cancellationReason != null &&
              effectiveStatus == DeliveryRequestStatus.cancelled) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Cancellation reason: ${detail.timing.cancellationReason}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (detail.timing.rejectionReason != null &&
              effectiveStatus == DeliveryRequestStatus.rejected) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Decline note: ${detail.timing.rejectionReason}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderInfoCard extends StatelessWidget {
  final DeliveryRequestEntity detail;

  const _OrderInfoCard({required this.detail});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final p = detail.packing;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'A. Order & Load Summary',
            subtitle: 'Items, quantities, and packaging details',
          ),
          const SizedBox(height: AppSpacing.md),
          if (p.fragileHandling) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: AppColors.warning, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'FRAGILE / CAREFUL HANDLING REQUIRED',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ...detail.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.circle,
                      size: 7, color: AppColors.brandBlue700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (item.variantName != null || item.brand != null)
                          Text(
                            [item.brand, item.variantName]
                                .whereType<String>()
                                .where((s) => s.isNotEmpty)
                                .join(' • '),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.quantity} ${item.unit}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 20),
          _InfoRow(
            label: 'Total Weight',
            value: p.totalWeightKg != null
                ? '${p.totalWeightKg!.toStringAsFixed(p.totalWeightKg! % 1 == 0 ? 0 : 1)} kg'
                : 'Not specified',
          ),
          _InfoRow(
            label: 'Package Count',
            value:
                p.packageCount != null ? '${p.packageCount}' : 'Not specified',
          ),
          if (p.dimensions != null && p.dimensions!.isNotEmpty)
            _InfoRow(label: 'Dimensions', value: p.dimensions!),
          if (p.loadingRequirements != null &&
              p.loadingRequirements!.isNotEmpty)
            _InfoRow(
                label: 'Handling / Loading', value: p.loadingRequirements!),
          if (p.notes != null && p.notes!.isNotEmpty)
            _InfoRow(label: 'Packing Notes', value: p.notes!),
        ],
      ),
    );
  }
}

class _VendorPickupCard extends StatelessWidget {
  final DeliveryRequestEntity detail;

  const _VendorPickupCard({required this.detail});

  @override
  Widget build(BuildContext context) {
    final pk = detail.pickup;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'B. Vendor Pickup Information',
            subtitle: 'Verified vendor dispatch warehouse',
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoRow(label: 'Vendor Name', value: detail.vendorName),
          _InfoRow(label: 'Pickup Warehouse', value: pk.warehouseName),
          _InfoRow(
            label: 'Pickup Address',
            value: pk.address.isNotEmpty ? pk.address : pk.area,
          ),
          if (pk.contactPhone != null)
            _InfoRow(
              label: pk.contactMasked
                  ? 'Pickup Desk (Masked)'
                  : 'Pickup Desk Phone',
              value: pk.contactPhone!,
            ),
          if (pk.instructions != null && pk.instructions!.isNotEmpty)
            _InfoRow(label: 'Pickup Instructions', value: pk.instructions!),
        ],
      ),
    );
  }
}

class _CustomerDeliveryCard extends StatelessWidget {
  final DeliveryRequestEntity detail;

  const _CustomerDeliveryCard({required this.detail});

  @override
  Widget build(BuildContext context) {
    final dl = detail.delivery;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'C. Customer Delivery Information',
            subtitle: 'Destination subject to dispatch privacy rules',
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoRow(
            label: 'Delivery Location',
            value: dl.address.isNotEmpty ? dl.address : dl.area,
          ),
          if (dl.contactName != null)
            _InfoRow(label: 'Site Recipient', value: dl.contactName!),
          if (dl.maskedPhone != null || dl.contactPhone != null)
            _InfoRow(
              label: 'Customer Contact',
              value: dl.maskedPhone ?? dl.contactPhone!,
            ),
          if (dl.instructions != null && dl.instructions!.isNotEmpty)
            _InfoRow(label: 'Delivery Instructions', value: dl.instructions!),
        ],
      ),
    );
  }
}

class _DeliveryMetricsAndVehicleCard extends StatelessWidget {
  final DeliveryRequestEntity detail;

  const _DeliveryMetricsAndVehicleCard({required this.detail});

  @override
  Widget build(BuildContext context) {
    final v = detail.vehicle;
    final m = detail.metrics;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'D. Delivery & Vehicle Suitability',
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoRow(
            label: 'Required Vehicle',
            value: '${v.requiredVehicleType} (max ${v.requiredMaxWeightKg} kg)',
          ),
          if (v.partnerVehicleType != null)
            _InfoRow(
              label: 'Your Registered Vehicle',
              value: v.partnerVehicleMaxWeightKg != null
                  ? '${v.partnerVehicleType} (max ${v.partnerVehicleMaxWeightKg} kg)'
                  : v.partnerVehicleType!,
            ),
          _InfoRow(
            label: 'Vehicle Fit',
            value: v.isCompatible ? 'Compatible' : 'Exceeds Vehicle Capacity',
          ),
          _InfoRow(
            label: 'Estimated Distance',
            value: m.distanceKm != null
                ? '${m.distanceKm!.toStringAsFixed(1)} km'
                : 'Not configured',
          ),
          _InfoRow(
            label: 'Estimated Time',
            value: m.estimatedMinutes != null
                ? '${m.estimatedMinutes} mins'
                : (detail.timing.estimatedDeliveryTime ?? 'Not configured'),
          ),
          _InfoRow(
            label: 'Delivery Earning',
            value: m.partnerEarningConfigured && m.partnerEarning != null
                ? 'INR ${m.partnerEarning!.toStringAsFixed(2)}'
                : 'Earnings & settlement ledger will be enabled in Phase 11.',
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
