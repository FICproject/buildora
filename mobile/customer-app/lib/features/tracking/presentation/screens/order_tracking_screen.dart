import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../../orders/presentation/widgets/order_status_timeline.dart';
import '../widgets/delivery_tracking_map.dart';

/// Dedicated Live Delivery Tracking Screen (`RouteNames.orderTracking`).
/// Synchronized with Socket.IO `/realtime` (with automatic controlled fallback polling),
/// privacy-filtered partner details, stage-gated handover OTP, Proof of Delivery,
/// and backend-driven multi-vendor tracking map & timeline.
class OrderTrackingScreen extends ConsumerStatefulWidget {
  final String orderIdOrNumber;
  final bool enableOsmNetworkTiles;

  const OrderTrackingScreen({
    super.key,
    required this.orderIdOrNumber,
    this.enableOsmNetworkTiles = true,
  });

  @override
  ConsumerState<OrderTrackingScreen> createState() =>
      _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen> {
  static final DateFormat _dtFmt = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final trackState = ref.watch(orderTrackingProvider(widget.orderIdOrNumber));
    final timeline = ref.watch(orderTimelineProvider(widget.orderIdOrNumber));
    final locationInfo =
        ref.watch(deliveryLocationProvider(widget.orderIdOrNumber));
    final snap = trackState.tracking;

    return Scaffold(
      key: const Key('order_tracking_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(
          snap != null ? 'Track #${snap.orderNumber}' : 'Track Delivery',
        ),
        actions: [
          if (snap != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Center(
                child: StatusBadge(
                  label: snap.isCompletedOrCancelled
                      ? 'COMPLETED'
                      : trackState.isSocketLive
                          ? 'LIVE'
                          : 'SYNCING',
                  tone: snap.isCompletedOrCancelled
                      ? StatusBadgeTone.success
                      : trackState.isSocketLive
                          ? StatusBadgeTone.info
                          : StatusBadgeTone.neutral,
                ),
              ),
            ),
          IconButton(
            key: const Key('tracking_refresh_btn'),
            tooltip: 'Refresh tracking status',
            onPressed: trackState.isRefreshing
                ? null
                : () => ref
                    .read(
                        orderTrackingProvider(widget.orderIdOrNumber).notifier)
                    .load(),
            icon: trackState.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(orderTrackingProvider(widget.orderIdOrNumber).notifier)
              .load(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth =
                  constraints.maxWidth >= 720 ? 780.0 : constraints.maxWidth;

              if (trackState.isLoading && snap == null) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: const Column(
                        children: [
                          ShimmerBox(height: 240),
                          SizedBox(height: AppSpacing.md),
                          ShimmerBox(height: 120),
                          SizedBox(height: AppSpacing.md),
                          ShimmerBox(height: 220),
                        ],
                      ),
                    ),
                  ),
                );
              }

              if (snap == null) {
                return BuildoraErrorState(
                  message: trackState.errorMessage ??
                      'Unable to load delivery tracking for this order.',
                  onRetry: () => ref
                      .read(orderTrackingProvider(widget.orderIdOrNumber)
                          .notifier)
                      .load(),
                );
              }

              final activeSplit = trackState.activeSplit;
              final activeShipment = trackState.activeShipment;
              final showOtpCard = activeShipment != null &&
                  activeShipment.otpAvailable &&
                  activeShipment.deliveryOtp != null &&
                  activeShipment.deliveryOtp!.isNotEmpty &&
                  !snap.isCompletedOrCancelled;

              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (snap.vendorSplits.length > 1) ...[
                          _buildMultiVendorTabs(snap, trackState),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        DeliveryTrackingMap(
                          pickupCoordinates: locationInfo.pickup,
                          destinationCoordinates: locationInfo.destination,
                          liveDriverCoordinates: locationInfo.liveDriver,
                          pickupLabel: activeSplit?.pickupWarehouseName ??
                              activeSplit?.vendorName,
                          destinationLabel:
                              snap.destinationAddress?.city ?? 'Delivery Site',
                          lastKnownLocationText:
                              locationInfo.lastKnownLocationText,
                          lastUpdatedAt: locationInfo.lastUpdatedAt,
                          isLiveStale: locationInfo.isLiveStale,
                          isOrderCompleted: locationInfo.isOrderCompleted,
                          enableOsmNetworkTiles: widget.enableOsmNetworkTiles,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (showOtpCard) ...[
                          _buildDeliveryOtpCard(
                            context,
                            activeShipment.deliveryOtp!,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (snap.isCompletedOrCancelled &&
                            (activeShipment?.deliveredAt != null ||
                                snap.deliveredAt != null)) ...[
                          _buildProofOfDeliveryCard(
                            context,
                            snap,
                            activeShipment,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        _buildEtaCard(context, snap, activeShipment),
                        const SizedBox(height: AppSpacing.md),
                        if (_canShowAssignedPartner(
                              snap: snap,
                              activeSplit: activeSplit,
                              activeShipment: activeShipment,
                            ) &&
                            snap.deliveryPartner != null) ...[
                          _buildPartnerCard(
                            context,
                            snap.deliveryPartner!,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        OrderLifecycleTimeline(
                          currentStatus: activeSplit?.status ?? snap.status,
                          paymentMethod: '',
                          paymentStatus: snap.paymentStatus,
                          hasAssignedPartner: _canShowAssignedPartner(
                            snap: snap,
                            activeSplit: activeSplit,
                            activeShipment: activeShipment,
                          ),
                          events: timeline,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        BuildoraButton(
                          label: 'View Full Order Details & Invoices',
                          variant: BuildoraButtonVariant.outline,
                          leadingIcon: Icons.receipt_long_rounded,
                          onPressed: () => context.push(
                            '${RouteNames.orders}/${snap.orderNumber}',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        BuildoraButton(
                          key: const Key('tracking_delivery_support_btn'),
                          label: 'Report Delivery Issue / Contact Support',
                          variant: BuildoraButtonVariant.outline,
                          leadingIcon: Icons.support_agent_rounded,
                          onPressed: () => context.push(
                            '${RouteNames.supportNewTicket}?orderId=${Uri.encodeComponent(snap.orderNumber)}&category=DELIVERY',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMultiVendorTabs(
    OrderTrackingSnapshot snap,
    OrderTrackingUiState trackState,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < snap.vendorSplits.length; i++) ...[
            ChoiceChip(
              key: Key('tracking_split_chip_${snap.vendorSplits[i].vendorId}'),
              label: Text(
                '${snap.vendorSplits[i].vendorName} • ${snap.vendorSplits[i].status.replaceAll('_', ' ')}',
              ),
              selected: trackState.selectedSplitIndex == i,
              onSelected: (_) => ref
                  .read(orderTrackingProvider(widget.orderIdOrNumber).notifier)
                  .selectSplit(i),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildDeliveryOtpCard(BuildContext context, String otp) {
    return Container(
      key: const Key('tracking_delivery_otp_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.brandBlue600),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.brandBlue900,
              borderRadius: AppRadius.mdAll,
            ),
            child: const Icon(
              Icons.pin_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Site Handover OTP',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  otp,
                  key: const Key('tracking_delivery_otp_value'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                      ),
                ),
                Text(
                  'Share this OTP with the authorized Delivery Partner only when materials are received at your site.',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.brandBlue900,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProofOfDeliveryCard(
    BuildContext context,
    OrderTrackingSnapshot snap,
    OrderShipmentSnapshot? shipment,
  ) {
    return Container(
      key: const Key('tracking_pod_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.success),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: AppColors.success),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Delivery Confirmed',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.actionGreenDark,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Delivered at ${_formatDate(shipment?.deliveredAt ?? snap.deliveredAt ?? '')}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (shipment?.recipientName != null &&
              shipment!.recipientName!.isNotEmpty)
            Text(
              'Received by: ${shipment.recipientName}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (shipment?.proofOfDeliveryUrl != null &&
              shipment!.proofOfDeliveryUrl!.isNotEmpty)
            Text(
              'Proof of Delivery Reference: ${shipment.proofOfDeliveryUrl}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
        ],
      ),
    );
  }

  Widget _buildEtaCard(
    BuildContext context,
    OrderTrackingSnapshot snap,
    OrderShipmentSnapshot? shipment,
  ) {
    final eta = shipment?.estimatedArrivalTime?.isNotEmpty == true
        ? shipment!.estimatedArrivalTime!
        : (snap.estimatedDeliveryTime ?? '');
    if (eta.trim().isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('tracking_eta_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, color: AppColors.brandOrange600),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimated Arrival (Approximate)',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  _tryFormatIsoOrText(eta),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
          ),
          StatusBadge.fromStatus(snap.status),
        ],
      ),
    );
  }

  Widget _buildPartnerCard(
    BuildContext context,
    OrderDeliveryPartnerInfo partner,
  ) {
    return Container(
      key: const Key('tracking_partner_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.brandBlue50,
            child: Icon(
              Icons.person_outline_rounded,
              color: AppColors.brandBlue900,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  partner.firstName,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                if (partner.vehicleType != null ||
                    partner.vehicleNumber != null)
                  Text(
                    [
                      if (partner.vehicleType?.isNotEmpty == true)
                        partner.vehicleType!,
                      if (partner.vehicleNumber?.isNotEmpty == true)
                        partner.vehicleNumber!,
                    ].join(' • '),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                if (partner.maskedPhone != null &&
                    partner.maskedPhone!.isNotEmpty)
                  Text(
                    'Protected Contact: ${partner.maskedPhone}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.brandBlue700,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
              ],
            ),
          ),
          if (partner.status.isNotEmpty) StatusBadge.fromStatus(partner.status),
        ],
      ),
    );
  }

  static const _postReadyStatuses = {
    'READY_FOR_PICKUP',
    'READY_FOR_DISPATCH',
    'ASSIGNED',
    'PICKED_UP',
    'DISPATCHED',
    'IN_TRANSIT',
    'OUT_FOR_DELIVERY',
    'PARTIALLY_DISPATCHED',
    'PARTIALLY_DELIVERED',
    'DELIVERED',
    'COMPLETED',
    'FAILED_ATTEMPT',
  };

  bool _canShowAssignedPartner({
    required OrderTrackingSnapshot snap,
    required VendorFulfilmentSplit? activeSplit,
    required OrderShipmentSnapshot? activeShipment,
  }) {
    final stage = (activeSplit?.status ?? snap.status).trim().toUpperCase();
    final shipStatus = (activeShipment?.status ?? '').trim().toUpperCase();
    if (!_postReadyStatuses.contains(stage) &&
        !_postReadyStatuses.contains(shipStatus)) {
      return false;
    }
    if (activeSplit != null) {
      return (activeShipment?.vehicleNumber?.trim().isNotEmpty ?? false) ||
          (activeShipment?.driverFirstName?.trim().isNotEmpty ?? false) ||
          shipStatus == 'ASSIGNED';
    }
    return snap.deliveryPartner != null ||
        (activeShipment?.vehicleNumber?.trim().isNotEmpty ?? false) ||
        (activeShipment?.driverFirstName?.trim().isNotEmpty ?? false);
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dtFmt.format(dt);
  }

  String _tryFormatIsoOrText(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt != null) return _dtFmt.format(dt);
    return raw;
  }
}
