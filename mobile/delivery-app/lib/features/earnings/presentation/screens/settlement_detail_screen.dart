import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../../domain/entities/earnings_entities.dart';
import '../providers/earnings_providers.dart';

/// Phase 11 Read-Only Settlement Detail Screen (`RoutePaths.settlementDetail`).
class SettlementDetailScreen extends ConsumerStatefulWidget {
  final String settlementId;

  const SettlementDetailScreen({
    super.key,
    required this.settlementId,
  });

  @override
  ConsumerState<SettlementDetailScreen> createState() =>
      _SettlementDetailScreenState();
}

class _SettlementDetailScreenState
    extends ConsumerState<SettlementDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(earningsControllerProvider.notifier)
          .loadSettlementDetail(widget.settlementId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(earningsControllerProvider);
    final controller = ref.read(earningsControllerProvider.notifier);

    final cachedMatch = (state.settlements?.items ?? const [])
        .where((e) => e.id == widget.settlementId);
    final item = state.selectedSettlementDetail?.id == widget.settlementId
        ? state.selectedSettlementDetail
        : (cachedMatch.isNotEmpty ? cachedMatch.first : null);

    return AppScaffold(
      appBar: AppHeader(
        title: 'Settlement Details',
        actions: [
          IconButton(
            onPressed: state.isLoadingSettlementDetail
                ? null
                : () => controller.loadSettlementDetail(widget.settlementId),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoadingSettlementDetail && item == null) {
            return const AppLoadingIndicator(
              message: 'Loading settlement record...',
            );
          }

          if (item == null) {
            return AppErrorView(
              title: 'Settlement Unavailable',
              message: state.settlementDetailError ??
                  'Unable to load this settlement record.',
              retryLabel: 'Retry',
              onRetry: () =>
                  controller.loadSettlementDetail(widget.settlementId),
            );
          }

          return SingleChildScrollView(
            child: ResponsivePadding(
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.reference,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        AppStatusBadge(
                          label: item.status,
                          tone: item.status.toUpperCase() == 'FAILED' ||
                                  item.status.toUpperCase() == 'REVERSED'
                              ? AppStatusTone.error
                              : (item.status.toUpperCase() == 'COMPLETED' ||
                                      item.status.toUpperCase() == 'PAID'
                                  ? AppStatusTone.success
                                  : AppStatusTone.warning),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      formatInr(item.amount, currency: item.currency),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const Divider(height: AppSpacing.lg),
                    _DetailRow(label: 'Settlement ID', value: item.id),
                    if (item.paymentMethod != null)
                      _DetailRow(
                        label: 'Payment Method',
                        value: item.paymentMethod!,
                      ),
                    if (item.maskedDestinationAccount != null)
                      _DetailRow(
                        label: 'Destination Account',
                        value: item.maskedDestinationAccount!,
                      ),
                    _DetailRow(
                      label: 'Initiated At',
                      value: formatHistoryTimestamp(item.initiatedAt),
                    ),
                    if (item.processedAt != null)
                      _DetailRow(
                        label: 'Processed At',
                        value: formatHistoryTimestamp(item.processedAt),
                      ),
                    if (item.failureReason != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.errorBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Failure Reason: ${item.failureReason}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.error),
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
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
