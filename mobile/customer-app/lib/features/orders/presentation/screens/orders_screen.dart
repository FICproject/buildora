import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';
import '../providers/order_providers.dart';
import '../widgets/order_summary_card.dart';

/// Customer My Orders Hub (`RouteNames.orders`).
/// Displays backend-authoritative orders grouped across tabs with search, filters, & pagination.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authFoundationProvider).isAuthenticated) {
        ref.read(customerOrdersProvider.notifier).loadOrders();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 220) {
      ref.read(customerOrdersProvider.notifier).loadMoreOrders();
    }
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      ref
          .read(customerOrdersProvider.notifier)
          .applyFilters(searchQuery: query);
    });
  }

  void _openFilterSheet(CustomerOrdersUiState state) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => _OrdersFilterSheet(
        initialPaymentStatus: state.paymentStatusFilter,
        initialOrderStatus: state.statusFilter,
        hasDateRange: state.fromDateIso != null,
        onApply: ({
          required String paymentStatus,
          required String orderStatus,
          int? lastDays,
        }) {
          String? fromIso;
          String? toIso;
          bool clearDates = false;
          if (lastDays != null) {
            final now = DateTime.now().toUtc();
            fromIso = now.subtract(Duration(days: lastDays)).toIso8601String();
            toIso = now.toIso8601String();
          } else {
            clearDates = true;
          }
          ref.read(customerOrdersProvider.notifier).applyFilters(
                paymentStatusFilter: paymentStatus,
                statusFilter: orderStatus,
                fromDateIso: fromIso,
                toDateIso: toIso,
                clearDateRange: clearDates,
              );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAuth = ref.watch(
      authFoundationProvider.select((s) => s.isAuthenticated),
    );
    if (!isAuth) {
      return Scaffold(
        key: const Key('orders_guest_prompt'),
        backgroundColor: AppColors.scaffoldBg,
        appBar: AppBar(title: const Text('My Orders')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BuildoraEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Sign In Required',
                  subtitle:
                      'Please sign in to your BUILDORA 60 account to continue with this action.',
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    BuildoraButton(
                      key: const Key('orders_continue_browsing_cta'),
                      label: 'Continue Browsing',
                      fullWidth: false,
                      variant: BuildoraButtonVariant.outline,
                      onPressed: () => context.go(RouteNames.home),
                    ),
                    BuildoraButton(
                      key: const Key('orders_login_cta'),
                      label: 'Sign In',
                      fullWidth: false,
                      variant: BuildoraButtonVariant.brandOrange,
                      onPressed: () {
                        final encoded = Uri.encodeComponent(RouteNames.orders);
                        context.push('${RouteNames.login}?from=$encoded');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final ordersState = ref.watch(customerOrdersProvider);

    return Scaffold(
      key: const Key('orders_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(
            key: const Key('orders_filter_btn'),
            tooltip: 'Filter orders',
            onPressed: () => _openFilterSheet(ordersState),
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(
            key: const Key('orders_refresh_btn'),
            tooltip: 'Refresh orders',
            onPressed: ordersState.isRefreshing
                ? null
                : () => ref
                    .read(customerOrdersProvider.notifier)
                    .loadOrders(forceRefresh: true),
            icon: ordersState.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth =
                constraints.maxWidth >= 720 ? 780.0 : constraints.maxWidth;

            return Column(
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BuildoraSearchField(
                            key: const Key('orders_search_field'),
                            controller: _searchController,
                            hintText: 'Search by Order ID or material...',
                            onChanged: _onSearchChanged,
                            onSubmitted: (q) => ref
                                .read(customerOrdersProvider.notifier)
                                .applyFilters(searchQuery: q),
                            onClear: () {
                              _searchController.clear();
                              ref
                                  .read(customerOrdersProvider.notifier)
                                  .applyFilters(searchQuery: '');
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _buildTabStrip(ordersState),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref
                        .read(customerOrdersProvider.notifier)
                        .loadOrders(forceRefresh: true),
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        AppSpacing.xxxl,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: _buildListContent(context, ordersState),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTabStrip(CustomerOrdersUiState ordersState) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in OrdersListTab.values) ...[
            ChoiceChip(
              key: Key('orders_tab_${tab.name}'),
              label: Text(tab.label),
              selected: ordersState.activeTab == tab,
              onSelected: (_) =>
                  ref.read(customerOrdersProvider.notifier).setTab(tab),
              selectedColor: AppColors.brandBlue900,
              backgroundColor: AppColors.surfaceWhite,
              side: BorderSide(
                color: ordersState.activeTab == tab
                    ? AppColors.brandBlue900
                    : AppColors.border,
              ),
              labelStyle: TextStyle(
                color: ordersState.activeTab == tab
                    ? Colors.white
                    : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildListContent(
    BuildContext context,
    CustomerOrdersUiState ordersState,
  ) {
    if (ordersState.isLoading && !ordersState.hasInitialized) {
      return const Column(
        children: [
          ShimmerBox(height: 150),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 150),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 150),
        ],
      );
    }

    if (ordersState.errorMessage != null && ordersState.orders.isEmpty) {
      return BuildoraErrorState(
        message: ordersState.errorMessage!,
        onRetry: () => ref
            .read(customerOrdersProvider.notifier)
            .loadOrders(forceRefresh: true),
      );
    }

    if (ordersState.orders.isEmpty) {
      final isFiltered = ordersState.searchQuery.isNotEmpty ||
          ordersState.activeTab != OrdersListTab.all ||
          ordersState.paymentStatusFilter != 'ALL' ||
          ordersState.statusFilter != 'ALL' ||
          ordersState.fromDateIso != null;

      return BuildoraEmptyState(
        icon: Icons.receipt_long_outlined,
        title: isFiltered ? 'No Matching Orders Found' : 'No Orders Placed Yet',
        subtitle: isFiltered
            ? 'Adjust your active tab, search query, or date filters to view orders.'
            : 'Once you place a material order from Checkout, it will appear here with live dispatch tracking.',
        actionLabel: isFiltered ? 'Reset Filters' : 'Browse Materials',
        onAction: isFiltered
            ? () {
                _searchController.clear();
                ref.read(customerOrdersProvider.notifier).applyFilters(
                      searchQuery: '',
                      statusFilter: 'ALL',
                      paymentStatusFilter: 'ALL',
                      clearDateRange: true,
                    );
                ref
                    .read(customerOrdersProvider.notifier)
                    .setTab(OrdersListTab.all);
              }
            : () => context.go(RouteNames.home),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final order in ordersState.orders) ...[
          OrderSummaryCard(
            order: order,
            onViewDetails: () =>
                context.push('${RouteNames.orders}/${order.orderNumber}'),
            onTrackOrder: () =>
                context.push('${RouteNames.orders}/${order.orderNumber}/track'),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (ordersState.isLoadingMore)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (ordersState.hasMore)
          BuildoraButton(
            label: 'Load Older Orders',
            variant: BuildoraButtonVariant.outline,
            onPressed: () =>
                ref.read(customerOrdersProvider.notifier).loadMoreOrders(),
          ),
      ],
    );
  }
}

class _OrdersFilterSheet extends StatefulWidget {
  final String initialPaymentStatus;
  final String initialOrderStatus;
  final bool hasDateRange;
  final void Function({
    required String paymentStatus,
    required String orderStatus,
    int? lastDays,
  }) onApply;

  const _OrdersFilterSheet({
    required this.initialPaymentStatus,
    required this.initialOrderStatus,
    required this.hasDateRange,
    required this.onApply,
  });

  @override
  State<_OrdersFilterSheet> createState() => _OrdersFilterSheetState();
}

class _OrdersFilterSheetState extends State<_OrdersFilterSheet> {
  late String _paymentStatus = widget.initialPaymentStatus;
  late String _orderStatus = widget.initialOrderStatus;
  int? _lastDays;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter Orders',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Payment Status',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: ['ALL', 'PAID', 'PENDING', 'FAILED', 'REFUNDED']
                    .map(
                      (ps) => ChoiceChip(
                        label: Text(ps),
                        selected: _paymentStatus == ps,
                        onSelected: (_) => setState(() => _paymentStatus = ps),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Fulfilment Stage',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  'ALL',
                  'ORDER_PLACED',
                  'PREPARING',
                  'READY_FOR_DISPATCH',
                  'OUT_FOR_DELIVERY',
                  'DELIVERED',
                  'CANCELLED',
                ]
                    .map(
                      (st) => ChoiceChip(
                        label: Text(st.replaceAll('_', ' ')),
                        selected: _orderStatus == st,
                        onSelected: (_) => setState(() => _orderStatus = st),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Date Range',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  ChoiceChip(
                    label: const Text('All Time'),
                    selected: _lastDays == null && !widget.hasDateRange,
                    onSelected: (_) => setState(() => _lastDays = null),
                  ),
                  ChoiceChip(
                    label: const Text('Last 7 Days'),
                    selected: _lastDays == 7,
                    onSelected: (_) => setState(() => _lastDays = 7),
                  ),
                  ChoiceChip(
                    label: const Text('Last 30 Days'),
                    selected: _lastDays == 30,
                    onSelected: (_) => setState(() => _lastDays = 30),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              BuildoraButton(
                label: 'Apply Filters',
                variant: BuildoraButtonVariant.navy,
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onApply(
                    paymentStatus: _paymentStatus,
                    orderStatus: _orderStatus,
                    lastDays: _lastDays,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
