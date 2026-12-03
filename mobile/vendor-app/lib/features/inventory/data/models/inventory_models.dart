import 'package:equatable/equatable.dart';

enum StockHealthStatus {
  all('ALL', 'All Inventory'),
  inStock('IN_STOCK', 'In Stock'),
  lowStock('LOW_STOCK', 'Low Stock'),
  outOfStock('OUT_OF_STOCK', 'Out of Stock'),
  reserved('RESERVED', 'Reserved Stock');

  const StockHealthStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static StockHealthStatus fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return StockHealthStatus.values.firstWhere(
      (s) => s.apiValue == normalized,
      orElse: () => StockHealthStatus.inStock,
    );
  }
}

enum StockAdjustmentType {
  add('ADD', 'Add Stock'),
  subtract('SUBTRACT', 'Reduce Stock'),
  set('SET', 'Set Exact');

  const StockAdjustmentType(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

enum StockMovementType {
  all('ALL', 'All Movements'),
  inward('INWARD', 'Stock Added'),
  outward('OUTWARD', 'Order Deduction'),
  dispatch('DISPATCH', 'Dispatch'),
  adjustment('ADJUSTMENT', 'Manual Adjustment'),
  returnStock('RETURN', 'Return / Release'),
  damaged('DAMAGED', 'Damaged');

  const StockMovementType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static StockMovementType fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return StockMovementType.values.firstWhere(
      (t) => t.apiValue == normalized,
      orElse: () => StockMovementType.adjustment,
    );
  }
}

enum InventorySortOrder {
  defaultOrder('Default'),
  availableLowToHigh('Available (Low–High)'),
  availableHighToLow('Available (High–Low)'),
  nameAsc('Product (A–Z)');

  const InventorySortOrder(this.label);
  final String label;
}

class WarehouseStockAllocation extends Equatable {
  const WarehouseStockAllocation({
    required this.warehouseId,
    required this.warehouseName,
    this.city = '',
    this.pincode = '',
    this.isPrimary = false,
    this.isActive = true,
    required this.physicalQty,
    required this.reservedQty,
    required this.availableQty,
    required this.status,
  });

  final String warehouseId;
  final String warehouseName;
  final String city;
  final String pincode;
  final bool isPrimary;
  final bool isActive;
  final int physicalQty;
  final int reservedQty;
  final int availableQty;
  final StockHealthStatus status;

  String get subtitle {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (pincode.trim().isNotEmpty) pincode.trim(),
    ];
    return parts.join(' - ');
  }

  factory WarehouseStockAllocation.fromJson(Map<String, dynamic> json) {
    final phys = _toInt(json['physicalQty']) ?? 0;
    final res = _toInt(json['reservedQty']) ?? 0;
    final avail = _toInt(json['availableQty']) ?? (phys - res).clamp(0, phys);
    return WarehouseStockAllocation(
      warehouseId: json['warehouseId']?.toString() ?? '',
      warehouseName: json['warehouseName']?.toString() ?? 'Dispatch Hub',
      city: json['city']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
      isActive: json['isActive'] != false,
      physicalQty: phys,
      reservedQty: res,
      availableQty: avail,
      status: StockHealthStatus.fromApi(json['status']?.toString()),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        warehouseId,
        warehouseName,
        city,
        pincode,
        isPrimary,
        isActive,
        physicalQty,
        reservedQty,
        availableQty,
        status,
      ];
}

class VendorWarehouseSummary extends Equatable {
  const VendorWarehouseSummary({
    required this.id,
    required this.name,
    this.city = '',
    this.pincode = '',
    this.address = '',
    this.isPrimary = false,
    this.isActive = true,
    this.skuCount = 0,
    this.totalUnits = 0,
  });

  final String id;
  final String name;
  final String city;
  final String pincode;
  final String address;
  final bool isPrimary;
  final bool isActive;
  final int skuCount;
  final int totalUnits;

  String get displayLabel => city.trim().isNotEmpty ? '$name ($city)' : name;

  factory VendorWarehouseSummary.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status']?.toString().toUpperCase();
    return VendorWarehouseSummary(
      id: json['id']?.toString() ?? '',
      name: json['warehouseName']?.toString() ??
          json['name']?.toString() ??
          'Warehouse',
      city: json['city']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
      isActive: json['isActive'] != false && rawStatus != 'INACTIVE',
      skuCount: _toInt(json['skuCount']) ?? 0,
      totalUnits: _toInt(json['totalUnits']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        city,
        pincode,
        isPrimary,
        isActive,
        skuCount,
        totalUnits,
      ];
}

class InventorySummary extends Equatable {
  const InventorySummary({
    this.totalProducts = 0,
    this.totalStockUnits = 0,
    this.totalAvailableUnits = 0,
    this.totalReservedUnits = 0,
    this.inStockCount = 0,
    this.lowStockCount = 0,
    this.outOfStockCount = 0,
    this.reservedProductsCount = 0,
  });

