import 'package:flutter/material.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/filter_entities.dart';

/// Modal bottom sheet exposing backend-supported sorting modes with radio selection.
class SortBottomSheet extends StatelessWidget {
  final CatalogSortOption selectedOption;
  final ValueChanged<CatalogSortOption> onSelect;

  const SortBottomSheet({
    super.key,
    required this.selectedOption,
    required this.onSelect,
  });

  static Future<void> show(
    BuildContext context, {
    required CatalogSortOption selectedOption,
    required ValueChanged<CatalogSortOption> onSelect,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SortBottomSheet(
        selectedOption: selectedOption,
        onSelect: onSelect,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      key: const Key('sort_bottom_sheet_root'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.swap_vert_rounded,
                  color: AppColors.brandBlue800,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Sort By',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                if (selectedOption != CatalogSortOption.relevance)
                  TextButton(
                    key: const Key('sort_reset_relevance'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onSelect(CatalogSortOption.relevance);
                    },
                    child: const Text('Reset'),
                  ),
                IconButton(
                  tooltip: 'Close Sort',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.xs),
            for (final option in CatalogSortOption.values)
              InkWell(
                key: Key('sort_option_${option.apiValue}'),
                borderRadius: AppRadius.mdAll,
                onTap: () {
                  Navigator.of(context).pop();
                  onSelect(option);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: option == selectedOption
                        ? AppColors.brandBlue50
                        : Colors.transparent,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        option == selectedOption
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: option == selectedOption
                            ? AppColors.brandBlue800
                            : AppColors.textMuted,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          option.label,
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: option == selectedOption
                                        ? AppColors.brandBlue900
                                        : AppColors.textPrimary,
                                    fontWeight: option == selectedOption
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                        ),
                      ),
                      if (option == selectedOption)
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: AppColors.brandOrange600,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
