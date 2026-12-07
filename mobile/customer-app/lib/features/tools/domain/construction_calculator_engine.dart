import 'dart:math' as math;

enum ConstructionQualityTier { basic, standard, premium }

enum ConstructionAreaUnit { sqFt, sqM }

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
}

enum ConstructionStageType {
  fullConstruction('FULL_CONSTRUCTION', 'Full Turnkey Construction', 1.0),
  foundation('FOUNDATION', 'Earthwork & Foundation', 0.16),
  structural('STRUCTURAL', 'RCC Superstructure & Framing', 0.42),
  brickwork('BRICKWORK', 'Masonry & Wall Construction', 0.55),
  roofing('ROOFING', 'Slab Casting & Waterproofing', 0.65),
  interiorFinishing('INTERIOR_FINISHING', 'Interior & Architectural Finishing', 0.38);

  final String code;
  final String label;
  final double multiplier;
  const ConstructionStageType(this.code, this.label, this.multiplier);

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
}

class ConstructionLocationState {
  final String state;
  final List<ConstructionLocationCity> cities;

  const ConstructionLocationState(this.state, this.cities);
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
  final bool isExcluded;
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
    required this.isExcluded,
    required this.colorHex,
  });
}

class ConstructionEstimateResult {
  final int builtUpAreaSqFt;
  final int totalEstimatedCost;
  final int costPerSqFt;
  final int materialCost;
  final int labourCost;
  final int architecturalCost;
  final int categoriesIncludedCount;
  final int deliverableCategoriesCount;
  final List<ConstructionCategoryResult> categories;

  const ConstructionEstimateResult({
    required this.builtUpAreaSqFt,
    required this.totalEstimatedCost,
    required this.costPerSqFt,
    required this.materialCost,
    required this.labourCost,
    required this.architecturalCost,
    required this.categoriesIncludedCount,
    required this.deliverableCategoriesCount,
    required this.categories,
  });
}

class _CategoryMeta {
  final String key;
  final String name;
  final double weightPct;
  final String unit;
  final int colorHex;
  final bool isDeliverable;
  final String? categorySlug;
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
    required this.specs,
    required this.qtyFn,
  });
}

