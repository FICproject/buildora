import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/features/warehouses/data/models/warehouse_models.dart';
import 'package:vendor_app/features/warehouses/domain/warehouse_validators.dart';

void main() {
  group('Warehouse models & parsing', () {
    test(
        'parses VendorWarehouseModel, summary KPIs, and registered business address',
        () {
      final wh = VendorWarehouseModel.fromJson(const <String, dynamic>{
        'id': 'vwh-1',
        'vendorId': 'vnd-1',
        'warehouseName': 'Peenya Central Hub',
        'locationType': 'DISPATCH_WAREHOUSE',
        'address': 'Plot 42, Peenya 2nd Stage',
        'addressLine2': 'Gate 3',
        'landmark': 'SRS Bus Stop',
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'pincode': '560058',
        'latitude': 13.0285,
        'longitude': 77.5197,
        'contactPerson': 'Ramesh',
        'phone': '9845012345',
        'isPrimary': true,
        'isActive': true,
        'verificationStatus': 'APPROVED',
        'skuCount': 12,
        'totalUnits': 450,
        'reservedUnits': 15,
      });

      expect(wh.name, 'Peenya Central Hub');
      expect(wh.hasCoordinates, isTrue);
      expect(wh.formattedAddress, contains('Near SRS Bus Stop'));
      expect(wh.skuCount, 12);

      final reg = RegisteredBusinessAddress.fromJson(const <String, dynamic>{
        'addressLine': '12 MG Road',
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'pincode': '560001',
        'fullSnapshot': '12 MG Road, Bengaluru, Karnataka, 560001',
      });
      expect(reg.isPopulated, isTrue);

      final summary = WarehouseSummary.fromItems(<VendorWarehouseModel>[wh]);
      expect(summary.totalWarehouses, 1);
      expect(summary.activeWarehouses, 1);
      expect(summary.defaultWarehouseId, 'vwh-1');
    });
  });

  group('WarehouseValidators', () {
    test('validates Indian PIN code, phone, email, coordinates, and 24h hours',
        () {
      expect(WarehouseValidators.validateName('A'), contains('at least 2'));
      expect(WarehouseValidators.validateAddressLine('123'), contains('min 5'));
      expect(
          WarehouseValidators.validatePincode('056001'), contains('6-digit'));
      expect(WarehouseValidators.validatePincode('560058'), isNull);
      expect(WarehouseValidators.validatePhone('1234567890'),
          contains('10-digit'));
      expect(WarehouseValidators.validatePhone('9845012345'), isNull);
      expect(
        WarehouseValidators.validateOptionalEmail('bad-email'),
        contains('valid email'),
      );
      expect(
        WarehouseValidators.validateOptionalLatitude('95.5'),
        contains('between -90 and 90'),
      );
      expect(
        WarehouseValidators.validateOptionalLongitude('200'),
        contains('between -180 and 180'),
      );
      expect(
        WarehouseValidators.validateOperatingHours('19:00', '08:00'),
        contains('later than opening time'),
      );
      expect(
        WarehouseValidators.validateOperatingHours('08:00', '20:00'),
        isNull,
      );
    });
  });
}
