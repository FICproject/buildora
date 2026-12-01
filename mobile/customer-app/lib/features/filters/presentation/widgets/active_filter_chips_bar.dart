import 'package:flutter/material.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/filter_entities.dart';

/// Displays removable applied filter chips plus a Clear All chip above search/listing grids.
class ActiveFilterChipsBar extends StatelessWidget {
  final List<ActiveFilterChipItem> chips;
  final ValueChanged<ActiveFilterChipItem> onRemoveChip;
  final VoidCallback onClearAll;

  const ActiveFilterChipsBar({
    super.key,
    required this.chips,
    required this.onRemoveChip,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) return const SizedBox.shrink();

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
      curve: BuildoraMotion.defaultCurve,
      child: Container(
        color: AppColors.surfaceWhite,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ActionChip(
                  key: const Key('active_chips_clear_all'),
                  label: const Text('Clear All'),
                  avatar: const Icon(
                    Icons.restart_alt_rounded,
                    size: 15,
                    color: AppColors.error,
                  ),
                  side: const BorderSide(color: AppColors.errorBg),
                  backgroundColor: AppColors.errorBg.withValues(alpha: 0.4),
                  labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                  onPressed: onClearAll,
                ),
              ),
              for (final chip in chips)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: InputChip(
                    key: Key('active_chip_${chip.kind.name}_${chip.value}'),
                    label: Text(chip.label),
                    backgroundColor: AppColors.brandBlue50,
                    side: const BorderSide(color: AppColors.brandBlue100),
                    deleteIconColor: AppColors.brandBlue800,
                    labelStyle:
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.brandBlue900,
                              fontWeight: FontWeight.w700,
                            ),
                    onDeleted: () => onRemoveChip(chip),
                    onPressed: () => onRemoveChip(chip),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
