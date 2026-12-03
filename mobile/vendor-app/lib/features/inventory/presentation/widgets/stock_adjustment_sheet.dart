import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';
import '../../domain/inventory_validators.dart';

typedef SubmitStockAdjustmentCallback = Future<bool> Function({
  required StockAdjustmentType adjustmentType,
  required int quantity,
  required String reason,
  required String idempotencyKey,
  String? warehouseId,
});

Future<void> showStockAdjustmentSheet({
  required BuildContext context,
  required VendorInventoryItem item,
  required List<VendorWarehouseSummary> warehouses,
  required SubmitStockAdjustmentCallback onSubmit,
  String? initialWarehouseId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(ctx).viewInsets.bottom,
      ),
      child: StockAdjustmentSheet(
        item: item,
        warehouses: warehouses,
        initialWarehouseId: initialWarehouseId,
        onSubmit: onSubmit,
      ),
    ),
  );
}

class StockAdjustmentSheet extends StatefulWidget {
  const StockAdjustmentSheet({
    super.key,
    required this.item,
    required this.warehouses,
    required this.onSubmit,
    this.initialWarehouseId,
  });

  final VendorInventoryItem item;
  final List<VendorWarehouseSummary> warehouses;
  final SubmitStockAdjustmentCallback onSubmit;
  final String? initialWarehouseId;

  @override
  State<StockAdjustmentSheet> createState() => _StockAdjustmentSheetState();
}

class _StockAdjustmentSheetState extends State<StockAdjustmentSheet> {
  static const Uuid _uuid = Uuid();
  static const List<String> _presetReasons = <String>[
    'Fresh plant inward received',
    'Physical cycle count reconciliation',
    'Damaged / expired units written off',
  ];

