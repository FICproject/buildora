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

  void _applyDatePreset(int? days) {
    final notifier = ref.read(walletProvider.notifier);
    if (days == null) {
      notifier.applyFilters(clearDateRange: true);
      return;
    }
    final now = DateTime.now().toUtc();
    final from = now.subtract(Duration(days: days)).toIso8601String();
    notifier.applyFilters(
      fromDateIso: from,
      toDateIso: now.toIso8601String(),
    );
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
    final notifier = ref.read(walletProvider.notifier);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filter Ledger (${walletState.totalTransactions} total)',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _chip(
                'All',
                txState.filterType == 'ALL' &&
                    txState.filterCategory == 'ALL' &&
                    txState.filterStatus == 'ALL',
                () => notifier.applyFilters(
                  type: 'ALL',
                  category: 'ALL',
                  status: 'ALL',
                ),
              ),
              _chip(
                'Top-Ups',
                txState.filterCategory == 'TOPUP',
                () => notifier.applyFilters(
                  type: 'CREDIT',
                  category: 'TOPUP',
                  status: 'ALL',
                ),
              ),
              _chip(
                'Order Spend',
                txState.filterCategory == 'CHECKOUT',
                () => notifier.applyFilters(
                  type: 'DEBIT',
                  category: 'CHECKOUT',
                  status: 'ALL',
                ),
              ),
              _chip(
                'Refunds',
                txState.filterCategory == 'REFUND',
                () => notifier.applyFilters(
                  type: 'CREDIT',
                  category: 'REFUND',
                  status: 'ALL',
                ),
              ),
              _chip(
                'Rewards',
                txState.filterCategory == 'REWARD',
                () => notifier.applyFilters(
                  type: 'CREDIT',
                  category: 'REWARD',
                  status: 'ALL',
                ),
              ),
              _chip(
                'Pending',
                txState.filterStatus == 'PENDING',
                () => notifier.applyFilters(
                  type: 'ALL',
                  category: 'ALL',
                  status: 'PENDING',
                ),
              ),
              _chip(
                'Failed',
                txState.filterStatus == 'FAILED',
                () => notifier.applyFilters(
                  type: 'ALL',
                  category: 'ALL',
                  status: 'FAILED',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _chip(
                'All Dates',
                walletState.fromDateIso == null,
                () => _applyDatePreset(null),
              ),
              _chip('Last 7 Days', false, () => _applyDatePreset(7)),
              _chip('Last 30 Days', false, () => _applyDatePreset(30)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.brandBlue900,
      backgroundColor: AppColors.surfaceSubtle,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
