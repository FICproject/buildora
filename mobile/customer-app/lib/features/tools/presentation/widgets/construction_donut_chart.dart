import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/construction_calculator_engine.dart';

/// Interactive Cost Distribution Donut Chart matching `HomeConstructionCalculatorPage.tsx`.
class ConstructionDonutChart extends StatefulWidget {
  final ConstructionEstimateResult estimate;

  const ConstructionDonutChart({super.key, required this.estimate});

  @override
  State<ConstructionDonutChart> createState() => _ConstructionDonutChartState();
}

class _ConstructionDonutChartState extends State<ConstructionDonutChart> {
  String? _selectedKey;

  @override
  Widget build(BuildContext context) {
    final segments = widget.estimate.chartData;
    ConstructionCostChartSegment? selected;
    if (_selectedKey != null) {
      for (final s in segments) {
        if (s.key == _selectedKey) {
          selected = s;
          break;
        }
      }
    }

    return Container(
      key: const Key('calculator_cost_chart_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cost Distribution Breakdown',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tap any category below to inspect its budget share',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: AppColors.brandBlue100),
                ),
                child: Text(
                  '${segments.length} Included',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: SizedBox(
              width: 196,
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(196, 196),
                    painter: _DonutPainter(
                      segments: segments,
                      selectedKey: _selectedKey,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selected != null ? selected.name : 'TOTAL BUILD',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppConstants.formatInr(
                            selected != null
                                ? selected.amount
                                : widget.estimate.totalEstimatedCost,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          selected != null
                              ? '${selected.percentage}% of build'
                              : '${segments.length} Categories',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: selected != null
                                ? AppColors.brandOrange600
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 520 ? 2 : 1;
              const gap = 8.0;
              final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final seg in segments)
                    InkWell(
                      borderRadius: AppRadius.mdAll,
                      onTap: () => setState(() {
                        _selectedKey =
                            _selectedKey == seg.key ? null : seg.key;
                      }),
                      child: Container(
                        width: w,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedKey == seg.key
                              ? AppColors.brandBlue50
                              : AppColors.surfaceSubtle,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(
                            color: _selectedKey == seg.key
                                ? AppColors.brandBlue700
                                : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(seg.colorHex),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                seg.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppConstants.formatInr(seg.amount),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${seg.percentage}%',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ConstructionCostChartSegment> segments;
  final String? selectedKey;

  const _DonutPainter({required this.segments, required this.selectedKey});

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (sum, s) => sum + s.percentage);
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 16;
    double startAngle = -math.pi / 2;

    for (final seg in segments) {
      final sweep = (seg.percentage / total) * (math.pi * 2);
      final isSelected = seg.key == selectedKey;
      final paint = Paint()
        ..color = Color(seg.colorHex)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 24 : 18
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        math.max(0.01, sweep - 0.015),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.segments != segments ||
      oldDelegate.selectedKey != selectedKey;
}
