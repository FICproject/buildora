import 'dart:math' as math;

enum ConstructionQualityTier {
  basic('BASIC', 'Basic', 'Economical', 1650),
  standard('STANDARD', 'Standard', 'Recommended', 2050),
  premium('PREMIUM', 'Premium', 'Luxury Turnkey', 2650);

  final String code;
  final String label;
  final String tag;
  final int baseRate;
  const ConstructionQualityTier(this.code, this.label, this.tag, this.baseRate);

  static ConstructionQualityTier fromCode(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'BASIC':
        return ConstructionQualityTier.basic;
      case 'PREMIUM':
        return ConstructionQualityTier.premium;
      default:
        return ConstructionQualityTier.standard;
    }
  }
}

enum ConstructionAreaUnit {
  sqFt('SQ_FT', 'Sq.Ft', 'Sq.Feet'),
  sqM('SQ_M', 'Sq.M', 'Sq.Meter');

  final String code;
  final String shortLabel;
  final String label;
  const ConstructionAreaUnit(this.code, this.shortLabel, this.label);

  static ConstructionAreaUnit fromCode(String? raw) {
    return (raw ?? '').trim().toUpperCase() == 'SQ_M'
        ? ConstructionAreaUnit.sqM
        : ConstructionAreaUnit.sqFt;
  }
}

enum ConstructionPropertyType {
  independentHouse('INDEPENDENT_HOUSE', 'Independent House', 1.0),
  villa('VILLA', 'Gated Villa', 1.15),
  apartment('APARTMENT', 'Apartment Unit', 0.95),
  commercialBuilding('COMMERCIAL_BUILDING', 'Commercial Building', 1.08),
  renovation('RENOVATION', 'Home Renovation', 0.65);

  final String code;
  final String label;
  final double multiplier;
  const ConstructionPropertyType(this.code, this.label, this.multiplier);

  static ConstructionPropertyType fromCode(String? raw) {
    final upper = (raw ?? '').trim().toUpperCase();
    for (final v in ConstructionPropertyType.values) {
      if (v.code == upper) return v;
    }
    return ConstructionPropertyType.independentHouse;
  }
}

enum ConstructionStageType {
  fullConstruction('FULL_CONSTRUCTION', 'Full Turnkey Construction', 1.0),
  foundation('FOUNDATION', 'Earthwork & Foundation', 0.16),
  structural('STRUCTURAL', 'RCC Superstructure & Framing', 0.42),
  brickwork('BRICKWORK', 'Masonry & Wall Construction', 0.55),
  roofing('ROOFING', 'Slab Casting & Waterproofing', 0.65),
  interiorFinishing(
    'INTERIOR_FINISHING',
    'Interior & Architectural Finishing',
    0.38,
  );

  final String code;
  final String label;
  final double multiplier;
  const ConstructionStageType(this.code, this.label, this.multiplier);

  static ConstructionStageType fromCode(String? raw) {
    final upper = (raw ?? '').trim().toUpperCase();
    for (final v in ConstructionStageType.values) {
      if (v.code == upper) return v;
    }
    return ConstructionStageType.fullConstruction;
  }

  List<String> get relevantCategories => switch (this) {
        ConstructionStageType.fullConstruction => const [
            'cement',
            'steel',
            'bricks',
            'aggregate',
            'sand',
            'tiles_flooring',
            'windows_grills',
            'doors',
            'electrical_wiring',
            'paint_putty',
            'sanitaryware',
            'modular_kitchen',
            'contractor_labour',
          ],
        ConstructionStageType.foundation => const [
            'cement',
            'steel',
            'sand',
            'aggregate',
            'contractor_labour',
          ],
        ConstructionStageType.structural => const [
            'cement',
            'steel',
            'sand',
            'aggregate',
            'bricks',
            'contractor_labour',
          ],
        ConstructionStageType.brickwork => const [
            'bricks',
            'cement',
            'sand',
            'contractor_labour',
          ],
        ConstructionStageType.roofing => const [
            'cement',
            'steel',
            'aggregate',
            'sand',
            'contractor_labour',
          ],
        ConstructionStageType.interiorFinishing => const [
            'tiles_flooring',
            'windows_grills',
            'doors',
            'electrical_wiring',
            'paint_putty',
            'sanitaryware',
            'modular_kitchen',
            'contractor_labour',
          ],
      };
}

class ConstructionLocationCity {
  final String name;
  final double multiplier;

  const ConstructionLocationCity(this.name, this.multiplier);

