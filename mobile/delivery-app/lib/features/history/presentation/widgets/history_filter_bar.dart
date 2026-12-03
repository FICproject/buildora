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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: DeliveryHistoryCategory.values.map((category) {
                final selected = query.status == category;
                final count = counts?.countFor(category);
                final label = count == null
                    ? category.label
                    : '${category.label} ($count)';
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key(
                        'history_filter_${category.apiValue.toLowerCase()}'),
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => onCategorySelected(category),
                    visualDensity: VisualDensity.compact,
                    selectedColor: AppColors.brandBlue900,
                    backgroundColor: AppColors.surfaceSubtle,
                    side: BorderSide(
                      color: selected
                          ? AppColors.brandBlue900
                          : AppColors.borderLight,
                    ),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: selected
                          ? AppColors.surfaceWhite
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ActionChip(
                key: const Key('history_date_filter_btn'),
                avatar: Icon(
                  Icons.date_range_outlined,
                  size: 16,
                  color: query.fromDate != null || query.toDate != null
                      ? AppColors.brandBlue900
                      : AppColors.textSecondary,
                ),
                label: Text(_dateLabel()),
                onPressed: onPickDateRange,
                visualDensity: VisualDensity.compact,
              ),
              if (query.fromDate != null || query.toDate != null)
                ActionChip(
                  key: const Key('history_clear_date_btn'),
                  label: const Text('Clear Dates'),
                  avatar: const Icon(Icons.close_rounded, size: 15),
                  onPressed: onClearDateRange,
                  visualDensity: VisualDensity.compact,
                ),
              ActionChip(
                key: const Key('history_sort_btn'),
                avatar: const Icon(Icons.swap_vert_rounded, size: 16),
                label: Text(query.sort.label),
                onPressed: () {
                  onSortChanged(
                    query.sort == DeliveryHistorySort.newest
                        ? DeliveryHistorySort.oldest
                        : DeliveryHistorySort.newest,
                  );
                },
                visualDensity: VisualDensity.compact,
              ),
              if (query.hasActiveFilters)
                TextButton(
                  key: const Key('history_reset_filters_btn'),
                  onPressed: onResetAll,
                  child: const Text('Reset All'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _dateLabel() {
    final from = query.fromDate;
    final to = query.toDate;
    if (from == null && to == null) return 'Date Range';
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    if (from != null && to != null) return '${fmt(from)} - ${fmt(to)}';
    if (from != null) return 'From ${fmt(from)}';
    return 'Until ${fmt(to!)}';
  }
}
