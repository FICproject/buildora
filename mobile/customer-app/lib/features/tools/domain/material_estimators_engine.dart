class ConcreteEstimate {
  final int areaSqFt;
  final double volumeCuM;
  final int cementBags;
  final double sandTons;
  final double aggregateTons;
  final int estimatedCost;

  const ConcreteEstimate({
    required this.areaSqFt,
    required this.volumeCuM,
    required this.cementBags,
    required this.sandTons,
    required this.aggregateTons,
    required this.estimatedCost,
  });
}

class PaintEstimate {
  final int carpetAreaSqFt;
  final int wallAreaSqFt;
  final int primerLitres;
  final int puttyKg;
  final int paintLitres;
  final int estimatedCost;

  const PaintEstimate({
    required this.carpetAreaSqFt,
    required this.wallAreaSqFt,
    required this.primerLitres,
    required this.puttyKg,
    required this.paintLitres,
    required this.estimatedCost,
  });
}

class TileEstimate {
  final int floorAreaSqFt;
  final int tileBoxes;
  final int totalTiles;
  final int adhesiveBags20Kg;
  final int groutKg;
  final int estimatedCost;

  const TileEstimate({
    required this.floorAreaSqFt,
    required this.tileBoxes,
    required this.totalTiles,
    required this.adhesiveBags20Kg,
    required this.groutKg,
    required this.estimatedCost,
  });
}

class WaterproofingEstimate {
  final int areaSqFt;
  final int waterproofingCompoundKg;
  final int fiberglassMeshSqM;
  final int estimatedCost;

  const WaterproofingEstimate({
    required this.areaSqFt,
    required this.waterproofingCompoundKg,
    required this.fiberglassMeshSqM,
    required this.estimatedCost,
  });
}

class PlywoodEstimate {
  final int totalPanelSqFt;
  final int plywoodSheets8x4;
  final int fevicolKg;
  final int estimatedCost;

  const PlywoodEstimate({
    required this.totalPanelSqFt,
    required this.plywoodSheets8x4,
    required this.fevicolKg,
    required this.estimatedCost,
  });
}

/// Exact port of `MaterialEstimators` from `packages/utils/src/index.ts`.
class MaterialEstimatorsEngine {
  MaterialEstimatorsEngine._();

  static ConcreteEstimate calculateConcrete(
    int lengthFt,
    int widthFt,
    int thicknessInches,
  ) {
    final areaSqFt = lengthFt * widthFt;
    final volumeCuFt = areaSqFt * (thicknessInches / 12.0);
    final volumeCuM = volumeCuFt * 0.0283168;
    final cementBags = (volumeCuM * 8.2 * 1.05).ceil();
    final sandTons = double.parse((volumeCuM * 0.8 * 1.05).toStringAsFixed(1));
    final aggregateTons =
        double.parse((volumeCuM * 1.5 * 1.05).toStringAsFixed(1));
    final estCost = cementBags * 395 + sandTons * 1600 + aggregateTons * 1200;

    return ConcreteEstimate(
      areaSqFt: areaSqFt,
      volumeCuM: double.parse(volumeCuM.toStringAsFixed(2)),
      cementBags: cementBags,
      sandTons: sandTons,
      aggregateTons: aggregateTons,
      estimatedCost: estCost.round(),
    );
  }

  static PaintEstimate calculatePaint(int carpetAreaSqFt, {int coats = 2}) {
    final wallAreaSqFt = carpetAreaSqFt * 3.2;
    final primerLitres = ((wallAreaSqFt / 140) * 1.05).ceil();
    final puttyKg = ((wallAreaSqFt / 16) * 1.05).ceil();
    final paintLitres = (((wallAreaSqFt * coats) / (130 * 2)) * 1.05).ceil();
    final estCost = primerLitres * 180 + puttyKg * 28 + paintLitres * 380;

    return PaintEstimate(
      carpetAreaSqFt: carpetAreaSqFt,
      wallAreaSqFt: wallAreaSqFt.round(),
      primerLitres: primerLitres,
      puttyKg: puttyKg,
      paintLitres: paintLitres,
      estimatedCost: estCost.round(),
    );
  }

  static TileEstimate calculateTiles(
    int lengthFt,
    int widthFt, {
    int tileSizeInches = 24,
  }) {
    final floorAreaSqFt = lengthFt * widthFt;
    final tileAreaSqFt = (tileSizeInches * tileSizeInches) / 144.0;
    final netTiles = ((floorAreaSqFt / tileAreaSqFt) * 1.1).ceil();
    final boxes = (netTiles / 4).ceil();
    final adhesiveBags = (floorAreaSqFt / 45).ceil();
    final groutKg = (floorAreaSqFt / 60).ceil();
    final estCost = boxes * 1150 + adhesiveBags * 460 + groutKg * 350;

    return TileEstimate(
      floorAreaSqFt: floorAreaSqFt,
      tileBoxes: boxes,
      totalTiles: netTiles,
      adhesiveBags20Kg: adhesiveBags,
      groutKg: groutKg,
      estimatedCost: estCost.round(),
    );
  }

  static WaterproofingEstimate calculateWaterproofing(
    int terraceLengthFt,
    int terraceWidthFt,
  ) {
    final areaSqFt = terraceLengthFt * terraceWidthFt;
    final coatingKg = ((areaSqFt / 18) * 1.08).ceil();
    final fiberglassMeshSqM = ((areaSqFt * 0.0929) * 1.1).ceil();
    final estCost = coatingKg * 290 + fiberglassMeshSqM * 65;

    return WaterproofingEstimate(
      areaSqFt: areaSqFt,
      waterproofingCompoundKg: coatingKg,
      fiberglassMeshSqM: fiberglassMeshSqM,
      estimatedCost: estCost.round(),
    );
  }

  static PlywoodEstimate calculatePlywood(
    int wardrobeWidthFt,
    int wardrobeHeightFt, {
    int depthFt = 2,
  }) {
    final totalPanelSqFt = 2 * (wardrobeWidthFt * wardrobeHeightFt) +
        2 * (wardrobeHeightFt * depthFt) +
        2 * (wardrobeWidthFt * depthFt) +
        (wardrobeWidthFt * depthFt * 3);
    final sheets = ((totalPanelSqFt / 32) * 1.15).ceil();
    final fevicolKg = (sheets * 1.5).ceil();
    final estCost = sheets * 2850 + fevicolKg * 260;

    return PlywoodEstimate(
      totalPanelSqFt: totalPanelSqFt.round(),
      plywoodSheets8x4: sheets,
      fevicolKg: fevicolKg,
      estimatedCost: estCost.round(),
    );
  }
}
