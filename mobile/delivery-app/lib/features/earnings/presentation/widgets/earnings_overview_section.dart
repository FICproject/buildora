import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/earnings_entities.dart';

class EarningsOverviewSection extends StatelessWidget {
  final EarningsSummarySnapshot summary;
  final ValueChanged<EarningsPeriodFilter> onPeriodSelected;
  final VoidCallback onPickDateRange;
  final VoidCallback onClearDateRange;

  const EarningsOverviewSection({
    super.key,
    required this.summary,
    required this.onPeriodSelected,
    required this.onPickDateRange,
    required this.onClearDateRange,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final o = summary.overview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Earnings Filter',
                subtitle: 'Backend-confirmed ledger periods',
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ...EarningsPeriodFilter.values.map((p) {
                    final selected = summary.period == p;
                    return ChoiceChip(
                      key: Key('earnings_period_${p.apiValue}'),
                      label: Text(p.label),
                      selected: selected,
                      onSelected: (_) => onPeriodSelected(p),
                      selectedColor: AppColors.brandBlue900,
                      backgroundColor: AppColors.surfaceSubtle,
                      labelStyle: textTheme.labelMedium?.copyWith(
                        color: selected
                            ? AppColors.surfaceWhite
                            : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  }),
                  ActionChip(
                    key: const Key('earnings_date_range_btn'),
                    avatar: const Icon(Icons.date_range_outlined, size: 16),
                    label: Text(_dateRangeLabel()),
                    onPressed: onPickDateRange,
                  ),
                  if (summary.fromDate != null && summary.toDate != null)
                    ActionChip(
                      key: const Key('earnings_clear_date_btn'),
                      avatar: const Icon(Icons.close_rounded, size: 15),
                      label: const Text('Reset Dates'),
                      onPressed: onClearDateRange,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!summary.configured)
          AppCard(
            backgroundColor: AppColors.warningBg,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Earnings & Payout Ledger Pending Backend Setup',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  summary.unavailableReason ??
                      'Earnings & settlement calculations await backend tariff & payout configuration. Completed deliveries remain tracked accurately.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    AppStatusBadge(
                      label:
                          'Completed in Period: ${summary.deliveredCountInPeriod}',
                      tone: AppStatusTone.info,
                    ),
                    AppStatusBadge(
                      label:
                          'Total Completed: ${summary.totalCompletedDeliveries}',
                      tone: AppStatusTone.success,
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Authoritative Balances',
                  subtitle: 'Earned, Pending, Available & Settled',
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _BalanceCardTile(
                      label: 'Today',
                      value: formatInr(o.todayEarnings,
                          currency: summary.currency),
                      tone: AppColors.brandBlue50,
                      textColor: AppColors.brandBlue900,
                    ),
                    _BalanceCardTile(
                      label: 'This Week',
                      value:
                          formatInr(o.weekEarnings, currency: summary.currency),
                      tone: AppColors.brandBlue50,
                      textColor: AppColors.brandBlue900,
                    ),
                    _BalanceCardTile(
                      label: 'This Month',
                      value: formatInr(o.monthEarnings,
                          currency: summary.currency),
                      tone: AppColors.brandBlue50,
                      textColor: AppColors.brandBlue900,
                    ),
                    _BalanceCardTile(
                      label: 'Total Earned',
                      value: formatInr(o.totalEarnings,
                          currency: summary.currency),
                      tone: AppColors.surfaceSubtle,
                      textColor: AppColors.textPrimary,
                    ),
                    _BalanceCardTile(
                      label: 'Pending Settlement',
                      value: formatInr(o.pendingEarnings,
                          currency: summary.currency),
                      tone: AppColors.warningBg,
                      textColor: AppColors.warning,
                    ),
                    _BalanceCardTile(
                      label: 'Available Balance',
                      value: formatInr(
                        o.availableBalance,
                        currency: summary.currency,
                      ),
                      tone: AppColors.successBg,
                      textColor: AppColors.safetyGreenDark,
                    ),
                    _BalanceCardTile(
                      label: 'Total Settled',
                      value:
                          formatInr(o.totalSettled, currency: summary.currency),
                      tone: AppColors.surfaceSubtle,
                      textColor: AppColors.textPrimary,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _dateRangeLabel() {
    final f = summary.fromDate;
    final t = summary.toDate;
    if (f == null && t == null) return 'Date Filter';
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    if (f != null && t != null) return '${fmt(f)} - ${fmt(t)}';
    if (f != null) return 'From ${fmt(f)}';
    return 'Until ${fmt(t!)}';
  }
}

class _BalanceCardTile extends StatelessWidget {
  final String label;
  final String value;
  final Color tone;
  final Color textColor;

  const _BalanceCardTile({
    required this.label,
    required this.value,
    required this.tone,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tone,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