  late StockAdjustmentType _adjustmentType;
  late String? _selectedWarehouseId;
  final TextEditingController _qtyController =
      TextEditingController(text: '25');
  final TextEditingController _reasonController =
      TextEditingController(text: 'Fresh plant inward received');
  late String _idempotencyKey;
  bool _isSubmitting = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _adjustmentType = StockAdjustmentType.add;
    _selectedWarehouseId = widget.initialWarehouseId ??
        (widget.item.warehouseAllocations.isNotEmpty
            ? widget.item.warehouseAllocations.first.warehouseId
            : (widget.warehouses.isNotEmpty
                ? widget.warehouses.first.id
                : widget.item.warehouseId));
    if (_selectedWarehouseId != null && _selectedWarehouseId!.isEmpty) {
      _selectedWarehouseId = null;
    }
    _idempotencyKey = 'stk-adj-${_uuid.v4()}';
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  List<_LocationChoice> get _locationChoices {
    final map = <String, _LocationChoice>{};
    for (final alloc in widget.item.warehouseAllocations) {
      map[alloc.warehouseId] = _LocationChoice(
        id: alloc.warehouseId,
        label: alloc.subtitle.isNotEmpty
            ? '${alloc.warehouseName} (${alloc.subtitle})'
            : alloc.warehouseName,
        physicalQty: alloc.physicalQty,
        reservedQty: alloc.reservedQty,
      );
    }
    for (final wh in widget.warehouses) {
      map.putIfAbsent(
        wh.id,
        () => _LocationChoice(
          id: wh.id,
          label: wh.displayLabel,
          physicalQty: 0,
          reservedQty: 0,
        ),
      );
    }
    return map.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final choices = _locationChoices;
    final parsedQty = int.tryParse(_qtyController.text.trim()) ?? 0;
    final selectedChoice =
        choices.where((c) => c.id == _selectedWarehouseId).firstOrNull;

    final preview = InventoryValidators.computePreview(
      item: widget.item,
      adjustmentType: _adjustmentType,
      quantity: parsedQty < 0 ? 0 : parsedQty,
      warehouseId: _selectedWarehouseId,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Adjust Inventory Stock',
                style: AppTextStyles.titleLarge),
            const SizedBox(height: 2),
            Text(
              '${widget.item.name} · SKU: ${widget.item.sku}',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            if (choices.isNotEmpty) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: choices.any((c) => c.id == _selectedWarehouseId)
                    ? _selectedWarehouseId
                    : choices.first.id,
                decoration: const InputDecoration(
                  labelText: 'Vendor Dispatch Location *',
                  border: OutlineInputBorder(),
                ),
                items: choices
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c.id,
                        child: Text(
                          '${c.label} (${c.physicalQty} ${widget.item.unit})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() {
                          _selectedWarehouseId = val;
                          _inlineError = null;
                        }),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            SegmentedButton<StockAdjustmentType>(
              segments: StockAdjustmentType.values
                  .map(
                    (t) => ButtonSegment<StockAdjustmentType>(
                      value: t,
                      label: Text(t.label),
                    ),
                  )
                  .toList(),
              selected: <StockAdjustmentType>{_adjustmentType},
              onSelectionChanged: _isSubmitting
                  ? null
                  : (sel) => setState(() {
                        _adjustmentType = sel.first;
                        _inlineError = null;
                      }),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _qtyController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _adjustmentType == StockAdjustmentType.set
                    ? 'New Stock Quantity (${widget.item.unit}) *'
                    : 'Quantity (${widget.item.unit}) *',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _inlineError = null),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _reasonController,
              enabled: !_isSubmitting,
              maxLength: 240,
              decoration: const InputDecoration(
                labelText: 'Adjustment Reason *',
                hintText: 'e.g., Fresh batch arrived from supplier',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _inlineError = null),
            ),
            Wrap(
              spacing: AppSpacing.xs,
              children: _presetReasons
                  .map(
                    (r) => ActionChip(
                      label: Text(r, style: AppTextStyles.caption),
                      onPressed: _isSubmitting
                          ? null
                          : () => setState(() {
                                _reasonController.text = r;
                                _inlineError = null;
                              }),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _previewRow(
                    'Location Stock (${selectedChoice?.label.split('(').first.trim() ?? 'Hub'})',
                    '${preview.locationBefore} -> ${preview.locationAfter} ${widget.item.unit}',
                  ),
                  const SizedBox(height: 4),
                  _previewRow(
                    'Reserved Floor',
                    '${preview.locationReserved} ${widget.item.unit}',
                  ),
                  const SizedBox(height: 4),
                  _previewRow(
                    'Updated Available Stock',
                    '${preview.totalAvailableAfter} ${widget.item.unit}',
                    highlight: true,
                  ),
                ],
              ),
            ),
            if (_inlineError != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _inlineError!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _confirmAndSubmit,
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Review & Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewRow(String k, String v, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(child: Text(k, style: AppTextStyles.caption)),
        Text(
          v,
          style: AppTextStyles.labelMedium.copyWith(
            color: highlight ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmAndSubmit() async {
    final choices = _locationChoices;
    final selectedChoice =
        choices.where((c) => c.id == _selectedWarehouseId).firstOrNull;
    final err = InventoryValidators.validateAdjustment(
      item: widget.item,
      adjustmentType: _adjustmentType,
      quantityText: _qtyController.text,
      reason: _reasonController.text,
      warehouseId: _selectedWarehouseId,
      warehousePhysicalQty: selectedChoice?.physicalQty,
      warehouseReservedQty: selectedChoice?.reservedQty,
      requireWarehouse: choices.isNotEmpty,
    );
    if (err != null) {
      setState(() => _inlineError = err);
      return;
    }

    final qty = int.parse(_qtyController.text.trim());
    final preview = InventoryValidators.computePreview(
      item: widget.item,
      adjustmentType: _adjustmentType,
      quantity: qty,
      warehouseId: _selectedWarehouseId,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Stock Adjustment'),
        content: Text(
          '${_adjustmentType.label} $qty ${widget.item.unit} for "${widget.item.name}"?\n\n'
          'Location stock: ${preview.locationBefore} -> ${preview.locationAfter} ${widget.item.unit}\n'
          'Total available: ${preview.totalAvailableAfter} ${widget.item.unit}',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm Update'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    final ok = await widget.onSubmit(
      adjustmentType: _adjustmentType,
      quantity: qty,
      reason: _reasonController.text.trim(),
      idempotencyKey: _idempotencyKey,
      warehouseId: _selectedWarehouseId,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _inlineError =
            'Stock adjustment failed on server. Check constraints or retry.';
      });
    }
  }
}

class _LocationChoice {
  const _LocationChoice({
    required this.id,
    required this.label,
    required this.physicalQty,
    required this.reservedQty,
  });

  final String id;
  final String label;
  final int physicalQty;
  final int reservedQty;
}
