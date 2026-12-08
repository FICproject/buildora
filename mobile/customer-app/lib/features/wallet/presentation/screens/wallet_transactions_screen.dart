import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/wallet_entities.dart';
import '../providers/wallet_providers.dart';
import '../widgets/wallet_transaction_tile.dart';

/// Paginated, filterable Buildora Cash Transaction Ledger (`${RouteNames.wallet}/transactions`).
class WalletTransactionsScreen extends ConsumerStatefulWidget {
  const WalletTransactionsScreen({super.key});

  @override
  ConsumerState<WalletTransactionsScreen> createState() =>
      _WalletTransactionsScreenState();
}

class _WalletTransactionsScreenState
    extends ConsumerState<WalletTransactionsScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(walletProvider).hasInitialized) {
        ref.read(walletProvider.notifier).loadWallet();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(walletProvider.notifier).loadMoreTransactions();
    }
  }

  int? _inferSelectedDateDays(WalletUiState walletState) {
    final fromRaw = walletState.fromDateIso;
    if (fromRaw == null || fromRaw.isEmpty) return null;
    final fromDt = DateTime.tryParse(fromRaw);
    final toDt = walletState.toDateIso != null
        ? DateTime.tryParse(walletState.toDateIso!)
        : DateTime.now().toUtc();
    if (fromDt == null || toDt == null) return null;
    final hours = toDt.difference(fromDt).inHours;
    if (hours <= 24 * 10) return 7;
    if (hours <= 24 * 35) return 30;
    return null;
  }

  ({String key, String label, String type, String category, String status})
      _resolveActiveTypeOption(WalletUiState walletState) {
    for (final opt in _typeFilterOptions) {
      if (opt.type == walletState.filterType &&
          opt.category == walletState.filterCategory &&
          opt.status == walletState.filterStatus) {
        return opt;
      }
    }
    if (walletState.filterCategory != 'ALL') {
      for (final opt in _typeFilterOptions) {
        if (opt.category == walletState.filterCategory) return opt;
      }
    }
    if (walletState.filterStatus != 'ALL') {
      for (final opt in _typeFilterOptions) {
        if (opt.status == walletState.filterStatus) return opt;
      }
    }
    return _typeFilterOptions.first;
  }

  static const _typeFilterOptions = <({
    String key,
    String label,
    String type,
    String category,
    String status,
  })>[
    (key: 'ALL', label: 'All', type: 'ALL', category: 'ALL', status: 'ALL'),
    (
      key: 'TOPUP',
      label: 'Top-Ups',
      type: 'CREDIT',
      category: 'TOPUP',
      status: 'ALL',
    ),
    (
      key: 'CHECKOUT',
      label: 'Order Spend',
      type: 'DEBIT',
      category: 'CHECKOUT',
      status: 'ALL',
    ),
    (
      key: 'REFUND',
      label: 'Refunds',
      type: 'CREDIT',
      category: 'REFUND',
      status: 'ALL',
    ),
    (
      key: 'REWARD',
      label: 'Rewards',
      type: 'CREDIT',
      category: 'REWARD',
      status: 'ALL',
    ),
    (
      key: 'PENDING',
      label: 'Pending',
      type: 'ALL',
      category: 'ALL',
      status: 'PENDING',
    ),
    (
      key: 'FAILED',
      label: 'Failed',
      type: 'ALL',
      category: 'ALL',
      status: 'FAILED',
    ),
  ];

  Future<void> _openFilterSheet(WalletUiState walletState) async {
    final activeType = _resolveActiveTypeOption(walletState);
    final activeDateDays = _inferSelectedDateDays(walletState);

    final selection =
        await showModalBottomSheet<({String typeKey, int? dateDays})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _WalletFilterBottomSheet(
        initialTypeKey: activeType.key,
        initialDateDays: activeDateDays,
        options: _typeFilterOptions,
      ),
    );

    if (selection == null || !mounted) return;
    final pickedType = _typeFilterOptions.firstWhere(
      (o) => o.key == selection.typeKey,
      orElse: () => _typeFilterOptions.first,
    );

    final notifier = ref.read(walletProvider.notifier);
    if (selection.dateDays == null) {
      await notifier.applyFilters(
        type: pickedType.type,
        category: pickedType.category,
        status: pickedType.status,
        clearDateRange: true,
      );
    } else {
      final now = DateTime.now().toUtc();
      final from =
          now.subtract(Duration(days: selection.dateDays!)).toIso8601String();
      await notifier.applyFilters(
        type: pickedType.type,
        category: pickedType.category,
        status: pickedType.status,
        fromDateIso: from,
        toDateIso: now.toIso8601String(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletProvider);
    final txState = ref.watch(walletTransactionProvider);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Wallet Ledger'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(walletProvider.notifier).loadWallet(forceRefresh: true),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth =
                  constraints.maxWidth >= 720 ? 760.0 : constraints.maxWidth;

              return SingleChildScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.xxxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFilterBar(walletState, txState),
                        const SizedBox(height: AppSpacing.md),
                        if (walletState.isLoading &&
                            !walletState.hasInitialized)
                          const Column(
                            children: [
                              ShimmerBox(height: 92),
                              SizedBox(height: AppSpacing.sm),
                              ShimmerBox(height: 92),
                              SizedBox(height: AppSpacing.sm),
                              ShimmerBox(height: 92),
                            ],
                          )
                        else if (walletState.errorMessage != null &&
                            txState.items.isEmpty)
                          BuildoraErrorState(
                            message: walletState.errorMessage!,
                            onRetry: () => ref
                                .read(walletProvider.notifier)
                                .loadWallet(forceRefresh: true),
                          )
                        else if (txState.items.isEmpty)
                          BuildoraEmptyState(
                            icon: Icons.filter_alt_off_outlined,
                            title: 'No Matching Transactions',
                            subtitle:
                                'No Buildora Cash entries match the active filters.',
                            actionLabel: 'Reset Filters',
                            onAction: () =>
                                ref.read(walletProvider.notifier).applyFilters(
                                      type: 'ALL',
                                      category: 'ALL',
                                      status: 'ALL',
                                      clearDateRange: true,
                                    ),
                          )
                        else ...[
                          for (final tx in txState.items) ...[
                            WalletTransactionTile(
                              transaction: tx,
                              isReconciling:
                                  walletState.reconcilingTxId == tx.id,
                              onTap: () => context.push(
                                '${RouteNames.wallet}/transactions/${tx.id}',
                              ),
                              onReconcileTap: () async {
                                final outcome = await ref
                                    .read(walletProvider.notifier)
                                    .reconcilePendingTopup(tx.id);
                                if (!context.mounted || outcome == null) return;
                                BuildoraFeedback.showSnackbar(
                                  context,
                                  message: outcome.verified
                                      ? 'Top-up verified and credited.'
                                      : outcome.message.isNotEmpty
                                          ? outcome.message
                                          : 'Payment confirmation still pending.',
                                  tone: outcome.verified
                                      ? BuildoraFeedbackTone.success
                                      : BuildoraFeedbackTone.info,
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          if (txState.isLoadingMore)
                            const Padding(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: Center(
                                child: CircularProgressIndicator(),
                              ),
                            )
                          else if (txState.hasMore)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: AppSpacing.sm),
                              child: BuildoraButton(
                                label: 'Load Older Transactions',
                                variant: BuildoraButtonVariant.outline,
                                onPressed: () => ref
                                    .read(walletProvider.notifier)
                                    .loadMoreTransactions(),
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
      ),
    );
  }

  Widget _buildFilterBar(
    WalletUiState walletState,
    ({
      List<WalletTransactionEntity> items,
      bool isLoading,
      bool isLoadingMore,
      bool hasMore,
      String filterType,
      String filterCategory,
      String filterStatus,
    }) txState,
  ) {
    final activeType = _resolveActiveTypeOption(walletState);
    final activeDateDays = _inferSelectedDateDays(walletState);
    final hasTypeFilter = activeType.key != 'ALL';
    final hasDateFilter = activeDateDays != null ||
        (walletState.fromDateIso != null &&
            walletState.fromDateIso!.isNotEmpty);
    final activeCount = (hasTypeFilter ? 1 : 0) + (hasDateFilter ? 1 : 0);

    return Container(
      key: const Key('wallet_ledger_header_card'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Wallet Ledger',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${walletState.totalTransactions} total',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ),
              Material(
                color: activeCount > 0
                    ? AppColors.brandBlue50
                    : AppColors.surfaceSubtle,
                borderRadius: AppRadius.mdAll,
                child: InkWell(
                  key: const Key('wallet_ledger_filter_btn'),
                  borderRadius: AppRadius.mdAll,
                  onTap: () => _openFilterSheet(walletState),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(
                        color: activeCount > 0
                            ? AppColors.brandBlue700
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: activeCount > 0
                              ? AppColors.brandBlue900
                              : AppColors.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Filter',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: activeCount > 0
                                        ? AppColors.brandBlue900
                                        : AppColors.textPrimary,
                                  ),
                        ),
                        if (activeCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: const Key('wallet_filter_active_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandBlue900,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$activeCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (activeCount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hasTypeFilter)
                  _activeTag(activeType.label),
                if (hasDateFilter)
                  _activeTag(
                    activeDateDays == 7
                        ? 'Last 7 Days'
                        : activeDateDays == 30
                            ? 'Last 30 Days'
                            : 'Custom Dates',
                  ),
                TextButton(
                  key: const Key('wallet_header_clear_filters_btn'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: () =>
                      ref.read(walletProvider.notifier).applyFilters(
                            type: 'ALL',
                            category: 'ALL',
                            status: 'ALL',
                            clearDateRange: true,
                          ),
                  child: const Text('Clear'),
                ),
              ],
            ),
          ],
          if (walletState.isRefreshing) ...[
            const SizedBox(height: AppSpacing.sm),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }

  Widget _activeTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.brandBlue700.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.brandBlue900,
        ),
      ),
    );
  }
}

class _WalletFilterBottomSheet extends StatefulWidget {
  final String initialTypeKey;
  final int? initialDateDays;
  final List<({String key, String label, String type, String category, String status})>
      options;

  const _WalletFilterBottomSheet({
    required this.initialTypeKey,
    required this.initialDateDays,
    required this.options,
  });

  @override
  State<_WalletFilterBottomSheet> createState() =>
      _WalletFilterBottomSheetState();
}

class _WalletFilterBottomSheetState extends State<_WalletFilterBottomSheet> {
  late String _draftTypeKey;
  late int? _draftDateDays;

  @override
  void initState() {
    super.initState();
    _draftTypeKey = widget.initialTypeKey;
    _draftDateDays = widget.initialDateDays;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter Wallet Ledger',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                    ),
                  ),
                  IconButton(
                    key: const Key('wallet_filter_close_btn'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Transaction Type',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final opt in widget.options)
                          _sheetChip(
                            key: Key('wallet_filter_type_${opt.key}'),
                            label: opt.label,
                            selected: _draftTypeKey == opt.key,
                            onTap: () =>
                                setState(() => _draftTypeKey = opt.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Date Range',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _sheetChip(
                          key: const Key('wallet_filter_date_ALL'),
                          label: 'All Dates',
                          selected: _draftDateDays == null,
                          onTap: () => setState(() => _draftDateDays = null),
                        ),
                        _sheetChip(
                          key: const Key('wallet_filter_date_7D'),
                          label: 'Last 7 Days',
                          selected: _draftDateDays == 7,
                          onTap: () => setState(() => _draftDateDays = 7),
                        ),
                        _sheetChip(
                          key: const Key('wallet_filter_date_30D'),
                          label: 'Last 30 Days',
                          selected: _draftDateDays == 30,
                          onTap: () => setState(() => _draftDateDays = 30),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: BuildoraButton(
                      key: const Key('wallet_filter_reset_btn'),
                      label: 'Reset',
                      height: 46,
                      variant: BuildoraButtonVariant.outline,
                      onPressed: () {
                        setState(() {
                          _draftTypeKey = 'ALL';
                          _draftDateDays = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: BuildoraButton(
                      key: const Key('wallet_filter_apply_btn'),
                      label: 'Apply Filters',
                      height: 46,
                      variant: BuildoraButtonVariant.navy,
                      onPressed: () => Navigator.of(context).pop(
                        (typeKey: _draftTypeKey, dateDays: _draftDateDays),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.brandBlue900,
      backgroundColor: AppColors.surfaceSubtle,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(
        color: selected ? AppColors.brandBlue900 : AppColors.border,
      ),
    );
  }
}
