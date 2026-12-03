import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/order_models.dart';
import '../../domain/order_validators.dart';
import '../providers/order_list_controller.dart';
import '../providers/order_providers.dart';
import '../widgets/order_action_dialogs.dart';
import '../widgets/order_badges_and_kpis.dart';

class VendorFulfilmentScreen extends ConsumerStatefulWidget {
  const VendorFulfilmentScreen({
    super.key,
    this.initialStatusParam,
  });

  final String? initialStatusParam;

  @override
  ConsumerState<VendorFulfilmentScreen> createState() =>
      _VendorFulfilmentScreenState();
}

class _VendorFulfilmentScreenState
    extends ConsumerState<VendorFulfilmentScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  static const List<OrderStatusBucket> _fulfilmentStages = <OrderStatusBucket>[
    OrderStatusBucket.all,
    OrderStatusBucket.newOrders,
    OrderStatusBucket.accepted,
    OrderStatusBucket.preparing,
    OrderStatusBucket.readyForPickup,
    OrderStatusBucket.delivered,
    OrderStatusBucket.cancelled,
    OrderStatusBucket.rejected,
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final parsedStatus = widget.initialStatusParam != null &&
              widget.initialStatusParam!.trim().isNotEmpty
          ? OrderStatusBucket.fromApi(widget.initialStatusParam)
          : null;
      ref
          .read(orderListControllerProvider.notifier)
          .initialize(initialStatus: parsedStatus);
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(orderListControllerProvider.notifier).loadMore();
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
    final state = ref.watch(orderListControllerProvider);

    ref.listen<String?>(
      orderListControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(next)));
          ref.read(orderListControllerProvider.notifier).clearFeedback();
        }
      },
    );

    return VendorShellScaffold(
      currentRoute: RoutePaths.delivery,
      pendingOrdersBadge: state.summaryCounts.activeFulfilmentCount,
      appBar: AppBar(
        title: const Text('Order Fulfilment & Pickup'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: state.sortOrder == OrderSortOrder.newest
                ? 'Sorting: Newest first'
                : 'Sorting: Oldest first',
            onPressed: () {
              final next = state.sortOrder == OrderSortOrder.newest
                  ? OrderSortOrder.oldest
                  : OrderSortOrder.newest;
              ref.read(orderListControllerProvider.notifier).setSortOrder(next);
            },
            icon: const Icon(Icons.swap_vert_rounded),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: state.isRefreshing
                ? null
                : () =>
                    ref.read(orderListControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              children: <Widget>[
                OrderKpiGrid(
                  counts: state.summaryCounts,
                  selectedStatus: state.selectedStatus,
                  onSelectStatus: (st) => ref
                      .read(orderListControllerProvider.notifier)
                      .setStatusFilter(st),
                ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search fulfilment by Order ID or SKU',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                    onChanged: (val) => ref
                        .read(orderListControllerProvider.notifier)
                        .setSearchQuery(val),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: _fulfilmentStages.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, idx) {
                      final chip = _fulfilmentStages[idx];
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
                            .read(orderListControllerProvider.notifier)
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

  Widget _buildBody(OrderListState state) {
    if (state.isLoading && !state.hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(state.errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: () =>
                  ref.read(orderListControllerProvider.notifier).refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(orderListControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: const <Widget>[
            SizedBox(height: 48),
            Icon(Icons.local_shipping_outlined,
                size: 52, color: AppColors.textMuted),
            SizedBox(height: AppSpacing.md),
            Text(
              'No orders in this fulfilment stage',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(orderListControllerProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final order = state.items[index];
          return _FulfilmentOrderCard(
            order: order,
            isMutating: state.mutatingOrderId == order.id,
            onOpenDetail: () => context.push('/orders/${order.id}'),
            onStartPreparing: OrderValidators.canStartPreparing(order)
                ? () async {
                    final note = await showStartPreparingConfirmationDialog(
                      context,
                      order,
                    );
                    if (note != null && mounted) {
                      await ref
                          .read(orderListControllerProvider.notifier)
                          .startPreparing(order, note: note);
                    }
                  }
                : null,
            onPrepareFlow: (OrderValidators.canConfirmPicking(order) ||
                        OrderValidators.canConfirmPacking(order)) &&
                    order.statusBucket == OrderStatusBucket.preparing
                ? () => context.push('/orders/${order.id}/prepare')
                : null,
            onReadyForPickup: OrderValidators.canMarkReadyForPickup(order)
                ? () async {
                    final input =
                        await showReadyForPickupDialog(context, order);
                    if (input != null && mounted) {
                      await ref
                          .read(orderListControllerProvider.notifier)
                          .markReadyForPickup(
                            order: order,
                            warehouseId: input.warehouseId,
                            confirmItemsPrepared: input.confirmItemsPrepared,
                            confirmQuantitiesVerified:
                                input.confirmQuantitiesVerified,
                            notes: input.notes,
                          );
                    }
                  }
                : null,
          );
        },
      ),
    );
  }
}

class _FulfilmentOrderCard extends StatelessWidget {
  const _FulfilmentOrderCard({
    required this.order,
    required this.isMutating,
    required this.onOpenDetail,
    this.onStartPreparing,
    this.onPrepareFlow,
    this.onReadyForPickup,
  });

  final VendorOrderModel order;
  final bool isMutating;
  final VoidCallback onOpenDetail;
  final VoidCallback? onStartPreparing;
  final VoidCallback? onPrepareFlow;
  final VoidCallback? onReadyForPickup;

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.tryParse(order.createdAt)?.toLocal();
    final dateStr =
        dt != null ? DateFormat('dd MMM, hh:mm a').format(dt) : order.createdAt;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onOpenDetail,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '#${order.orderNumber} · $dateStr',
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
                '${order.itemsSummaryLabel} · Hub: ${order.pickupLocation.warehouseName}',
                style: AppTextStyles.caption,
              ),
              if (order.packingDetails != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'Packed: ${order.packingDetails!.packageCount} pkg · ${order.packingDetails!.totalWeightKg} kg${(order.recommendedVehicle ?? '').isNotEmpty ? ' · ${order.recommendedVehicle}' : ''}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  if (onStartPreparing != null)
                    FilledButton.tonal(
                      onPressed: isMutating ? null : onStartPreparing,
                      child: const Text('Start Preparing'),
                    ),
                  if (onPrepareFlow != null)
                    OutlinedButton(
                      onPressed: isMutating ? null : onPrepareFlow,
                      child: const Text('Pick & Pack'),
                    ),
                  if (onReadyForPickup != null)
                    FilledButton(
                      onPressed: isMutating ? null : onReadyForPickup,
                      child: const Text('Mark Ready for Pickup'),
                    ),
                  if (order.statusBucket == OrderStatusBucket.readyForPickup)
                    Chip(
                      label: Text(
                        order.deliveryPartner != null
                            ? 'Partner: ${order.deliveryPartner!.driverName}'
                            : 'Awaiting Partner Collection',
                        style: AppTextStyles.caption,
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
