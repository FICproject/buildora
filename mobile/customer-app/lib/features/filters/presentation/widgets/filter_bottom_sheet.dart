import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/filter_entities.dart';

/// Draggable/modal bottom sheet dynamically driven by Admin-configured filter metadata.
/// Preserves draft changes locally until the customer presses "Apply Filters".
class FilterBottomSheet extends StatefulWidget {
  final ActiveCatalogFilters initialFilters;
  final FilterConfigurationResult? filterConfig;
  final bool isLoadingFilters;
  final String? filtersError;
  final VoidCallback? onRetryLoadFilters;
  final ValueChanged<ActiveCatalogFilters> onApply;

  const FilterBottomSheet({
    super.key,
    required this.initialFilters,
    required this.filterConfig,
    this.isLoadingFilters = false,
    this.filtersError,
    this.onRetryLoadFilters,
    required this.onApply,
  });

  static Future<void> show(
    BuildContext context, {
    required ActiveCatalogFilters initialFilters,
    required FilterConfigurationResult? filterConfig,
    bool isLoadingFilters = false,
    String? filtersError,
    VoidCallback? onRetryLoadFilters,
    required ValueChanged<ActiveCatalogFilters> onApply,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: FilterBottomSheet(
          initialFilters: initialFilters,
          filterConfig: filterConfig,
          isLoadingFilters: isLoadingFilters,
          filtersError: filtersError,
          onRetryLoadFilters: onRetryLoadFilters,
          onApply: onApply,
        ),
      ),
    );
  }

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  late ActiveCatalogFilters _draft;
  late TextEditingController _minPriceCtrl;
  late TextEditingController _maxPriceCtrl;
  final Map<String, String> _optionSearch = {};
  final Set<String> _expandedSections = {'availability', 'price', 'brand'};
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
    final dims = widget.filterConfig?.optionDimensions ?? const [];
    for (final dim in dims.take(4)) {
      _expandedSections.add(dim.id);
    }
  }

  @override
  void dispose() {
    _minPriceCtrl.dispose();
    _maxPriceCtrl.dispose();
    super.dispose();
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
      setState(() => _priceError = 'Enter valid numeric prices.');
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
      setState(() => _priceError = err);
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

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final config = widget.filterConfig;
    final optionDims = config?.optionDimensions ?? const [];
    final priceDim = config?.priceDimension;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Column(
        key: const Key('filter_bottom_sheet_root'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.tune_rounded,
                  color: AppColors.brandBlue800,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Filters',
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      if (_draft.activeFilterCount > 0) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brandOrange500,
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
                if (_draft.hasAnyFilter)
                  TextButton(
                    key: const Key('filter_sheet_clear_all'),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _clearAllDraft,
                    child: const Text('Clear All'),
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
          Expanded(
            child: _buildContent(optionDims, priceDim),
          ),
          const Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: BuildoraOutlinedButton(
                    label: 'Reset',
                    onPressed: _draft.hasAnyFilter ? _clearAllDraft : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 2,
                  child: BuildoraPrimaryButton(
                    key: const Key('filter_sheet_apply'),
                    label: _draft.activeFilterCount > 0
                        ? 'Apply Filters (${_draft.activeFilterCount})'
                        : 'Apply Filters',
                    onPressed: _handleApply,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    List<DynamicFilterDimension> optionDims,
    DynamicFilterDimension? priceDim,
  ) {
    if (widget.isLoadingFilters && widget.filterConfig == null) {
      return const BuildoraLoadingIndicator(
          label: 'Loading category filters...');
    }

    if (widget.filtersError != null && widget.filterConfig == null) {
      return BuildoraErrorState(
        message: 'Could not load dynamic filters right now.',
        onRetry: widget.onRetryLoadFilters ?? () {},
      );
    }

    return ListView(
      key: const Key('filter_sheet_listview'),
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _buildAvailabilitySection(),
        if (priceDim != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _buildPriceSection(priceDim),
        ],
        if (optionDims.isEmpty && priceDim == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: BuildoraEmptyState(
              icon: Icons.filter_list_off_rounded,
              title: 'No Category Filters Configured',
              subtitle:
                  'Only standard availability controls apply to the current selection.',
            ),
          ),
        for (final dim in optionDims) ...[
          const SizedBox(height: AppSpacing.sm),
          _buildDynamicOptionDimension(dim),
        ],
      ],
    );
  }

  Widget _buildAvailabilitySection() {
    final isExpanded = _expandedSections.contains('availability');
    return _AccordionSection(
      title: 'Availability & Speed',
      activeCount: (_draft.inStockOnly ? 1 : 0) + (_draft.asapOnly ? 1 : 0),
      expanded: isExpanded,
      onToggleExpand: () => setState(() {
        isExpanded
            ? _expandedSections.remove('availability')
            : _expandedSections.add('availability');
      }),
      child: Column(
        children: [
          CheckboxListTile(
            key: const Key('filter_toggle_instock'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _draft.inStockOnly,
            activeColor: AppColors.brandBlue800,
            title: const Text('In-Stock Only'),
            onChanged: (v) => setState(
                () => _draft = _draft.copyWith(inStockOnly: v ?? false)),
          ),
          CheckboxListTile(
            key: const Key('filter_toggle_asap60'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _draft.asapOnly,
            activeColor: AppColors.brandOrange600,
            title: const Text('60-Minute Express Delivery'),
            onChanged: (v) =>
                setState(() => _draft = _draft.copyWith(asapOnly: v ?? false)),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceSection(DynamicFilterDimension priceDim) {
    final isExpanded = _expandedSections.contains('price');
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

    return _AccordionSection(
      title: priceDim.name,
      activeCount: (_draft.minPrice != null || _draft.maxPrice != null) ? 1 : 0,
      expanded: isExpanded,
      onToggleExpand: () => setState(() {
        isExpanded
            ? _expandedSections.remove('price')
            : _expandedSections.add('price');
      }),
      onResetSection: (_draft.minPrice != null || _draft.maxPrice != null)
          ? () => _syncPriceDraft(clearInputs: true)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasSlider) ...[
            RangeSlider(
              key: const Key('filter_price_slider'),
              min: bMin,
              max: bMax,
              values: RangeValues(sliderStart.toDouble(), sliderEnd.toDouble()),
              activeColor: AppColors.brandBlue700,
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
            const SizedBox(height: AppSpacing.sm),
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
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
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
            const SizedBox(height: 6),
            Text(
              _priceError!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: () => _syncPriceDraft(clearInputs: true),
                  child: const Text('Reset Price'),
                ),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
                  ),
                  onPressed: _syncPriceDraft,
                  child: const Text('Set Range'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicOptionDimension(DynamicFilterDimension dim) {
    final isExpanded = _expandedSections.contains(dim.id);
    final selected = _selectedValuesForDimension(dim);
    final search = (_optionSearch[dim.id] ?? '').trim().toLowerCase();
    final visibleOptions = search.isEmpty
        ? dim.options
        : dim.options
            .where((o) => o.label.toLowerCase().contains(search))
            .toList(growable: false);

    return _AccordionSection(
      title: dim.name,
      subtitle: dim.isSingleSelect ? 'Single select' : null,
      activeCount: selected.length,
      expanded: isExpanded,
      onToggleExpand: () => setState(() {
        isExpanded
            ? _expandedSections.remove(dim.id)
            : _expandedSections.add(dim.id);
      }),
      onResetSection:
          selected.isNotEmpty ? () => _resetSingleDimension(dim) : null,
      child: Column(
        children: [
          if (dim.options.length >= 5) ...[
            TextField(
              decoration: InputDecoration(
                hintText: 'Search ${dim.name}...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.smAll),
              ),
              onChanged: (v) => setState(() => _optionSearch[dim.id] = v),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          for (final opt in visibleOptions)
            _buildOptionRow(
              dim: dim,
              option: opt,
              isSelected: selected.any(
                (v) => v.toLowerCase() == opt.value.toLowerCase(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOptionRow({
    required DynamicFilterDimension dim,
    required FilterOptionItem option,
    required bool isSelected,
  }) {
    final labelText = option.displayText(showCount: option.count != null);
    if (dim.isSingleSelect) {
      return InkWell(
        key: Key('filter_radio_${dim.id}_${option.value}'),
        onTap: () => _toggleOption(dim, option.value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color:
                    isSelected ? AppColors.brandBlue800 : AppColors.textMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  labelText,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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

    return CheckboxListTile(
      key: Key('filter_opt_${dim.id}_${option.value}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: isSelected,
      activeColor: AppColors.brandBlue800,
      title: Text(
        labelText,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
      ),
      onChanged: (_) => _toggleOption(dim, option.value),
    );
  }
}

class _AccordionSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int activeCount;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback? onResetSection;
  final Widget child;

  const _AccordionSection({
    required this.title,
    this.subtitle,
    required this.activeCount,
    required this.expanded,
    required this.onToggleExpand,
    this.onResetSection,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggleExpand,
            borderRadius: AppRadius.mdAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (activeCount > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandBlue50,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$activeCount',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: AppColors.brandBlue800,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ),
                  if (onResetSection != null)
                    TextButton(
                      onPressed: onResetSection,
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Reset'),
                    ),
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: child,
            ),
          ],
        ],
      ),
    );
  }
}
