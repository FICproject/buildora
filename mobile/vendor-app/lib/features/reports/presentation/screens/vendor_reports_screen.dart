import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../../inventory/data/models/inventory_models.dart';
import '../../../orders/data/models/order_models.dart';
import '../../data/models/reports_models.dart';
import '../providers/reports_controller.dart';
import '../providers/reports_providers.dart';
import '../widgets/report_charts.dart';

class VendorReportsScreen extends ConsumerStatefulWidget {
  const VendorReportsScreen({
    super.key,
    this.initialTabParam,
  });

  final String? initialTabParam;

  @override
  ConsumerState<VendorReportsScreen> createState() =>
      _VendorReportsScreenState();
}

class _VendorReportsScreenState extends ConsumerState<VendorReportsScreen> {
  final TextEditingController _orderSearchCtrl = TextEditingController();
  final TextEditingController _productSearchCtrl = TextEditingController();
  final TextEditingController _inventorySearchCtrl = TextEditingController();
  final TextEditingController _cancellationSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tab = widget.initialTabParam != null
          ? ReportDomainTab.fromQuery(widget.initialTabParam)
          : null;
      ref.read(reportsControllerProvider.notifier).initialize(initialTab: tab);
    });
  }

  @override
  void dispose() {
    _orderSearchCtrl.dispose();
    _productSearchCtrl.dispose();
    _inventorySearchCtrl.dispose();
    _cancellationSearchCtrl.dispose();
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
    await ref.read(reportsControllerProvider.notifier).setPeriod(
          ReportPeriodPreset.custom,
          dateFrom: fmt.format(picked.start),
          dateTo: fmt.format(picked.end),
        );
  }

  void _showExportMenu(ReportsState state) {
    final cap = state.overview.exportCapability;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Export Reports',
              style: AppTextStyles.titleLarge.copyWith(
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Period: ${state.overview.periodLabel}',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              leading: const Icon(
                Icons.table_chart_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Export Sales Report (CSV)'),
              subtitle: const Text(
                'Includes period trend rows and authenticated vendor sales splits.',
              ),
              trailing: const Icon(Icons.download_rounded),
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(reportsControllerProvider.notifier).exportSalesCsv();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.picture_as_pdf_outlined,
                color:
                    cap.pdfSupported ? AppColors.primary : AppColors.textMuted,
              ),
              title: const Text('Analytics PDF / Excel Export'),
              subtitle: Text(cap.message),
              enabled: cap.pdfSupported || cap.excelSupported,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reportsControllerProvider);

    ref.listen<String?>(
      reportsControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(next)));
          ref.read(reportsControllerProvider.notifier).clearFeedback();
        }
      },
    );

    return VendorShellScaffold(
      currentRoute: RoutePaths.reports,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Reports & Analytics'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Export Reports',
            onPressed: state.isExporting ? null : () => _showExportMenu(state),
            icon: state.isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
          ),
          IconButton(
            tooltip: 'Refresh Reports',
            onPressed: () =>
                ref.read(reportsControllerProvider.notifier).refreshAll(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(reportsControllerProvider.notifier).refreshAll(),
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            _buildPeriodBar(state),
            const SizedBox(height: AppSpacing.sm),
            _buildDomainTabs(state),
            const SizedBox(height: AppSpacing.md),
            if (state.errorMessage != null)
              _buildErrorBanner(state.errorMessage!),
            _buildTabContent(state),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodBar(ReportsState state) {
    final lastUpdatedText = state.overview.lastUpdated.isNotEmpty
        ? _formatTimestamp(state.overview.lastUpdated)
        : '';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.date_range_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  state.period == ReportPeriodPreset.custom &&
                          state.dateFrom != null
                      ? 'Range: ${state.dateFrom} to ${state.dateTo}'
                      : 'Period: ${state.period.label}',
                  style: AppTextStyles.labelLarge,
                ),
              ),
              if (lastUpdatedText.isNotEmpty)
                Text(
                  'Updated $lastUpdatedText',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ReportPeriodPreset.values.map((preset) {
                final selected = state.period == preset;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(preset.label),
                    selected: selected,
                    onSelected: (_) {
                      if (preset == ReportPeriodPreset.custom) {
                        _pickCustomDateRange();
                      } else {
                        ref
                            .read(reportsControllerProvider.notifier)
                            .setPeriod(preset);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDomainTabs(ReportsState state) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: ReportDomainTab.values.map((tab) {
          final selected = state.activeTab == tab;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              label: Text(tab.label),
              onSelected: (_) =>
                  ref.read(reportsControllerProvider.notifier).selectTab(tab),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.error_outline_rounded, color: AppColors.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger),
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(reportsControllerProvider.notifier).refreshAll(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(ReportsState state) {
    if ((state.isOverviewLoading || state.isTabLoading) &&
        state.overview.lastUpdated.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    switch (state.activeTab) {
      case ReportDomainTab.overview:
        return _buildOverviewTab(state);
      case ReportDomainTab.sales:
        return _buildSalesTab(state);
      case ReportDomainTab.orders:
        return _buildOrdersTab(state);
      case ReportDomainTab.revenue:
        return _buildRevenueTab(state);
      case ReportDomainTab.products:
        return _buildProductsTab(state);
      case ReportDomainTab.inventory:
        return _buildInventoryAndWarehousesTab(state);
      case ReportDomainTab.cancellations:
        return _buildCancellationsTab(state);
    }
  }

  Widget _buildOverviewTab(ReportsState state) {
    final ov = state.overview;
    final comp = ov.comparison;
    final salesGrowth = comp.supported && comp.salesGrowthPct != null
        ? '${comp.salesGrowthPct! >= 0 ? '+' : ''}${comp.salesGrowthPct!.toStringAsFixed(1)}%'
        : null;
    final ordGrowth = comp.supported && comp.ordersGrowthPct != null
        ? '${comp.ordersGrowthPct! >= 0 ? '+' : ''}${comp.ordersGrowthPct!.toStringAsFixed(1)}%'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(
            label: 'Total Sales (Taxable)',
            value: formatReportInr(ov.totalSales),
            subtitle: 'Excludes cancelled/rejected',
            badgeText: salesGrowth,
            badgeTone: (comp.salesGrowthPct ?? 0) >= 0
                ? AppColors.success
                : AppColors.danger,
          ),
          ReportKpiTile(
            label: 'Gross Order Value',
            value: formatReportInr(ov.grossOrderValue),
            subtitle: 'Customer split total',
            accentColor: AppColors.info,
          ),
          ReportKpiTile(
            label: 'Eligible Vendor Earnings',
            value: formatReportInr(ov.eligibleVendorEarnings),
            subtitle: 'Delivered net of comm & TDS',
            accentColor: AppColors.success,
          ),
          ReportKpiTile(
            label: 'Pending Settlements',
            value: formatReportInr(ov.pendingSettlement),
            subtitle: 'Completed: ${formatReportInr(ov.completedSettlements)}',
            accentColor: AppColors.warning,
          ),
          ReportKpiTile(
            label: 'Total Orders',
            value: '${ov.totalOrders}',
            subtitle:
                '${ov.completedOrders} completed · ${ov.pendingOrders} pending',
            badgeText: ordGrowth,
            badgeTone: (comp.ordersGrowthPct ?? 0) >= 0
                ? AppColors.success
                : AppColors.danger,
          ),
          ReportKpiTile(
            label: 'Cancelled & Rejected',
            value: '${ov.cancelledOrders}',
            subtitle: '${ov.rejectedOrders} vendor rejected',
            accentColor: AppColors.danger,
          ),
          ReportKpiTile(
            label: 'Active Products',
            value: '${ov.activeProducts}',
            subtitle:
                '${ov.lowStockProductsCount} low stock · ${ov.outOfStockProductsCount} out',
          ),
          ReportKpiTile(
            label: 'Repeat Customer Rate',
            value: ov.customerTrends.supported
                ? '${ov.customerTrends.repeatOrderRatePercent.toStringAsFixed(1)}%'
                : 'N/A',
            subtitle:
                '${ov.customerTrends.repeatCustomers} of ${ov.customerTrends.uniqueCustomers} buyers',
            accentColor: AppColors.info,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        SalesTrendLineChart(points: state.salesReport.dailySummary),
        const SizedBox(height: AppSpacing.md),
        OrderStatusDonutChart(
          title: 'Order Status Breakdown',
          segments: <ChartSegmentData>[
            ChartSegmentData(
              label: 'New',
              value: ov.newOrders,
              color: AppColors.gold,
            ),
            ChartSegmentData(
              label: 'In Progress',
              value: ov.acceptedOrders +
                  ov.preparingOrders +
                  ov.readyForPickupOrders +
                  ov.pickedUpOrders +
                  ov.outForDeliveryOrders,
              color: AppColors.info,
            ),
            ChartSegmentData(
              label: 'Completed',
              value: ov.completedOrders,
              color: AppColors.success,
            ),
            ChartSegmentData(
              label: 'Cancelled/Rejected',
              value: ov.cancelledOrders,
              color: AppColors.danger,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ProductSalesBarChart(products: ov.bestPerformingProducts),
        if (ov.lowStockProducts.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Low & Out-of-Stock Alerts',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref
                          .read(reportsControllerProvider.notifier)
                          .selectTab(ReportDomainTab.inventory),
                      child: const Text('Stock Report'),
                    ),
                  ],
                ),
                ...ov.lowStockProducts.map(
                  (item) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name, style: AppTextStyles.labelLarge),
                    subtitle: Text('SKU: ${item.sku}'),
                    trailing: Text(
                      '${item.availableStock} avail',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: item.availableStock == 0
                            ? AppColors.danger
                            : AppColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.inventoryDetail,
                      pathParameters: <String, String>{
                        'productId': item.productId,
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSalesTab(ReportsState state) {
    final s = state.salesReport;
    final categoryNames = <String>[
      'ALL',
      ...s.topCategories.map((c) => c.name),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text('Granularity', style: AppTextStyles.labelLarge),
                  TextButton.icon(
                    onPressed: state.isExporting
                        ? null
                        : () => ref
                            .read(reportsControllerProvider.notifier)
                            .exportSalesCsv(),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Export CSV'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: ReportSalesGranularity.values.map((g) {
                  return ChoiceChip(
                    label: Text(g.label),
                    selected: state.salesGranularity == g,
                    onSelected: (_) => ref
                        .read(reportsControllerProvider.notifier)
                        .setSalesGranularity(g),
                  );
                }).toList(),
              ),
              if (categoryNames.length > 1) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categoryNames.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(cat == 'ALL' ? 'All Categories' : cat),
                          selected: state.salesCategory == cat,
                          onSelected: (_) => ref
                              .read(reportsControllerProvider.notifier)
                              .setSalesFilters(category: cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _kpiGrid(<Widget>[
          ReportKpiTile(
            label: 'Total Taxable Sales',
            value: formatReportInr(s.totalSales),
            subtitle: '${s.totalOrders} valid splits',
          ),
          ReportKpiTile(
            label: 'Average Order Value',
            value: formatReportInr(s.averageOrderValue),
            subtitle: 'Gross: ${formatReportInr(s.grossOrderValue)}',
            accentColor: AppColors.info,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        SalesTrendLineChart(
          points: s.dailySummary,
          title: '${state.salesGranularity.label} Sales Trend',
        ),
        if (s.topCategories.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Sales by Category',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...s.topCategories.map((c) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${c.name} (${c.orderCount} ord · ${c.unitsSold} units)',
                                style: AppTextStyles.labelMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${formatReportInr(c.revenue)} (${c.percentage.toStringAsFixed(1)}%)',
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: (c.percentage / 100).clamp(0.03, 1.0),
                          minHeight: 7,
                          color: AppColors.primary,
                          backgroundColor: AppColors.primarySoft,
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        if (s.salesByWarehouse.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Sales by Dispatch Warehouse',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...s.salesByWarehouse.map(
                  (w) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.warehouse_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(w.warehouseName),
                    subtitle: Text('${w.orderCount} orders'),
                    trailing: Text(
                      formatReportInr(w.salesAmount),
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Sales Order Records (Vendor Suborders Only)',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (s.records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text('No sales records found for selected filters.'),
                  ),
                )
              else
                ...s.records.map(
                  (rec) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: <Widget>[
                        Text(rec.orderNumber, style: AppTextStyles.labelLarge),
                        if (rec.isMultiVendorOrder) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.infoSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Multi-Vendor Split',
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 10,
                                color: AppColors.info,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      '${_formatTimestamp(rec.createdAt)} · ${rec.warehouseName} · ${rec.itemCount} items',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          formatReportInr(rec.subtotal),
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          'Gross ${formatReportInr(rec.totalAmount)}',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.orderDetail,
                      pathParameters: <String, String>{'orderId': rec.orderId},
                    ),
                  ),
                ),
              ReportPaginationBar(
                page: s.page,
                totalPages: s.totalPages,
                totalItems: s.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersTab(ReportsState state) {
    final op = state.orderPage;
    final counts = op.summaryCounts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(label: 'Total Orders', value: '${counts.totalOrders}'),
          ReportKpiTile(
            label: 'New / Accepted',
            value: '${counts.newOrders} / ${counts.accepted}',
            accentColor: AppColors.gold,
          ),
          ReportKpiTile(
            label: 'Preparing / Ready',
            value: '${counts.preparing} / ${counts.readyForPickup}',
            accentColor: AppColors.info,
          ),
          ReportKpiTile(
            label: 'Completed / Cancelled',
            value: '${counts.delivered} / ${counts.rejectedCancelled}',
            subtitle: '${counts.rejectedCount} rejected',
            accentColor: AppColors.success,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        OrderStatusDonutChart(
          title: 'Period Order Status Distribution',
          segments: <ChartSegmentData>[
            ChartSegmentData(
              label: 'New',
              value: counts.newOrders,
              color: AppColors.gold,
            ),
            ChartSegmentData(
              label: 'Accepted / Preparing',
              value: counts.accepted + counts.preparing,
              color: AppColors.info,
            ),
            ChartSegmentData(
              label: 'Pickup / Transit',
              value: counts.readyForPickup +
                  counts.pickedUp +
                  counts.outForDelivery,
              color: AppColors.warning,
            ),
            ChartSegmentData(
              label: 'Completed',
              value: counts.delivered,
              color: AppColors.success,
            ),
            ChartSegmentData(
              label: 'Cancelled / Rejected',
              value: counts.rejectedCancelled,
              color: AppColors.danger,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _orderSearchCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by Order ID or Customer...',
                  isDense: true,
                ),
                onChanged: (val) => ref
                    .read(reportsControllerProvider.notifier)
                    .setOrderFilters(search: val),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: OrderStatusBucket.values.map((st) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(st.label),
                        selected: state.orderStatusFilter == st,
                        onSelected: (_) => ref
                            .read(reportsControllerProvider.notifier)
                            .setOrderFilters(status: st),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (op.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text('No orders match the selected filters.'),
                  ),
                )
              else
                ...op.items.map(
                  (o) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(o.orderNumber, style: AppTextStyles.labelLarge),
                    subtitle: Text(
                      '${o.statusBucket.label} · ${_formatTimestamp(o.createdAt)}',
                    ),
                    trailing: Text(
                      formatReportInr(o.subtotal),
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.orderDetail,
                      pathParameters: <String, String>{'orderId': o.id},
                    ),
                  ),
                ),
              ReportPaginationBar(
                page: op.page,
                totalPages: op.totalPages,
                totalItems: op.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRevenueTab(ReportsState state) {
    final fin = state.financialSummary;
    final stlPage = state.settlementsPage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(
            label: 'Gross Sales (Taxable)',
            value: formatReportInr(fin.totalSales),
            subtitle: 'Order Value: ${formatReportInr(fin.grossOrderValue)}',
          ),
          ReportKpiTile(
            label: 'Eligible Vendor Earnings',
            value: formatReportInr(fin.totalEligibleEarnings),
            subtitle:
                'Held in delivery: ${formatReportInr(fin.holdingPendingDeliveryEarnings)}',
            accentColor: AppColors.success,
          ),
          ReportKpiTile(
            label: 'Commission & TDS',
            value: formatReportInr(fin.platformCommission + fin.taxDeducted),
            subtitle:
                '${fin.commissionRatePercent.toStringAsFixed(1)}% Comm · ${fin.tdsRatePercent.toStringAsFixed(1)}% TDS',
            accentColor: AppColors.warning,
          ),
          ReportKpiTile(
            label: 'Pending vs Completed Payout',
            value: formatReportInr(fin.pendingPayout),
            subtitle: 'Completed: ${formatReportInr(fin.completedPayout)}',
            accentColor: AppColors.info,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        FinancialBreakdownChart(
          grossSales: fin.totalSales,
          commission: fin.platformCommission,
          tds: fin.taxDeducted,
          refunds: fin.refundDeductions,
          eligibleEarnings: fin.totalEligibleEarnings,
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Order Financial Breakdown (Read-Only)',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (fin.orderBreakdowns.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text('No order financial splits in this period.'),
                  ),
                )
              else
                ...fin.orderBreakdowns.take(15).map(
                      (b) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${b.orderNumber} · ${b.settlementStatus.replaceAll('_', ' ')}',
                          style: AppTextStyles.labelLarge,
                        ),
                        subtitle: Text(
                          'Gross ${formatReportInr(b.subtotal)} · Comm ${formatReportInr(b.commissionAmount)} · TDS ${formatReportInr(b.tdsAmount)}',
                        ),
                        trailing: Text(
                          formatReportInr(b.netEligibleAmount),
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.success,
                          ),
                        ),
                        onTap: () => context.pushNamed(
                          RouteNames.orderDetail,
                          pathParameters: <String, String>{
                            'orderId': b.orderId,
                          },
                        ),
                      ),
                    ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Settlement Transaction History',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (stlPage.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(child: Text('No settlement records found.')),
                )
              else
                ...stlPage.items.map(
                  (stl) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      stl.settlementNumber,
                      style: AppTextStyles.labelLarge,
                    ),
                    subtitle: Text(
                      '${stl.status.label} · UTR: ${stl.utr ?? 'Pending'}',
                    ),
                    trailing: Text(
                      formatReportInr(stl.netPayable),
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.settlementDetail,
                      pathParameters: <String, String>{'settlementId': stl.id},
                    ),
                  ),
                ),
              ReportPaginationBar(
                page: stlPage.page,
                totalPages: stlPage.totalPages,
                totalItems: stlPage.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProductsTab(ReportsState state) {
    final pr = state.productReport;
    final sum = pr.summary;
    final cats = <String>['ALL', ...pr.categories];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(
              label: 'Active Products', value: '${sum.activeProducts}'),
          ReportKpiTile(
            label: 'Approved Catalog',
            value: '${sum.approvedProducts}',
            accentColor: AppColors.success,
          ),
          ReportKpiTile(
            label: 'Pending Approval',
            value: '${sum.pendingApprovalProducts}',
            accentColor: AppColors.warning,
          ),
          ReportKpiTile(
            label: 'Rejected Products',
            value: '${sum.rejectedProducts}',
            accentColor: AppColors.danger,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        ProductSalesBarChart(
          products: pr.items,
          sortByUnits: state.productSort == 'units',
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _productSearchCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search product name, SKU, or category...',
                  isDense: true,
                ),
                onChanged: (val) => ref
                    .read(reportsControllerProvider.notifier)
                    .setProductFilters(search: val),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Sort: Sales'),
                    selected: state.productSort == 'sales',
                    onSelected: (_) => ref
                        .read(reportsControllerProvider.notifier)
                        .setProductFilters(sort: 'sales'),
                  ),
                  ChoiceChip(
                    label: const Text('Sort: Units Sold'),
                    selected: state.productSort == 'units',
                    onSelected: (_) => ref
                        .read(reportsControllerProvider.notifier)
                        .setProductFilters(sort: 'units'),
                  ),
                  ChoiceChip(
                    label: const Text('Sort: Orders'),
                    selected: state.productSort == 'orders',
                    onSelected: (_) => ref
                        .read(reportsControllerProvider.notifier)
                        .setProductFilters(sort: 'orders'),
                  ),
                ],
              ),
              if (cats.length > 1) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: cats.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(cat == 'ALL' ? 'All Categories' : cat),
                          selected: state.productCategory == cat,
                          onSelected: (_) => ref
                              .read(reportsControllerProvider.notifier)
                              .setProductFilters(category: cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (pr.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child:
                        Text('No product performance records match filters.'),
                  ),
                )
              else
                ...pr.items.map(
                  (item) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name, style: AppTextStyles.labelLarge),
                    subtitle: Text(
                      'SKU ${item.sku} · ${item.category} · ${item.approvalStatus} · ${item.unitsSold} units (${item.orderCount} ord)',
                    ),
                    trailing: Text(
                      formatReportInr(item.salesAmount),
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.productDetail,
                      pathParameters: <String, String>{
                        'productId': item.productId,
                      },
                    ),
                  ),
                ),
              ReportPaginationBar(
                page: pr.page,
                totalPages: pr.totalPages,
                totalItems: pr.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInventoryAndWarehousesTab(ReportsState state) {
    final inv = state.inventoryPage;
    final invSum = inv.summary;
    final whRep = state.warehouseReport;
    final whSum = whRep.summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(
            label: 'Total Inventory SKUs',
            value: '${invSum.totalProducts}',
            subtitle: '${invSum.inStockCount} in stock',
          ),
          ReportKpiTile(
            label: 'Low / Out of Stock',
            value: '${invSum.lowStockCount} / ${invSum.outOfStockCount}',
            accentColor: AppColors.danger,
          ),
          ReportKpiTile(
            label: 'Available vs Reserved',
            value: '${invSum.totalAvailableUnits}',
            subtitle: '${invSum.totalReservedUnits} reserved units',
            accentColor: AppColors.success,
          ),
          ReportKpiTile(
            label: 'Owned Warehouses',
            value: '${whSum.totalWarehouses}',
            subtitle: '${whSum.activeWarehouses} active dispatch hubs',
            accentColor: AppColors.info,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        OrderStatusDonutChart(
          title: 'Inventory Stock Health',
          segments: <ChartSegmentData>[
            ChartSegmentData(
              label: 'In Stock',
              value: invSum.inStockCount,
              color: AppColors.success,
            ),
            ChartSegmentData(
              label: 'Low Stock',
              value: invSum.lowStockCount,
              color: AppColors.warning,
            ),
            ChartSegmentData(
              label: 'Out of Stock',
              value: invSum.outOfStockCount,
              color: AppColors.danger,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Warehouse-Wise Stock & Orders (Vendor Owned)',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (whRep.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text('No vendor warehouses registered.'),
                  ),
                )
              else
                ...whRep.items.map(
                  (wh) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.warehouse_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      '${wh.warehouseName} (${wh.status})',
                      style: AppTextStyles.labelLarge,
                    ),
                    subtitle: Text(
                      '${wh.totalProducts} SKUs · ${wh.availableQuantity} avail (${wh.reservedQuantity} reserved) · ${wh.lowStockProducts} low · ${wh.orderCount} orders',
                    ),
                    trailing: Text(
                      formatReportInr(wh.salesAmount),
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.warehouseDetail,
                      pathParameters: <String, String>{
                        'warehouseId': wh.warehouseId,
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _inventorySearchCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search stock SKU or product...',
                  isDense: true,
                ),
                onChanged: (val) => ref
                    .read(reportsControllerProvider.notifier)
                    .setInventoryFilters(search: val),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: StockHealthStatus.values.map((st) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(st.label),
                        selected: state.inventoryStatus == st,
                        onSelected: (_) => ref
                            .read(reportsControllerProvider.notifier)
                            .setInventoryFilters(status: st),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ...inv.items.map(
                (item) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name, style: AppTextStyles.labelLarge),
                  subtitle: Text(
                    'SKU ${item.sku} · ${item.warehouseName} · Res ${item.reservedStock} · Stock ${item.stockCount}',
                  ),
                  trailing: Text(
                    '${item.availableStock} avail',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: item.availableStock == 0
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                  ),
                  onTap: () => context.pushNamed(
                    RouteNames.inventoryDetail,
                    pathParameters: <String, String>{
                      'productId': item.productId,
                    },
                  ),
                ),
              ),
              ReportPaginationBar(
                page: inv.page,
                totalPages: inv.totalPages,
                totalItems: inv.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
        if (state.movementsPage.items.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Recent Stock Movements Summary',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...state.movementsPage.items.take(6).map(
                      (m) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${m.productName} (${m.type.label})',
                          style: AppTextStyles.labelMedium,
                        ),
                        subtitle: Text(
                          '${m.warehouseName} · ${m.reason}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          '${m.quantityDelta >= 0 ? '+' : ''}${m.quantityDelta}',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: m.quantityDelta >= 0
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCancellationsTab(ReportsState state) {
    final cr = state.cancellationReport;
    final sum = cr.summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _kpiGrid(<Widget>[
          ReportKpiTile(
            label: 'Cancelled Orders',
            value: '${sum.cancelledOrders}',
            subtitle: 'Rejected by Vendor: ${sum.rejectedOrders}',
            accentColor: AppColors.danger,
          ),
          ReportKpiTile(
            label: 'Return Requests',
            value: '${sum.returnRequests}',
            subtitle: 'Refund Total: ${formatReportInr(sum.totalRefundAmount)}',
            accentColor: AppColors.warning,
          ),
          ReportKpiTile(
            label: 'Refunds In Progress',
            value: '${sum.refundInitiated + sum.refundProcessing}',
            subtitle:
                '${sum.refundInitiated} initiated · ${sum.refundProcessing} processing',
            accentColor: AppColors.info,
          ),
          ReportKpiTile(
            label: 'Refunds Completed / Failed',
            value: '${sum.refundCompleted} / ${sum.refundFailed}',
            subtitle:
                'Cancelled value: ${formatReportInr(sum.cancelledOrderValue)}',
            accentColor: AppColors.success,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _cancellationSearchCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search Order # or cancellation/return reason...',
                  isDense: true,
                ),
                onChanged: (val) => ref
                    .read(reportsControllerProvider.notifier)
                    .setCancellationFilters(search: val),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <String>[
                    'ALL',
                    'CANCELLATION',
                    'REJECTION',
                    'RETURN',
                  ].map((t) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(t == 'ALL' ? 'All Types' : t),
                        selected: state.cancellationType == t,
                        onSelected: (_) => ref
                            .read(reportsControllerProvider.notifier)
                            .setCancellationFilters(type: t),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <String>[
                    'ALL',
                    'INITIATED',
                    'PROCESSING',
                    'COMPLETED',
                    'FAILED',
                    'NOT_APPLICABLE',
                  ].map((rs) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(rs.replaceAll('_', ' ')),
                        selected: state.cancellationRefundStatus == rs,
                        onSelected: (_) => ref
                            .read(reportsControllerProvider.notifier)
                            .setCancellationFilters(refundStatus: rs),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (cr.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text(
                      'No cancellations or refunds recorded in this period.',
                    ),
                  ),
                )
              else
                ...cr.items.map(
                  (rec) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${rec.orderNumber} · ${rec.recordType}',
                      style: AppTextStyles.labelLarge,
                    ),
                    subtitle: Text(
                      '${rec.reason} · Refund: ${rec.refundStatus.replaceAll('_', ' ')} (${_formatTimestamp(rec.timestamp)})',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          rec.refundStatus == 'NOT_APPLICABLE'
                              ? 'No Refund'
                              : formatReportInr(rec.refundAmount),
                          style: AppTextStyles.labelLarge.copyWith(
                            color: rec.refundStatus == 'FAILED'
                                ? AppColors.danger
                                : AppColors.primary,
                          ),
                        ),
                        Text(
                          'Ord ${formatReportInr(rec.orderAmount)}',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                    onTap: () => context.pushNamed(
                      RouteNames.orderDetail,
                      pathParameters: <String, String>{'orderId': rec.orderId},
                    ),
                  ),
                ),
              ReportPaginationBar(
                page: cr.page,
                totalPages: cr.totalPages,
                totalItems: cr.total,
                isLoadingMore: state.isLoadingMore,
                onLoadMore: () => ref
                    .read(reportsControllerProvider.notifier)
                    .loadMoreActiveTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiGrid(List<Widget> tiles) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        final cols = width >= 720 ? 4 : 2;
        const spacing = 10.0;
        final itemW = (width - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: tiles.map((t) => SizedBox(width: itemW, child: t)).toList(),
        );
      },
    );
  }

  String _formatTimestamp(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
  }
}
