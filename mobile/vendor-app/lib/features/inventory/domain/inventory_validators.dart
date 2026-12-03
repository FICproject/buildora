import '../data/models/inventory_models.dart';

class StockAdjustmentPreview {
  const StockAdjustmentPreview({
    required this.locationBefore,
    required this.locationAfter,
    required this.locationReserved,
    required this.locationAvailableAfter,
    required this.totalBefore,
    required this.totalAfter,
    required this.totalReserved,
    required this.totalAvailableAfter,
  });

  final int locationBefore;
  final int locationAfter;
  final int locationReserved;
  final int locationAvailableAfter;
  final int totalBefore;
  final int totalAfter;
  final int totalReserved;
  final int totalAvailableAfter;
}

/// Pure Dart validation rules mirroring `VendorController.adjustStock`.
abstract final class InventoryValidators {
  static String? validateAdjustment({
    required VendorInventoryItem item,
    required StockAdjustmentType adjustmentType,
    required String quantityText,
    required String reason,
    String? warehouseId,
    int? warehousePhysicalQty,
    int? warehouseReservedQty,
    bool requireWarehouse = false,
  }) {
    if (requireWarehouse &&
        (warehouseId == null || warehouseId.trim().isEmpty)) {
      return 'Select a valid vendor dispatch location.';
    }

    final trimmedQty = quantityText.trim();
    if (trimmedQty.isEmpty) {
      return 'Enter adjustment quantity.';
    }
    final parsedDouble = double.tryParse(trimmedQty);
    final parsedInt = int.tryParse(trimmedQty);
    if (parsedDouble == null) {
      return 'Enter a valid numeric quantity.';
    }
    if (parsedInt == null) {
      return 'Stock quantity must be a whole number in ${item.unit}.';
    }
    if (parsedInt < 0) {
      return 'Quantity cannot be negative.';
    }
    if (adjustmentType != StockAdjustmentType.set && parsedInt <= 0) {
      return 'Quantity must be greater than 0.';
    }
    if (parsedInt > 10000000) {
      return 'Quantity exceeds safe upper limit.';
    }

    final alloc = warehouseId != null ? item.allocationFor(warehouseId) : null;
    final locPhysical =
        warehousePhysicalQty ?? alloc?.physicalQty ?? item.stockCount;
    final locReserved =
        warehouseReservedQty ?? alloc?.reservedQty ?? item.reservedStock;

    if (adjustmentType == StockAdjustmentType.subtract) {
      if (parsedInt > locPhysical) {
        return 'Cannot deduct $parsedInt ${item.unit} from current location stock ($locPhysical). Negative stock is blocked.';
      }
      final nextLoc = locPhysical - parsedInt;
      if (nextLoc < locReserved) {
        return 'Cannot reduce stock to $nextLoc below reserved order quantity ($locReserved).';
      }
      final nextTotal = item.stockCount - parsedInt;
      if (nextTotal < item.reservedStock) {
        return 'Cannot reduce total stock below total reserved quantity (${item.reservedStock}).';
      }
    } else if (adjustmentType == StockAdjustmentType.set) {
      if (parsedInt < locReserved) {
        return 'Cannot set stock to $parsedInt below active reserved quantity ($locReserved).';
      }
      final delta = parsedInt - locPhysical;
      final nextTotal = item.stockCount + delta;
      if (nextTotal < item.reservedStock) {
        return 'Cannot reduce total stock below total reserved quantity (${item.reservedStock}).';
      }
    }

    final cleanReason = reason.trim();
    if (cleanReason.length < 3) {
      return 'Provide a clear adjustment reason (at least 3 characters).';
    }
    if (cleanReason.length > 240) {
      return 'Adjustment reason must be 240 characters or fewer.';
    }

    return null;
  }

  static StockAdjustmentPreview computePreview({
    required VendorInventoryItem item,
    required StockAdjustmentType adjustmentType,
    required int quantity,
    String? warehouseId,
  }) {
    final alloc = warehouseId != null ? item.allocationFor(warehouseId) : null;
    final locBefore = alloc?.physicalQty ?? item.stockCount;
    final locReserved = alloc?.reservedQty ?? item.reservedStock;

    final int locAfter = switch (adjustmentType) {
      StockAdjustmentType.add => locBefore + quantity,
      StockAdjustmentType.subtract => (locBefore - quantity).clamp(0, 1 << 30),
      StockAdjustmentType.set => quantity.clamp(0, 1 << 30),
    };
    final delta = locAfter - locBefore;
    final totalAfter = (item.stockCount + delta).clamp(0, 1 << 30);

    return StockAdjustmentPreview(
      locationBefore: locBefore,
      locationAfter: locAfter,
      locationReserved: locReserved,
      locationAvailableAfter: (locAfter - locReserved).clamp(0, locAfter),
      totalBefore: item.stockCount,
      totalAfter: totalAfter,
      totalReserved: item.reservedStock,
      totalAvailableAfter:
          (totalAfter - item.reservedStock).clamp(0, totalAfter),
    );
  }
}
