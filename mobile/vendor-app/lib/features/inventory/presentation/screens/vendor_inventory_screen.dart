import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/inventory_models.dart';
import '../providers/inventory_controller.dart';
import '../providers/inventory_providers.dart';
import '../widgets/inventory_kpi_grid.dart';
import '../widgets/inventory_status_badge.dart';
import '../widgets/stock_adjustment_sheet.dart';

class VendorInventoryScreen extends ConsumerStatefulWidget {
  const VendorInventoryScreen({
    super.key,
    this.initialStatusParam,
    this.initialWarehouseIdParam,
    this.initialSearchParam,
  });

  final String? initialStatusParam;
  final String? initialWarehouseIdParam;
  final String? initialSearchParam;

  @override
  ConsumerState<VendorInventoryScreen> createState() =>
      _VendorInventoryScreenState();
}

class _VendorInventoryScreenState extends ConsumerState<VendorInventoryScreen> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.initialSearchParam ?? '',
    );
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final parsedStatus = widget.initialStatusParam != null &&
              widget.initialStatusParam!.trim().isNotEmpty
          ? StockHealthStatus.fromApi(widget.initialStatusParam)
          : null;
      ref.read(inventoryControllerProvider.notifier).initialize(
            initialStatus: parsedStatus,
            initialWarehouseId: widget.initialWarehouseIdParam,
            initialSearch: widget.initialSearchParam,
          );
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(inventoryControllerProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);

    ref.listen<String?>(
      inventoryControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(next)));
          ref.read(inventoryControllerProvider.notifier).clearFeedback();
        }
      },
    );

    final displayedItems = state.sortedItems;

    return VendorShellScaffold(
      currentRoute: RoutePaths.inventory,
      appBar: AppBar(
        title: const Text('Inventory & Stock'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Dispatch location stock',
            onPressed: () => context.push(RoutePaths.inventoryWarehouses),
            icon: const Icon(Icons.warehouse_outlined),
          ),
          IconButton(
            tooltip: 'Stock movement history',
            onPressed: () => context.push(RoutePaths.inventoryMovements),
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Refresh inventory',
            onPressed: state.isRefreshing
                ? null
                : () =>
                    ref.read(inventoryControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.only(
                top: AppSpacing.sm, bottom: AppSpacing.sm),
            child: Column(
              children: <Widget>[
                InventoryKpiGrid(
                  summary: state.summary,
                  selectedStatus: state.selectedStatus,
                  onSelectStatus: (st) => ref
                      .read(inventoryControllerProvider.notifier)
                      .setStatusFilter(st),
                ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search by product name or SKU',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      ref
                                          .read(inventoryControllerProvider
                                              .notifier)
                                          .submitSearchImmediately('');
                                      setState(() {});
                                    },
                                  )
                                : null,
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                          ),
                          onChanged: (val) {
                            setState(() {});
                            ref
                                .read(inventoryControllerProvider.notifier)
                                .setSearchQuery(val);
                          },
                          onSubmitted: (val) => ref
                              .read(inventoryControllerProvider.notifier)
                              .submitSearchImmediately(val),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      PopupMenuButton<InventorySortOrder>(
                        tooltip: 'Sort inventory',
                        initialValue: state.sortOrder,
                        icon: const Icon(Icons.sort_rounded),
                        onSelected: (order) => ref
                            .read(inventoryControllerProvider.notifier)
                            .setSortOrder(order),
                        itemBuilder: (_) => InventorySortOrder.values
                            .map(
                              (order) => PopupMenuItem<InventorySortOrder>(
                                value: order,
                                child: Text(order.label),
                              ),
                            )
                            .toList(),
                      ),
                      IconButton(
                        tooltip: 'Filter by dispatch location',
                        icon: Icon(
                          Icons.location_on_outlined,
                          color: state.selectedWarehouseId != null
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        onPressed: () => _openWarehouseFilterSheet(state),
                      ),
                      IconButton(
                        tooltip: 'Filter by category',
                        icon: Icon(
                          Icons.filter_list_rounded,
                          color: state.selectedCategory != null
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        onPressed: () => _openCategoryFilterSheet(state),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: StockHealthStatus.values.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, index) {
                      final chip = StockHealthStatus.values[index];
                      final selected = state.selectedStatus == chip;
                      return ChoiceChip(
                        label: Text(chip.label),
                        selected: selected,
                        selectedColor: AppColors.primarySoft,
                        labelStyle: AppTextStyles.caption.copyWith(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) => ref
                            .read(inventoryControllerProvider.notifier)
                            .setStatusFilter(chip),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildListBody(state, displayedItems)),
        ],
      ),
    );
  }

  Widget _buildListBody(
    InventoryState state,
    List<VendorInventoryItem> items,
  ) {
    if (state.isLoading && !state.hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.cloud_off_rounded,
                  size: 48, color: AppColors.danger),
              const SizedBox(height: AppSpacing.md),
              Text(state.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () =>
                    ref.read(inventoryControllerProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(inventoryControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: const <Widget>[
            SizedBox(height: 40),
            Icon(Icons.inventory_2_outlined,
                size: 54, color: AppColors.textMuted),
            SizedBox(height: AppSpacing.md),
            Text(
              'No inventory items match this filter',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium,
            ),
            SizedBox(height: AppSpacing.xs),
            Text(
              'Clear status, warehouse, or search filters to view all stock levels.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(inventoryControllerProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: items.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = items[index];
          return _InventoryItemCard(
            item: item,
            isAdjusting: state.isAdjusting,
            onTap: () => context.push('/inventory/${item.productId}'),
            onAdjust: () => showStockAdjustmentSheet(
              context: context,
              item: item,
              warehouses: state.warehouses,
              initialWarehouseId: state.selectedWarehouseId,
              onSubmit: ({
                required adjustmentType,
                required quantity,
                required reason,
                required idempotencyKey,
                warehouseId,
              }) =>
                  ref.read(inventoryControllerProvider.notifier).adjustStock(
                        productId: item.productId,
                        adjustmentType: adjustmentType,
                        quantity: quantity,
                        reason: reason,
                        idempotencyKey: idempotencyKey,
                        warehouseId: warehouseId,
                      ),
            ),
          );
        },
      ),
    );
  }

  void _openWarehouseFilterSheet(InventoryState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: <Widget>[
            ListTile(
              title: const Text('Filter by Dispatch Location',
                  style: AppTextStyles.titleMedium),
              trailing: state.selectedWarehouseId != null
                  ? TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        ref
                            .read(inventoryControllerProvider.notifier)
                            .setWarehouseFilter(null);
                      },
                      child: const Text('Clear'),
                    )
                  : null,
            ),
            const Divider(height: 1),
            ListTile(
              title: const Text('All Vendor Locations'),
              selected: state.selectedWarehouseId == null,
              onTap: () {
                Navigator.of(ctx).pop();
                ref
                    .read(inventoryControllerProvider.notifier)
                    .setWarehouseFilter(null);
              },
            ),
            for (final wh in state.warehouses)
              ListTile(
                title: Text(wh.name),
                subtitle: Text('${wh.city} ${wh.pincode} · ${wh.skuCount} SKUs',
                    style: AppTextStyles.caption),
                selected: state.selectedWarehouseId == wh.id,
                trailing: state.selectedWarehouseId == wh.id
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  ref
                      .read(inventoryControllerProvider.notifier)
                      .setWarehouseFilter(wh.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openCategoryFilterSheet(InventoryState state) {
    final cats = state.availableCategories;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: <Widget>[
            ListTile(
              title: const Text('Filter by Category',
                  style: AppTextStyles.titleMedium),
              trailing: state.selectedCategory != null
                  ? TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        ref
                            .read(inventoryControllerProvider.notifier)
                            .setCategoryFilter(null);
                      },
                      child: const Text('Clear'),
                    )
                  : null,
            ),
            const Divider(height: 1),
            ListTile(
              title: const Text('All Categories'),
              selected: state.selectedCategory == null,
              onTap: () {
                Navigator.of(ctx).pop();
                ref
                    .read(inventoryControllerProvider.notifier)
                    .setCategoryFilter(null);
              },
            ),
            for (final cat in cats)
              ListTile(
                title: Text(cat),
                selected: state.selectedCategory == cat,
                trailing: state.selectedCategory == cat
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  ref
                      .read(inventoryControllerProvider.notifier)
                      .setCategoryFilter(cat);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _InventoryItemCard extends StatelessWidget {
  const _InventoryItemCard({
    required this.item,
    required this.isAdjusting,
    required this.onTap,
    required this.onAdjust,
  });

  final VendorInventoryItem item;
  final bool isAdjusting;
  final VoidCallback onTap;
  final VoidCallback onAdjust;

  String _formatUpdated(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 58,
                      height: 58,
                      color: AppColors.surfaceSubtle,
                      child: (item.imageUrl ?? '').isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: item.imageUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.inventory_2_outlined,
                                color: AppColors.textMuted,
                              ),
                            )
                          : const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.textMuted,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                item.name,
                                style: AppTextStyles.titleMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            StockHealthBadge(
                                status: item.status, compact: true),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'SKU: ${item.sku}${item.category.isNotEmpty ? ' · ${item.category}' : ''}',
                          style: AppTextStyles.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (item.productType.isNotEmpty ||
                            item.packSize.isNotEmpty)
                          Text(
                            <String>[
                              if (item.productType.isNotEmpty) item.productType,
                              if (item.packSize.isNotEmpty) item.packSize,
                            ].join(' · '),
                            style: AppTextStyles.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: <Widget>[
                    _metricColumn('Total', '${item.stockCount} ${item.unit}'),
                    _metricColumn(
                      'Available',
                      '${item.availableStock} ${item.unit}',
                      color: item.status == StockHealthStatus.outOfStock
                          ? AppColors.danger
                          : (item.status == StockHealthStatus.lowStock
                              ? AppColors.warning
                              : AppColors.success),
                    ),
                    _metricColumn(
                      'Reserved',
                      '${item.reservedStock} ${item.unit}',
                      color: item.reservedStock > 0
                          ? AppColors.info
                          : AppColors.textSecondary,
                    ),
                    _metricColumn(
                      'Min Alert',
                      '${item.lowStockThreshold}',
                    ),
                  ],
                ),
              ),
              if (item.warehouseAllocations.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  children: item.warehouseAllocations
                      .take(3)
                      .map(
                        (alloc) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${alloc.warehouseName}: ${alloc.availableQty} avail',
                            style: AppTextStyles.caption.copyWith(fontSize: 11),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const Divider(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    _formatUpdated(item.updatedAt).isNotEmpty
                        ? 'Updated ${_formatUpdated(item.updatedAt)}'
                        : item.warehouseName,
                    style: AppTextStyles.caption,
                  ),
                  FilledButton.tonalIcon(
                    onPressed: isAdjusting ? null : onAdjust,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Adjust Stock'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricColumn(String label, String val, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTextStyles.caption.copyWith(fontSize: 11)),
          const SizedBox(height: 2),
          Text(
            val,
            style: AppTextStyles.labelMedium.copyWith(
              color: color ?? AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
