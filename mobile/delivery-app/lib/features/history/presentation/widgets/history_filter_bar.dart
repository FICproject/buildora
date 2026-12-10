import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/delivery_history_entities.dart';

class HistoryFilterBar extends StatelessWidget {
  final DeliveryHistoryQueryParams query;
  final HistoryCounts? counts;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onClearSearch;
  final ValueChanged<DeliveryHistoryCategory> onCategorySelected;
  final VoidCallback onPickDateRange;
  final VoidCallback onClearDateRange;
  final ValueChanged<DeliveryHistorySort> onSortChanged;
  final VoidCallback onResetAll;

  const HistoryFilterBar({
    super.key,
    required this.query,
    required this.counts,
    required this.searchController,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onClearSearch,
    required this.onCategorySelected,
    required this.onPickDateRange,
    required this.onClearDateRange,
    required this.onSortChanged,
    required this.onResetAll,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('history_search_field'),
            controller: searchController,
            onChanged: onSearchChanged,
            onSubmitted: onSearchSubmitted,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search Order #, delivery ID, vendor, reason...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              suffixIcon: query.search.isNotEmpty
                  ? IconButton(
                      key: const Key('history_clear_search_btn'),
                      tooltip: 'Clear search',
                      onPressed: onClearSearch,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<DeliveryHistoryCategory>(
                      key: const Key('history_status_dropdown'),
                      value: query.status,
                      isExpanded: true,
                      isDense: true,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      items: DeliveryHistoryCategory.values.map((category) {
                        final count = counts?.countFor(category);
                        final label = count == null
                            ? category.label
                            : '${category.label} ($count)';
                        return DropdownMenuItem(
                          value: category,
                          child: Text(label, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) onCategorySelected(val);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<DeliveryHistorySort>(
                      key: const Key('history_sort_dropdown'),
                      value: query.sort,
                      isExpanded: true,
                      isDense: true,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      items: DeliveryHistorySort.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.label, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) onSortChanged(val);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                key: const Key('history_date_filter_btn'),
                onTap: onPickDateRange,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (query.fromDate != null || query.toDate != null)
                        ? AppColors.brandBlue900.withValues(alpha: 0.1)
                        : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (query.fromDate != null || query.toDate != null)
                          ? AppColors.brandBlue900
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Icon(
                    Icons.date_range_outlined,
                    size: 18,
                    color: (query.fromDate != null || query.toDate != null)
                        ? AppColors.brandBlue900
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              if (query.hasActiveFilters) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('history_reset_filters_btn'),
                  tooltip: 'Reset Filters',
                  onPressed: onResetAll,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
