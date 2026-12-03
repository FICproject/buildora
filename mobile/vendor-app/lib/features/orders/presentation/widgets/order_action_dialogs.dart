import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/order_models.dart';
import '../../domain/order_validators.dart';

Future<String?> showAcceptOrderConfirmationDialog(
  BuildContext context,
  VendorOrderModel order,
) {
  final noteController = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Accept Order #${order.orderNumber}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Confirm fulfilment responsibility for ${order.totalItemQuantity} unit(s) from ${order.pickupLocation.warehouseName.isNotEmpty ? order.pickupLocation.warehouseName : 'your registered pickup location'}.',
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: noteController,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Acceptance Note (Optional)',
                hintText: 'e.g., Loading bay ready today',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(noteController.text.trim()),
          child: const Text('Confirm Acceptance'),
        ),
      ],
    ),
  );
}

Future<String?> showRejectOrderConfirmationDialog(
  BuildContext context,
  VendorOrderModel order,
) {
  final reasonController = TextEditingController();
  String? errorText;

  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Reject Order #${order.orderNumber}?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Rejecting this fulfilment releases reserved stock immediately and initiates refund processing for prepaid online orders.',
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: 4,
                children: OrderValidators.standardRejectionReasons
                    .map(
                      (r) => ActionChip(
                        label: Text(r, style: AppTextStyles.caption),
                        onPressed: () => setState(() {
                          reasonController.text = r;
                          errorText = null;
                        }),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: reasonController,
                maxLines: 2,
                maxLength: 240,
                decoration: InputDecoration(
                  labelText: 'Rejection Reason *',
                  hintText: 'Enter reason (minimum 3 characters)',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (errorText != null) setState(() => errorText = null);
                },
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keep Order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              final err = OrderValidators.validateRejectionReason(
                  reasonController.text);
              if (err != null) {
                setState(() => errorText = err);
                return;
              }
              Navigator.of(ctx).pop(reasonController.text.trim());
            },
            child: const Text('Reject Order'),
          ),
        ],
      ),
    ),
  );
}

class ReadyForPickupInput {
  const ReadyForPickupInput({
    this.warehouseId,
    required this.confirmItemsPrepared,
    required this.confirmQuantitiesVerified,
    this.notes,
  });

  final String? warehouseId;
  final bool confirmItemsPrepared;
  final bool confirmQuantitiesVerified;
  final String? notes;
}

Future<String?> showStartPreparingConfirmationDialog(
  BuildContext context,
  VendorOrderModel order,
) {
  final noteController = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Start Preparing #${order.orderNumber}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Begin staging ${order.totalItemQuantity} unit(s) at ${order.pickupLocation.warehouseName.isNotEmpty ? order.pickupLocation.warehouseName : 'your pickup hub'}.',
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: noteController,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Preparation Note (Optional)',
                hintText: 'e.g., Loading cement & TMT bars onto staging bay',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(noteController.text.trim()),
          child: const Text('Start Preparing'),
        ),
      ],
    ),
  );
}

