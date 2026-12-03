import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/entities/delivery_history_entities.dart';
import '../providers/history_providers.dart';
import '../widgets/history_filter_bar.dart';
import '../widgets/history_summary_card.dart';

/// Phase 10 Read-Only Delivery History Screen (`RoutePaths.history`).
class DeliveryHistoryScreen extends ConsumerStatefulWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  ConsumerState<DeliveryHistoryScreen> createState() =>
      _DeliveryHistoryScreenState();
}

class _DeliveryHistoryScreenState extends ConsumerState<DeliveryHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(historyControllerProvider.notifier).initialize();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels > 0 && pos.pixels >= pos.maxScrollExtent - 180) {
      ref.read(historyControllerProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange(
    BuildContext context,
    DeliveryHistoryQueryParams current,
  ) async {
    final now = DateTime.now();
    final initialRange = (current.fromDate != null && current.toDate != null)
        ? DateTimeRange(start: current.fromDate!, end: current.toDate!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: initialRange,
    );
    if (picked == null || !mounted) return;
    await ref
        .read(historyControllerProvider.notifier)
        .setDateRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(historyControllerProvider);
    final controller = ref.read(historyControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);

    if (_searchController.text != state.query.search) {
      _searchController.value = TextEditingValue(
        text: state.query.search,
        selection: TextSelection.collapsed(offset: state.query.search.length),
      );
    }

    return AppScaffold(
      appBar: AppHeader(
        title: 'Delivery History',
        actions: [
          IconButton(
            key: const Key('history_refresh_btn'),
            tooltip: 'Refresh History',
            onPressed: state.isRefreshing ? null : () => controller.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner session...',
            );
          }

          return Column(
            children: [
              HistoryFilterBar(
                query: state.query,
                counts: state.counts,
                searchController: _searchController,
                onSearchChanged: controller.setSearchQuery,
                onSearchSubmitted: controller.applySearchImmediately,
                onClearSearch: () {
                  _searchController.clear();
                  controller.applySearchImmediately('');
                },
                onCategorySelected: controller.setCategory,
                onPickDateRange: () => _pickDateRange(context, state.query),
                onClearDateRange: () => controller.setDateRange(null, null),
                onSortChanged: controller.setSort,
                onResetAll: () {
                  _searchController.clear();
                  controller.clearFilters();
                },
              ),
              Expanded(
                child: _buildBody(context, state, controller),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    HistoryState state,
    HistoryController controller,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return const _HistorySkeleton();
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorView(
        title: 'Unable to Load History',
        message: state.errorMessage!,
        retryLabel: 'Retry',
        onRetry: () => controller.initialize(),
      );
    }

    if (state.items.isEmpty) {
      final filtered = state.query.hasActiveFilters;
      return RefreshIndicator(
        onRefresh: () => controller.refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppEmptyView(
              icon: Icons.history_rounded,
              title: filtered
                  ? 'No Matching History Found'
                  : 'No Delivery History Yet',
              message: filtered
                  ? 'Try clearing your search term, date range, or category filter.'
                  : 'Completed, cancelled, failed, rejected, and expired deliveries will appear here.',
              actionLabel: filtered ? 'Reset Filters' : 'Refresh',
              onAction: filtered
                  ? () {
                      _searchController.clear();
                      controller.clearFilters();
                    }
                  : () => controller.refresh(),
            ),
          ],
        ),
      );
    }

    final totalCount = state.pagination?.totalItems ?? state.items.length;
    return RefreshIndicator(
      onRefresh: () => controller.refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: state.items.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$totalCount record${totalCount == 1 ? '' : 's'} shown',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  if (state.isLoading || state.isRefreshing)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            );
          }

          if (index <= state.items.length) {
            final item = state.items[index - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: HistorySummaryCard(
                item: item,
                onTap: () => context.push(
                  RoutePaths.historyDetailFor(item.vendorOrderId),
                ),
              ),
            );
          }

          // Footer: pagination loader / error / end notice
          if (state.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (state.loadMoreErrorMessage != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: AppCard(
                backgroundColor: AppColors.errorBg,
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.loadMoreErrorMessage!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: controller.loadMore,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (state.hasMore) {
            return Center(
              child: OutlinedButton(
                key: const Key('history_load_more_btn'),
                onPressed: controller.loadMore,
                child: const Text('Load More'),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Center(
              child: Text(
                'End of delivery archive',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        AppSkeletonBox(height: 120),
        SizedBox(height: AppSpacing.sm),
        AppSkeletonBox(height: 120),
        SizedBox(height: AppSpacing.sm),
        AppSkeletonBox(height: 120),
      ],
    );
  }
}
