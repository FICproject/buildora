import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/inventory/domain/inventory_validators.dart';

void main() {
  group('Inventory models & parsing', () {
    test('parses multi-warehouse allocations, reserved floor, and KPI summary',
        () {
      final item = VendorInventoryItem.fromJson(const <String, dynamic>{
        'productId': 'vp-cement-1',
        'name': 'UltraTech Cement 50kg Bag',
        'sku': 'SKU-CEM-50',
        'category': 'Cement',
        'productType': 'OPC 53 Grade',
        'unit': 'Bag',
        'packSize': '50 Kg',
        'weightGrams': 50000,
        'stockCount': 120,
        'reservedStock': 25,
        'availableStock': 95,
        'lowStockThreshold': 30,
        'status': 'IN_STOCK',
        'warehouseAllocations': <Map<String, dynamic>>[
          <String, dynamic>{
            'warehouseId': 'wh-blr-a',
            'warehouseName': 'Peenya Hub',
            'city': 'Bengaluru',
            'pincode': '560058',
            'isPrimary': true,
            'physicalQty': 80,
            'reservedQty': 25,
            'availableQty': 55,
            'status': 'IN_STOCK',
          },
          <String, dynamic>{
            'warehouseId': 'wh-blr-b',
            'warehouseName': 'Whitefield Yard',
            'city': 'Bengaluru',
            'pincode': '560066',
            'isPrimary': false,
            'physicalQty': 40,
            'reservedQty': 0,
            'availableQty': 40,
            'status': 'IN_STOCK',
          },
        ],
      });

      expect(item.availableStock, 95);
      expect(item.warehouseAllocations, hasLength(2));
      expect(item.allocationFor('wh-blr-a')?.availableQty, 55);
      expect(item.allocationFor('wh-blr-b')?.physicalQty, 40);
      expect(item.weightGrams, 50000);
    });
  });

  group('InventoryValidators', () {
    const sampleItem = VendorInventoryItem(
      productId: 'vp-1',
      name: 'TMT Steel Bar 12mm',
      sku: 'SKU-STL-12',
      category: 'Steel',
      unit: 'Piece',
      stockCount: 100,
      reservedStock: 20,
      availableStock: 80,
      lowStockThreshold: 15,
      status: StockHealthStatus.inStock,
      warehouseId: 'wh-a',
      warehouseName: 'Warehouse A',
      warehouseAllocations: <WarehouseStockAllocation>[
        WarehouseStockAllocation(
          warehouseId: 'wh-a',
          warehouseName: 'Warehouse A',
          physicalQty: 60,
          reservedQty: 20,
          availableQty: 40,
          status: StockHealthStatus.inStock,
        ),
        WarehouseStockAllocation(
          warehouseId: 'wh-b',
          warehouseName: 'Warehouse B',
          physicalQty: 40,
          reservedQty: 0,
          availableQty: 40,
          status: StockHealthStatus.inStock,
        ),
      ],
    );

    test(
        'blocks negative stock, fractional units, and dropping below reserved floor',
        () {
      expect(
        InventoryValidators.validateAdjustment(
          item: sampleItem,
          adjustmentType: StockAdjustmentType.subtract,
          quantityText: '-5',
          reason: 'Audit correction',
          warehouseId: 'wh-a',
        ),
        contains('cannot be negative'),
      );

      expect(
        InventoryValidators.validateAdjustment(
          item: sampleItem,
          adjustmentType: StockAdjustmentType.add,
          quantityText: '2.5',
          reason: 'Inward stock',
          warehouseId: 'wh-a',
        ),
        contains('whole number'),
      );

      expect(
        InventoryValidators.validateAdjustment(
          item: sampleItem,
          adjustmentType: StockAdjustmentType.subtract,
          quantityText: '65',
          reason: 'Write off',
          warehouseId: 'wh-a',
        ),
        contains('Negative stock is blocked'),
      );

      // 60 physical - 45 = 15, below 20 reserved at Warehouse A!
      expect(
        InventoryValidators.validateAdjustment(
          item: sampleItem,
          adjustmentType: StockAdjustmentType.subtract,
          quantityText: '45',
          reason: 'Damage adjustment',
          warehouseId: 'wh-a',
        ),
        contains('below reserved order quantity (20)'),
      );

      expect(
        InventoryValidators.validateAdjustment(
          item: sampleItem,
          adjustmentType: StockAdjustmentType.set,
          quantityText: '15',
          reason: 'Set exact',
          warehouseId: 'wh-a',
        ),
        contains('below active reserved quantity (20)'),
      );
    });

    test('computes deterministic location + total stock preview', () {
      final preview = InventoryValidators.computePreview(
        item: sampleItem,
        adjustmentType: StockAdjustmentType.add,
        quantity: 25,
        warehouseId: 'wh-a',
      );
      expect(preview.locationBefore, 60);
      expect(preview.locationAfter, 85);
      expect(preview.locationAvailableAfter, 65);
      expect(preview.totalAfter, 125);
      expect(preview.totalAvailableAfter, 105);
    });
  });
}