  factory ConstructionLocationCity.fromJson(Map<String, dynamic> json) {
    return ConstructionLocationCity(
      (json['name'] ?? '').toString().trim(),
      (json['multiplier'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class ConstructionLocationState {
  final String state;
  final List<ConstructionLocationCity> cities;

  const ConstructionLocationState(this.state, this.cities);

  factory ConstructionLocationState.fromJson(Map<String, dynamic> json) {
    final rawCities = json['cities'] as List? ?? const [];
    return ConstructionLocationState(
      (json['state'] ?? '').toString().trim(),
      rawCities
          .whereType<Map>()
          .map(
            (e) =>
                ConstructionLocationCity.fromJson(Map<String, dynamic>.from(e)),
          )
          .where((c) => c.name.isNotEmpty)
          .toList(),
    );
  }
}

class ConstructionCategoryPreviewMeta {
  final String key;
  final String name;
  final double weightPct;
  final String unit;
  final int colorHex;
  final bool isDeliverable;
  final String? categorySlug;
  final String? recommendedProductSlug;

  const ConstructionCategoryPreviewMeta({
    required this.key,
    required this.name,
    required this.weightPct,
    required this.unit,
    required this.colorHex,
    required this.isDeliverable,
    this.categorySlug,
    this.recommendedProductSlug,
  });
}

class ConstructionCategoryResult {
  final String key;
  final String name;
  final int quantity;
  final String unit;
  final String specification;
  final ConstructionQualityTier quality;
  final int cost;
  final double percentage;
  final bool isDeliverable;
  final String? categorySlug;
  final String? recommendedProductSlug;
  final bool isExcluded;
  final bool hasOverride;
  final int colorHex;

  const ConstructionCategoryResult({
    required this.key,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.specification,
    required this.quality,
    required this.cost,
    required this.percentage,
    required this.isDeliverable,
    this.categorySlug,
    this.recommendedProductSlug,
    required this.isExcluded,
    this.hasOverride = false,
    required this.colorHex,
  });

  factory ConstructionCategoryResult.fromApiJson(Map<String, dynamic> json) {
    final key = (json['key'] ?? '').toString().trim();
    final meta = ConstructionCalculatorEngine.metaByKey(key);
    return ConstructionCategoryResult(
      key: key,
      name: (json['name'] ?? meta?.name ?? key).toString(),
      quantity: (json['quantity'] as num?)?.round() ?? 0,
      unit: (json['unit'] ?? meta?.unit ?? '').toString(),
      specification: (json['specification'] ?? '').toString(),
      quality: ConstructionQualityTier.fromCode(json['quality']?.toString()),
      cost: (json['cost'] as num?)?.round() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
      isDeliverable: (json['isDeliverable'] as bool?) ?? meta?.isDeliverable ?? false,
      categorySlug: json['categorySlug']?.toString() ?? meta?.categorySlug,
      recommendedProductSlug: json['recommendedProductSlug']?.toString() ??
          meta?.recommendedProductSlug,
      isExcluded: (json['isExcluded'] as bool?) ?? false,
      hasOverride: (json['hasOverride'] as bool?) ?? false,
      colorHex: meta?.colorHex ?? 0xFF1E3A8A,
    );
  }
}

class ConstructionCostChartSegment {
  final String key;
  final String name;
  final int amount;
  final double percentage;
  final int colorHex;
  final bool isDeliverable;

  const ConstructionCostChartSegment({
    required this.key,
    required this.name,
    required this.amount,
    required this.percentage,
    required this.colorHex,
    required this.isDeliverable,
  });
}

class ConstructionEstimateResult {
  final int builtUpAreaSqFt;
  final String state;
  final String city;
  final ConstructionPropertyType propertyType;
  final int floors;
  final ConstructionStageType stage;
  final ConstructionQualityTier globalQuality;
  final int totalEstimatedCost;
  final int costPerSqFt;
  final int materialCost;
  final int labourCost;
  final int architecturalCost;
  final int categoriesIncludedCount;
  final int deliverableCategoriesCount;
  final List<ConstructionCategoryResult> categories;
  final String calculationTimestamp;

  const ConstructionEstimateResult({
    required this.builtUpAreaSqFt,
    this.state = 'Karnataka',
    this.city = 'Bengaluru',
    this.propertyType = ConstructionPropertyType.independentHouse,
    this.floors = 2,
    this.stage = ConstructionStageType.fullConstruction,
    this.globalQuality = ConstructionQualityTier.standard,
    required this.totalEstimatedCost,
    required this.costPerSqFt,
    required this.materialCost,
    required this.labourCost,
    required this.architecturalCost,
    required this.categoriesIncludedCount,
    required this.deliverableCategoriesCount,
    required this.categories,
    this.calculationTimestamp = '',
  });

  List<ConstructionCostChartSegment> get chartData => categories
      .where((c) => !c.isExcluded && c.cost > 0)
      .map(
        (c) => ConstructionCostChartSegment(
          key: c.key,
          name: c.name,
          amount: c.cost,
          percentage: c.percentage,
          colorHex: c.colorHex,
          isDeliverable: c.isDeliverable,
        ),
      )
      .toList();

  factory ConstructionEstimateResult.fromApiJson(Map<String, dynamic> json) {
    final summary = Map<String, dynamic>.from(
      json['summary'] as Map? ?? const {},
    );
    final rawCategories = json['categories'] as List? ?? const [];
    final categories = rawCategories
        .whereType<Map>()
        .map(
          (c) =>
              ConstructionCategoryResult.fromApiJson(Map<String, dynamic>.from(c)),
        )
        .toList();

    return ConstructionEstimateResult(
      builtUpAreaSqFt: (summary['builtUpAreaSqFt'] as num?)?.round() ?? 0,
      state: (summary['state'] ?? 'Karnataka').toString(),
      city: (summary['city'] ?? 'Bengaluru').toString(),
      propertyType:
          ConstructionPropertyType.fromCode(summary['propertyType']?.toString()),
      floors: (summary['floors'] as num?)?.round() ?? 2,
      stage: ConstructionStageType.fromCode(summary['stage']?.toString()),
      globalQuality: ConstructionQualityTier.fromCode(
        summary['globalQuality']?.toString(),
      ),
      totalEstimatedCost: (summary['totalEstimatedCost'] as num?)?.round() ?? 0,
      costPerSqFt: (summary['costPerSqFt'] as num?)?.round() ?? 0,
      materialCost: (summary['materialCost'] as num?)?.round() ?? 0,
      labourCost: (summary['labourCost'] as num?)?.round() ?? 0,
      architecturalCost: (summary['architecturalCost'] as num?)?.round() ?? 0,
      categoriesIncludedCount:
          (summary['categoriesIncludedCount'] as num?)?.round() ??
              categories.where((c) => !c.isExcluded).length,
      deliverableCategoriesCount:
          (summary['deliverableCategoriesCount'] as num?)?.round() ??
              categories.where((c) => !c.isExcluded && c.isDeliverable).length,
      categories: categories,
      calculationTimestamp: (json['calculationTimestamp'] ?? '').toString(),
    );
  }
}

class ConstructionCalculatorInputDto {
  final String state;
  final String city;
  final double builtUpArea;
  final ConstructionAreaUnit areaUnit;
  final ConstructionPropertyType propertyType;
  final int floors;
  final ConstructionStageType stage;
  final ConstructionQualityTier globalQuality;
  final Map<String, ConstructionQualityTier> categoryOverrides;
  final Set<String> excludedCategories;
  final int bedrooms;
  final int bathrooms;
  final int kitchens;
  final String siteCondition;
  final String brandPreference;
  final bool compoundWall;
  final bool sumpAndTank;
  final bool rooftopSolar;
  final bool falseCeiling;

  const ConstructionCalculatorInputDto({
    this.state = 'Karnataka',
    this.city = 'Bengaluru',
    this.builtUpArea = 1200,
    this.areaUnit = ConstructionAreaUnit.sqFt,
    this.propertyType = ConstructionPropertyType.independentHouse,
    this.floors = 2,
    this.stage = ConstructionStageType.fullConstruction,
    this.globalQuality = ConstructionQualityTier.standard,
    this.categoryOverrides = const {},
    this.excludedCategories = const {},
    this.bedrooms = 3,
    this.bathrooms = 3,
    this.kitchens = 1,
    this.siteCondition = 'PLAIN',
    this.brandPreference = 'ANY',
    this.compoundWall = true,
    this.sumpAndTank = true,
    this.rooftopSolar = false,
    this.falseCeiling = false,
  });

  Map<String, dynamic> toJson() => {
        'state': state,
        'city': city,
        'builtUpArea': builtUpArea,
        'areaUnit': areaUnit.code,
        'propertyType': propertyType.code,
        'floors': floors,
        'stage': stage.code,
        'globalQuality': globalQuality.code,
        'categoryOverrides': categoryOverrides.map(
          (key, value) => MapEntry(key, value.code),
        ),
        'excludedCategories': excludedCategories.toList(),
        'advancedDetails': {
          'bedrooms': bedrooms,
          'bathrooms': bathrooms,
          'kitchens': kitchens,
          'siteCondition': siteCondition,
          'brandPreference': brandPreference,
          'additionalInclusions': {
            'compoundWall': compoundWall,
            'sumpAndTank': sumpAndTank,
            'rooftopSolar': rooftopSolar,
            'falseCeiling': falseCeiling,
          },
        },
      };

  factory ConstructionCalculatorInputDto.fromJson(Map<String, dynamic> json) {
    final adv = Map<String, dynamic>.from(
      json['advancedDetails'] as Map? ?? const {},
    );
    final add = Map<String, dynamic>.from(
      adv['additionalInclusions'] as Map? ?? const {},
    );
    final rawOverrides = Map<String, dynamic>.from(
      json['categoryOverrides'] as Map? ?? const {},
    );
    final rawExcluded = (json['excludedCategories'] as List? ?? const [])
        .map((e) => e.toString())
        .toSet();

    return ConstructionCalculatorInputDto(
      state: (json['state'] ?? 'Karnataka').toString(),
      city: (json['city'] ?? 'Bengaluru').toString(),
      builtUpArea: (json['builtUpArea'] as num?)?.toDouble() ?? 1200,
      areaUnit: ConstructionAreaUnit.fromCode(json['areaUnit']?.toString()),
      propertyType:
          ConstructionPropertyType.fromCode(json['propertyType']?.toString()),
      floors: (json['floors'] as num?)?.round() ?? 2,
      stage: ConstructionStageType.fromCode(json['stage']?.toString()),
      globalQuality:
          ConstructionQualityTier.fromCode(json['globalQuality']?.toString()),
      categoryOverrides: rawOverrides.map(
        (key, value) =>
            MapEntry(key, ConstructionQualityTier.fromCode(value?.toString())),
      ),
      excludedCategories: rawExcluded,
      bedrooms: (adv['bedrooms'] as num?)?.round() ?? 3,
      bathrooms: (adv['bathrooms'] as num?)?.round() ?? 3,
      kitchens: (adv['kitchens'] as num?)?.round() ?? 1,
      siteCondition: (adv['siteCondition'] ?? 'PLAIN').toString(),
      brandPreference: (adv['brandPreference'] ?? 'ANY').toString(),
      compoundWall: add['compoundWall'] == true,
      sumpAndTank: add['sumpAndTank'] == true,
      rooftopSolar: add['rooftopSolar'] == true,
      falseCeiling: add['falseCeiling'] == true,
    );
  }
}

class SavedConstructionProjectDto {
  final String id;
  final String? userId;
  final String projectName;
  final ConstructionCalculatorInputDto input;
  final ConstructionEstimateResult resultSnapshot;
  final String createdAt;
  final String updatedAt;

  const SavedConstructionProjectDto({
    required this.id,
    this.userId,
    required this.projectName,
    required this.input,
    required this.resultSnapshot,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SavedConstructionProjectDto.fromJson(Map<String, dynamic> json) {
    final inputMap = Map<String, dynamic>.from(
      json['input'] as Map? ?? const {},
    );
    final resultMap = Map<String, dynamic>.from(
      json['resultSnapshot'] as Map? ?? const {},
    );
    return SavedConstructionProjectDto(
      id: (json['id'] ?? '').toString(),
      userId: json['userId']?.toString(),
      projectName: (json['projectName'] ?? 'Saved Estimate').toString(),
      input: ConstructionCalculatorInputDto.fromJson(inputMap),
      resultSnapshot: ConstructionEstimateResult.fromApiJson(resultMap),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
    );
  }
}

class ConstructionCalculatorConfigDto {
  final List<ConstructionLocationState> locations;
  final Map<ConstructionQualityTier, int> baseRates;

  const ConstructionCalculatorConfigDto({
    required this.locations,
    required this.baseRates,
  });

  factory ConstructionCalculatorConfigDto.fromJson(Map<String, dynamic> json) {
    final rawLocs = json['locations'] as List? ?? const [];
    final parsedLocs = rawLocs
        .whereType<Map>()
        .map(
          (e) =>
              ConstructionLocationState.fromJson(Map<String, dynamic>.from(e)),
        )
        .where((s) => s.state.isNotEmpty && s.cities.isNotEmpty)
        .toList();

    final rawRates = Map<String, dynamic>.from(
      json['baseRates'] as Map? ?? const {},
    );
    final parsedRates = <ConstructionQualityTier, int>{
      ConstructionQualityTier.basic:
          (rawRates['BASIC'] as num?)?.round() ?? 1650,
      ConstructionQualityTier.standard:
          (rawRates['STANDARD'] as num?)?.round() ?? 2050,
      ConstructionQualityTier.premium:
          (rawRates['PREMIUM'] as num?)?.round() ?? 2650,
    };

    return ConstructionCalculatorConfigDto(
      locations: parsedLocs.isNotEmpty
          ? parsedLocs
          : ConstructionCalculatorEngine.supportedLocations,
      baseRates: parsedRates,
    );
  }
}

class _CategoryMeta {
  final String key;
  final String name;
  final double weightPct;
  final String unit;
  final int colorHex;
  final bool isDeliverable;
  final String? categorySlug;
  final String? recommendedProductSlug;
  final Map<ConstructionQualityTier, ({String label, double rate})> specs;
  final int Function(int areaSqFt, ConstructionQualityTier tier) qtyFn;

  const _CategoryMeta({
    required this.key,
    required this.name,
    required this.weightPct,
    required this.unit,
    required this.colorHex,
    required this.isDeliverable,
    this.categorySlug,
    this.recommendedProductSlug,
    required this.specs,
    required this.qtyFn,
  });
}

/// Exact port of `calculateFullConstructionEstimate` from `packages/utils/src/index.ts`.
class ConstructionCalculatorEngine {
  ConstructionCalculatorEngine._();

  static const int minAreaSqFt = 200;
  static const int maxAreaSqFt = 50000;

  static const List<ConstructionLocationState> supportedLocations = [
    ConstructionLocationState('Karnataka', [
      ConstructionLocationCity('Bengaluru', 1.0),
      ConstructionLocationCity('Mysuru', 0.94),
      ConstructionLocationCity('Hubballi-Dharwad', 0.91),
      ConstructionLocationCity('Mangaluru', 0.97),
      ConstructionLocationCity('Belagavi', 0.90),
    ]),
    ConstructionLocationState('Maharashtra', [
      ConstructionLocationCity('Mumbai', 1.15),
      ConstructionLocationCity('Pune', 1.05),
      ConstructionLocationCity('Nagpur', 0.95),
      ConstructionLocationCity('Thane', 1.12),
      ConstructionLocationCity('Nashik', 0.93),
    ]),
    ConstructionLocationState('Tamil Nadu', [
      ConstructionLocationCity('Chennai', 1.04),
      ConstructionLocationCity('Coimbatore', 0.98),
      ConstructionLocationCity('Madurai', 0.92),
      ConstructionLocationCity('Tiruchirappalli', 0.91),
      ConstructionLocationCity('Salem', 0.90),
    ]),
    ConstructionLocationState('Telangana', [
      ConstructionLocationCity('Hyderabad', 1.02),
      ConstructionLocationCity('Warangal', 0.93),
      ConstructionLocationCity('Nizamabad', 0.90),
      ConstructionLocationCity('Karimnagar', 0.91),
    ]),
    ConstructionLocationState('Delhi NCR', [
      ConstructionLocationCity('New Delhi', 1.10),
      ConstructionLocationCity('Gurugram', 1.12),
      ConstructionLocationCity('Noida', 1.08),
      ConstructionLocationCity('Faridabad', 1.05),
      ConstructionLocationCity('Ghaziabad', 1.04),
    ]),
    ConstructionLocationState('Kerala', [
      ConstructionLocationCity('Kochi', 1.06),
      ConstructionLocationCity('Thiruvananthapuram', 1.02),
      ConstructionLocationCity('Kozhikode', 0.99),
      ConstructionLocationCity('Thrissur', 0.98),
    ]),
    ConstructionLocationState('Gujarat', [
      ConstructionLocationCity('Ahmedabad', 0.96),
      ConstructionLocationCity('Surat', 0.98),
      ConstructionLocationCity('Vadodara', 0.94),
      ConstructionLocationCity('Rajkot', 0.92),
    ]),
    ConstructionLocationState('Andhra Pradesh', [
      ConstructionLocationCity('Visakhapatnam', 0.98),
      ConstructionLocationCity('Vijayawada', 0.96),
      ConstructionLocationCity('Guntur', 0.93),
      ConstructionLocationCity('Tirupati', 0.94),
    ]),
    ConstructionLocationState('West Bengal', [
      ConstructionLocationCity('Kolkata', 0.98),
      ConstructionLocationCity('Siliguri', 0.93),
      ConstructionLocationCity('Howrah', 0.96),
    ]),
    ConstructionLocationState('Rajasthan', [
      ConstructionLocationCity('Jaipur', 0.96),
      ConstructionLocationCity('Jodhpur', 0.93),
      ConstructionLocationCity('Udaipur', 0.94),
    ]),
    ConstructionLocationState('Punjab & Chandigarh', [
      ConstructionLocationCity('Chandigarh', 1.06),
      ConstructionLocationCity('Ludhiana', 0.96),
      ConstructionLocationCity('Amritsar', 0.94),
    ]),
    ConstructionLocationState('Goa', [
      ConstructionLocationCity('Panaji', 1.08),
      ConstructionLocationCity('Margao', 1.04),
    ]),
  ];

  static const Map<ConstructionQualityTier, int> globalBaseRates = {
    ConstructionQualityTier.basic: 1650,
    ConstructionQualityTier.standard: 2050,
    ConstructionQualityTier.premium: 2650,
  };

  static final List<_CategoryMeta> _categoryConfigs = [
    _CategoryMeta(
      key: 'cement',
      name: 'Cement',
      weightPct: 14.0,
      unit: 'Bags (50kg)',
      colorHex: 0xFFF97316,
      isDeliverable: true,
      categorySlug: 'cement-concrete',
      recommendedProductSlug: 'ultratech-super-cement-ppc-50kg',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'PPC 53 Grade Blended',
          rate: 0.88,
        ),
        ConstructionQualityTier.standard: (
          label: 'UltraTech Super PPC',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'UltraTech Weather Plus / Birla A1',
          rate: 1.15,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 0.42).ceil(),
    ),
    _CategoryMeta(
      key: 'steel',
      name: 'TMT Steel',
      weightPct: 15.0,
      unit: 'Kg (Metric)',
      colorHex: 0xFF2563EB,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (label: 'Fe 500 TMT Rebars', rate: 0.88),
        ConstructionQualityTier.standard: (
          label: 'Fe 550D High Ductility TMT',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Jindal Panther / Tata Tiscon 550D',
          rate: 1.18,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 3.8).ceil(),
    ),
    _CategoryMeta(
      key: 'bricks',
      name: 'Bricks & Blocks',
      weightPct: 5.5,
      unit: 'Units',
      colorHex: 0xFFEA580C,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Fly-Ash Brick Masonry',
          rate: 0.85,
        ),
        ConstructionQualityTier.standard: (
          label: 'Solid Concrete Blocks (6" & 4")',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'AAC Light-Weight Thermal Blocks',
          rate: 1.25,
        ),
      },
      qtyFn: (sqFt, q) =>
          q == ConstructionQualityTier.basic
              ? (sqFt * 16).ceil()
              : (sqFt * 1.4).ceil(),
    ),
    _CategoryMeta(
      key: 'aggregate',
      name: 'Aggregate',
      weightPct: 4.0,
      unit: 'Cu.ft',
      colorHex: 0xFF64748B,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (
          label: '20mm & 40mm Crushed Metal',
          rate: 0.86,
        ),
        ConstructionQualityTier.standard: (
          label: 'Machine-Crushed Blue Metal (20mm)',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'VSI Washed Angular Aggregate',
          rate: 1.18,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 1.35).ceil(),
    ),
    _CategoryMeta(
      key: 'sand',
      name: 'Sand (M-Sand & P-Sand)',
      weightPct: 6.0,
      unit: 'Cu.ft',
      colorHex: 0xFFD97706,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Single-Washed M-Sand',
          rate: 0.86,
        ),
        ConstructionQualityTier.standard: (
          label: 'Double-Washed M-Sand & Plaster P-Sand',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Certified River Sand / Robo Sand',
          rate: 1.35,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 2.1).ceil(),
    ),
    _CategoryMeta(
      key: 'tiles_flooring',
      name: 'Tiles & Flooring',
      weightPct: 8.5,
      unit: 'Sq.ft',
      colorHex: 0xFF0284C7,
      isDeliverable: true,
      categorySlug: 'tiling-tile-adhesives',
      recommendedProductSlug: 'kajaria-double-charge-vitrified-tiles-600x600',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Ceramic Floor Tiles (16"x16")',
          rate: 0.75,
        ),
        ConstructionQualityTier.standard: (
          label: 'Kajaria Double Charge GVT (2x2 ft)',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Large Format 4x2ft GVT / Italian Marble',
          rate: 1.45,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 1.25).ceil(),
    ),
    _CategoryMeta(
      key: 'windows_grills',
      name: 'Windows & Grills',
      weightPct: 4.5,
      unit: 'Sq.ft',
      colorHex: 0xFF0D9488,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Aluminium Sliding Windows (2-Track)',
          rate: 0.80,
        ),
        ConstructionQualityTier.standard: (
          label: 'uPVC 2.5-Track with Mesh & MS Grill',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'German uPVC / Thermal-Break Aluminium',
          rate: 1.50,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 0.12).ceil(),
    ),
    _CategoryMeta(
      key: 'doors',
      name: 'Doors & Frames',
      weightPct: 4.0,
      unit: 'Units',
      colorHex: 0xFFB45309,
      isDeliverable: true,
      categorySlug: 'hinges-channels-handles',
      recommendedProductSlug: 'godrej-nav-tal-8-levers-brass-padlock',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Flush Doors & Hardwood Frames',
          rate: 0.78,
        ),
        ConstructionQualityTier.standard: (
          label: 'Laminated Flush Doors + Godrej Locksets',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Teakwood Main Door + Smart Digital Locks',
          rate: 1.60,
        ),
      },
      qtyFn: (sqFt, _) => math.max(3, (sqFt * 0.0055).ceil()),
    ),
    _CategoryMeta(
      key: 'electrical_wiring',
      name: 'Electrical & Wiring',
      weightPct: 7.0,
      unit: 'Sq.ft Point',
      colorHex: 0xFFEAB308,
      isDeliverable: true,
      categorySlug: 'wires-mcb-distribution-boards',
      recommendedProductSlug:
          'havells-lifeline-plus-frls-copper-wire-2-5sqmm-90m',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Standard FRLS Wires & Anchor Modulars',
          rate: 0.80,
        ),
        ConstructionQualityTier.standard: (
          label: 'Havells LifeLine Plus FRLS + PVC Conduits',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Zero-Halogen FRLS + Schneider Smart Touch',
          rate: 1.45,
        ),
      },
      qtyFn: (sqFt, _) => sqFt,
    ),
    _CategoryMeta(
      key: 'paint_putty',
      name: 'Paint & Putty',
      weightPct: 5.5,
      unit: 'Sq.ft Surface',
      colorHex: 0xFFEC4899,
      isDeliverable: true,
      categorySlug: 'waterproofing',
      recommendedProductSlug: 'dr-fixit-101-lw-plus-integral-waterproofing-5l',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Tractor Acrylic Emulsion + 2 Coats Putty',
          rate: 0.76,
        ),
        ConstructionQualityTier.standard: (
          label: 'Asian Paints Royale + Dr. Fixit LW+',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Royale Aspira / PU Finish + Weather Shield',
          rate: 1.40,
        ),
      },
      qtyFn: (sqFt, _) => (sqFt * 3.2).ceil(),
    ),
    _CategoryMeta(
      key: 'sanitaryware',
      name: 'Sanitaryware & Bath',
      weightPct: 6.0,
      unit: 'Sets',
      colorHex: 0xFF06B6D4,
      isDeliverable: true,
      categorySlug: 'sanitary-bath-fittings',
      recommendedProductSlug:
          'jaquar-alive-single-lever-brass-basin-mixer-tap',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Hindware / Cera White Ceramics & Taps',
          rate: 0.75,
        ),
        ConstructionQualityTier.standard: (
          label: 'Jaquar Wall-Hung WC & Single-Lever Mixers',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Kohler / Grohe Thermostatic & Glass Partitions',
          rate: 1.55,
        ),
      },
      qtyFn: (sqFt, _) => math.max(2, (sqFt / 450).ceil()),
    ),
    _CategoryMeta(
      key: 'modular_kitchen',
      name: 'Modular Kitchen',
      weightPct: 4.5,
      unit: 'Kitchen Set',
      colorHex: 0xFF8B5CF6,
      isDeliverable: true,
      categorySlug: 'kitchen-systems-accessories',
      recommendedProductSlug:
          'godrej-kitchen-ss-304-wire-plain-basket-17x20x6',
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Granite Countertop & Basic SS Sink',
          rate: 0.70,
        ),
        ConstructionQualityTier.standard: (
          label: 'BWP Marine Carcass + Godrej SS 304 Baskets',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Hafele Soft-Close Tandems & Quartz Island',
          rate: 1.65,
        ),
      },
      qtyFn: (sqFt, _) => math.max(1, (sqFt / 1400).round()),
    ),
    _CategoryMeta(
      key: 'contractor_labour',
      name: 'Contractor & Labour',
      weightPct: 15.5,
      unit: 'Sq.ft Turnkey',
      colorHex: 0xFF1E293B,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (
          label: 'Independent Trades & Daily Labour',
          rate: 0.85,
        ),
        ConstructionQualityTier.standard: (
          label: 'Turnkey Civil Contractor with Site Supervisor',
          rate: 1.0,
        ),
        ConstructionQualityTier.premium: (
          label: 'Grade-A Engineering Contractor + Quality Lab',
          rate: 1.35,
        ),
      },
      qtyFn: (sqFt, _) => sqFt,
    ),
  ];

  static ConstructionCategoryPreviewMeta? metaByKey(String key) {
    for (final c in _categoryConfigs) {
      if (c.key == key) {
        return ConstructionCategoryPreviewMeta(
          key: c.key,
          name: c.name,
          weightPct: c.weightPct,
          unit: c.unit,
          colorHex: c.colorHex,
          isDeliverable: c.isDeliverable,
          categorySlug: c.categorySlug,
          recommendedProductSlug: c.recommendedProductSlug,
        );
      }
    }
    return null;
  }

  static List<ConstructionCategoryPreviewMeta> get categoryPreviews =>
      _categoryConfigs
          .map(
            (c) => ConstructionCategoryPreviewMeta(
              key: c.key,
              name: c.name,
              weightPct: c.weightPct,
              unit: c.unit,
              colorHex: c.colorHex,
              isDeliverable: c.isDeliverable,
              categorySlug: c.categorySlug,
              recommendedProductSlug: c.recommendedProductSlug,
            ),
          )
          .toList();

  static ConstructionEstimateResult calculateFromInput(
    ConstructionCalculatorInputDto dto, {
    List<ConstructionLocationState>? locationsOverride,
    Map<ConstructionQualityTier, int>? baseRatesOverride,
  }) {
    return calculate(
      stateName: dto.state,
      cityName: dto.city,
      builtUpArea: dto.builtUpArea,
      areaUnit: dto.areaUnit,
      propertyType: dto.propertyType,
      floors: dto.floors,
      stage: dto.stage,
      globalQuality: dto.globalQuality,
      excludedCategories: dto.excludedCategories,
      overrides: dto.categoryOverrides,
      includeCompoundWall: dto.compoundWall,
      includeSumpAndTank: dto.sumpAndTank,
      includeRooftopSolar: dto.rooftopSolar,
      includeFalseCeiling: dto.falseCeiling,
      locationsOverride: locationsOverride,
      baseRatesOverride: baseRatesOverride,
    );
  }

  static ConstructionEstimateResult calculate({
    required String stateName,
    required String cityName,
    required double builtUpArea,
    ConstructionAreaUnit areaUnit = ConstructionAreaUnit.sqFt,
    ConstructionPropertyType propertyType =
        ConstructionPropertyType.independentHouse,
    int floors = 1,
    ConstructionStageType stage = ConstructionStageType.fullConstruction,
    ConstructionQualityTier globalQuality = ConstructionQualityTier.standard,
    Set<String> excludedCategories = const {},
    Map<String, ConstructionQualityTier> overrides = const {},
    bool includeCompoundWall = true,
    bool includeSumpAndTank = true,
    bool includeRooftopSolar = false,
    bool includeFalseCeiling = false,
    List<ConstructionLocationState>? locationsOverride,
    Map<ConstructionQualityTier, int>? baseRatesOverride,
  }) {
    final sqFt = areaUnit == ConstructionAreaUnit.sqM
        ? (builtUpArea * 10.7639).round()
        : builtUpArea.round();

    double locationMultiplier = 1.0;
    for (final s in (locationsOverride ?? supportedLocations)) {
      if (s.state.toLowerCase() == stateName.toLowerCase()) {
        for (final c in s.cities) {
          if (c.name.toLowerCase() == cityName.toLowerCase()) {
            locationMultiplier = c.multiplier;
            break;
          }
        }
      }
    }

    double floorMultiplier = 1.0;
    if (floors == 2) {
      floorMultiplier = 1.02;
    } else if (floors == 3) {
      floorMultiplier = 1.05;
    } else if (floors == 4) {
      floorMultiplier = 1.08;
    } else if (floors > 4) {
      floorMultiplier = 1.12;
    }

    final rates = baseRatesOverride ?? globalBaseRates;
    final baseRate = rates[globalQuality] ?? 2050;
    final unadjustedTotal = sqFt *
        baseRate *
        locationMultiplier *
        propertyType.multiplier *
        floorMultiplier *
        stage.multiplier;

    final relevant = stage.relevantCategories;
    int rawTotalCost = 0;
    final tempItems = <({
      _CategoryMeta cfg,
      ConstructionQualityTier effQ,
      String specLabel,
      int cost,
      int qty,
      bool isExcluded,
      bool hasOverride,
    })>[];

    for (final cfg in _categoryConfigs) {
      final isStageRelevant = relevant.contains(cfg.key);
      final isExcluded = excludedCategories.contains(cfg.key) || !isStageRelevant;
      final overrideTier = overrides[cfg.key];
      final hasOverride = overrideTier != null && overrideTier != globalQuality;
      final effQ = overrideTier ?? globalQuality;
      final spec = cfg.specs[effQ]!;
      final globalSpec = cfg.specs[globalQuality]!;
      final categoryBaseCost = unadjustedTotal * (cfg.weightPct / 100.0);
      final qualityScale = spec.rate / globalSpec.rate;
      final cost = isExcluded ? 0 : (categoryBaseCost * qualityScale).round();
      if (!isExcluded) {
        rawTotalCost += cost;
      }
      tempItems.add((
        cfg: cfg,
        effQ: effQ,
        specLabel: spec.label,
        cost: cost,
        qty: cfg.qtyFn(sqFt, effQ),
        isExcluded: isExcluded,
        hasOverride: hasOverride,
      ));
    }

    int additionalCost = 0;
    if (includeCompoundWall) additionalCost += 120000;
    if (includeSumpAndTank) additionalCost += 95000;
    if (includeRooftopSolar) additionalCost += 75000;
    if (includeFalseCeiling) additionalCost += (sqFt * 85).round();

    final totalEstimatedCost = rawTotalCost + additionalCost;
    final costPerSqFt = (totalEstimatedCost / math.max(1, sqFt)).round();

    final results = tempItems
        .map(
          (item) => ConstructionCategoryResult(
            key: item.cfg.key,
            name: item.cfg.name,
            quantity: item.qty,
            unit: item.cfg.unit,
            specification: item.specLabel,
            quality: item.effQ,
            cost: item.cost,
            percentage: totalEstimatedCost > 0
                ? double.parse(
                    ((item.cost / totalEstimatedCost) * 100).toStringAsFixed(1),
                  )
                : 0,
            isDeliverable: item.cfg.isDeliverable,
            categorySlug: item.cfg.categorySlug,
            recommendedProductSlug: item.cfg.recommendedProductSlug,
            isExcluded: item.isExcluded,
            hasOverride: item.hasOverride,
            colorHex: item.cfg.colorHex,
          ),
        )
        .toList();

    final materialCost = (totalEstimatedCost * 0.62).round();
    final labourCost = (totalEstimatedCost * 0.28).round();
    final architecturalCost =
        math.max(0, totalEstimatedCost - materialCost - labourCost);

    return ConstructionEstimateResult(
      builtUpAreaSqFt: sqFt,
      state: stateName,
      city: cityName,
      propertyType: propertyType,
      floors: floors,
      stage: stage,
      globalQuality: globalQuality,
      totalEstimatedCost: totalEstimatedCost,
      costPerSqFt: costPerSqFt,
      materialCost: materialCost,
      labourCost: labourCost,
      architecturalCost: architecturalCost,
      categoriesIncludedCount: results.where((c) => !c.isExcluded).length,
      deliverableCategoriesCount:
          results.where((c) => !c.isExcluded && c.isDeliverable).length,
      categories: results,
    );
  }
}
