import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/warehouse_models.dart';
import '../providers/warehouse_list_controller.dart';
import '../providers/warehouse_providers.dart';
import '../widgets/warehouse_badges_and_kpis.dart';

class VendorWarehousesScreen extends ConsumerStatefulWidget {
  const VendorWarehousesScreen({
    super.key,
    this.initialStatusParam,
    this.initialSearchParam,
  });

  final String? initialStatusParam;
  final String? initialSearchParam;

  @override
  ConsumerState<VendorWarehousesScreen> createState() =>
      _VendorWarehousesScreenState();
}

class _VendorWarehousesScreenState
    extends ConsumerState<VendorWarehousesScreen> {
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
          ? WarehouseFilterStatus.fromApi(widget.initialStatusParam)
          : null;
      ref.read(warehouseListControllerProvider.notifier).initialize(
            initialStatus: parsedStatus,
            initialSearch: widget.initialSearchParam,
          );
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(warehouseListControllerProvider.notifier).loadMore();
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
    final state = ref.watch(warehouseListControllerProvider);

    ref.listen<String?>(
      warehouseListControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(next)));
          ref.read(warehouseListControllerProvider.notifier).clearFeedback();
        }
      },
    );

    return VendorShellScaffold(
      currentRoute: RoutePaths.warehouses,
      appBar: AppBar(
        title: Text('Dispatch Warehouses (${state.summary.totalWarehouses})'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh warehouses',
            onPressed: state.isRefreshing
                ? null
                : () => ref
                    .read(warehouseListControllerProvider.notifier)
                    .refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilledButton.icon(
              onPressed: () => context.push(RoutePaths.warehouseCreate),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.warehouseCreate),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Warehouse'),
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.only(
                top: AppSpacing.sm, bottom: AppSpacing.sm),
            child: Column(
              children: <Widget>[
                WarehouseKpiGrid(
                  summary: state.summary,
                  selectedStatus: state.selectedStatus,
                  onSelectStatus: (st) => ref
                      .read(warehouseListControllerProvider.notifier)
                      .setStatusFilter(st),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (state.summary.defaultWarehouseName != null ||
                    state.registeredBusinessAddress.isPopulated)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm + 2),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.star_rounded,
                              size: 18, color: AppColors.primary),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              state.summary.defaultWarehouseName != null
                                  ? 'Default Dispatch: ${state.summary.defaultWarehouseName}'
                                  : 'Default Pickup Fallback: ${state.registeredBusinessAddress.fullSnapshot}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by warehouse name, city, or PIN code',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                ref
                                    .read(warehouseListControllerProvider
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
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {});
                      ref
                          .read(warehouseListControllerProvider.notifier)
                          .setSearchQuery(val);
                    },
                    onSubmitted: (val) => ref
                        .read(warehouseListControllerProvider.notifier)
                        .submitSearchImmediately(val),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: WarehouseFilterStatus.values.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, idx) {
                      final chip = WarehouseFilterStatus.values[idx];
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
                            .read(warehouseListControllerProvider.notifier)
                            .setStatusFilter(chip),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(WarehouseListState state) {
    if (state.isLoading && !state.hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && state.items.isEmpty) {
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
                onPressed: () => ref
                    .read(warehouseListControllerProvider.notifier)
                    .refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(warehouseListControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: <Widget>[
            const SizedBox(height: 36),
            const Icon(Icons.warehouse_outlined,
                size: 56, color: AppColors.textMuted),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'No dispatch warehouses found',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              state.registeredBusinessAddress.isPopulated
                  ? 'Your registered business address (${state.registeredBusinessAddress.city} - ${state.registeredBusinessAddress.pincode}) serves as default pickup until you add dedicated dispatch hubs.'
                  : 'Add your first warehouse or pickup yard so Delivery Partners can collect confirmed orders.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: FilledButton.icon(
                onPressed: () => context.push(RoutePaths.warehouseCreate),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Dispatch Location'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(warehouseListControllerProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          96,
        ),
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final wh = state.items[index];
          return _WarehouseListCard(
            warehouse: wh,
            isMutating: state.mutatingWarehouseId == wh.id,
            onTap: () => context.push('/warehouses/${wh.id}'),
            onEdit: () => context.push('/warehouses/${wh.id}/edit'),
            onSetDefault: wh.isPrimary || !wh.isActive
                ? null
                : () => _confirmSetDefault(wh),
            onDelete: () => _confirmDelete(wh),
          );
        },
      ),
    );
  }

  Future<void> _confirmSetDefault(VendorWarehouseModel wh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Default Dispatch Location?'),
        content: Text(
          'Make "${wh.name}" (${wh.city} - ${wh.pincode}) your default dispatch location?\n\nExisting confirmed orders and existing product stock balances will NOT be moved or modified.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Set as Default'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(warehouseListControllerProvider.notifier)
          .setPrimaryWarehouse(wh);
    }
  }

  Future<void> _confirmDelete(VendorWarehouseModel wh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Dispatch Location?'),
        content: Text(
          'Remove "${wh.name}"?\n\nIf historical shipments or stocked inventory exist at this location, it will be deactivated safely instead of deleted.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(warehouseListControllerProvider.notifier)
          .deleteWarehouse(wh.id);
    }
  }
}

class _WarehouseListCard extends StatelessWidget {
  const _WarehouseListCard({
    required this.warehouse,
    required this.isMutating,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onSetDefault,
  });

  final VendorWarehouseModel warehouse;
  final bool isMutating;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onSetDefault;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: warehouse.isPrimary ? AppColors.primary : AppColors.border,
          width: warehouse.isPrimary ? 1.4 : 1,
        ),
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
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warehouse_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                warehouse.name,
                                style: AppTextStyles.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (warehouse.isPrimary)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.goldSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Default',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${warehouse.locationType.label} · ID: ${warehouse.id}',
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
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: 4,
                children: <Widget>[
                  WarehouseOperationalBadge(isActive: warehouse.isActive),
                  WarehouseVerificationBadge(
                    status: warehouse.verificationStatus,
                    compact: true,
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${warehouse.skuCount} SKUs · ${warehouse.totalUnits} units',
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(Icons.location_on_outlined,
                      size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warehouse.formattedAddress,
                      style: AppTextStyles.bodyMedium,
                    ),
                  ),
                ],
              ),
              if (warehouse.contactPerson.isNotEmpty ||
                  warehouse.phone.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Icon(Icons.person_outline_rounded,
                        size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        <String>[
                          if (warehouse.contactPerson.isNotEmpty)
                            warehouse.contactPerson,
                          if (warehouse.phone.isNotEmpty) warehouse.phone,
                        ].join(' · '),
                        style: AppTextStyles.caption,
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  if (onSetDefault != null)
                    TextButton(
                      onPressed: isMutating ? null : onSetDefault,
                      child: const Text('Set Default'),
                    )
                  else
                    Text(
                      warehouse.pickupAvailable
                          ? 'Pickup Enabled (${warehouse.openingTime}–${warehouse.closingTime})'
                          : 'Pickup Paused',
                      style: AppTextStyles.caption,
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Edit warehouse',
                    onPressed: isMutating ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  if (!warehouse.isPrimary)
                    IconButton(
                      tooltip: 'Remove warehouse',
                      onPressed: isMutating ? null : onDelete,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.danger,
                        size: 20,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