  final int totalProducts;
  final int totalStockUnits;
  final int totalAvailableUnits;
  final int totalReservedUnits;
  final int inStockCount;
  final int lowStockCount;
  final int outOfStockCount;
  final int reservedProductsCount;

  factory InventorySummary.fromJson(Map<String, dynamic> json) {
    return InventorySummary(
      totalProducts: _toInt(json['totalProducts']) ?? 0,
      totalStockUnits: _toInt(json['totalStockUnits']) ?? 0,
      totalAvailableUnits: _toInt(json['totalAvailableUnits']) ?? 0,
      totalReservedUnits: _toInt(json['totalReservedUnits']) ?? 0,
      inStockCount: _toInt(json['inStockCount']) ?? 0,
      lowStockCount: _toInt(json['lowStockCount']) ?? 0,
      outOfStockCount: _toInt(json['outOfStockCount']) ?? 0,
      reservedProductsCount: _toInt(json['reservedProductsCount']) ?? 0,
    );
  }

  factory InventorySummary.fromItems(List<VendorInventoryItem> items) {
    return InventorySummary(
      totalProducts: items.length,
      totalStockUnits: items.fold<int>(0, (s, i) => s + i.stockCount),
      totalAvailableUnits: items.fold<int>(0, (s, i) => s + i.availableStock),
      totalReservedUnits: items.fold<int>(0, (s, i) => s + i.reservedStock),
      inStockCount:
          items.where((i) => i.status == StockHealthStatus.inStock).length,
      lowStockCount:
          items.where((i) => i.status == StockHealthStatus.lowStock).length,
      outOfStockCount:
          items.where((i) => i.status == StockHealthStatus.outOfStock).length,
      reservedProductsCount: items.where((i) => i.reservedStock > 0).length,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalProducts,
        totalStockUnits,
        totalAvailableUnits,
        totalReservedUnits,
        inStockCount,
        lowStockCount,
        outOfStockCount,
        reservedProductsCount,
      ];
}

class VendorInventoryItem extends Equatable {
  const VendorInventoryItem({
    required this.productId,
    required this.name,
    required this.sku,
    required this.category,
    this.productType = '',
    this.unit = 'Unit',
    this.packSize = '',
    this.weightGrams,
    this.imageUrl,
    required this.stockCount,
    required this.reservedStock,
    required this.availableStock,
    required this.lowStockThreshold,
    required this.status,
    this.approvalStatus = 'DRAFT',
    this.isActive = true,
    this.warehouseName = '',
    this.warehouseId = '',
    this.warehouseAllocations = const <WarehouseStockAllocation>[],
    this.updatedAt,
  });

  final String productId;
  final String name;
  final String sku;
  final String category;
  final String productType;
  final String unit;
  final String packSize;
  final int? weightGrams;
  final String? imageUrl;
  final int stockCount;
  final int reservedStock;
  final int availableStock;
  final int lowStockThreshold;
  final StockHealthStatus status;
  final String approvalStatus;
  final bool isActive;
  final String warehouseName;
  final String warehouseId;
  final List<WarehouseStockAllocation> warehouseAllocations;
  final String? updatedAt;

  WarehouseStockAllocation? allocationFor(String whId) {
    for (final alloc in warehouseAllocations) {
      if (alloc.warehouseId == whId) return alloc;
    }
    return null;
  }

