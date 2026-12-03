import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/order_models.dart';
import '../../domain/order_validators.dart';
import '../providers/order_providers.dart';
import '../widgets/order_action_dialogs.dart';
import '../widgets/order_badges_and_kpis.dart';

class VendorOrderPreparationScreen extends ConsumerStatefulWidget {
  const VendorOrderPreparationScreen({
    super.key,
    required this.orderId,
  });

  final String orderId;

  @override
  ConsumerState<VendorOrderPreparationScreen> createState() =>
      _VendorOrderPreparationScreenState();
}

class _VendorOrderPreparationScreenState
    extends ConsumerState<VendorOrderPreparationScreen> {
  final Map<String, int> _pickedQuantities = <String, int>{};
  final Map<String, TextEditingController> _shortageControllers =
      <String, TextEditingController>{};
  final TextEditingController _pickingNotesController = TextEditingController();

  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _bagsController = TextEditingController();
  final TextEditingController _boxesController = TextEditingController();
  final TextEditingController _bundlesController = TextEditingController();
  final TextEditingController _piecesController = TextEditingController();
  final TextEditingController _palletsController = TextEditingController();
  final TextEditingController _dimensionsController = TextEditingController();
  final TextEditingController _loadingReqController = TextEditingController();
  final TextEditingController _packingNotesController = TextEditingController();

  bool _fragileHandling = false;
  bool _markPacked = true;
  bool _hydratedOrder = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(orderDetailControllerProvider(widget.orderId).notifier).load();
    });
  }

  @override
  void dispose() {
    for (final ctrl in _shortageControllers.values) {
      ctrl.dispose();
    }
    _pickingNotesController.dispose();
    _weightController.dispose();
    _bagsController.dispose();
    _boxesController.dispose();
    _bundlesController.dispose();
    _piecesController.dispose();
    _palletsController.dispose();
    _dimensionsController.dispose();
    _loadingReqController.dispose();
    _packingNotesController.dispose();
    super.dispose();
  }

  void _hydrateFromOrder(VendorOrderModel order) {
    if (_hydratedOrder) return;
    _hydratedOrder = true;
    for (final item in order.items) {
      _pickedQuantities[item.productId] = item.pickedQuantity ?? item.quantity;
      _shortageControllers[item.productId] = TextEditingController(
        text: item.shortageReason ?? '',
      );
    }
    final packing = order.packingDetails;
    if (packing != null) {
      if (packing.totalWeightKg > 0) {
        _weightController.text = packing.totalWeightKg.toString();
      }
      if (packing.bagCount > 0) _bagsController.text = '${packing.bagCount}';
      if (packing.boxCount > 0) _boxesController.text = '${packing.boxCount}';
      if (packing.bundleCount > 0) {
        _bundlesController.text = '${packing.bundleCount}';
      }
      if (packing.pieceCount > 0) {
        _piecesController.text = '${packing.pieceCount}';
      }
      if (packing.palletCount > 0) {
        _palletsController.text = '${packing.palletCount}';
      }
      _dimensionsController.text = packing.dimensions;
      _loadingReqController.text = packing.loadingRequirements;
      _packingNotesController.text = packing.notes;
      _fragileHandling = packing.fragileHandling;
    }
  }

  Future<void> _submitPicking(VendorOrderModel order) async {
    setState(() => _validationError = null);
    final payloadItems = <Map<String, dynamic>>[];
    for (final item in order.items) {
      final picked = _pickedQuantities[item.productId] ?? item.quantity;
      final reason = _shortageControllers[item.productId]?.text.trim() ?? '';
      final err = OrderValidators.validatePickingShortage(
        orderedQuantity: item.quantity,
        pickedQuantity: picked,
        shortageReason: reason,
      );
      if (err != null) {
        setState(() => _validationError = '${item.name}: $err');
        return;
      }
      payloadItems.add(<String, dynamic>{
        'productId': item.productId,
        if (item.sku.isNotEmpty) 'sku': item.sku,
        'pickedQuantity': picked,
        if (picked < item.quantity) 'shortageReason': reason,
      });
    }

    await ref
        .read(orderDetailControllerProvider(widget.orderId).notifier)
        .confirmPicking(
          pickedItems: payloadItems,
          notes: _pickingNotesController.text.trim(),
        );
  }

  Future<void> _submitPacking(VendorOrderModel order) async {
    setState(() => _validationError = null);
    final weight = double.tryParse(_weightController.text.trim());
    final err = OrderValidators.validatePackingWeight(weight);
    if (err != null) {
      setState(() => _validationError = err);
      return;
    }

    await ref
        .read(orderDetailControllerProvider(widget.orderId).notifier)
        .confirmPacking(
          totalWeightKg: weight!,
          bagCount: int.tryParse(_bagsController.text.trim()) ?? 0,
          boxCount: int.tryParse(_boxesController.text.trim()) ?? 0,
          bundleCount: int.tryParse(_bundlesController.text.trim()) ?? 0,
          pieceCount: int.tryParse(_piecesController.text.trim()) ?? 0,
          palletCount: int.tryParse(_palletsController.text.trim()) ?? 0,
          dimensions: _dimensionsController.text.trim(),
          fragileHandling: _fragileHandling,
          loadingRequirements: _loadingReqController.text.trim(),
          notes: _packingNotesController.text.trim(),
          markPacked: _markPacked,
        );
  }

  Future<void> _handleMarkReadyForPickup(VendorOrderModel order) async {
    final input = await showReadyForPickupDialog(context, order);
    if (input == null || !mounted) return;
    final ok = await ref
        .read(orderDetailControllerProvider(widget.orderId).notifier)
        .markReadyForPickup(
          warehouseId: input.warehouseId,
          confirmItemsPrepared: input.confirmItemsPrepared,
          confirmQuantitiesVerified: input.confirmQuantitiesVerified,
          notes: input.notes,
        );
    if (ok && mounted) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = orderDetailControllerProvider(widget.orderId);
    final state = ref.watch(provider);
    final order = state.order;
    if (order != null) {
      _hydrateFromOrder(order);
    }

    ref.listen<String?>(provider.select((s) => s.feedbackMessage), (_, next) {
      if (next != null && next.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next)));
        ref.read(provider.notifier).clearFeedback();
      }
    });

    ref.listen<String?>(provider.select((s) => s.errorMessage), (_, next) {
      if (next != null && next.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next), backgroundColor: AppColors.danger),
        );
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          order != null ? 'Prepare #${order.orderNumber}' : 'Order Preparation',
        ),
        backgroundColor: AppColors.surface,
      ),
      body: state.isLoading && order == null
          ? const Center(child: CircularProgressIndicator())
          : order == null
              ? Center(
                  child: Text(state.errorMessage ?? 'Order not found.'),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: <Widget>[
                    _buildHeaderCard(order),
                    if (_validationError != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _validationError!,
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: AppColors.danger),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _buildPickingSection(order, state.isMutating),
                    const SizedBox(height: AppSpacing.md),
                    _buildPackingSection(order, state.isMutating),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
      bottomNavigationBar:
          order == null || !OrderValidators.canMarkReadyForPickup(order)
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: FilledButton.icon(
                      onPressed: state.isMutating
                          ? null
                          : () => _handleMarkReadyForPickup(order),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Mark Ready for Pickup'),
                    ),
                  ),
                ),
    );
  }

  Widget _buildHeaderCard(VendorOrderModel order) {
    return _sectionCard(
      title: 'Fulfilment Summary',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Order #${order.orderNumber}',
                style: AppTextStyles.titleMedium,
              ),
            ),
            OrderStatusBadge(
              bucket: order.statusBucket,
              isRejected: order.isRejected,
              isCancelled: order.isCancelled,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Pickup Hub: ${order.pickupLocation.warehouseName} (${order.pickupLocation.address})',
          style: AppTextStyles.caption,
        ),
        if (order.deliveryInstructions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            'Order Instructions: ${order.deliveryInstructions}',
            style: AppTextStyles.caption.copyWith(color: AppColors.primary),
          ),
        ],
      ],
    );
  }

  Widget _buildPickingSection(VendorOrderModel order, bool isMutating) {
    final canPick = OrderValidators.canConfirmPicking(order);
    return _sectionCard(
      title: '1. Material Picking & Batch Verification',
      children: <Widget>[
        const Text(
          'Verify picked quantities against original ordered counts. SKU substitution is prohibited; shortage reasons are logged to Admin.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        for (final item in order.items) ...<Widget>[
          _buildPickItemCard(item, enabled: canPick && !isMutating),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextField(
          controller: _pickingNotesController,
          enabled: canPick && !isMutating,
          decoration: const InputDecoration(
            labelText: 'Picking Verification Notes (Optional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed:
                canPick && !isMutating ? () => _submitPicking(order) : null,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Save Picking Verification'),
          ),
        ),
      ],
    );
  }

  Widget _buildPickItemCard(OrderItemModel item, {required bool enabled}) {
    final picked = _pickedQuantities[item.productId] ?? item.quantity;
    final hasShortage = picked < item.quantity;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 44,
                  height: 44,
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
                      'Ordered: ${item.quantity} ${item.unit}${item.sku.isNotEmpty ? ' · SKU ${item.sku}' : ''}',
                      style: AppTextStyles.caption,
                    ),
                    if (item.weightKg != null ||
                        (item.dimensions ?? '').isNotEmpty)
                      Text(
                        <String>[
                          if (item.weightKg != null) '${item.weightKg} kg/unit',
                          if ((item.dimensions ?? '').isNotEmpty)
                            item.dimensions!,
                        ].join(' · '),
                        style: AppTextStyles.caption,
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    onPressed: enabled && picked > 0
                        ? () => setState(() {
                              _pickedQuantities[item.productId] = picked - 1;
                            })
                        : null,
                  ),
                  Text(
                    '$picked',
                    style: AppTextStyles.titleMedium,
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    onPressed: enabled && picked < item.quantity
                        ? () => setState(() {
                              _pickedQuantities[item.productId] = picked + 1;
                            })
                        : null,
                  ),
                ],
              ),
            ],
          ),
          if (hasShortage) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _shortageControllers[item.productId],
              enabled: enabled,
              decoration: const InputDecoration(
                labelText: 'Shortage Reason *',
                hintText: 'Specify shortage reason (min 3 chars)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPackingSection(VendorOrderModel order, bool isMutating) {
    final canPack = OrderValidators.canConfirmPacking(order);
    return _sectionCard(
      title: '2. Construction Packing & Load Specs',
      children: <Widget>[
        const Text(
          'Enter verified load weight and package counts for vehicle capacity matching.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _weightController,
          enabled: canPack && !isMutating,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Total Shipment Weight (kg) *',
            hintText: 'e.g., 250',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _numField(
                _bagsController,
                'Bags',
                enabled: canPack && !isMutating,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _numField(
                _boxesController,
                'Boxes',
                enabled: canPack && !isMutating,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _numField(
                _bundlesController,
                'Bundles',
                enabled: canPack && !isMutating,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _numField(
                _piecesController,
                'Pieces',
                enabled: canPack && !isMutating,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _numField(
                _palletsController,
                'Pallets',
                enabled: canPack && !isMutating,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _dimensionsController,
                enabled: canPack && !isMutating,
                decoration: const InputDecoration(
                  labelText: 'Dimensions',
                  hintText: 'L×W×H cm',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Fragile / Special Handling Required',
            style: AppTextStyles.bodyMedium,
          ),
          value: _fragileHandling,
          onChanged: canPack && !isMutating
              ? (v) => setState(() => _fragileHandling = v)
              : null,
        ),
        TextField(
          controller: _loadingReqController,
          enabled: canPack && !isMutating,
          decoration: const InputDecoration(
            labelText: 'Loading / Unloading Requirements',
            hintText: 'e.g., Forklift or 2 loaders required at bay',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _markPacked,
          onChanged: canPack && !isMutating
              ? (v) => setState(() => _markPacked = v == true)
              : null,
          title: const Text(
            'Mark Preparation Complete (Packed)',
            style: AppTextStyles.bodyMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed:
                canPack && !isMutating ? () => _submitPacking(order) : null,
            icon: const Icon(Icons.inventory_rounded),
            label: Text(
              _markPacked ? 'Mark Preparation Complete' : 'Save Packing Specs',
            ),
          ),
        ),
      ],
    );
  }

  Widget _numField(
    TextEditingController controller,
    String label, {
    required bool enabled,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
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
}
