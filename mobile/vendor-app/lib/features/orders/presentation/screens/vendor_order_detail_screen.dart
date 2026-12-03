import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/order_models.dart';
import '../../domain/order_validators.dart';
import '../providers/order_providers.dart';
import '../widgets/order_action_dialogs.dart';
import '../widgets/order_badges_and_kpis.dart';

class VendorOrderDetailScreen extends ConsumerStatefulWidget {
  const VendorOrderDetailScreen({
    super.key,
    required this.orderId,
  });

  final String orderId;

  @override
  ConsumerState<VendorOrderDetailScreen> createState() =>
      _VendorOrderDetailScreenState();
}

class _VendorOrderDetailScreenState
    extends ConsumerState<VendorOrderDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(orderDetailControllerProvider(widget.orderId).notifier).load();
    });
  }

  String _formatDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final provider = orderDetailControllerProvider(widget.orderId);
    final state = ref.watch(provider);
    final order = state.order;

    ref.listen<String?>(provider.select((s) => s.feedbackMessage), (_, next) {
      if (next != null && next.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next)));
        ref.read(provider.notifier).clearFeedback();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
            order != null ? 'Order #${order.orderNumber}' : 'Order Details'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh order',
            onPressed: () =>
                ref.read(provider.notifier).load(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: state.isLoading && order == null
          ? const Center(child: CircularProgressIndicator())
          : order == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.error_outline_rounded,
                            size: 48, color: AppColors.danger),
                        const SizedBox(height: AppSpacing.md),
                        Text(state.errorMessage ?? 'Order not found.'),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: () => ref
                              .read(provider.notifier)
                              .load(forceRefresh: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(provider.notifier).load(forceRefresh: true),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: <Widget>[
                      _buildAlerts(order),
                      _buildSectionAOrderInfo(order),
                      const SizedBox(height: AppSpacing.md),
                      _buildSectionBCustomerInfo(order),
                      const SizedBox(height: AppSpacing.md),
                      _buildSectionCProducts(order),
                      if (order.packingDetails != null ||
                          (order.recommendedVehicle ?? '').isNotEmpty ||
                          order.hasShortage) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        _buildSectionCPackingSummary(order),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      _buildSectionDPricing(order),
                      const SizedBox(height: AppSpacing.md),
                      _buildSectionEFulfilment(order),
                      const SizedBox(height: AppSpacing.md),
                      _buildSectionFTimeline(order),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
      bottomNavigationBar: order == null
          ? null
          : _buildActionBar(context, order, state.isMutating),
    );
  }

  Widget _buildAlerts(VendorOrderModel order) {
    final alerts = <Widget>[];
    final acceptBlock = OrderValidators.getAcceptBlockingReason(order);
    if (order.statusBucket == OrderStatusBucket.newOrders &&
        acceptBlock != null) {
      alerts.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.lock_outline_rounded, color: AppColors.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  acceptBlock,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (order.isTerminalNegative) {
      alerts.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
          ),
          child: Text(
            order.isRejected
                ? 'Order Rejected: ${order.rejectionReason ?? 'Rejected by vendor.'}'
                : 'Order Cancelled: ${order.cancellationReason ?? 'Cancelled before dispatch.'}',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.danger),
          ),
        ),
      );
    }

    if (order.isMultiVendorOrder) {
      alerts.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.sm + 2),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            'Multi-Vendor Customer Order: Displaying strictly your fulfilment split (#${order.id}). Parent order status and other sellers are managed separately.',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return Column(children: alerts);
  }

  Widget _buildSectionAOrderInfo(VendorOrderModel order) {
    return _sectionCard(
      title: 'A. Order & Payment Information',
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: 6,
          children: <Widget>[
            OrderStatusBadge(
              bucket: order.statusBucket,
              isRejected: order.isRejected,
              isCancelled: order.isCancelled,
            ),
            PaymentStatusBadge(
              status: order.paymentStatus,
              method: order.paymentMethod,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _infoRow('Parent Order ID', '#${order.orderNumber}'),
        _infoRow('Vendor Fulfilment ID', order.id),
        _infoRow('Order Date', _formatDateTime(order.createdAt)),
        _infoRow('Raw Status', order.rawStatus),
        if ((order.refundStatus ?? '').isNotEmpty)
          _infoRow('Refund Status', order.refundStatus!.replaceAll('_', ' ')),
      ],
    );
  }

  Widget _buildSectionBCustomerInfo(VendorOrderModel order) {
    return _sectionCard(
      title: 'B. Customer Delivery Details',
      children: <Widget>[
        _infoRow('Customer Name', order.customerName),
        if (order.customerPhone.isNotEmpty)
          _infoRow('Authorized Contact', order.customerPhone),
        _infoRow('Delivery Address', order.deliveryAddress.formatted),
        if (order.deliveryAddress.pincode.isNotEmpty)
          _infoRow('Delivery PIN Code', order.deliveryAddress.pincode),
        if (order.deliveryInstructions.isNotEmpty)
          _infoRow('Instructions', order.deliveryInstructions),
      ],
    );
  }

  Widget _buildSectionCProducts(VendorOrderModel order) {
    return _sectionCard(
      title: 'C. Ordered Products (${order.items.length} vendor items)',
      children: <Widget>[
        for (var i = 0; i < order.items.length; i++) ...<Widget>[
          _buildItemRow(order.items[i]),
          if (i < order.items.length - 1) const Divider(height: AppSpacing.md),
        ],
      ],
    );
  }

  Widget _buildItemRow(OrderItemModel item) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 50,
            height: 50,
            color: AppColors.surfaceSubtle,
            child: (item.imageUrl ?? '').isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: item.imageUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        const Icon(Icons.inventory_2_outlined),
                  )
                : const Icon(Icons.inventory_2_outlined),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(item.name, style: AppTextStyles.labelLarge),
              Text(
                'SKU: ${item.sku.isEmpty ? '—' : item.sku}${item.brand.isNotEmpty ? ' · ${item.brand}' : ''}',
                style: AppTextStyles.caption,
              ),
              if ((item.variantName ?? '').isNotEmpty)
                Text('Variant: ${item.variantName}',
                    style: AppTextStyles.caption),
              const SizedBox(height: 2),
              Text(
                'Qty: ${item.quantity} ${item.unit} × ${formatOrderInr(item.unitPrice)} (GST ${item.gstRate}%)',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              if (item.weightKg != null ||
                  (item.dimensions ?? '').isNotEmpty ||
                  (item.packSize ?? '').isNotEmpty ||
                  item.fragile == true)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    <String>[
                      if ((item.packSize ?? '').isNotEmpty)
                        'Pack: ${item.packSize}',
                      if (item.weightKg != null) '${item.weightKg} kg/unit',
                      if ((item.dimensions ?? '').isNotEmpty) item.dimensions!,
                      if (item.fragile == true) 'FRAGILE',
                    ].join(' · '),
                    style: AppTextStyles.caption,
                  ),
                ),
              if ((item.handlingInstructions ?? '').isNotEmpty)
                Text(
                  'Handling: ${item.handlingInstructions}',
                  style: AppTextStyles.caption,
                ),
              if ((item.loadingInstructions ?? '').isNotEmpty)
                Text(
                  'Loading: ${item.loadingInstructions}',
                  style: AppTextStyles.caption,
                ),
              if (item.pickedQuantity != null)
                Text(
                  item.pickedQuantity! < item.quantity
                      ? 'Picked: ${item.pickedQuantity}/${item.quantity} (Shortage: ${item.shortageReason ?? 'Logged'})'
                      : 'Picked & Verified: ${item.pickedQuantity}/${item.quantity} ${item.unit}',
                  style: AppTextStyles.caption.copyWith(
                    color: item.pickedQuantity! < item.quantity
                        ? AppColors.warning
                        : AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              Text(
                'Stock Status: ${item.stockReservationStatus} (Avail: ${item.availableStock})',
                style: AppTextStyles.caption.copyWith(
                  color:
                      item.hasStockIssue ? AppColors.danger : AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Text(
          formatOrderInr(item.totalAmount),
          style: AppTextStyles.labelLarge,
        ),
      ],
    );
  }

  Widget _buildSectionCPackingSummary(VendorOrderModel order) {
    final packing = order.packingDetails;
    return _sectionCard(
      title: 'Construction Packing & Vehicle Readiness',
      children: <Widget>[
        if (order.hasShortage && order.shortageReport.isNotEmpty) ...<Widget>[
          for (final s in order.shortageReport)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Shortage Flagged · ${s.name}: picked ${s.picked}/${s.ordered} (${s.reason})',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
        if (packing != null) ...<Widget>[
          _infoRow('Total Packages', '${packing.packageCount}'),
          if (packing.totalWeightKg > 0)
            _infoRow('Verified Weight', '${packing.totalWeightKg} kg'),
          if (packing.bagCount > 0 ||
              packing.boxCount > 0 ||
              packing.bundleCount > 0 ||
              packing.pieceCount > 0 ||
              packing.palletCount > 0)
            _infoRow(
              'Breakdown',
              <String>[
                if (packing.bagCount > 0) '${packing.bagCount} bags',
                if (packing.boxCount > 0) '${packing.boxCount} boxes',
                if (packing.bundleCount > 0) '${packing.bundleCount} bundles',
                if (packing.pieceCount > 0) '${packing.pieceCount} pcs',
                if (packing.palletCount > 0) '${packing.palletCount} pallets',
              ].join(', '),
            ),
          if (packing.dimensions.isNotEmpty)
            _infoRow('Dimensions', packing.dimensions),
          if (packing.fragileHandling)
            _infoRow('Handling Alert', 'Fragile construction materials'),
          if (packing.loadingRequirements.isNotEmpty)
            _infoRow('Loading Notes', packing.loadingRequirements),
        ],
        if ((order.recommendedVehicle ?? '').isNotEmpty)
          _infoRow('Vehicle Suitability', order.recommendedVehicle!),
      ],
    );
  }

  Widget _buildSectionDPricing(VendorOrderModel order) {
    return _sectionCard(
      title: 'D. Vendor Fulfilment Pricing',
      children: <Widget>[
        _priceRow('Vendor Taxable Subtotal', order.subtotal),
        _priceRow('Applicable GST', order.gstAmount),
        if (order.discountAmount > 0)
          _priceRow('Discount', -order.discountAmount),
        if (order.shippingCharges > 0)
          _priceRow('Shipping Charges', order.shippingCharges),
        const Divider(height: AppSpacing.md),
        _priceRow('Vendor Fulfilment Total', order.totalAmount, bold: true),
        if (order.isMultiVendorOrder) ...<Widget>[
          const SizedBox(height: 6),
          _priceRow(
            'Parent Customer Order Total (Multi-Vendor)',
            order.parentOrderTotal,
          ),
        ],
      ],
    );
  }

  Widget _buildSectionEFulfilment(VendorOrderModel order) {
    final pickup = order.pickupLocation;
    return _sectionCard(
      title: 'E. Dispatch Location & Delivery Status',
      children: <Widget>[
        _infoRow('Dispatch Hub', pickup.warehouseName),
        _infoRow('Pickup Address', pickup.address),
        if (pickup.pincode.isNotEmpty)
          _infoRow('Pickup PIN Code', pickup.pincode),
        _infoRow('Delivery SLA', order.deliverySpeed.replaceAll('_', ' ')),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              final slip = await ref
                  .read(orderDetailControllerProvider(widget.orderId).notifier)
                  .fetchPackingSlip();
              if (!mounted || slip == null) return;
              await showPackingSlipDialog(context, slip);
            },
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('View Packing Slip'),
          ),
        ),
        if (order.deliveryPartner != null) ...<Widget>[
          const Divider(height: AppSpacing.md),
          _infoRow('Fleet Partner', order.deliveryPartner!.partnerName),
          _infoRow(
            'Driver / Vehicle',
            '${order.deliveryPartner!.driverName} (${order.deliveryPartner!.vehicleNumber})',
          ),
          _infoRow(
            'Assignment Status',
            order.deliveryPartner!.assignmentStatus.replaceAll('_', ' '),
          ),
        ] else
          _infoRow(
            'Delivery Partner',
            order.statusBucket == OrderStatusBucket.readyForPickup
                ? (order.eligiblePartnersCount != null
                    ? 'Awaiting partner (${order.eligiblePartnersCount} eligible notified)'
                    : 'Awaiting partner assignment')
                : 'Assigned automatically after Ready for Pickup',
          ),
      ],
    );
  }

  Widget _buildSectionFTimeline(VendorOrderModel order) {
    final stages = OrderValidators.buildTimelineStages(order);
    return _sectionCard(
      title: 'F. Order Fulfilment Timeline',
      children: <Widget>[
        for (var i = 0; i < stages.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  stages[i].completed
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: stages[i].isCurrent
                      ? AppColors.primary
                      : (stages[i].completed
                          ? AppColors.success
                          : AppColors.textMuted),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        stages[i].label,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: stages[i].completed
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                      ),
                      if (stages[i].timestamp != null)
                        Text(
                          _formatDateTime(stages[i].timestamp),
                          style: AppTextStyles.caption,
                        ),
                      for (final sub in stages[i].subStages)
                        if (sub.timestamp != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${sub.label}: ${_formatDateTime(sub.timestamp)}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget? _buildActionBar(
    BuildContext context,
    VendorOrderModel order,
    bool isMutating,
  ) {
    final canAccept = OrderValidators.canAcceptOrder(order);
    final canReject = OrderValidators.canRejectOrder(order);
    final canStartPrep = OrderValidators.canStartPreparing(order);
    final canPickPack = (OrderValidators.canConfirmPicking(order) ||
            OrderValidators.canConfirmPacking(order)) &&
        order.statusBucket == OrderStatusBucket.preparing;
    final canReadyPickup = OrderValidators.canMarkReadyForPickup(order) &&
        order.statusBucket == OrderStatusBucket.preparing;

    if (!canAccept &&
        !canReject &&
        !canStartPrep &&
        !canPickPack &&
        !canReadyPickup &&
        order.statusBucket != OrderStatusBucket.readyForPickup) {
      return null;
    }

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: <Widget>[
            if (canReject &&
                (canAccept ||
                    canStartPrep ||
                    order.statusBucket ==
                        OrderStatusBucket.readyForPickup)) ...<Widget>[
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                ),
                onPressed: isMutating
                    ? null
                    : () async {
                        final reason = await showRejectOrderConfirmationDialog(
                          context,
                          order,
                        );
                        if (reason != null && mounted) {
                          await ref
                              .read(
                                  orderDetailControllerProvider(widget.orderId)
                                      .notifier)
                              .rejectOrder(reason);
                        }
                      },
                child: const Text(
                  'Reject Order',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            if (canAccept)
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: isMutating
                      ? null
                      : () async {
                          final note = await showAcceptOrderConfirmationDialog(
                            context,
                            order,
                          );
                          if (note != null && mounted) {
                            await ref
                                .read(orderDetailControllerProvider(
                                        widget.orderId)
                                    .notifier)
                                .acceptOrder(note: note);
                          }
                        },
                  child: isMutating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Accept Order'),
                ),
              )
            else if (canStartPrep)
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: isMutating
                      ? null
                      : () async {
                          final note =
                              await showStartPreparingConfirmationDialog(
                            context,
                            order,
                          );
                          if (note != null && mounted) {
                            await ref
                                .read(orderDetailControllerProvider(
                                        widget.orderId)
                                    .notifier)
                                .startPreparing(note: note);
                          }
                        },
                  child: const Text('Start Preparing'),
                ),
              )
            else if (canPickPack || canReadyPickup) ...<Widget>[
              if (canPickPack) ...<Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: isMutating
                        ? null
                        : () => context.push('/orders/${order.id}/prepare'),
                    child: const Text('Pick & Pack'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              if (canReadyPickup)
                Expanded(
                  child: FilledButton(
                    onPressed: isMutating
                        ? null
                        : () async {
                            final input =
                                await showReadyForPickupDialog(context, order);
                            if (input != null && mounted) {
                              await ref
                                  .read(orderDetailControllerProvider(
                                          widget.orderId)
                                      .notifier)
                                  .markReadyForPickup(
                                    warehouseId: input.warehouseId,
                                    confirmItemsPrepared:
                                        input.confirmItemsPrepared,
                                    confirmQuantitiesVerified:
                                        input.confirmQuantitiesVerified,
                                    notes: input.notes,
                                  );
                            }
                          },
                    child: const Text('Ready for Pickup'),
                  ),
                ),
            ] else if (order.statusBucket == OrderStatusBucket.readyForPickup)
              Expanded(
                child: Text(
                  order.deliveryPartner != null
                      ? 'Ready for Pickup · Partner assigned: ${order.deliveryPartner!.driverName}'
                      : 'Ready for Pickup · Awaiting Delivery Partner collection',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.info,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 136, child: Text(k, style: AppTextStyles.caption)),
          Expanded(
            child: Text(
              v,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceRow(String k, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Text(
              k,
              style: bold ? AppTextStyles.labelLarge : AppTextStyles.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            formatOrderInr(amount),
            style: bold
                ? AppTextStyles.titleMedium.copyWith(color: AppColors.primary)
                : AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
          ),
        ],
      ),
    );
  }
}
