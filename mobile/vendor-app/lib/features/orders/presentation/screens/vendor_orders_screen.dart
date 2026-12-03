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

class VendorOrdersScreen extends ConsumerStatefulWidget {
  const VendorOrdersScreen({
    super.key,
    this.initialStatusParam,
    this.initialSearchParam,
  });

  final String? initialStatusParam;
  final String? initialSearchParam;

  @override
  ConsumerState<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends ConsumerState<VendorOrdersScreen> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();

  static const List<OrderStatusBucket> _filterChips = <OrderStatusBucket>[
    OrderStatusBucket.all,
    OrderStatusBucket.newOrders,
    OrderStatusBucket.accepted,
    OrderStatusBucket.preparing,
    OrderStatusBucket.readyForPickup,
    OrderStatusBucket.delivered,
    OrderStatusBucket.rejected,
    OrderStatusBucket.cancelled,
  ];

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
          ? OrderStatusBucket.fromApi(widget.initialStatusParam)
          : null;
      ref.read(orderListControllerProvider.notifier).initialize(
            initialStatus: parsedStatus,
            initialSearch: widget.initialSearchParam,
          );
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
      currentRoute: RoutePaths.orders,
      pendingOrdersBadge: state.summaryCounts.newOrders,
      appBar: AppBar(
        title: Text('Orders (${state.summaryCounts.totalOrders})'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: 'Filter by date',
            icon: Icon(
              Icons.date_range_rounded,
              color: state.dateFrom != null
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
            onSelected: (choice) {
              final now = DateTime.now();
              final fmt = DateFormat('yyyy-MM-dd');
              if (choice == 'today') {
                final day = fmt.format(now);
                ref
                    .read(orderListControllerProvider.notifier)
                    .setDateRange(dateFrom: day, dateTo: day);
              } else if (choice == '7d') {
                ref.read(orderListControllerProvider.notifier).setDateRange(
                      dateFrom:
                          fmt.format(now.subtract(const Duration(days: 7))),
                      dateTo: fmt.format(now),
                    );
              } else if (choice == '30d') {
                ref.read(orderListControllerProvider.notifier).setDateRange(
                      dateFrom:
                          fmt.format(now.subtract(const Duration(days: 30))),
                      dateTo: fmt.format(now),
                    );
              } else {
                ref
                    .read(orderListControllerProvider.notifier)
                    .setDateRange(dateFrom: null, dateTo: null);
              }
            },
            itemBuilder: (_) => const <PopupMenuItem<String>>[
              PopupMenuItem<String>(value: 'today', child: Text('Today')),
              PopupMenuItem<String>(value: '7d', child: Text('Last 7 Days')),
              PopupMenuItem<String>(value: '30d', child: Text('Last 30 Days')),
              PopupMenuItem<String>(value: 'all', child: Text('All Dates')),
            ],
          ),
          IconButton(
            tooltip: state.sortOrder == OrderSortOrder.newest
                ? 'Sort: Newest First'
                : 'Sort: Oldest First',
            onPressed: () {
              final next = state.sortOrder == OrderSortOrder.newest
                  ? OrderSortOrder.oldest
                  : OrderSortOrder.newest;
              ref.read(orderListControllerProvider.notifier).setSortOrder(next);
            },
            icon: Icon(
              Icons.swap_vert_rounded,
              color: state.sortOrder == OrderSortOrder.oldest
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
          ),
          IconButton(
            tooltip: 'Refresh orders',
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
            padding: const EdgeInsets.only(
                top: AppSpacing.sm, bottom: AppSpacing.sm),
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
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search Order ID, product, or SKU',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      ref
                                          .read(orderListControllerProvider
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
                                .read(orderListControllerProvider.notifier)
                                .setSearchQuery(val);
                          },
                          onSubmitted: (val) => ref
                              .read(orderListControllerProvider.notifier)
                              .submitSearchImmediately(val),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      PopupMenuButton<OrderPaymentStatus>(
                        tooltip: 'Payment filter',
                        icon: Icon(
                          Icons.payments_outlined,
                          color: state.selectedPaymentStatus !=
                                  OrderPaymentStatus.all
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        onSelected: (ps) => ref
                            .read(orderListControllerProvider.notifier)
                            .setPaymentFilter(ps),
                        itemBuilder: (_) => <OrderPaymentStatus>[
                          OrderPaymentStatus.all,
                          OrderPaymentStatus.paid,
                          OrderPaymentStatus.pending,
                          OrderPaymentStatus.failed,
                          OrderPaymentStatus.refunded,
                        ]
                            .map(
                              (ps) => PopupMenuItem<OrderPaymentStatus>(
                                value: ps,
                                child: Text(ps.label),
                              ),
                            )
                            .toList(),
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
                    itemCount: _filterChips.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (_, idx) {
                      final chip = _filterChips[idx];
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
          Expanded(child: _buildList(state)),
        ],
      ),
    );
  }

  Widget _buildList(OrderListState state) {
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
                onPressed: () =>
                    ref.read(orderListControllerProvider.notifier).refresh(),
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
            ref.read(orderListControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: const <Widget>[
            SizedBox(height: 48),
            Icon(Icons.shopping_bag_outlined,
                size: 56, color: AppColors.textMuted),
            SizedBox(height: AppSpacing.md),
            Text(
              'No vendor orders match your filter',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium,
            ),
            SizedBox(height: AppSpacing.xs),
            Text(
              'New customer orders for your products will appear here in real time.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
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
          return _OrderListCard(
            order: order,
            isMutating: state.mutatingOrderId == order.id,
            onTap: () => context.push('/orders/${order.id}'),
            onAccept: OrderValidators.canAcceptOrder(order)
                ? () async {
                    final note =
                        await showAcceptOrderConfirmationDialog(context, order);
                    if (note != null && mounted) {
                      await ref
                          .read(orderListControllerProvider.notifier)
                          .acceptOrder(order, note: note);
                    }
                  }
                : null,
            onReject: OrderValidators.canRejectOrder(order)
                ? () async {
                    final reason =
                        await showRejectOrderConfirmationDialog(context, order);
                    if (reason != null && mounted) {
                      await ref
                          .read(orderListControllerProvider.notifier)
                          .rejectOrder(order, reason);
                    }
                  }
                : null,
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
            onPrepare: (OrderValidators.canConfirmPicking(order) ||
                        OrderValidators.canConfirmPacking(order)) &&
                    order.statusBucket == OrderStatusBucket.preparing
                ? () => context.push('/orders/${order.id}/prepare')
                : null,
            onReadyForPickup: OrderValidators.canMarkReadyForPickup(order) &&
                    order.statusBucket == OrderStatusBucket.preparing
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

class _OrderListCard extends StatelessWidget {
  const _OrderListCard({
    required this.order,
    required this.isMutating,
    required this.onTap,
    this.onAccept,
    this.onReject,
    this.onStartPreparing,
    this.onPrepare,
    this.onReadyForPickup,
  });

  final VendorOrderModel order;
  final bool isMutating;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onStartPreparing;
  final VoidCallback? onPrepare;
  final VoidCallback? onReadyForPickup;

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '#${order.orderNumber}',
                          style: AppTextStyles.titleMedium,
                        ),
                        Text(
                          'Fulfilment: ${order.id}',
                          style: AppTextStyles.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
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
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Customer: ${order.customerName} · ${_formatDate(order.createdAt)}',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                order.itemsSummaryLabel,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: 4,
                children: <Widget>[
                  PaymentStatusBadge(
                    status: order.paymentStatus,
                    method: order.paymentMethod,
                  ),
                  if (order.isMultiVendorOrder)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Multi-Vendor Split',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (order.pickupLocation.warehouseName.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Hub: ${order.pickupLocation.warehouseName}',
                        style: AppTextStyles.caption.copyWith(fontSize: 11),
                      ),
                    ),
                ],
              ),
              const Divider(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text('Vendor Amount',
                            style: AppTextStyles.caption),
                        Text(
                          formatOrderInr(order.totalAmount),
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onReject != null) ...<Widget>[
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      onPressed: isMutating ? null : onReject,
                      child: const Text('Reject'),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  if (onAccept != null)
                    FilledButton(
                      onPressed: isMutating ? null : onAccept,
                      child: const Text('Accept'),
                    )
                  else if (onStartPreparing != null)
                    FilledButton.tonal(
                      onPressed: isMutating ? null : onStartPreparing,
                      child: const Text('Start Preparing'),
                    )
                  else if (onReadyForPickup != null)
                    FilledButton(
                      onPressed: isMutating ? null : onReadyForPickup,
                      child: const Text('Ready for Pickup'),
                    )
                  else if (onPrepare != null)
                    OutlinedButton(
                      onPressed: isMutating ? null : onPrepare,
                      child: const Text('Pick & Pack'),
                    )
                  else
                    TextButton(
                      onPressed: onTap,
                      child: const Text('View Details'),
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
