import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/earnings_models.dart';
import '../../domain/earnings_validators.dart';
import '../providers/earnings_controller.dart';
import '../providers/earnings_providers.dart';
import '../widgets/earnings_badges_and_dialogs.dart';

class VendorEarningsScreen extends ConsumerStatefulWidget {
  const VendorEarningsScreen({super.key});

  @override
  ConsumerState<VendorEarningsScreen> createState() =>
      _VendorEarningsScreenState();
}

class _VendorEarningsScreenState extends ConsumerState<VendorEarningsScreen> {
  final TextEditingController _orderSearchCtrl = TextEditingController();
  final TextEditingController _settlementSearchCtrl = TextEditingController();
  final ScrollController _settlementScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _settlementScrollCtrl.addListener(_onSettlementScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(earningsControllerProvider.notifier).initialize();
    });
  }

  void _onSettlementScroll() {
    if (!_settlementScrollCtrl.hasClients) return;
    final pos = _settlementScrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 220) {
      ref.read(earningsControllerProvider.notifier).loadMoreSettlements();
    }
  }

  @override
  void dispose() {
    _orderSearchCtrl.dispose();
    _settlementSearchCtrl.dispose();
    _settlementScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final fmt = DateFormat('yyyy-MM-dd');
    await ref.read(earningsControllerProvider.notifier).setPeriod(
          FinancialPeriodFilter.custom,
          dateFrom: fmt.format(picked.start),
          dateTo: fmt.format(picked.end),
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(earningsControllerProvider);

    ref.listen<String?>(
      earningsControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(next)));
          ref.read(earningsControllerProvider.notifier).clearMessages();
        }
      },
    );

    ref.listen<String?>(
      earningsControllerProvider.select((s) => s.errorMessage),
      (_, next) {
        if (next != null && next.isNotEmpty && state.hasLoadedOnce) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(next), backgroundColor: AppColors.danger),
          );
          ref.read(earningsControllerProvider.notifier).clearMessages();
        }
      },
    );

    return DefaultTabController(
      length: 4,
      child: VendorShellScaffold(
        currentRoute: RoutePaths.earnings,
        appBar: AppBar(
          title: const Text('Payments & Settlements'),
          backgroundColor: AppColors.surface,
          actions: <Widget>[
            IconButton(
              tooltip: 'Refresh financials',
              onPressed: state.isRefreshing
                  ? null
                  : () =>
                      ref.read(earningsControllerProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(text: 'Overview'),
              Tab(text: 'Order Ledger'),
              Tab(text: 'Settlements'),
              Tab(text: 'Bank & Payout'),
            ],
          ),
        ),
        body: state.isLoading && !state.hasLoadedOnce
            ? const Center(child: CircularProgressIndicator())
            : state.errorMessage != null && !state.hasLoadedOnce
                ? _buildFullError(state.errorMessage!)
                : TabBarView(
                    children: <Widget>[
                      _buildOverviewTab(state),
                      _buildOrderLedgerTab(state),
                      _buildSettlementsTab(state),
                      _buildBankAndPayoutTab(state),
                    ],
                  ),
      ),
    );
  }

  Widget _buildFullError(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.account_balance_wallet_outlined,
                size: 48, color: AppColors.danger),
            const SizedBox(height: AppSpacing.md),
            Text(msg, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: () =>
                  ref.read(earningsControllerProvider.notifier).refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(EarningsState state) {
    final s = state.summary;
    return RefreshIndicator(
      onRefresh: () => ref.read(earningsControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: FinancialPeriodFilter.values.map((pf) {
                final selected = state.selectedPeriod == pf;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(pf.label),
                    selected: selected,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) {
                      if (pf == FinancialPeriodFilter.custom) {
                        _pickCustomDateRange();
                      } else {
                        ref
                            .read(earningsControllerProvider.notifier)
                            .setPeriod(pf);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          if (s.lastUpdated.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Updated: ${_formatDate(s.lastUpdated)}',
              style: AppTextStyles.caption,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          GridView.count(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 3 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: (1.55 / MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45)).clamp(1.0, 1.55),
            children: <Widget>[
              _metricTile(
                'Total Sales (Taxable)',
                formatInr(s.totalSales),
                'Gross order value: ${formatInr(s.grossOrderValue)}',
                AppColors.primary,
              ),
              _metricTile(
                'Available Balance',
                formatInr(s.availableBalance),
                'Held pre-delivery: ${formatInr(s.holdingPendingDeliveryEarnings)}',
                AppColors.success,
              ),
              _metricTile(
                'Pending Settlement',
                formatInr(s.pendingPayout),
                s.payoutSchedule,
                AppColors.warning,
              ),
              _metricTile(
                'Completed Settlements',
                formatInr(s.completedPayout),
                'Paid to verified bank',
                AppColors.info,
              ),
              _metricTile(
                "Today's Sales",
                formatInr(s.todaySales),
                'This month: ${formatInr(s.thisMonthSales)}',
                AppColors.primary,
              ),
              _metricTile(
                'Eligible Earnings',
                formatInr(s.totalEligibleEarnings),
                'Total deductions: ${formatInr(s.totalDeductions)}',
                AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionCard(
            title: 'Earnings & Deduction Breakdown',
            children: <Widget>[
              _kvRow('Gross Order Value (Incl. GST)',
                  formatInr(s.grossOrderValue)),
              _kvRow('Product Sales (Taxable)', formatInr(s.totalSales)),
              _kvRow(
                'Platform Commission (${s.commissionRatePercent.toStringAsFixed(1)}%)',
                '- ${formatInr(s.platformCommission)}',
                valueColor: AppColors.danger,
              ),
              _kvRow(
                'TDS Deduction (${s.tdsRatePercent.toStringAsFixed(1)}%)',
                '- ${formatInr(s.taxDeducted)}',
                valueColor: AppColors.danger,
              ),
              _kvRow(
                'Refund & Return Deductions',
                '- ${formatInr(s.refundDeductions)}',
                valueColor: AppColors.danger,
              ),
              const Divider(height: AppSpacing.md),
              _kvRow(
                'Net Period Earnings',
                formatInr(s.netEarnings),
                bold: true,
                valueColor: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionCard(
            title: 'Vendor Wallet & Ledger Integration',
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AppColors.info),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      s.walletCapability.message,
                      style: AppTextStyles.caption,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (s.refundAdjustments.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _sectionCard(
              title: 'Refund & Cancellation Adjustments',
              children: <Widget>[
                for (final adj in s.refundAdjustments) ...<Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      '#${adj.orderNumber} · ${adj.type.replaceAll('_', ' ')}',
                      style: AppTextStyles.labelMedium,
                    ),
                    subtitle: Text(
                      '${adj.reason} · ${adj.status}',
                      style: AppTextStyles.caption,
                    ),
                    trailing: Text(
                      '- ${formatInr(adj.amount)}',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderLedgerTab(EarningsState state) {
    final orders = state.filteredOrderBreakdowns;
    const statuses = <String>[
      'ALL',
      'ELIGIBLE',
      'HELD_PENDING_DELIVERY',
      'SETTLEMENT_PENDING',
      'SETTLED',
      'CANCELLED_ADJUSTED',
    ];

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _orderSearchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search Order ID, product, SKU',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onChanged: (v) => ref
                      .read(earningsControllerProvider.notifier)
                      .setOrderLedgerFilters(search: v),
                ),
              ),
              IconButton(
                tooltip: state.orderLedgerNewestFirst
                    ? 'Newest First'
                    : 'Oldest First',
                onPressed: () => ref
                    .read(earningsControllerProvider.notifier)
                    .setOrderLedgerFilters(
                      newestFirst: !state.orderLedgerNewestFirst,
                    ),
                icon: const Icon(Icons.swap_vert_rounded),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: statuses.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, idx) {
              final st = statuses[idx];
              final selected = state.orderLedgerStatusFilter == st;
              return ChoiceChip(
                label: Text(st.replaceAll('_', ' ')),
                selected: selected,
                selectedColor: AppColors.primarySoft,
                onSelected: (_) => ref
                    .read(earningsControllerProvider.notifier)
                    .setOrderLedgerFilters(statusFilter: st),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: orders.isEmpty
              ? const Center(child: Text('No order financial records found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: orders.length,
                  itemBuilder: (_, index) {
                    final o = orders[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => context.push('/orders/${o.orderId}'),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '#${o.orderNumber}',
                                      style: AppTextStyles.titleMedium,
                                    ),
                                  ),
                                  Text(
                                    o.settlementStatus.replaceAll('_', ' '),
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              if (o.isMultiVendorOrder)
                                Text(
                                  'Multi-Vendor Split · Parent Order Total ${formatInr(o.parentOrderTotal)}',
                                  style: AppTextStyles.caption,
                                ),
                              const SizedBox(height: 4),
                              Text(
                                '${o.paymentMethod} (${o.paymentStatus}) · Fulfilment: ${o.fulfilmentStatus}',
                                style: AppTextStyles.caption,
                              ),
                              const Divider(height: AppSpacing.md),
                              _kvRow('Suborder Taxable', formatInr(o.subtotal)),
                              _kvRow('GST', formatInr(o.gstAmount)),
                              _kvRow(
                                'Commission + TDS',
                                '- ${formatInr(o.commissionAmount + o.tdsAmount)}',
                                valueColor: AppColors.danger,
                              ),
                              if (o.refundAmount > 0)
                                _kvRow(
                                  'Refund / Deduction',
                                  '- ${formatInr(o.refundAmount)}',
                                  valueColor: AppColors.danger,
                                ),
                              _kvRow(
                                'Net Eligible Vendor Amount',
                                formatInr(o.netEligibleAmount),
                                bold: true,
                                valueColor: AppColors.success,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSettlementsTab(EarningsState state) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TextField(
            controller: _settlementSearchCtrl,
            decoration: InputDecoration(
              hintText: 'Search Settlement ID or UTR reference',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onChanged: (v) => ref
                .read(earningsControllerProvider.notifier)
                .setSettlementSearch(v),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: SettlementStatusFilter.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, idx) {
              final st = SettlementStatusFilter.values[idx];
              final selected = state.settlementStatus == st;
              return ChoiceChip(
                label: Text(st.label),
                selected: selected,
                selectedColor: AppColors.primarySoft,
                onSelected: (_) => ref
                    .read(earningsControllerProvider.notifier)
                    .setSettlementStatus(st),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: state.settlements.isEmpty
              ? RefreshIndicator(
                  onRefresh: () =>
                      ref.read(earningsControllerProvider.notifier).refresh(),
                  child: ListView(
                    children: const <Widget>[
                      SizedBox(height: 64),
                      Center(child: Text('No settlements match your filter.')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(earningsControllerProvider.notifier).refresh(),
                  child: ListView.builder(
                    controller: _settlementScrollCtrl,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: state.settlements.length +
                        (state.isLoadingMoreSettlements ? 1 : 0),
                    itemBuilder: (_, index) {
                      if (index >= state.settlements.length) {
                        return const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final stl = state.settlements[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () =>
                              context.push('/earnings/settlements/${stl.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        stl.settlementNumber,
                                        style: AppTextStyles.titleMedium,
                                      ),
                                    ),
                                    SettlementStatusBadge(status: stl.status),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${stl.displayPeriod} · ${stl.orderCount} order(s)',
                                  style: AppTextStyles.caption,
                                ),
                                const Divider(height: AppSpacing.md),
                                _kvRow(
                                    'Gross Sales', formatInr(stl.grossRevenue)),
                                _kvRow(
                                  'Commission + Deductions',
                                  '- ${formatInr(stl.totalDeductions)}',
                                  valueColor: AppColors.danger,
                                ),
                                _kvRow(
                                  'Net Payout',
                                  formatInr(stl.netPayable),
                                  bold: true,
                                  valueColor: AppColors.success,
                                ),
                                Text(
                                  'UTR: ${stl.utr ?? 'Pending'}',
                                  style: AppTextStyles.caption,
                                ),
                                if ((stl.failureReason ?? '').isNotEmpty &&
                                    (stl.status ==
                                            SettlementStatusFilter.failed ||
                                        stl.status ==
                                            SettlementStatusFilter.reversed))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Failure Reason: ${stl.failureReason}',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.danger,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildBankAndPayoutTab(EarningsState state) {
    final s = state.summary;
    final bank = s.bankAccount;
    final blockingReason = EarningsValidators.getPayoutBlockingReason(s);

    return RefreshIndicator(
      onRefresh: () => ref.read(earningsControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: <Widget>[
          _sectionCard(
            title: 'Registered Settlement Bank Account',
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      bank.hasAccount
                          ? '${bank.bankName} · ${bank.accountNumberMasked}'
                          : 'No bank account registered',
                      style: AppTextStyles.titleMedium,
                    ),
                  ),
                  BankVerificationBadge(bank: bank),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (bank.accountHolderName.isNotEmpty)
                _kvRow('Beneficiary', bank.accountHolderName),
              if (bank.ifsc.isNotEmpty) _kvRow('IFSC Code', bank.ifsc),
              _kvRow('Account Type', bank.accountType),
              if (bank.isRejected && (bank.rejectionReason ?? '').isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Bank Rejection Reason: ${bank.rejectionReason}',
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.danger),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: state.isUpdatingBank
                      ? null
                      : () async {
                          final form = await showUpdateBankDetailsDialog(
                            context,
                            bank,
                          );
                          if (form != null && mounted) {
                            await ref
                                .read(earningsControllerProvider.notifier)
                                .updateBankDetails(
                                  accountHolderName: form.accountHolderName,
                                  bankName: form.bankName,
                                  accountNumber: form.accountNumber,
                                  ifsc: form.ifsc,
                                  accountType: form.accountType,
                                );
                          }
                        },
                  icon: const Icon(Icons.account_balance_outlined),
                  label: const Text('Update Bank Account Details'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionCard(
            title: 'Settlement Payout Request',
            children: <Widget>[
              _kvRow(
                'Available Eligible Balance',
                formatInr(s.availableBalance),
                bold: true,
                valueColor: AppColors.success,
              ),
              _kvRow('Settlement Schedule', s.payoutSchedule),
              if (blockingReason != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    blockingReason,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: blockingReason == null && !state.isRequestingPayout
                      ? () async {
                          final amount = await showPayoutRequestDialog(
                            context,
                            s,
                          );
                          if (amount != null && mounted) {
                            await ref
                                .read(earningsControllerProvider.notifier)
                                .requestPayout(amount: amount);
                          }
                        }
                      : null,
                  icon: state.isRequestingPayout
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.payments_outlined),
                  label: const Text('Request Payout'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricTile(
    String title,
    String value,
    String subtitle,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            title,
            style: AppTextStyles.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            value,
            style: AppTextStyles.titleLarge.copyWith(color: accent),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtitle,
            style: AppTextStyles.caption.copyWith(fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _kvRow(
    String k,
    String v, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Text(
              k,
              style: bold ? AppTextStyles.labelLarge : AppTextStyles.caption,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            v,
            style:
                (bold ? AppTextStyles.titleMedium : AppTextStyles.labelMedium)
                    .copyWith(color: valueColor ?? AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }
}
