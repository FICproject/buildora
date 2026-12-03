import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';
import '../providers/inventory_providers.dart';

/// Read-only vendor dispatch location stock summary (Warehouse CRUD belongs to Phase 8).
class VendorWarehouseStockScreen extends ConsumerStatefulWidget {
  const VendorWarehouseStockScreen({super.key});

  @override
  ConsumerState<VendorWarehouseStockScreen> createState() =>
      _VendorWarehouseStockScreenState();
}

class _VendorWarehouseStockScreenState
    extends ConsumerState<VendorWarehouseStockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(inventoryControllerProvider.notifier).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dispatch Location Stock'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh locations',
            onPressed: () =>
                ref.read(inventoryControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: state.isLoading && !state.hasLoadedOnce
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(inventoryControllerProvider.notifier).refresh(),
              child: state.warehouses.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      children: const <Widget>[
                        SizedBox(height: 48),
                        Icon(Icons.warehouse_outlined,
                            size: 56, color: AppColors.textMuted),
                        SizedBox(height: AppSpacing.md),
                        Text(
                          'No vendor dispatch locations linked yet',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.titleMedium,
                        ),
                        SizedBox(height: AppSpacing.xs),
                        Text(
                          'Only dispatch warehouses belonging to your vendor account appear here.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium,
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: state.warehouses.length,
                      itemBuilder: (context, index) {
                        final wh = state.warehouses[index];
                        final linkedItems = state.items
                            .where(
                              (item) => item.warehouseAllocations
                                  .any((a) => a.warehouseId == wh.id),
                            )
                            .toList();
                        final alertCount = linkedItems.where((item) {
                          final alloc = item.allocationFor(wh.id);
                          return alloc != null &&
                              alloc.status != StockHealthStatus.inStock;
                        }).length;

                        return Card(
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          elevation: 0,
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              ref
                                  .read(inventoryControllerProvider.notifier)
                                  .setWarehouseFilter(wh.id);
                              context.pop();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          wh.name,
                                          style: AppTextStyles.titleMedium,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: wh.isPrimary
                                              ? AppColors.primarySoft
                                              : AppColors.surfaceSubtle,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          wh.isPrimary
                                              ? 'Primary'
                                              : 'Secondary',
                                          style: AppTextStyles.caption.copyWith(
                                            color: wh.isPrimary
                                                ? AppColors.primary
                                                : AppColors.textSecondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${wh.city}${wh.pincode.isNotEmpty ? ' - ${wh.pincode}' : ''}',
                                    style: AppTextStyles.caption,
                                  ),
                                  const Divider(height: AppSpacing.lg),
                                  Row(
                                    children: <Widget>[
                                      _metric('SKUs', '${wh.skuCount}'),
                                      _metric(
                                        'Total Units',
                                        '${wh.totalUnits}',
                                      ),
                                      _metric(
                                        'Stock Alerts',
                                        '$alertCount',
                                        color: alertCount > 0
                                            ? AppColors.warning
                                            : AppColors.success,
                                      ),
                                    ],
                                  ),
                                  if (linkedItems.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: AppSpacing.sm),
                                    for (final skuItem in linkedItems.take(3))
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 2),
                                        child: Text(
                                          '• ${skuItem.name}: ${skuItem.allocationFor(wh.id)?.availableQty ?? 0} ${skuItem.unit} available',
                                          style: AppTextStyles.caption,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  Widget _metric(String label, String value, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTextStyles.caption),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.titleMedium.copyWith(
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
