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
        // Clean Navy Earnings Hero Card with Period Dropdown + Date Picker
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0D1E42), Color(0xFF17346E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total Earnings',
                      style: textTheme.labelMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<EarningsPeriodFilter>(
                        key: const Key('earnings_period_dropdown'),
                        value: summary.period,
                        dropdownColor: const Color(0xFF0D1E42),
                        iconEnabledColor: Colors.white,
                        isDense: true,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                        items: EarningsPeriodFilter.values
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.label),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) onPeriodSelected(val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                summary.configured
                    ? formatInr(o.totalEarnings, currency: summary.currency)
                    : '₹0',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trips in Period',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${summary.deliveredCountInPeriod} Done',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'All-Time Trips',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${summary.totalCompletedDeliveries} Done',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  InkWell(
                    key: const Key('earnings_date_range_btn'),
                    onTap: onPickDateRange,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.date_range_outlined,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _dateRangeLabel(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (summary.fromDate != null && summary.toDate != null) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      key: const Key('earnings_clear_date_btn'),
                      onTap: onClearDateRange,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!summary.configured)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue900.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: AppColors.brandBlue900,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Trip earnings & payout breakdowns update automatically as you complete deliveries.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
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
