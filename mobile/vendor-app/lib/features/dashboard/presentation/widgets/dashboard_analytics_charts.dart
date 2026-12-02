import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/dashboard_models.dart';

class OrdersOverviewChartCard extends StatelessWidget {
  const OrdersOverviewChartCard({
    super.key,
    required this.overview,
    required this.filters,
    required this.isLoading,
    required this.onGranularityChanged,
    required this.onPickCustomRange,
    required this.onClearCustomRange,
    required this.onBucketTap,
  });

  final OrdersOverviewData overview;
  final DashboardFilters filters;
  final bool isLoading;
  final ValueChanged<AnalyticsGranularity> onGranularityChanged;
  final VoidCallback onPickCustomRange;
  final VoidCallback onClearCustomRange;
  final ValueChanged<BucketTarget> onBucketTap;

  @override
  Widget build(BuildContext context) {
    final series = overview.series;
    final maxCount = series.fold<int>(
      4,
      (best, cur) => math.max(best, cur.orderCount),
    );
    var peakIndex = 0;
    for (var i = 1; i < series.length; i++) {
      if (series[i].orderCount > series[peakIndex].orderCount) {
        peakIndex = i;
      }
    }

    final growth = overview.growthPct;
    final isPositive = (growth ?? 0) >= 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Orders Overview',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      '${overview.totalOrders} orders in period (${overview.previousPeriodOrders} prev)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (growth != null)
                StatusBadge(
                  label:
                      '${isPositive ? '+' : ''}${growth.toStringAsFixed(1)}%',
                  tone: isPositive ? StatusTone.success : StatusTone.danger,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _GranularityRow(
            selected: filters.ordersGranularity,
            hasCustomRange: filters.hasCustomOrdersRange,
            customRangeLabel: filters.hasCustomOrdersRange
                ? '${filters.ordersStartDate} to ${filters.ordersEndDate}'
                : null,
            onGranularitySelected: onGranularityChanged,
            onCustomTap: onPickCustomRange,
            onClearCustom: onClearCustomRange,
          ),
          const SizedBox(height: AppSpacing.md),
          if (isLoading && series.isEmpty)
            const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (series.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: Text(
                  'No order buckets available for the selected range.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: series.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final bucket = series[index];
                  final ratio = maxCount > 0
                      ? (bucket.orderCount / maxCount).clamp(0.08, 1.0)
                      : 0.08;
                  final isPeak = index == peakIndex && bucket.orderCount > 0;

                  return InkWell(
                    onTap: () => onBucketTap(
                      BucketTarget(
                        label: bucket.label,
                        startIso: bucket.startIso,
                        endIso: bucket.endIso,
                        metric: 'orders',
                      ),
                    ),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: SizedBox(
                      width: 44,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            '${bucket.orderCount}',
                            style: AppTextStyles.caption.copyWith(
                              fontWeight: FontWeight.w700,
                              color: isPeak
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: ratio,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: 24,
                                  decoration: BoxDecoration(
                                    color: isPeak
                                        ? AppColors.gold
                                        : AppColors.primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            bucket.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          if (series.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                'Tap any bar to inspect underlying orders in that period.',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SalesOverviewChartCard extends StatelessWidget {
  const SalesOverviewChartCard({
    super.key,
    required this.overview,
    required this.filters,
    required this.isLoading,
    required this.onGranularityChanged,
    required this.onPickCustomRange,
    required this.onClearCustomRange,
    required this.onBucketTap,
  });

  final SalesOverviewData overview;
  final DashboardFilters filters;
  final bool isLoading;
  final ValueChanged<AnalyticsGranularity> onGranularityChanged;
  final VoidCallback onPickCustomRange;
  final VoidCallback onClearCustomRange;
  final ValueChanged<BucketTarget> onBucketTap;

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final series = overview.series;
    final growth = overview.growthPct;
    final isPositive = (growth ?? 0) >= 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Sales Revenue Overview',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      '${_inr.format(overview.totalRevenue)} (${_inr.format(overview.previousPeriodRevenue)} prev)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (growth != null)
                StatusBadge(
                  label:
                      '${isPositive ? '+' : ''}${growth.toStringAsFixed(1)}%',
                  tone: isPositive ? StatusTone.success : StatusTone.danger,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _GranularityRow(
            selected: filters.salesGranularity,
            hasCustomRange: filters.hasCustomSalesRange,
            customRangeLabel: filters.hasCustomSalesRange
                ? '${filters.salesStartDate} to ${filters.salesEndDate}'
                : null,
            onGranularitySelected: onGranularityChanged,
            onCustomTap: onPickCustomRange,
            onClearCustom: onClearCustomRange,
          ),
          const SizedBox(height: AppSpacing.md),
          if (isLoading && series.isEmpty)
            const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (series.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: Text(
                  'No sales revenue points for the selected period.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            )
          else ...<Widget>[
            SizedBox(
              height: 135,
              width: double.infinity,
              child: CustomPaint(
                painter: _SalesAreaChartPainter(series: series),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 54,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: series.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final b = series[index];
                  return InkWell(
                    onTap: () => onBucketTap(
                      BucketTarget(
                        label: b.label,
                        startIso: b.startIso,
                        endIso: b.endIso,
                        metric: 'sales',
                      ),
                    ),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            b.label,
                            style: AppTextStyles.caption.copyWith(fontSize: 10),
                          ),
                          Text(
                            _inr.format(b.revenue),
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ProductBrandDonutCard extends StatelessWidget {
  const ProductBrandDonutCard({
    super.key,
    required this.productsSplit,
    required this.brandsSplit,
    required this.onNavigate,
  });

  final EntitySplitSummary productsSplit;
  final EntitySplitSummary brandsSplit;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Catalog & Brand Health',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _DonutTile(
                  title: 'Products',
                  total: productsSplit.total,
                  active: productsSplit.active,
                  inactive: productsSplit.inactive,
                  activeColor: AppColors.primary,
                  inactiveColor: AppColors.border,
                  onTap: () => onNavigate('/products?status=ACTIVE'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _DonutTile(
                  title: 'Brands',
                  total: brandsSplit.total,
                  active: brandsSplit.active,
                  inactive: brandsSplit.inactive,
                  activeColor: AppColors.gold,
                  inactiveColor: AppColors.border,
                  onTap: () => onNavigate('/reports?tab=BRANDS'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TopBrandsCard extends StatelessWidget {
  const TopBrandsCard({
    super.key,
    required this.brands,
    required this.onBrandTap,
    required this.onViewAllTap,
  });

  final List<TopBrandSalesRow> brands;
  final ValueChanged<String> onBrandTap;
  final VoidCallback onViewAllTap;

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final maxSales = brands.fold<double>(
      1,
      (best, cur) => math.max(best, cur.totalSales),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Top Brands by Sales',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                child: const Text('View All'),
              ),
            ],
          ),
          if (brands.isEmpty)
            Text(
              'Brand revenue breakdown will appear as customer orders complete.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            ...brands.map((brand) {
              final fraction = (brand.totalSales / maxSales).clamp(0.08, 1.0);
              return InkWell(
                onTap: () => onBrandTap(brand.brandName),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              brand.brandName,
                              style: AppTextStyles.labelLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${_inr.format(brand.totalSales)} (${brand.contributionPct.toStringAsFixed(1)}%)',
                            style: AppTextStyles.caption.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 7,
                          color: AppColors.primary,
                          backgroundColor: AppColors.primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class AnalyticsDrilldownSheet extends StatelessWidget {
  const AnalyticsDrilldownSheet({
    super.key,
    required this.target,
    required this.isLoading,
    this.pageData,
    this.error,
    required this.onPageChange,
    required this.onOrderTap,
  });

  final BucketTarget target;
  final bool isLoading;
  final AnalyticsBucketDetailsPage? pageData;
  final String? error;
  final ValueChanged<int> onPageChange;
  final ValueChanged<String> onOrderTap;

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final metricTitle =
        target.metric == 'sales' ? 'Sales Breakdown' : 'Orders Breakdown';
    final items = pageData?.items ?? const <RecentOrderSummary>[];

    return Padding(
      padding: AppSpacing.screenPadding,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$metricTitle · ${target.label}',
                        style: AppTextStyles.titleLarge,
                      ),
                      if (pageData != null)
                        Text(
                          'Orders: ${pageData!.total} · Revenue: ${_inr.format(pageData!.totalRevenue)}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : error != null
                      ? Center(
                          child: Text(
                            error!,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.danger,
                            ),
                          ),
                        )
                      : items.isEmpty
                          ? const Center(
                              child: Text(
                                'No orders recorded in this period bucket.',
                                style: AppTextStyles.bodyMedium,
                              ),
                            )
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const Divider(),
                              itemBuilder: (_, index) {
                                final o = items[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    o.orderNumber,
                                    style: AppTextStyles.labelLarge,
                                  ),
                                  subtitle: Text(
                                    '${o.customerName} · ${o.itemsSummary}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        _inr.format(o.totalAmount),
                                        style: AppTextStyles.labelLarge,
                                      ),
                                      Text(
                                        o.status.replaceAll('_', ' '),
                                        style: AppTextStyles.caption,
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    onOrderTap(o.orderNumber);
                                  },
                                );
                              },
                            ),
            ),
            if (pageData != null && pageData!.totalPages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  TextButton(
                    onPressed: pageData!.page > 1
                        ? () => onPageChange(pageData!.page - 1)
                        : null,
                    child: const Text('Previous'),
                  ),
                  Text(
                    'Page ${pageData!.page} of ${pageData!.totalPages}',
                    style: AppTextStyles.caption,
                  ),
                  TextButton(
                    onPressed: pageData!.page < pageData!.totalPages
                        ? () => onPageChange(pageData!.page + 1)
                        : null,
                    child: const Text('Next'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _GranularityRow extends StatelessWidget {
  const _GranularityRow({
    required this.selected,
    required this.hasCustomRange,
    required this.onGranularitySelected,
    required this.onCustomTap,
    required this.onClearCustom,
    this.customRangeLabel,
  });

  final AnalyticsGranularity selected;
  final bool hasCustomRange;
  final String? customRangeLabel;
  final ValueChanged<AnalyticsGranularity> onGranularitySelected;
  final VoidCallback onCustomTap;
  final VoidCallback onClearCustom;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        ...AnalyticsGranularity.values.map((g) {
          final active = !hasCustomRange && selected == g;
          return ChoiceChip(
            label: Text(g.shortLabel),
            selected: active,
            visualDensity: VisualDensity.compact,
            selectedColor: AppColors.primarySoft,
            labelStyle: AppTextStyles.caption.copyWith(
              color: active ? AppColors.primary : AppColors.textSecondary,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
            onSelected: (_) => onGranularitySelected(g),
          );
        }),
        ActionChip(
          avatar: const Icon(Icons.date_range_outlined, size: 15),
          label: Text(
            hasCustomRange ? (customRangeLabel ?? 'Custom') : 'Custom',
          ),
          visualDensity: VisualDensity.compact,
          onPressed: onCustomTap,
        ),
        if (hasCustomRange)
          ActionChip(
            label: const Text('Reset'),
            visualDensity: VisualDensity.compact,
            onPressed: onClearCustom,
          ),
      ],
    );
  }
}

class _DonutTile extends StatelessWidget {
  const _DonutTile({
    required this.title,
    required this.total,
    required this.active,
    required this.inactive,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final String title;
  final int total;
  final int active;
  final int inactive;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeFraction = total > 0 ? (active / total).clamp(0.0, 1.0) : 0.0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Column(
          children: <Widget>[
            SizedBox(
              width: 96,
              height: 96,
              child: CustomPaint(
                painter: _RingDonutPainter(
                  fraction: activeFraction,
                  activeColor: activeColor,
                  inactiveColor: inactiveColor,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '$total',
                        style: AppTextStyles.titleLarge.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(title, style: AppTextStyles.caption),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Active: $active · Inactive: $inactive',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingDonutPainter extends CustomPainter {
  const _RingDonutPainter({
    required this.fraction,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double fraction;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, 2 * math.pi, false, bgPaint);

    if (fraction > 0) {
      final fgPaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        fraction * 2 * math.pi,
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingDonutPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.activeColor != activeColor;
  }
}

class _SalesAreaChartPainter extends CustomPainter {
  const _SalesAreaChartPainter({required this.series});

  final List<SalesSeriesBucket> series;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;

    final maxVal = series.fold<double>(
      1000,
      (best, cur) => math.max(best, cur.revenue),
    );
    const padV = 12.0;
    const padH = 10.0;
    final plotW = size.width - padH * 2;
    final plotH = size.height - padV * 2;

    final points = List<Offset>.generate(series.length, (i) {
      final x = series.length == 1
          ? padH + plotW / 2
          : padH + (i / (series.length - 1)) * plotW;
      final ratio = (series[i].revenue / maxVal).clamp(0.0, 1.0);
      final y = padV + plotH - ratio * plotH;
      return Offset(x, y);
    });

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = padV + (plotH * i / 2);
      canvas.drawLine(Offset(padH, y), Offset(size.width - padH, y), gridPaint);
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(points.last.dx, padV + plotH)
      ..lineTo(points.first.dx, padV + plotH)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AppColors.primary.withValues(alpha: 0.28),
          AppColors.primary.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    final dotFill = Paint()..color = AppColors.gold;
    final dotStroke = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final pt in points) {
      canvas.drawCircle(pt, 4.2, dotFill);
      canvas.drawCircle(pt, 4.2, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SalesAreaChartPainter oldDelegate) {
    return oldDelegate.series != series;
  }
}