  factory VendorInventoryItem.fromJson(Map<String, dynamic> json) {
    final stock = _toInt(json['stockCount']) ?? (_toInt(json['stock']) ?? 0);
    final reserved = _toInt(json['reservedStock']) ?? 0;
    final available =
        _toInt(json['availableStock']) ?? (stock - reserved).clamp(0, stock);
    final threshold = _toInt(json['lowStockThreshold']) ?? 10;

    final rawAllocs =
        json['warehouseAllocations'] as List<dynamic>? ?? const <dynamic>[];
    var allocations = rawAllocs
        .whereType<Map>()
        .map(
          (e) =>
              WarehouseStockAllocation.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();

    if (allocations.isEmpty && json['warehouseStocks'] is Map) {
      final rawMap = Map<String, dynamic>.from(json['warehouseStocks'] as Map);
      final rawResMap = json['warehouseReservedStocks'] is Map
          ? Map<String, dynamic>.from(json['warehouseReservedStocks'] as Map)
          : const <String, dynamic>{};
      final primaryId = json['warehouseId']?.toString() ?? '';
      final primaryName = json['warehouse']?.toString() ?? 'Dispatch Hub';
      allocations = rawMap.entries.map((entry) {
        final phys = _toInt(entry.value) ?? 0;
        final res = _toInt(rawResMap[entry.key]) ?? 0;
        final avail = (phys - res).clamp(0, phys);
        return WarehouseStockAllocation(
          warehouseId: entry.key,
          warehouseName:
              entry.key == primaryId ? primaryName : 'Warehouse ${entry.key}',
          isPrimary: entry.key == primaryId,
          physicalQty: phys,
          reservedQty: res,
          availableQty: avail,
          status: avail == 0
              ? StockHealthStatus.outOfStock
              : (avail <= threshold
                  ? StockHealthStatus.lowStock
                  : StockHealthStatus.inStock),
        );
      }).toList();
    }

    final rawStatus = json['status']?.toString();
    final derivedStatus = rawStatus != null && rawStatus.trim().isNotEmpty
        ? StockHealthStatus.fromApi(rawStatus)
        : (available == 0
            ? StockHealthStatus.outOfStock
            : (available <= threshold
                ? StockHealthStatus.lowStock
                : StockHealthStatus.inStock));

    return VendorInventoryItem(
      productId: json['productId']?.toString() ?? json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      productType: json['productType']?.toString() ?? '',
      unit: json['unit']?.toString() ?? 'Unit',
      packSize: json['packSize']?.toString() ?? '',
      weightGrams: _toInt(json['weightGrams']),
      imageUrl: json['image']?.toString(),
      stockCount: stock,
      reservedStock: reserved,
      availableStock: available,
      lowStockThreshold: threshold,
      status: derivedStatus,
      approvalStatus: json['approvalStatus']?.toString() ?? 'DRAFT',
      isActive: json['isActive'] != false,
      warehouseName: json['warehouse']?.toString() ??
          json['warehouseLocation']?.toString() ??
          'Primary Depot',
      warehouseId: json['warehouseId']?.toString() ?? '',
      warehouseAllocations: allocations,
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        productId,
        name,
        sku,
        stockCount,
        reservedStock,
        availableStock,
        lowStockThreshold,
        status,
        warehouseId,
        warehouseAllocations,
        updatedAt,
      ];
}

class InventoryListPage extends Equatable {
  const InventoryListPage({
    required this.summary,
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final InventorySummary summary;
  final List<VendorInventoryItem> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props =>
      <Object?>[summary, items, total, page, limit, totalPages];
}

class StockMovementRecord extends Equatable {
  const StockMovementRecord({
    required this.id,
    this.vendorId = '',
    required this.productId,
    required this.productName,
    required this.sku,
    this.warehouseId = '',
    this.warehouseName = '',
    required this.type,
    required this.quantityDelta,
    required this.quantityBefore,
    required this.quantityAfter,
    required this.reason,
    this.referenceNumber = '',
    this.performedBy = '',
    required this.createdAt,
  });

  final String id;
  final String vendorId;
  final String productId;
  final String productName;
  final String sku;
  final String warehouseId;
  final String warehouseName;
  final StockMovementType type;
  final int quantityDelta;
  final int quantityBefore;
  final int quantityAfter;
  final String reason;
  final String referenceNumber;
  final String performedBy;
  final String createdAt;

  factory StockMovementRecord.fromJson(Map<String, dynamic> json) {
    return StockMovementRecord(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendorId']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      warehouseId: json['warehouseId']?.toString() ?? '',
      warehouseName: json['warehouseName']?.toString() ?? 'Primary Depot',
      type: StockMovementType.fromApi(json['type']?.toString()),
      quantityDelta: _toInt(json['quantityDelta']) ?? 0,
      quantityBefore: _toInt(json['quantityBefore']) ?? 0,
      quantityAfter: _toInt(json['quantityAfter']) ?? 0,
      reason: json['reason']?.toString() ?? '',
      referenceNumber: json['referenceNumber']?.toString() ?? '',
      performedBy: json['performedBy']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        productId,
        warehouseId,
        type,
        quantityDelta,
        quantityBefore,
        quantityAfter,
        reason,
        referenceNumber,
        createdAt,
      ];
}

class StockMovementListPage extends Equatable {
  const StockMovementListPage({
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 25,
    this.totalPages = 1,
  });

  final List<StockMovementRecord> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props => <Object?>[items, total, page, limit, totalPages];
}

class StockAdjustmentResult extends Equatable {
  const StockAdjustmentResult({
    required this.productId,
    required this.newStock,
    required this.reservedStock,
    required this.availableStock,
    required this.inStock,
    required this.warehouseId,
    this.warehouseAllocations = const <WarehouseStockAllocation>[],
    this.movement,
    required this.message,
    this.idempotentReplay = false,
  });

  final String productId;
  final int newStock;
  final int reservedStock;
  final int availableStock;
  final bool inStock;
  final String warehouseId;
  final List<WarehouseStockAllocation> warehouseAllocations;
  final StockMovementRecord? movement;
  final String message;
  final bool idempotentReplay;

  @override
  List<Object?> get props => <Object?>[
        productId,
        newStock,
        reservedStock,
        availableStock,
        inStock,
        warehouseId,
        warehouseAllocations,
        movement,
        message,
        idempotentReplay,
      ];
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}