Future<ReadyForPickupInput?> showReadyForPickupDialog(
  BuildContext context,
  VendorOrderModel order,
) {
  final warehouses = order.pickupLocation.activeWarehouses;
  final eligibleIds = order.pickupLocation.eligibleWarehouseIds;
  final canPickWh =
      OrderValidators.canMutatePickupWarehouse(order) && warehouses.isNotEmpty;
  final noteController = TextEditingController();

  var selectedWarehouseId = order.pickupLocation.warehouseId.isNotEmpty
      ? order.pickupLocation.warehouseId
      : (eligibleIds.isNotEmpty
          ? eligibleIds.first
          : (warehouses.isNotEmpty ? warehouses.first.id : ''));
  if (canPickWh &&
      !warehouses.any((w) => w.id == selectedWarehouseId) &&
      warehouses.isNotEmpty) {
    selectedWarehouseId = warehouses.first.id;
  }

  var confirmPrepared = false;
  var confirmQuantities = false;
  String? errorText;

  return showDialog<ReadyForPickupInput>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Mark Ready for Pickup • #${order.orderNumber}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Confirm item preparation and your active pickup warehouse so eligible Delivery Partners can collect this load.',
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (canPickWh) ...<Widget>[
                const Text(
                  'Vendor Pickup Location',
                  style: AppTextStyles.labelMedium,
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue:
                      selectedWarehouseId.isEmpty ? null : selectedWarehouseId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: warehouses.map((w) {
                    final stockOk =
                        eligibleIds.isEmpty || eligibleIds.contains(w.id);
                    return DropdownMenuItem<String>(
                      value: w.id,
                      child: Text(
                        '${w.name} (${w.pincode})${stockOk ? '' : ' [Stock check needed]'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => selectedWarehouseId = val);
                    }
                  },
                ),
                if ((order.pickupLocation.warning ?? '')
                    .isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    order.pickupLocation.warning!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
              ] else ...<Widget>[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Pickup Location: ${order.pickupLocation.warehouseName} — ${order.pickupLocation.address}',
                    style: AppTextStyles.caption,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: confirmPrepared,
                onChanged: (v) => setState(() {
                  confirmPrepared = v == true;
                  errorText = null;
                }),
                title: const Text(
                  'All ordered items are prepared and staged safely for pickup',
                  style: AppTextStyles.caption,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: confirmQuantities,
                onChanged: (v) => setState(() {
                  confirmQuantities = v == true;
                  errorText = null;
                }),
                title: const Text(
                  'Exact ordered quantities and SKU specifications verified',
                  style: AppTextStyles.caption,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: noteController,
                maxLength: 160,
                decoration: const InputDecoration(
                  labelText: 'Gate / Pickup Handover Note (Optional)',
                  hintText: 'e.g., Gate 2 loading bay, bring tarpaulin',
                  border: OutlineInputBorder(),
                ),
              ),
              if (errorText != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    errorText!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!confirmPrepared || !confirmQuantities) {
                setState(() {
                  errorText =
                      'Both item preparation and quantity verification confirmations are required.';
                });
                return;
              }
              Navigator.of(ctx).pop(
                ReadyForPickupInput(
                  warehouseId: selectedWarehouseId.isNotEmpty
                      ? selectedWarehouseId
                      : null,
                  confirmItemsPrepared: confirmPrepared,
                  confirmQuantitiesVerified: confirmQuantities,
                  notes: noteController.text.trim().isEmpty
                      ? null
                      : noteController.text.trim(),
                ),
              );
            },
            child: const Text('Confirm Ready for Pickup'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showPackingSlipDialog(
  BuildContext context,
  OrderPackingSlip slip,
) {
  final order = slip.order;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Packing Slip · ${slip.slipNumber}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (slip.vendorBusinessName.isNotEmpty)
              Text(slip.vendorBusinessName, style: AppTextStyles.labelLarge),
            if (slip.vendorGstin.isNotEmpty)
              Text('GSTIN: ${slip.vendorGstin}', style: AppTextStyles.caption),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Order #${order.orderNumber} · Status: ${order.rawStatus}',
              style: AppTextStyles.caption,
            ),
            Text(
              'Pickup Hub: ${order.pickupLocation.warehouseName}',
              style: AppTextStyles.caption,
            ),
            const Divider(height: AppSpacing.md),
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${item.name}${item.sku.isNotEmpty ? ' (${item.sku})' : ''}',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                    Text(
                      '${item.quantity} ${item.unit}',
                      style: AppTextStyles.labelMedium,
                    ),
                  ],
                ),
              ),
            if (order.packingDetails != null) ...<Widget>[
              const Divider(height: AppSpacing.md),
              Text(
                'Packages: ${order.packingDetails!.packageCount} · Weight: ${order.packingDetails!.totalWeightKg} kg',
                style: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (order.packingDetails!.dimensions.isNotEmpty)
                Text(
                  'Dimensions: ${order.packingDetails!.dimensions}',
                  style: AppTextStyles.caption,
                ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
