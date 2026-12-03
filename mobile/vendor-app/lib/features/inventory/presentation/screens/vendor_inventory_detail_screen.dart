import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';
import '../providers/inventory_providers.dart';
import '../widgets/inventory_status_badge.dart';
import '../widgets/stock_adjustment_sheet.dart';

class VendorInventoryDetailScreen extends ConsumerStatefulWidget {
  const VendorInventoryDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  ConsumerState<VendorInventoryDetailScreen> createState() =>
      _VendorInventoryDetailScreenState();
}

class _VendorInventoryDetailScreenState
    extends ConsumerState<VendorInventoryDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(inventoryDetailControllerProvider(widget.productId).notifier)
          .load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = inventoryDetailControllerProvider(widget.productId);
    final state = ref.watch(provider);
    final item = state.item;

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
        title: Text(item?.name ?? 'Stock Details'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh stock',
            onPressed: () =>
                ref.read(provider.notifier).load(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: state.isLoading && item == null
          ? const Center(child: CircularProgressIndicator())
          : item == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.error_outline_rounded,
                            size: 48, color: AppColors.danger),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          state.errorMessage ?? 'Stock record not found.',
                          textAlign: TextAlign.center,
                        ),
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
                      if (item.status != StockHealthStatus.inStock)
                        _buildAlertBanner(item),
                      _buildHeaderCard(item),
                      const SizedBox(height: AppSpacing.md),
                      _buildStockMetricsCard(item),
                      const SizedBox(height: AppSpacing.md),
                      _buildWarehouseAllocationsCard(
                        context,
                        item,
                        state.warehouses,
                        state.isAdjusting,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _buildMovementsSection(context, state.movements),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
      bottomNavigationBar: item == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: FilledButton.icon(
                  onPressed: state.isAdjusting
                      ? null
                      : () => _openAdjust(item, state.warehouses),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Adjust Stock Quantity'),
                ),
              ),
            ),
    );
  }

  Widget _buildAlertBanner(VendorInventoryItem item) {
    final isOut = item.status == StockHealthStatus.outOfStock;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isOut ? AppColors.dangerSoft : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isOut ? AppColors.danger : AppColors.warning)
              .withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isOut ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
            color: isOut ? AppColors.danger : AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              isOut
                  ? 'Out of Stock: Customer purchases are blocked until available units are replenished.'
                  : 'Low Stock Alert: Available units (${item.availableStock} ${item.unit}) reached threshold (${item.lowStockThreshold}).',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(VendorInventoryItem item) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 68,
                height: 68,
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
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  StockHealthBadge(status: item.status),
                  const SizedBox(height: 6),
                  Text(item.name, style: AppTextStyles.titleLarge),
                  const SizedBox(height: 2),
                  Text('SKU: ${item.sku}', style: AppTextStyles.caption),
                  Text(
                    <String>[
                      if (item.category.isNotEmpty) item.category,
                      if (item.packSize.isNotEmpty) 'Pack: ${item.packSize}',
                      if (item.weightGrams != null)
                        'Weight: ${item.weightGrams} g',
                    ].join(' · '),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockMetricsCard(VendorInventoryItem item) {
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
            const Text('Real-Time Stock Summary',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                _statTile('Physical Stock', '${item.stockCount} ${item.unit}'),
                const SizedBox(width: AppSpacing.sm),
                _statTile(
                  'Available',
                  '${item.availableStock} ${item.unit}',
                  color: AppColors.success,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                _statTile(
                  'Reserved Orders',
                  '${item.reservedStock} ${item.unit}',
                  color: AppColors.info,
                ),
                const SizedBox(width: AppSpacing.sm),
                _statTile(
                  'Alert Threshold',
                  '${item.lowStockThreshold} ${item.unit}',
                  color: AppColors.warning,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile(String label, String value, {Color? color}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: AppTextStyles.caption),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTextStyles.titleLarge.copyWith(
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarehouseAllocationsCard(
    BuildContext context,
    VendorInventoryItem item,
    List<VendorWarehouseSummary> warehouses,
    bool isAdjusting,
  ) {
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
            Text(
              'Dispatch Location Stock (${item.warehouseAllocations.length})',
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Stock is managed per vendor-owned dispatch location.',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (item.warehouseAllocations.isEmpty)
              const Text(
                'No linked dispatch location recorded yet for this product.',
                style: AppTextStyles.bodyMedium,
              )
            else
              for (final alloc in item.warehouseAllocations)
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    alloc.warehouseName,
                                    style: AppTextStyles.labelLarge,
                                  ),
                                ),
                                if (alloc.isPrimary)
                                  Text(
                                    'Primary',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                            if (alloc.subtitle.isNotEmpty)
                              Text(alloc.subtitle,
                                  style: AppTextStyles.caption),
                            const SizedBox(height: 4),
                            Text(
                              'Available: ${alloc.availableQty} · Reserved: ${alloc.reservedQty} · Total: ${alloc.physicalQty} ${item.unit}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: isAdjusting
                            ? null
                            : () => _openAdjust(
                                  item,
                                  warehouses,
                                  initialWarehouseId: alloc.warehouseId,
                                ),
                        child: const Text('Update'),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildMovementsSection(
    BuildContext context,
    List<StockMovementRecord> movements,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              'Recent Stock Movements (${movements.length})',
              style: AppTextStyles.titleMedium,
            ),
            TextButton(
              onPressed: () => context.push(RoutePaths.inventoryMovements),
              child: const Text('View All'),
            ),
          ],
        ),
        if (movements.isEmpty)
          const Card(
            elevation: 0,
            color: AppColors.surface,
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text('No stock movements recorded for this SKU yet.'),
            ),
          )
        else
          for (final mv in movements.take(10))
            StockMovementTile(movement: mv, showProductHeader: false),
      ],
    );
  }

  void _openAdjust(
    VendorInventoryItem item,
    List<VendorWarehouseSummary> warehouses, {
    String? initialWarehouseId,
  }) {
    showStockAdjustmentSheet(
      context: context,
      item: item,
      warehouses: warehouses,
      initialWarehouseId: initialWarehouseId,
      onSubmit: ({
        required adjustmentType,
        required quantity,
        required reason,
        required idempotencyKey,
        warehouseId,
      }) =>
          ref
              .read(
                  inventoryDetailControllerProvider(widget.productId).notifier)
              .adjustStock(
                adjustmentType: adjustmentType,
                quantity: quantity,
                reason: reason,
                idempotencyKey: idempotencyKey,
                warehouseId: warehouseId,
              ),
    );
  }
}
