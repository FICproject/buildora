import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../../domain/entities/earnings_entities.dart';
import '../providers/earnings_providers.dart';

/// Phase 11 Delivery Partner Settlement History Screen (`RoutePaths.settlementHistory`).
class SettlementHistoryScreen extends ConsumerStatefulWidget {
  const SettlementHistoryScreen({super.key});

  @override
  ConsumerState<SettlementHistoryScreen> createState() =>
      _SettlementHistoryScreenState();
}

class _SettlementHistoryScreenState
    extends ConsumerState<SettlementHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  static const _statusOptions = [
    'ALL',
    'PENDING',
    'PROCESSING',
    'COMPLETED',
    'FAILED',
    'REVERSED',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = ref.read(earningsControllerProvider);
      if (s.settlements == null) {
        ref.read(earningsControllerProvider.notifier).loadSettlements();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(earningsControllerProvider);
    final controller = ref.read(earningsControllerProvider.notifier);
    final settlements = state.settlements;

    return AppScaffold(
      appBar: AppHeader(
        title: 'Settlement History',
        actions: [
          IconButton(
            key: const Key('settlements_refresh_btn'),
            tooltip: 'Refresh Settlements',
            onPressed: state.isLoadingSettlements
                ? null
                : () => controller.loadSettlements(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surfaceWhite,
              border: Border(bottom: BorderSide(color: AppColors.borderLight)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('settlements_search_field'),
                  controller: _searchController,
                  onSubmitted: (val) => controller.loadSettlements(search: val),
                  decoration: InputDecoration(
                    hintText: 'Search Settlement ID or reference...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    suffixIcon: IconButton(
                      key: const Key('settlements_search_btn'),
                      onPressed: () => controller.loadSettlements(
                        search: _searchController.text,
                      ),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      key: const Key('settlement_status_dropdown'),
                      value: _statusOptions.contains(state.settlementStatusFilter)
                          ? state.settlementStatusFilter
                          : _statusOptions.first,
                      isExpanded: true,
                      isDense: true,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                      items: _statusOptions
                          .map(
                            (st) => DropdownMenuItem(
                              value: st,
                              child: Text(st),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          controller.loadSettlements(status: val);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (state.isLoadingSettlements && settlements == null) {
                  return const AppLoadingIndicator(
                    message: 'Loading settlements...',
                  );
                }

                if (settlements == null ||
                    !settlements.supported ||
                    settlements.items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => controller.loadSettlements(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        AppEmptyView(
                          icon: Icons.account_balance_outlined,
                          title: settlements?.supported == true
                              ? 'No Settlement Records'
                              : 'No Settlements Yet',
                          message: settlements?.supported == true
                              ? 'No settlement records match the selected filters.'
                              : 'Your payout settlement batches will appear here once trips are settled.',
                          actionLabel: 'Refresh',
                          onAction: () => controller.loadSettlements(),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => controller.loadSettlements(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: settlements.items.length,
                    itemBuilder: (context, index) {
                      final s = settlements.items[index];
                      final tone = _toneForStatus(s.status);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          key: Key('settlement_card_${s.id}'),
                          onTap: () => context.push(
                            RoutePaths.settlementDetailFor(s.id),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.reference,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  AppStatusBadge(label: s.status, tone: tone),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formatInr(s.amount, currency: s.currency),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  if (s.paymentMethod != null) s.paymentMethod!,
                                  if (s.maskedDestinationAccount != null)
                                    s.maskedDestinationAccount!,
                                  formatHistoryTimestamp(
                                    s.processedAt ?? s.initiatedAt,
                                  ),
                                ].join(' • '),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                              if (s.failureReason != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Failure reason: ${s.failureReason}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.error),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  AppStatusTone _toneForStatus(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'PAID' => AppStatusTone.success,
      'FAILED' || 'REVERSED' => AppStatusTone.error,
      'PENDING' || 'PROCESSING' => AppStatusTone.warning,
      _ => AppStatusTone.neutral,
    };
  }
}
