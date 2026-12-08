import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/filter_entities.dart';

enum _FilterGroupKind {
  optionDimension,
  range,
  availability,
  sort,
}

class _FilterGroupTab {
  final String id;
  final String label;
  final _FilterGroupKind kind;
  final DynamicFilterDimension? dimension;
  final int activeCount;

  const _FilterGroupTab({
    required this.id,
    required this.label,
    required this.kind,
    this.dimension,
    this.activeCount = 0,
  });
}

/// Two-column split-pane Filter Bottom Sheet matching BUILDORA 60 mobile design:
/// - Fixed Header ("Filters" + Close X)
/// - Left Column: Vertical list of category-specific filter groups + Price + Delivery & Stock + Sort By
/// - Right Column: Selected group's options (checkboxes, single-select radios, color swatches, searchable lists, numeric price range, toggles)
/// - Fixed Footer: "Clear All" + green "Show Products" CTA
class FilterBottomSheet extends StatefulWidget {
  final ActiveCatalogFilters initialFilters;
  final FilterConfigurationResult? filterConfig;
  final bool isLoadingFilters;
  final String? filtersError;
  final VoidCallback? onRetryLoadFilters;
  final ValueChanged<ActiveCatalogFilters> onApply;
  final bool includeSortGroup;

  const FilterBottomSheet({
    super.key,
    required this.initialFilters,
    required this.filterConfig,
    this.isLoadingFilters = false,
    this.filtersError,
    this.onRetryLoadFilters,
    required this.onApply,
    this.includeSortGroup = false,
  });

