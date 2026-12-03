import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/models/reports_models.dart';

final NumberFormat _inrFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String formatReportInr(double value) => _inrFmt.format(value.round());

class ReportKpiTile extends StatelessWidget {
  const ReportKpiTile({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.accentColor = AppColors.primary,
    this.badgeText,
    this.badgeTone,
  });

  final String label;
  final String value;
  final String? subtitle;
  final Color accentColor;
  final String? badgeText;
  final Color? badgeTone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (badgeText != null && badgeText!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (badgeTone ?? AppColors.primary)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText!,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeTone ?? AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleLarge.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class SalesTrendLineChart extends StatelessWidget {
  const SalesTrendLineChart({
    super.key,
    required this.points,
    this.title = 'Sales Trend',
    this.subtitle = 'Taxable vendor sales over time (INR)',
  });

  final List<SalesBucketPoint> points;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(
      0,
      (best, p) => math.max(best, p.sales),
    );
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
                      title,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (points.isNotEmpty)
                Text(
                  'Peak: ${formatReportInr(maxVal)}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (points.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: Text(
                  'No sales points recorded in this period.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            )
          else ...<Widget>[
            SizedBox(
              height: 150,
              width: double.infinity,
              child: CustomPaint(
                painter: _SalesLinePainter(points: points),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 50,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: points.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final p = points[idx];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${p.label} · ${p.orders} ord',
                          style: AppTextStyles.caption.copyWith(fontSize: 10),
                        ),
                        Text(
                          formatReportInr(p.sales),
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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

class _SalesLinePainter extends CustomPainter {
  _SalesLinePainter({required this.points});

  final List<SalesBucketPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final maxY = points.fold<double>(
      1,
      (m, e) => math.max(m, e.sales),
    );
    const padV = 12.0;
    const padH = 10.0;
    final usableW = math.max(1.0, size.width - padH * 2);
    final usableH = math.max(1.0, size.height - padV * 2);

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = padV + usableH * (i / 2);
      canvas.drawLine(Offset(padH, y), Offset(size.width - padH, y), gridPaint);
    }

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? padH + usableW / 2
          : padH + usableW * (i / (points.length - 1));
      final norm = maxY <= 0 ? 0.0 : (points[i].sales / maxY).clamp(0.0, 1.0);
      final y = padV + usableH * (1 - norm);
      coords.add(Offset(x, y));
    }

    final areaPath = Path()
      ..moveTo(coords.first.dx, padV + usableH)
      ..lineTo(coords.first.dx, coords.first.dy);
    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      areaPath.lineTo(coords[i].dx, coords[i].dy);
      linePath.lineTo(coords[i].dx, coords[i].dy);
    }
    areaPath
      ..lineTo(coords.last.dx, padV + usableH)
      ..close();

    final fillPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(areaPath, fillPaint);
    if (coords.length > 1) {
      canvas.drawPath(linePath, linePaint);
    }

    final dotPaint = Paint()..color = AppColors.gold;
    final borderPaint = Paint()..color = AppColors.primary;
    for (final c in coords) {
      canvas.drawCircle(c, 5, borderPaint);
      canvas.drawCircle(c, 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SalesLinePainter oldDelegate) =>
      oldDelegate.points != points;
}

class ChartSegmentData {
  const ChartSegmentData({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

class OrderStatusDonutChart extends StatelessWidget {
  const OrderStatusDonutChart({
    super.key,
    required this.title,
    required this.segments,
  });

  final String title;
  final List<ChartSegmentData> segments;

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (s, e) => s + e.value);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          if (total == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(
                child: Text(
                  'No distribution records in this reporting window.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            )
          else
            Row(
              children: <Widget>[
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      CustomPaint(
                        size: const Size(112, 112),
                        painter: _DonutPainter(
                          segments: segments,
                          total: total,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '$total',
                            style: AppTextStyles.titleLarge.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Total',
                            style: AppTextStyles.caption.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    children: segments.map((s) {
                      final pct =
                          total > 0 ? ((s.value / total) * 100).round() : 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: s.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.label,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${s.value} ($pct%)',
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments, required this.total});

  final List<ChartSegmentData> segments;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    var startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = (seg.value / total) * math.pi * 2;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.segments != segments || oldDelegate.total != total;
}

class ProductSalesBarChart extends StatelessWidget {
  const ProductSalesBarChart({
    super.key,
    required this.products,
    this.sortByUnits = false,
  });

  final List<ProductPerformanceRow> products;
  final bool sortByUnits;

  @override
  Widget build(BuildContext context) {
    final top = products.take(6).toList();
    final maxMetric = top.fold<double>(
      1,
      (m, p) => math.max(
        m,
        sortByUnits ? p.unitsSold.toDouble() : p.salesAmount,
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            sortByUnits
                ? 'Top Products by Units Sold'
                : 'Top Products by Sales Amount',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          if (top.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  'No product sales recorded in this period.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            )
          else
            ...top.map((p) {
              final val = sortByUnits ? p.unitsSold.toDouble() : p.salesAmount;
              final fraction =
                  maxMetric > 0 ? (val / maxMetric).clamp(0.05, 1.0) : 0.05;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          sortByUnits
                              ? '${p.unitsSold} units (${formatReportInr(p.salesAmount)})'
                              : '${formatReportInr(p.salesAmount)} (${p.unitsSold} units)',
                          style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 8,
                        color: AppColors.primary,
                        backgroundColor: AppColors.primarySoft,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class FinancialBreakdownChart extends StatelessWidget {
  const FinancialBreakdownChart({
    super.key,
    required this.grossSales,
    required this.commission,
    required this.tds,
    required this.refunds,
    required this.eligibleEarnings,
  });

  final double grossSales;
  final double commission;
  final double tds;
  final double refunds;
  final double eligibleEarnings;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, double, Color)>[
      ('Taxable Gross Sales', grossSales, AppColors.primary),
      ('Platform Commission', commission, AppColors.warning),
      ('TDS Withheld', tds, AppColors.info),
      ('Refund Deductions', refunds, AppColors.danger),
      ('Eligible Earnings', eligibleEarnings, AppColors.success),
    ];
    final maxVal = rows.fold<double>(
      1,
      (m, r) => math.max(m, r.$2),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Revenue vs Deductions Breakdown',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          ...rows.map((r) {
            final frac = maxVal > 0 ? (r.$2 / maxVal).clamp(0.02, 1.0) : 0.02;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(r.$1, style: AppTextStyles.caption),
                      Text(
                        formatReportInr(r.$2),
                        style: AppTextStyles.labelMedium.copyWith(
                          color: r.$3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: r.$2 <= 0 ? 0 : frac,
                      minHeight: 7,
                      color: r.$3,
                      backgroundColor: AppColors.surfaceSubtle,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class ReportPaginationBar extends StatelessWidget {
  const ReportPaginationBar({
    super.key,
    required this.page,
    required this.totalPages,
    required this.totalItems,
    required this.isLoadingMore,
    required this.onLoadMore,
  });

  final int page;
  final int totalPages;
  final int totalItems;
  final bool isLoadingMore;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (totalItems == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            'Page $page of $totalPages · $totalItems records',
            style: AppTextStyles.caption,
          ),
          if (page < totalPages)
            OutlinedButton.icon(
              onPressed: isLoadingMore ? null : onLoadMore,
              icon: isLoadingMore
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded, size: 18),
              label: const Text('Load More'),
            ),
        ],
      ),
    );
  }
}