/// Exact port of `calculateFullConstructionEstimate` from `packages/utils/src/index.ts`.
class ConstructionCalculatorEngine {
  ConstructionCalculatorEngine._();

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
    ]),
    ConstructionLocationState('Tamil Nadu', [
      ConstructionLocationCity('Chennai', 1.04),
      ConstructionLocationCity('Coimbatore', 0.98),
      ConstructionLocationCity('Madurai', 0.92),
    ]),
    ConstructionLocationState('Telangana', [
      ConstructionLocationCity('Hyderabad', 1.02),
      ConstructionLocationCity('Warangal', 0.93),
    ]),
    ConstructionLocationState('Delhi NCR', [
      ConstructionLocationCity('New Delhi', 1.10),
      ConstructionLocationCity('Gurugram', 1.12),
      ConstructionLocationCity('Noida', 1.08),
    ]),
    ConstructionLocationState('Kerala', [
      ConstructionLocationCity('Kochi', 1.06),
      ConstructionLocationCity('Thiruvananthapuram', 1.02),
    ]),
    ConstructionLocationState('Gujarat', [
      ConstructionLocationCity('Ahmedabad', 0.96),
      ConstructionLocationCity('Surat', 0.98),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'PPC 53 Grade Blended', rate: 0.88),
        ConstructionQualityTier.standard: (label: 'UltraTech Super PPC', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'UltraTech Weather Plus', rate: 1.15),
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
        ConstructionQualityTier.standard: (label: 'Fe 550D High Ductility TMT', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Jindal Panther / Tata Tiscon', rate: 1.18),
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
        ConstructionQualityTier.basic: (label: 'Fly-Ash Brick Masonry', rate: 0.85),
        ConstructionQualityTier.standard: (label: 'Solid Concrete Blocks', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'AAC Thermal Blocks', rate: 1.25),
      },
      qtyFn: (sqFt, q) =>
          q == ConstructionQualityTier.basic ? (sqFt * 16).ceil() : (sqFt * 1.4).ceil(),
    ),
    _CategoryMeta(
      key: 'aggregate',
      name: 'Aggregate',
      weightPct: 4.0,
      unit: 'Cu.ft',
      colorHex: 0xFF64748B,
      isDeliverable: false,
      specs: const {
        ConstructionQualityTier.basic: (label: '20mm & 40mm Crushed Metal', rate: 0.86),
        ConstructionQualityTier.standard: (label: 'Blue Metal (20mm)', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'VSI Washed Aggregate', rate: 1.18),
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
        ConstructionQualityTier.basic: (label: 'Single-Washed M-Sand', rate: 0.86),
        ConstructionQualityTier.standard: (label: 'Double-Washed M-Sand & P-Sand', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Certified Fine River Sand', rate: 1.35),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'Ceramic Floor Tiles', rate: 0.75),
        ConstructionQualityTier.standard: (label: 'Kajaria Double Charge GVT', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Large Format GVT / Marble', rate: 1.45),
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
        ConstructionQualityTier.basic: (label: 'Aluminium Sliding', rate: 0.80),
        ConstructionQualityTier.standard: (label: 'uPVC 2.5-Track + MS Grill', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'German uPVC + Acoustic Glass', rate: 1.50),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'Flush Doors & Hardwood', rate: 0.78),
        ConstructionQualityTier.standard: (label: 'Laminated Doors + Godrej Locks', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Teakwood Main Door + Smart Lock', rate: 1.60),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'FRLS Wires & Modulars', rate: 0.80),
        ConstructionQualityTier.standard: (label: 'Havells LifeLine FRLS + Anchor', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Zero-Halogen FRLS + Smart Touch', rate: 1.45),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'Tractor Acrylic + 2x Putty', rate: 0.76),
        ConstructionQualityTier.standard: (label: 'Asian Paints Royale + Dr. Fixit', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Royale Aspira + Weather Shield', rate: 1.40),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'Hindware / Cera White Ceramics', rate: 0.75),
        ConstructionQualityTier.standard: (label: 'Jaquar Wall-Hung WC & Mixers', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Kohler / Grohe Thermostatic', rate: 1.55),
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
      specs: const {
        ConstructionQualityTier.basic: (label: 'Granite Top & Basic SS Sink', rate: 0.70),
        ConstructionQualityTier.standard: (label: 'BWP Marine + Godrej SS 304', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Hafele Soft-Close + Quartz', rate: 1.65),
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
        ConstructionQualityTier.basic: (label: 'Independent Trades & Daily Labour', rate: 0.85),
        ConstructionQualityTier.standard: (label: 'Turnkey Civil Contractor', rate: 1.0),
        ConstructionQualityTier.premium: (label: 'Grade-A Engineering Contractor', rate: 1.35),
      },
      qtyFn: (sqFt, _) => sqFt,
    ),
  ];

  static ConstructionEstimateResult calculate({
    required String stateName,
    required String cityName,
    required double builtUpArea,
    ConstructionAreaUnit areaUnit = ConstructionAreaUnit.sqFt,
    ConstructionPropertyType propertyType = ConstructionPropertyType.independentHouse,
    int floors = 1,
    ConstructionStageType stage = ConstructionStageType.fullConstruction,
    ConstructionQualityTier globalQuality = ConstructionQualityTier.standard,
    Set<String> excludedCategories = const {},
    Map<String, ConstructionQualityTier> overrides = const {},
    bool includeCompoundWall = true,
    bool includeSumpAndTank = true,
    bool includeRooftopSolar = false,
    bool includeFalseCeiling = false,
  }) {
    final sqFt = areaUnit == ConstructionAreaUnit.sqM
        ? (builtUpArea * 10.7639).round()
        : builtUpArea.round();

    double locationMultiplier = 1.0;
    for (final s in supportedLocations) {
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

    final baseRate = globalBaseRates[globalQuality] ?? 2050;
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
    })>[];

    for (final cfg in _categoryConfigs) {
      final isStageRelevant = relevant.contains(cfg.key);
      final isExcluded = excludedCategories.contains(cfg.key) || !isStageRelevant;
      final effQ = overrides[cfg.key] ?? globalQuality;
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
            isExcluded: item.isExcluded,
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