  static Future<void> show(
    BuildContext context, {
    required ActiveCatalogFilters initialFilters,
    required FilterConfigurationResult? filterConfig,
    bool isLoadingFilters = false,
    String? filtersError,
    VoidCallback? onRetryLoadFilters,
    required ValueChanged<ActiveCatalogFilters> onApply,
    bool includeSortGroup = false,
  }) {
    final height = MediaQuery.sizeOf(context).height;
    final factor = height < 700 ? 0.86 : 0.78;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: factor,
        child: FilterBottomSheet(
          initialFilters: initialFilters,
          filterConfig: filterConfig,
          isLoadingFilters: isLoadingFilters,
          filtersError: filtersError,
          onRetryLoadFilters: onRetryLoadFilters,
          onApply: onApply,
          includeSortGroup: includeSortGroup,
        ),
      ),
    );
  }

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  static const String _availabilityGroupId = 'availability';
  static const String _sortGroupId = 'sort';
  static const Color _selectedGroupBg = Color(0xFFEAF7ED);

  late ActiveCatalogFilters _draft;
  late TextEditingController _minPriceCtrl;
  late TextEditingController _maxPriceCtrl;
  final Map<String, String> _optionSearch = {};
  final Map<String, TextEditingController> _searchControllers = {};
  late String _selectedGroupId;
  String? _priceError;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilters;
    _minPriceCtrl = TextEditingController(
      text: _draft.minPrice != null ? '${_draft.minPrice!.round()}' : '',
    );
    _maxPriceCtrl = TextEditingController(
      text: _draft.maxPrice != null ? '${_draft.maxPrice!.round()}' : '',
    );
    _selectedGroupId = _resolveInitialGroupId();
  }

  @override
  void didUpdateWidget(covariant FilterBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final groups = _buildGroups();
    if (!groups.any((g) => g.id == _selectedGroupId)) {
      _selectedGroupId =
          groups.isNotEmpty ? groups.first.id : _availabilityGroupId;
    }
  }

  @override
  void dispose() {
    _minPriceCtrl.dispose();
    _maxPriceCtrl.dispose();
    for (final ctrl in _searchControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  String _resolveInitialGroupId() {
    final groups = _buildGroups();
    if (groups.isNotEmpty) return groups.first.id;
    return _availabilityGroupId;
  }

  List<_FilterGroupTab> _buildGroups() {
    final config = widget.filterConfig;
    final optionDims = (config?.optionDimensions ?? const [])
        .where((d) => d.id.toLowerCase() != 'rating')
        .toList(growable: false);
    final priceDim = config?.priceDimension;

    final groups = <_FilterGroupTab>[
      for (final dim in optionDims)
        _FilterGroupTab(
          id: dim.id,
          label: dim.name,
          kind: _FilterGroupKind.optionDimension,
          dimension: dim,
          activeCount: _selectedValuesForDimension(dim).length,
        ),
      if (priceDim != null)
        _FilterGroupTab(
          id: priceDim.id,
          label: priceDim.name,
          kind: _FilterGroupKind.range,
          dimension: priceDim,
          activeCount:
              (_draft.minPrice != null || _draft.maxPrice != null) ? 1 : 0,
        ),
      _FilterGroupTab(
        id: _availabilityGroupId,
        label: 'Delivery & Stock',
        kind: _FilterGroupKind.availability,
        activeCount: (_draft.asapOnly ? 1 : 0) + (_draft.inStockOnly ? 1 : 0),
      ),
      if (widget.includeSortGroup)
        _FilterGroupTab(
          id: _sortGroupId,
          label: 'Sort By',
          kind: _FilterGroupKind.sort,
          activeCount: _draft.sortBy != CatalogSortOption.relevance ? 1 : 0,
        ),
    ];
    return groups;
  }

  List<String> _selectedValuesForDimension(DynamicFilterDimension dim) {
    final key = dim.id.toLowerCase();
    if (key == 'childcategory') return _draft.selectedChildCategories;
    if (key == 'brand') return _draft.selectedBrands;
    if (key == 'subcategory' || key == 'category') {
      return _draft.selectedSubcategories;
    }
    return _draft.specifications[dim.id] ?? const [];
  }

  void _toggleOption(DynamicFilterDimension dim, String optionValue) {
    final current = List<String>.from(_selectedValuesForDimension(dim));
    final alreadySelected =
        current.any((v) => v.toLowerCase() == optionValue.toLowerCase());

    List<String> updated;
    if (dim.isSingleSelect) {
      updated = alreadySelected ? <String>[] : <String>[optionValue];
    } else {
      updated = alreadySelected
          ? current
              .where((v) => v.toLowerCase() != optionValue.toLowerCase())
              .toList()
          : [...current, optionValue];
    }

    setState(() {
      final key = dim.id.toLowerCase();
      if (key == 'childcategory') {
        _draft = _draft.copyWith(selectedChildCategories: updated);
      } else if (key == 'brand') {
        _draft = _draft.copyWith(selectedBrands: updated);
      } else if (key == 'subcategory' || key == 'category') {
        _draft = _draft.copyWith(selectedSubcategories: updated);
      } else {
        final nextSpecs = Map<String, List<String>>.from(_draft.specifications);
        if (updated.isEmpty) {
          nextSpecs.remove(dim.id);
        } else {
          nextSpecs[dim.id] = updated;
        }
        _draft = _draft.copyWith(specifications: nextSpecs);
      }
    });
  }

  void _resetSingleDimension(DynamicFilterDimension dim) {
    setState(() {
      final key = dim.id.toLowerCase();
      if (key == 'childcategory') {
        _draft = _draft.copyWith(selectedChildCategories: const []);
      } else if (key == 'brand') {
        _draft = _draft.copyWith(selectedBrands: const []);
      } else if (key == 'subcategory' || key == 'category') {
        _draft = _draft.copyWith(selectedSubcategories: const []);
      } else {
        final nextSpecs = Map<String, List<String>>.from(_draft.specifications)
          ..remove(dim.id);
        _draft = _draft.copyWith(specifications: nextSpecs);
      }
    });
  }

  void _syncPriceDraft({bool clearInputs = false}) {
    if (clearInputs) {
      _minPriceCtrl.clear();
      _maxPriceCtrl.clear();
      setState(() {
        _priceError = null;
        _draft = _draft.copyWith(clearMinPrice: true, clearMaxPrice: true);
      });
      return;
    }

    final minText = _minPriceCtrl.text.trim();
    final maxText = _maxPriceCtrl.text.trim();
    final minVal = minText.isEmpty ? null : double.tryParse(minText);
    final maxVal = maxText.isEmpty ? null : double.tryParse(maxText);

    if ((minText.isNotEmpty && minVal == null) ||
        (maxText.isNotEmpty && maxVal == null)) {
      setState(() => _priceError = 'Enter valid numeric prices.');
      return;
    }

    final priceDim = widget.filterConfig?.priceDimension;
    final validationMsg = ActiveCatalogFilters.validatePriceRange(
      minVal,
      maxVal,
      boundaryMin: priceDim?.minPriceBoundary,
      boundaryMax: priceDim?.maxPriceBoundary,
    );
    setState(() {
      _priceError = validationMsg;
      if (validationMsg == null) {
        _draft = _draft.copyWith(
          minPrice: minVal,
          maxPrice: maxVal,
          clearMinPrice: minVal == null,
          clearMaxPrice: maxVal == null,
        );
      }
    });
  }

  void _clearAllDraft() {
    _minPriceCtrl.clear();
    _maxPriceCtrl.clear();
    setState(() {
      _priceError = null;
      _draft = _draft.clearAllFilters();
    });
  }

  void _handleApply() {
    final minText = _minPriceCtrl.text.trim();
    final maxText = _maxPriceCtrl.text.trim();
    final minVal = minText.isEmpty ? null : double.tryParse(minText);
    final maxVal = maxText.isEmpty ? null : double.tryParse(maxText);
    if ((minText.isNotEmpty && minVal == null) ||
        (maxText.isNotEmpty && maxVal == null)) {
      setState(() {
        _priceError = 'Enter valid numeric prices.';
        final priceDim = widget.filterConfig?.priceDimension;
        if (priceDim != null) {
          _selectedGroupId = priceDim.id;
        }
      });
      return;
    }

    final priceDim = widget.filterConfig?.priceDimension;
    final err = ActiveCatalogFilters.validatePriceRange(
      minVal,
      maxVal,
      boundaryMin: priceDim?.minPriceBoundary,
      boundaryMax: priceDim?.maxPriceBoundary,
    );
    if (err != null) {
      setState(() {
        _priceError = err;
        if (priceDim != null) {
          _selectedGroupId = priceDim.id;
        }
      });
      return;
    }

    final finalDraft = _draft.copyWith(
      minPrice: minVal,
      maxPrice: maxVal,
      clearMinPrice: minVal == null,
      clearMaxPrice: maxVal == null,
    );
    Navigator.of(context).pop();
    widget.onApply(finalDraft);
  }

  TextEditingController _controllerForSearch(String groupId) {
    return _searchControllers.putIfAbsent(
      groupId,
      () => TextEditingController(text: _optionSearch[groupId] ?? ''),
    );
  }

  bool _isColorDimension(DynamicFilterDimension dim) {
    final idLow = dim.id.toLowerCase();
    final nameLow = dim.name.toLowerCase();
    return idLow.contains('color') ||
        idLow.contains('colour') ||
        nameLow.contains('color') ||
        nameLow.contains('colour');
  }

  Color? _resolveColorSwatch(String rawLabel) {
    final lower = rawLabel.toLowerCase();
    if (lower.contains('white') || lower.contains('ivory')) {
      return const Color(0xFFF8FAFC);
    }
    if (lower.contains('black') || lower.contains('graphite')) {
      return const Color(0xFF1E293B);
    }
    if (lower.contains('grey') ||
        lower.contains('gray') ||
        lower.contains('anthracite') ||
        lower.contains('silver') ||
        lower.contains('chrome') ||
        lower.contains('stainless') ||
        lower.contains('nickel')) {
      return const Color(0xFF94A3B8);
    }
    if (lower.contains('red') || lower.contains('terracotta')) {
      return const Color(0xFFDC2626);
    }
    if (lower.contains('blue')) return const Color(0xFF2563EB);
    if (lower.contains('green')) return const Color(0xFF16A34A);
    if (lower.contains('yellow') ||
        lower.contains('gold') ||
        lower.contains('brass')) {
      return const Color(0xFFEAB308);
    }
    if (lower.contains('orange')) return const Color(0xFFF97316);
    if (lower.contains('brown') ||
        lower.contains('wood') ||
        lower.contains('teak') ||
        lower.contains('beige') ||
        lower.contains('cream')) {
      return const Color(0xFFA16207);
    }
    if (lower.contains('clear') || lower.contains('translucent')) {
      return const Color(0xFFE2E8F0);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final groups = _buildGroups();
    final activeGroup = groups.firstWhere(
      (g) => g.id == _selectedGroupId,
      orElse: () => groups.first,
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: Column(
          key: const Key('filter_bottom_sheet_root'),
          children: [
            // A. Fixed Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Filters',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                                color: AppColors.textPrimary,
                              ),
                        ),
                        if (_draft.activeFilterCount > 0) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.actionGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_draft.activeFilterCount}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('filter_sheet_close'),
                    tooltip: 'Close Filters',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),

            // B + C. Two-Column Split Panel (Left Categories | Right Options)
            Expanded(
              child: _buildSplitBody(groups, activeGroup),
            ),

            const Divider(height: 1, color: AppColors.border),

            // Fixed Bottom Action Bar ("Clear All" | "Show Products")
            Container(
              color: AppColors.surfaceWhite,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm + 2,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('filter_sheet_clear_all'),
                      onPressed: _draft.hasAnyFilter ? _clearAllDraft : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        backgroundColor: AppColors.surfaceWhite,
                        foregroundColor: _draft.hasAnyFilter
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mdAll,
                        ),
                      ),
                      child: const Text(
                        'Clear All',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      key: const Key('filter_sheet_apply'),
                      onPressed: _handleApply,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        backgroundColor: AppColors.actionGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mdAll,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Flexible(
                            child: Text(
                              'Show Products',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          if (_draft.activeFilterCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_draft.activeFilterCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitBody(
    List<_FilterGroupTab> groups,
    _FilterGroupTab activeGroup,
  ) {
    if (widget.isLoadingFilters && widget.filterConfig == null) {
      return const BuildoraLoadingIndicator(
        label: 'Loading category filters...',
      );
    }

    if (widget.filtersError != null && widget.filterConfig == null) {
      return BuildoraErrorState(
        message: 'Could not load dynamic filters right now.',
        onRetry: widget.onRetryLoadFilters ?? () {},
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final leftWidth = (constraints.maxWidth * 0.34).clamp(104.0, 148.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // B. Left Side – Filter Categories
            Container(
              key: const Key('filter_left_group_list'),
              width: leftWidth,
              decoration: const BoxDecoration(
                color: AppColors.surfaceWhite,
                border: Border(
                  right: BorderSide(color: AppColors.border),
                ),
              ),
              child: ListView.separated(
                itemCount: groups.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  thickness: 0.6,
                  color: AppColors.border,
                ),
                itemBuilder: (context, index) {
                  final group = groups[index];
                  final isSelected = group.id == activeGroup.id;
                  return Material(
                    key: Key('filter_group_${group.id}'),
                    color: isSelected
                        ? _selectedGroupBg
                        : AppColors.surfaceWhite,
                    child: InkWell(
                      onTap: () => setState(() => _selectedGroupId = group.id),
                      child: Stack(
                        children: [
                          if (isSelected)
                            Positioned(
                              top: 0,
                              bottom: 0,
                              left: 0,
                              child: Container(
                                width: 3.5,
                                color: AppColors.actionGreen,
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    group.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? AppColors.textPrimary
                                              : AppColors.textSecondary,
                                        ),
                                  ),
                                ),
                                if (group.activeCount > 0) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    width: 18,
                                    height: 18,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.actionGreen
                                          : AppColors.brandBlue50,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${group.activeCount}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : AppColors.brandBlue800,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // C. Right Side – Filter Options
            Expanded(
              child: Container(
                key: const Key('filter_right_options_pane'),
                color: AppColors.surfaceWhite,
                child: _buildRightOptionsPane(activeGroup),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRightOptionsPane(_FilterGroupTab group) {
    switch (group.kind) {
      case _FilterGroupKind.optionDimension:
        return _buildOptionDimensionPane(group.dimension!);
      case _FilterGroupKind.range:
        return _buildPriceRangePane(group.dimension!);
      case _FilterGroupKind.availability:
        return _buildAvailabilityPane();
      case _FilterGroupKind.sort:
        return _buildSortPane();
    }
  }

  Widget _buildOptionDimensionPane(DynamicFilterDimension dim) {
    final selected = _selectedValuesForDimension(dim);
    final rawSearch = _optionSearch[dim.id] ?? '';
    final search = rawSearch.trim().toLowerCase();
    final visibleOptions = search.isEmpty
        ? dim.options
        : dim.options
            .where((o) => o.label.toLowerCase().contains(search))
            .toList(growable: false);
    final isColorGroup = _isColorDimension(dim);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dim.options.length >= 5 || dim.isSingleSelect || selected.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dim.isSingleSelect || selected.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        dim.isSingleSelect ? 'Choose one' : '${selected.length} selected',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (selected.isNotEmpty)
                        TextButton(
                          onPressed: () => _resetSingleDimension(dim),
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (dim.options.length >= 5) ...[
                  const SizedBox(height: 6),
                  TextField(
                    key: Key('filter_search_${dim.id}'),
                    controller: _controllerForSearch(dim.id),
                    decoration: InputDecoration(
                      hintText: 'Search ${dim.name}...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: rawSearch.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () {
                                _controllerForSearch(dim.id).clear();
                                setState(() => _optionSearch[dim.id] = '');
                              },
                            )
                          : null,
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.surfaceSubtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.smAll,
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadius.smAll,
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                    onChanged: (v) => setState(() => _optionSearch[dim.id] = v),
                  ),
                ],
              ],
            ),
          ),
        Expanded(
          child: visibleOptions.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'No matching options found',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                    ),
                  ),
                )
              : ListView.builder(
                  key: const Key('filter_sheet_listview'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  itemCount: visibleOptions.length,
                  itemBuilder: (context, idx) {
                    final opt = visibleOptions[idx];
                    final isSelected = selected.any(
                      (v) => v.toLowerCase() == opt.value.toLowerCase(),
                    );
                    return _buildOptionRow(
                      dim: dim,
                      option: opt,
                      isSelected: isSelected,
                      swatchColor: isColorGroup
                          ? _resolveColorSwatch(opt.label)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildOptionRow({
    required DynamicFilterDimension dim,
    required FilterOptionItem option,
    required bool isSelected,
    Color? swatchColor,
  }) {
    final labelText = option.displayText(showCount: option.count != null);
    final isSingle = dim.isSingleSelect;

    return InkWell(
      key: Key(
        isSingle
            ? 'filter_radio_${dim.id}_${option.value}'
            : 'filter_opt_${dim.id}_${option.value}',
      ),
      borderRadius: AppRadius.smAll,
      onTap: () => _toggleOption(dim, option.value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          children: [
            if (isSingle)
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: isSelected
                    ? AppColors.actionGreen
                    : AppColors.textMuted,
              )
            else
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.actionGreen
                      : AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.actionGreen
                        : const Color(0xFFCBD5E1),
                    width: 1.5,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            if (swatchColor != null) ...[
              const SizedBox(width: 10),
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: swatchColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.border,
                    width: 1,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                labelText,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      color: AppColors.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceRangePane(DynamicFilterDimension priceDim) {
    final bMin = priceDim.minPriceBoundary;
    final bMax = priceDim.maxPriceBoundary;
    final hasSlider = bMin != null && bMax != null && bMax > bMin;

    final sliderStart = (_draft.minPrice ?? bMin ?? 0).clamp(
      bMin ?? 0,
      bMax ?? 100000,
    );
    final sliderEnd = (_draft.maxPrice ?? bMax ?? 100000).clamp(
      sliderStart,
      bMax ?? 100000,
    );

    return ListView(
      key: const Key('filter_sheet_listview'),
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'Select Price Range',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (hasSlider) ...[
          RangeSlider(
            key: const Key('filter_price_slider'),
            min: bMin,
            max: bMax,
            values: RangeValues(sliderStart.toDouble(), sliderEnd.toDouble()),
            activeColor: AppColors.actionGreen,
            onChanged: (values) {
              _minPriceCtrl.text = '${values.start.round()}';
              _maxPriceCtrl.text = '${values.end.round()}';
              setState(() {
                _priceError = null;
                _draft = _draft.copyWith(
                  minPrice: values.start.roundToDouble(),
                  maxPrice: values.end.roundToDouble(),
                );
              });
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Min ₹${bMin.round()}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Text(
                'Max ₹${bMax.round()}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('filter_min_price_input'),
                controller: _minPriceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Min (₹)',
                  hintText: bMin != null ? '${bMin.round()}' : '0',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.smAll),
                ),
                onChanged: (_) => _syncPriceDraft(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text('–'),
            ),
            Expanded(
              child: TextField(
                key: const Key('filter_max_price_input'),
                controller: _maxPriceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Max (₹)',
                  hintText: bMax != null ? '${bMax.round()}' : 'Any',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.smAll),
                ),
                onChanged: (_) => _syncPriceDraft(),
              ),
            ),
          ],
        ),
        if (_priceError != null) ...[
          const SizedBox(height: 8),
          Text(
            _priceError!,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => _syncPriceDraft(clearInputs: true),
            child: const Text('Reset Price'),
          ),
        ),
      ],
    );
  }

  Widget _buildAvailabilityPane() {
    return ListView(
      key: const Key('filter_sheet_listview'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      children: [
        _buildToggleOptionRow(
          tileKey: const Key('filter_toggle_instock'),
          label: 'In-Stock Only',
          subtitle: 'Show materials ready for dispatch',
          value: _draft.inStockOnly,
          onTap: () => setState(
            () => _draft = _draft.copyWith(inStockOnly: !_draft.inStockOnly),
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        _buildToggleOptionRow(
          tileKey: const Key('filter_toggle_asap60'),
          label: '60-Minute Express Delivery',
          subtitle: 'Deliverable within 60 mins',
          value: _draft.asapOnly,
          onTap: () => setState(
            () => _draft = _draft.copyWith(asapOnly: !_draft.asapOnly),
          ),
        ),
      ],
    );
  }

  Widget _buildToggleOptionRow({
    required Key tileKey,
    required String label,
    required String subtitle,
    required bool value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: tileKey,
      onTap: onTap,
      borderRadius: AppRadius.smAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: value ? AppColors.actionGreen : AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: value
                      ? AppColors.actionGreen
                      : const Color(0xFFCBD5E1),
                  width: 1.5,
                ),
              ),
              child: value
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13.5,
                          fontWeight: value ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortPane() {
    return ListView.separated(
      key: const Key('filter_sheet_listview'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      itemCount: CatalogSortOption.values.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 0.6,
        color: AppColors.border,
      ),
      itemBuilder: (context, index) {
        final opt = CatalogSortOption.values[index];
        final isSelected = _draft.sortBy == opt;
        return InkWell(
          key: Key('filter_sort_${opt.apiValue}'),
          onTap: () => setState(
            () => _draft = _draft.copyWith(sortBy: opt),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
            child: Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: isSelected
                      ? AppColors.actionGreen
                      : AppColors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    opt.label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
