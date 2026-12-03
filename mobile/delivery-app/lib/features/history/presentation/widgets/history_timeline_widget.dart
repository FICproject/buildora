import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/delivery_history_entities.dart';
import 'history_summary_card.dart';

class HistoryTimelineWidget extends StatelessWidget {
  final List<HistoryTimelineEntry> events;

  const HistoryTimelineWidget({
    super.key,
    required this.events,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (events.isEmpty) {
      return Text(
        'No status timeline events were recorded for this assignment.',
        style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
      );
    }

    return Column(
      children: List.generate(events.length, (index) {
        final ev = events[index];
        final isLast = index == events.length - 1;
        final dotColor = _statusColor(ev.status);

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.surfaceWhite,
                          width: 2,
                        ),
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: AppColors.borderLight,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ev.title,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatHistoryTimestamp(ev.timestamp),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      if (ev.description != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          ev.description!,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (ev.location != null || ev.actorName != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (ev.location != null) ev.location!,
                            if (ev.actorName != null) 'By ${ev.actorName!}',
                          ].join(' • '),
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Color _statusColor(String status) {
    final upper = status.toUpperCase();
    if (upper.contains('DELIVERED') || upper.contains('COMPLETED')) {
      return AppColors.safetyGreen;
    }
    if (upper.contains('FAIL')) return AppColors.error;
    if (upper.contains('CANCEL')) return AppColors.warning;
    if (upper.contains('REJECT') || upper.contains('EXPIR')) {
      return AppColors.textMuted;
    }
    return AppColors.brandBlue700;
  }
}
