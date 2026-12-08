import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';
import '../providers/order_providers.dart';
import '../widgets/order_cancellation_sheet.dart';
import '../widgets/order_reward_summary_card.dart';
import '../widgets/order_status_timeline.dart';

/// Complete Order Details Screen (`RouteNames.orderDetails`).
/// Renders backend snapshot items, exact pricing, multi-vendor fulfilment groups,
/// refund tracking, PDF invoice downloads, cancellation workflow, and return/issue actions.
class OrderDetailsScreen extends ConsumerStatefulWidget {
  final String orderIdOrNumber;

  const OrderDetailsScreen({
    super.key,
    required this.orderIdOrNumber,
  });

  @override
  ConsumerState<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends ConsumerState<OrderDetailsScreen> {
  static final DateFormat _dtFmt = DateFormat('dd MMM yyyy, hh:mm a');
  int _selectedSplitIdx = -1; // -1 = All Vendors

  Future<void> _sharePdfBytes(
    List<int> bytes,
    String filename,
  ) async {
    if (bytes.isEmpty) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'PDF document is currently empty.',
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }
    if (kIsWeb) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Downloaded $filename (${bytes.length} bytes).',
        tone: BuildoraFeedbackTone.success,
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: filename,
      ),
    );
  }

  void _openCancelSheet(CustomerOrderEntity order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => OrderCancellationSheet(
        orderIdOrNumber: order.orderNumber,
        onCancelled: (_) {
          if (!mounted) return;
          ref
              .read(orderDetailsProvider(widget.orderIdOrNumber).notifier)
              .load();
          BuildoraFeedback.showSnackbar(
            context,
            message: 'Order cancelled and inventory released.',
            tone: BuildoraFeedbackTone.info,
          );
        },
      ),
    );
  }

  void _openReturnDialog(CustomerOrderEntity order) {
    final reasonCtrl = TextEditingController();
    final commentsCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Request Return #${order.orderNumber}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BuildoraTextField(
                label: 'Return Reason',
                hint: 'e.g. Excess unopened cement bags',
                controller: reasonCtrl,
              ),
              const SizedBox(height: AppSpacing.md),
              BuildoraTextField(
                label: 'Comments (Optional)',
                hint: 'Additional inspection details...',
                controller: commentsCtrl,
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.length < 3) return;
              Navigator.of(dialogCtx).pop();
              final ok = await ref
                  .read(orderDetailsProvider(widget.orderIdOrNumber).notifier)
                  .submitReturn(
                    reason: reason,
                    comments: commentsCtrl.text,
                  );
              if (!mounted) return;
              BuildoraFeedback.showSnackbar(
                context,
                message: ok
                    ? 'Return request submitted to supplier.'
                    : (ref
                            .read(orderDetailsProvider(widget.orderIdOrNumber))
                            .errorMessage ??
                        'Unable to submit return request.'),
                tone: ok
                    ? BuildoraFeedbackTone.success
                    : BuildoraFeedbackTone.error,
              );
            },
            child: const Text('Submit Return'),
          ),
        ],
      ),
    );
  }

  void _openReportIssueDialog(CustomerOrderEntity order) {
    final descCtrl = TextEditingController();
    String selectedType = 'DAMAGED';

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Report Issue #${order.orderNumber}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration:
                      const InputDecoration(labelText: 'Issue Category'),
                  items: const [
                    DropdownMenuItem(
                        value: 'DAMAGED', child: Text('Damaged Material')),
                    DropdownMenuItem(
                        value: 'MISSING_ITEM',
                        child: Text('Missing Quantity / Item')),
                    DropdownMenuItem(
                        value: 'WRONG_MATERIAL',
                        child: Text('Wrong Material Delivered')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Other')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedType = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraTextField(
                  label: 'Description (min 5 chars)',
                  hint: 'Describe the issue clearly...',
                  controller: descCtrl,
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final desc = descCtrl.text.trim();
                if (desc.length < 5) return;
                Navigator.of(dialogCtx).pop();
                final ok = await ref
                    .read(orderDetailsProvider(widget.orderIdOrNumber).notifier)
                    .submitIssue(type: selectedType, description: desc);
                if (!mounted) return;
                BuildoraFeedback.showSnackbar(
                  context,
                  message: ok
                      ? 'Issue logged with Buildora Support Desk.'
                      : 'Unable to submit issue right now.',
                  tone: ok
                      ? BuildoraFeedbackTone.success
                      : BuildoraFeedbackTone.error,
                );
              },
              child: const Text('Submit Issue'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailsState =
        ref.watch(orderDetailsProvider(widget.orderIdOrNumber));
    final order = detailsState.order;

    return Scaffold(
      key: const Key('order_details_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(
            order != null ? 'Order #${order.orderNumber}' : 'Order Details'),
        actions: [
          if (order != null)
            IconButton(
              tooltip: 'Track Order',
              onPressed: () => context.push(
                '${RouteNames.orders}/${order.orderNumber}/track',
              ),
              icon: const Icon(Icons.local_shipping_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(orderDetailsProvider(widget.orderIdOrNumber).notifier)
              .load(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth =
                  constraints.maxWidth >= 720 ? 780.0 : constraints.maxWidth;

              if (detailsState.isLoading && order == null) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: const Column(
                        children: [
                          ShimmerBox(height: 130),
                          SizedBox(height: AppSpacing.md),
                          ShimmerBox(height: 180),
                          SizedBox(height: AppSpacing.md),
                          ShimmerBox(height: 160),
                        ],
                      ),
                    ),
                  ),
                );
              }

              if (order == null) {
                return BuildoraErrorState(
                  message: detailsState.errorMessage ?? 'Order not found.',
                  onRetry: () => ref
                      .read(
                          orderDetailsProvider(widget.orderIdOrNumber).notifier)
                      .load(),
                );
              }

              final splits = order.vendorSplits;
              final activeSplit =
                  (_selectedSplitIdx >= 0 && _selectedSplitIdx < splits.length)
                      ? splits[_selectedSplitIdx]
                      : null;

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
                        _buildOrderInfoCard(context, order),
                        const SizedBox(height: AppSpacing.md),
                        if ((activeSplit?.rewardSummary ?? order.rewardSummary)
                                .hasRewards &&
                            (activeSplit?.rewardSummary ?? order.rewardSummary)
                                    .totalRewardPoints >
                                0) ...[
                          OrderRewardSummaryCard(
                            orderNumber: order.orderNumber,
                            summary:
                                activeSplit?.rewardSummary ?? order.rewardSummary,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (order.refundSummary.hasRefund) ...[
                          _buildRefundCard(context, order.refundSummary),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (splits.length > 1) ...[
                          _buildVendorSplitTabs(splits),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (activeSplit != null)
                          _buildVendorSplitSection(context, order, activeSplit)
                        else if (splits.isNotEmpty) ...[
                          for (final sp in splits) ...[
                            _buildVendorSplitSection(context, order, sp),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ] else ...[
                          _buildItemsSnapshotCard(
                            context,
                            order.items,
                            null,
                            order: order,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        OrderLifecycleTimeline(
                          currentStatus: activeSplit?.status ?? order.status,
                          paymentMethod: order.paymentMethod,
                          paymentStatus: order.paymentStatus,
                          hasAssignedPartner: _isSplitOrOrderReadyForPartner(
                            activeSplit: activeSplit,
                            order: order,
                          ),
                          events: activeSplit != null
                              ? _mergeSplitTimeline(order, activeSplit)
                              : order.timeline,
                          cancellationReason: order.cancellationReason,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildPriceBreakdownCard(context, order),
                        const SizedBox(height: AppSpacing.md),
                        _buildActionsCard(context, order, detailsState),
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

  Widget _buildOrderInfoCard(BuildContext context, CustomerOrderEntity order) {
    final addr = order.deliveryAddress;
    return Container(
      key: const Key('order_details_info_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parent Order #${order.orderNumber}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Placed ${_formatDate(order.createdAt)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              StatusBadge.fromStatus(order.status),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          _InfoPair('Payment Status', order.paymentStatus),
          _InfoPair('Payment Method', order.paymentMethod),
          if (order.walletUsed > 0)
            _InfoPair(
              'Buildora Cash Applied',
              AppConstants.formatInr(order.walletUsed),
            ),
          if (order.razorpayPaymentId != null &&
              order.razorpayPaymentId!.isNotEmpty)
            _InfoPair('Razorpay Reference', order.razorpayPaymentId!),
          if (order.isBusinessOrder &&
              order.gstin != null &&
              order.gstin!.isNotEmpty)
            _InfoPair(
              'Buyer GSTIN',
              '${order.gstin}${order.companyName?.isNotEmpty == true ? ' (${order.companyName})' : ''}',
            ),
          if (addr != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Delivery Destination',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              '${addr.recipientName} • ${addr.mobile}\n${addr.formattedAddressLine}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height: 1.35,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRefundCard(
    BuildContext context,
    OrderRefundSummary refund,
  ) {
    final tone = switch ((refund.refundStatus ?? '').toUpperCase()) {
      'REFUNDED' => StatusBadgeTone.success,
      'REFUND_FAILED' || 'FAILED' => StatusBadgeTone.error,
      _ => StatusBadgeTone.warning,
    };

    return Container(
      key: const Key('order_refund_status_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.brandBlue100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.currency_rupee_rounded,
                size: 18,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Refund Status',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              StatusBadge(
                label:
                    (refund.refundStatus ?? 'PROCESSING').replaceAll('_', ' '),
                tone: tone,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (refund.refundDestination != null)
            _InfoPair('Refund Destination', refund.refundDestination!),
          if (refund.walletRefundAmount > 0)
            _InfoPair(
              'Buildora Cash Credit',
              AppConstants.formatInr(refund.walletRefundAmount),
            ),
          if (refund.gatewayRefundAmount > 0)
            _InfoPair(
              'Razorpay Source Refund',
              AppConstants.formatInr(refund.gatewayRefundAmount),
            ),
          if (refund.razorpayRefundId != null &&
              refund.razorpayRefundId!.isNotEmpty)
            _InfoPair('Razorpay Refund Ref', refund.razorpayRefundId!),
          if (refund.refundReason != null && refund.refundReason!.isNotEmpty)
            _InfoPair('Reason', refund.refundReason!),
        ],
      ),
    );
  }

  Widget _buildVendorSplitTabs(List<VendorFulfilmentSplit> splits) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: Text('All Suppliers (${splits.length})'),
            selected: _selectedSplitIdx == -1,
            onSelected: (_) => setState(() => _selectedSplitIdx = -1),
          ),
          const SizedBox(width: AppSpacing.xs),
          for (var i = 0; i < splits.length; i++) ...[
            ChoiceChip(
              key: Key('vendor_split_chip_${splits[i].vendorId}'),
              label: Text(splits[i].vendorName),
              selected: _selectedSplitIdx == i,
              onSelected: (_) => setState(() => _selectedSplitIdx = i),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildVendorSplitSection(
    BuildContext context,
    CustomerOrderEntity order,
    VendorFulfilmentSplit split,
  ) {
    return _buildItemsSnapshotCard(context, split.items, split, order: order);
  }

  Widget _buildItemsSnapshotCard(
    BuildContext context,
    List<OrderItemSnapshot> items,
    VendorFulfilmentSplit? split, {
    CustomerOrderEntity? order,
  }) {
    return Container(
      key: Key(
        split != null
            ? 'vendor_fulfilment_card_${split.vendorId}'
            : 'order_items_snapshot_card',
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 18,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      split?.vendorName ?? 'Ordered Materials',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (split?.pickupWarehouseName != null &&
                        split!.pickupWarehouseName!.isNotEmpty)
                      Text(
                        'Pickup: ${split.pickupWarehouseName} (${split.vendorCity})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                  ],
                ),
              ),
              if (split != null) StatusBadge.fromStatus(split.status),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          for (final item in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (item.sku.isNotEmpty) 'SKU: ${item.sku}',
                          if (item.variantLabel.isNotEmpty) item.variantLabel,
                          '${item.quantity} ${item.unit} × ${AppConstants.formatInr(item.unitPrice)}',
                          'GST ${item.gstRate.toStringAsFixed(0)}%',
                        ].join(' • '),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                      if (item.shortageQuantity > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: StatusBadge(
                            label: 'SHORTAGE: ${item.shortageQuantity}',
                            tone: StatusBadgeTone.warning,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      AppConstants.formatInr(item.totalAmount),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (order != null)
                      TextButton.icon(
                        key: Key('order_item_support_btn_${item.productId}'),
                        onPressed: () {
                          final orderRef = order.orderNumber.isNotEmpty
                              ? order.orderNumber
                              : order.id;
                          final prodRef = item.productId;
                          context.push(
                            '${RouteNames.supportNewTicket}'
                            '?orderId=${Uri.encodeComponent(orderRef)}'
                            '&productId=${Uri.encodeComponent(prodRef)}'
                            '&category=PRODUCT',
                          );
                        },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.support_agent_outlined, size: 14),
                      label: const Text(
                        'Get Support',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (split?.invoice != null && order != null) ...[
            const Divider(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  final inv = split.invoice;
                  if (inv == null) return;
                  final bytes = await ref
                      .read(
                          orderDetailsProvider(widget.orderIdOrNumber).notifier)
                      .fetchInvoicePdf(inv.id);
                  if (bytes != null) {
                    await _sharePdfBytes(
                      bytes,
                      '${inv.invoiceNumber}.pdf',
                    );
                  }
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                label: Text('Tax Invoice (${split!.invoice!.invoiceNumber})'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPriceBreakdownCard(
    BuildContext context,
    CustomerOrderEntity order,
  ) {
    return Container(
      key: const Key('order_price_breakdown_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Order Price Breakdown',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoPair('Item Subtotal', AppConstants.formatInr(order.subtotal)),
          if (order.itemDiscount > 0)
            _InfoPair(
              'Catalogue Discount',
              '-${AppConstants.formatInr(order.itemDiscount)}',
              valueColor: AppColors.success,
            ),
          if (order.couponDiscount > 0)
            _InfoPair(
              'Coupon Discount${order.couponCode?.isNotEmpty == true ? ' (${order.couponCode})' : ''}',
              '-${AppConstants.formatInr(order.couponDiscount)}',
              valueColor: AppColors.success,
            ),
          _InfoPair(
            'Delivery Charges',
            order.deliveryFee <= 0
                ? 'FREE'
                : AppConstants.formatInr(order.deliveryFee),
          ),
          if (order.handlingFee > 0)
            _InfoPair(
                'Handling Charge', AppConstants.formatInr(order.handlingFee)),
          if (order.unloadingFee > 0)
            _InfoPair(
              'Site Unloading Charge',
              AppConstants.formatInr(order.unloadingFee),
            ),
          _InfoPair(
              'Included GST Taxes', AppConstants.formatInr(order.gstTotal)),
          if (order.walletUsed > 0)
            _InfoPair(
              'Buildora Cash Wallet Applied',
              '-${AppConstants.formatInr(order.walletUsed)}',
              valueColor: AppColors.success,
            ),
          const Divider(height: AppSpacing.lg),
          _InfoPair(
            'Final Grand Total',
            AppConstants.formatInr(order.grandTotal),
            bold: true,
          ),
          _InfoPair('Amount Paid', AppConstants.formatInr(order.amountPaid)),
          if (order.outstandingAmount > 0)
            _InfoPair(
              'Outstanding Payable',
              AppConstants.formatInr(order.outstandingAmount),
              valueColor: AppColors.brandOrange700,
              bold: true,
            ),
        ],
      ),
    );
  }

  Widget _buildActionsCard(
    BuildContext context,
    CustomerOrderEntity order,
    OrderDetailsUiState detailsState,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BuildoraButton(
            key: const Key('order_details_track_btn'),
            label: 'Open Live Delivery Tracking',
            leadingIcon: Icons.local_shipping_rounded,
            variant: BuildoraButtonVariant.navy,
            onPressed: () =>
                context.push('${RouteNames.orders}/${order.orderNumber}/track'),
          ),
          const SizedBox(height: AppSpacing.sm),
          BuildoraButton(
            label: 'Download Order Summary PDF',
            leadingIcon: Icons.picture_as_pdf_outlined,
            variant: BuildoraButtonVariant.outline,
            isLoading: detailsState.isDownloadingPdf,
            onPressed: () async {
              final bytes = await ref
                  .read(orderDetailsProvider(widget.orderIdOrNumber).notifier)
                  .fetchSummaryPdf();
              if (bytes != null) {
                await _sharePdfBytes(
                  bytes,
                  'Order-Summary-${order.orderNumber}.pdf',
                );
              }
            },
          ),
          if (order.canCancel) ...[
            const SizedBox(height: AppSpacing.sm),
            BuildoraButton(
              key: const Key('order_details_cancel_btn'),
              label: 'Cancel Order',
              leadingIcon: Icons.cancel_outlined,
              variant: BuildoraButtonVariant.brandOrange,
              onPressed: () => _openCancelSheet(order),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (order.canRequestReturn) ...[
                Expanded(
                  child: BuildoraButton(
                    key: const Key('order_details_return_btn'),
                    label: 'Request Return',
                    variant: BuildoraButtonVariant.outline,
                    isLoading: detailsState.isSubmittingAction,
                    onPressed: () => _openReturnDialog(order),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: BuildoraButton(
                  key: const Key('order_details_issue_btn'),
                  label: 'Report Damaged / Missing',
                  variant: BuildoraButtonVariant.outline,
                  isLoading: detailsState.isSubmittingAction,
                  onPressed: () => _openReportIssueDialog(order),
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          Text(
            'Need Help With This Order?',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              ActionChip(
                key: const Key('order_support_contact_chip'),
                avatar: const Icon(Icons.support_agent_rounded, size: 16),
                label: const Text('Contact Support'),
                onPressed: () => context.push(
                  '${RouteNames.supportNewTicket}?orderId=${Uri.encodeComponent(order.orderNumber)}&category=ORDER',
                ),
              ),
              ActionChip(
                key: const Key('order_support_delivery_chip'),
                avatar: const Icon(Icons.local_shipping_outlined, size: 16),
                label: const Text('Delivery Issue'),
                onPressed: () => context.push(
                  '${RouteNames.supportNewTicket}?orderId=${Uri.encodeComponent(order.orderNumber)}&category=DELIVERY',
                ),
              ),
              ActionChip(
                key: const Key('order_support_payment_chip'),
                avatar: const Icon(Icons.payments_outlined, size: 16),
                label: const Text('Payment Issue'),
                onPressed: () {
                  final payQuery = order.razorpayPaymentId != null &&
                          order.razorpayPaymentId!.isNotEmpty
                      ? '&paymentId=${Uri.encodeComponent(order.razorpayPaymentId!)}'
                      : '';
                  context.push(
                    '${RouteNames.supportNewTicket}?orderId=${Uri.encodeComponent(order.orderNumber)}&category=PAYMENT$payQuery',
                  );
                },
              ),
            ],
          ),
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

  bool _isSplitOrOrderReadyForPartner({
    required VendorFulfilmentSplit? activeSplit,
    required CustomerOrderEntity order,
  }) {
    final stage = (activeSplit?.status ?? order.status).trim().toUpperCase();
    final shipStatus =
        (activeSplit?.shipment?.status ?? '').trim().toUpperCase();
    if (!_postReadyStatuses.contains(stage) &&
        !_postReadyStatuses.contains(shipStatus)) {
      return false;
    }
    if (activeSplit != null) {
      return (activeSplit.shipment?.vehicleNumber?.trim().isNotEmpty ?? false) ||
          (activeSplit.shipment?.driverFirstName?.trim().isNotEmpty ?? false) ||
          shipStatus == 'ASSIGNED';
    }
    return order.deliveryPartner != null ||
        order.shipments.any(
          (s) =>
              (s.vehicleNumber?.trim().isNotEmpty ?? false) ||
              (s.driverFirstName?.trim().isNotEmpty ?? false) ||
              _postReadyStatuses.contains(s.status.trim().toUpperCase()),
        );
  }

  List<OrderTimelineEntry> _mergeSplitTimeline(
    CustomerOrderEntity order,
    VendorFulfilmentSplit split,
  ) {
    final parentHeaderEvents = order.timeline.where((e) {
      final st = e.status.trim().toUpperCase();
      return st == 'ORDER_PLACED' ||
          st == 'NEW' ||
          st == 'PAYMENT_VERIFIED' ||
          st == 'PAYMENT_PENDING';
    });
    return [...parentHeaderEvents, ...split.timeline];
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dtFmt.format(dt);
  }
}

class _InfoPair extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  const _InfoPair(
    this.label,
    this.value, {
    this.valueColor,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: valueColor ?? AppColors.textPrimary,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
