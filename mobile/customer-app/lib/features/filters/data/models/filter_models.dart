import '../../domain/entities/filter_entities.dart';

/// Parses `/api/v1/filters` payload into mobile [FilterConfigurationResult],
/// honoring configured sortOrder, selectionMode (`SINGLE`/`MULTI`), and real backend counts.
class FilterConfigurationModel {
  FilterConfigurationModel._();

  static FilterConfigurationResult fromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAt,
  }) {
    final configOrderMap = <String, int>{};
    final configModeMap = <String, FilterSelectionMode>{};

    final rawConfigs = json['filterConfigs'];
    if (rawConfigs is List) {
      for (final cfg in rawConfigs) {
        if (cfg is! Map<String, dynamic>) continue;
        if (cfg['isActive'] == false || cfg['showInCustomer'] == false) {
          continue;
        }
        final key = (cfg['fieldKey'] ?? cfg['id'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        if (key.isEmpty) continue;
        final order = (cfg['sortOrder'] as num?)?.toInt() ?? 9999;
        configOrderMap[key] = order;

        final rawMode =
            (cfg['selectionMode'] ?? '').toString().trim().toUpperCase();
        configModeMap[key] = rawMode == 'SINGLE'
            ? FilterSelectionMode.single
            : FilterSelectionMode.multi;
      }
    }

    final parsedDimensions = <DynamicFilterDimension>[];
    final seenDimIds = <String>{};
    final rawAvailable = json['availableFilters'];
    if (rawAvailable is List) {
      for (var idx = 0; idx < rawAvailable.length; idx++) {
        final rawDim = rawAvailable[idx];
        if (rawDim is! Map<String, dynamic>) continue;

        final id = (rawDim['id'] ?? '').toString().trim();
        final name =
            (rawDim['name'] ?? rawDim['label'] ?? id).toString().trim();
        if (id.isEmpty || name.isEmpty) continue;
        if (id.toLowerCase() == 'rating') continue;
        if (!seenDimIds.add(id.toLowerCase())) continue;

        final rawType = (rawDim['type'] ?? 'checkbox').toString().toLowerCase();
        final type = (rawType == 'range' || id.toLowerCase() == 'price')
            ? FilterDimensionType.range
            : FilterDimensionType.checkbox;

        final rawMode =
            (rawDim['selectionMode'] ?? '').toString().trim().toUpperCase();
        final selectionMode = rawMode == 'SINGLE'
            ? FilterSelectionMode.single
            : (rawMode == 'MULTI'
                ? FilterSelectionMode.multi
                : (configModeMap[id.toLowerCase()] ??
                    FilterSelectionMode.multi));

        final options = <FilterOptionItem>[];
        final seenOptionVals = <String>{};
        final rawOpts = rawDim['options'];
        if (rawOpts is List) {
          for (final opt in rawOpts) {
            if (opt is Map<String, dynamic>) {
              final value = (opt['value'] ?? '').toString().trim();
              final label = (opt['label'] ?? value).toString().trim();
              if (value.isEmpty || !seenOptionVals.add(value.toLowerCase())) {
                continue;
              }
              final count = (opt['count'] as num?)?.toInt();
              options.add(
                FilterOptionItem(
                  value: value,
                  label: label,
                  count: (count != null && count >= 0) ? count : null,
                ),
              );
            }
          }
        }

        // Do not emit empty non-range filter dimensions.
        if (type != FilterDimensionType.range && options.isEmpty) {
          continue;
        }

        final minPrice = (rawDim['minPrice'] as num?)?.toDouble();
        final maxPrice = (rawDim['maxPrice'] as num?)?.toDouble();

        final order = configOrderMap[id.toLowerCase()] ?? idx;
        parsedDimensions.add(
          DynamicFilterDimension(
            id: id,
            name: name,
            type: type,
            selectionMode: selectionMode,
            options: options,
            minPriceBoundary: minPrice,
            maxPriceBoundary: maxPrice,
            sortOrder: order,
          ),
        );
      }
    }

    parsedDimensions.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    return FilterConfigurationResult(
      dimensions: parsedDimensions,
      hasFilterConfiguration: json['hasFilterConfiguration'] as bool? ?? false,
      filterConfigVersion: (json['filterConfigVersion'] as num?)?.toInt() ?? 0,
      totalMatchingProducts:
          (json['totalMatchingProducts'] as num?)?.toInt() ?? 0,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
  }
}
