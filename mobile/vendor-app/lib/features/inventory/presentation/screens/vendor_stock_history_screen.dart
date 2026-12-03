import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/inventory_models.dart';
import '../providers/inventory_providers.dart';
import '../widgets/inventory_status_badge.dart';

class VendorStockHistoryScreen extends ConsumerStatefulWidget {
  const VendorStockHistoryScreen({
    super.key,
    this.productId,
  });

  final String? productId;

  @override
  ConsumerState<VendorStockHistoryScreen> createState() =>
      _VendorStockHistoryScreenState();
}

class _VendorStockHistoryScreenState
    extends ConsumerState<VendorStockHistoryScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(stockMovementControllerProvider(widget.productId).notifier)
          .initialize();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref
          .read(stockMovementControllerProvider(widget.productId).notifier)
          .loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = stockMovementControllerProvider(widget.productId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Stock Movements (${state.total})'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: 'Date filter',
            icon: Icon(
              Icons.date_range_rounded,
              color: state.fromDateIso != null
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
            onSelected: (choice) {
              final now = DateTime.now();
              if (choice == '7d') {
                controller.setDateRange(
                  fromIso:
                      now.subtract(const Duration(days: 7)).toIso8601String(),
                  toIso: now.toIso8601String(),
                );
              } else if (choice == '30d') {
                controller.setDateRange(
                  fromIso:
                      now.subtract(const Duration(days: 30)).toIso8601String(),
                  toIso: now.toIso8601String(),
                );
              } else {
                controller.setDateRange(fromIso: null, toIso: null);
              }
            },
            itemBuilder: (_) => const <PopupMenuItem<String>>[
              PopupMenuItem<String>(value: '7d', child: Text('Last 7 Days')),
              PopupMenuItem<String>(value: '30d', child: Text('Last 30 Days')),
              PopupMenuItem<String>(value: 'clear', child: Text('All Dates')),
            ],
          ),
          IconButton(
            tooltip: 'Refresh history',
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: StockMovementType.values.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, index) {
                      final t = StockMovementType.values[index];
                      final selected = state.selectedType == t;
                      return ChoiceChip(
                        label: Text(t.label),
                        selected: selected,
                        selectedColor: AppColors.primarySoft,
                        labelStyle: AppTextStyles.caption.copyWith(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) => controller.setTypeFilter(t),
                      );
                    },
                  ),
                ),
                if (state.warehouses.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: state.warehouses
                            .any((w) => w.id == state.selectedWarehouseId)
                        ? state.selectedWarehouseId
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'Dispatch Location',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String>>[
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('All Dispatch Locations'),
                      ),
                      ...state.warehouses.map(
                        (w) => DropdownMenuItem<String>(
                          value: w.id,
                          child: Text(w.displayLabel),
                        ),
                      ),
                    ],
                    onChanged: (val) => controller.setWarehouseFilter(val),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: state.isLoading && !state.hasLoadedOnce
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: controller.refresh,
                    child: state.movements.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            children: const <Widget>[
                              SizedBox(height: 48),
                              Icon(Icons.history_rounded,
                                  size: 56, color: AppColors.textMuted),
                              SizedBox(height: AppSpacing.md),
                              Text(
                                'No stock movements recorded',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.titleMedium,
                              ),
                              SizedBox(height: AppSpacing.xs),
                              Text(
                                'Manual adjustments, order deductions, and cancellations will appear here.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodyMedium,
                              ),
                            ],
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: state.movements.length +
                                (state.isLoadingMore ? 1 : 0),
                            itemBuilder: (_, index) {
                              if (index >= state.movements.length) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(
                                      vertical: AppSpacing.md),
                                  child: Center(
                                      child: CircularProgressIndicator()),
                                );
                              }
                              return StockMovementTile(
                                movement: state.movements[index],
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
