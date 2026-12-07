import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/features/products/data/models/product_models.dart';
import 'package:vendor_app/features/products/domain/product_validators.dart';

Uint8List buildPngHeader({required int width, required int height}) {
  final bytes = Uint8List(32);
  bytes.setRange(0, 8, <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final bd = ByteData.sublistView(bytes);
  bd.setUint32(16, width, Endian.big);
  bd.setUint32(20, height, Endian.big);
  return bytes;
}

void main() {
  group('ProductValidators', () {
    test(
        'rejects images smaller than 200x200 px and accepts valid PNG dimensions',
        () {
      final smallPng = buildPngHeader(width: 120, height: 120);
      final smallErr = ProductValidators.validateImageBytes(
        bytes: smallPng,
        fileName: 'small.png',
      );
      expect(smallErr, contains('Minimum size is 200x200 px'));

      final validPng = buildPngHeader(width: 800, height: 800);
      final validErr = ProductValidators.validateImageBytes(
        bytes: validPng,
        fileName: 'valid.png',
      );
      expect(validErr, isNull);
    });

    test('rejects placeholder URLs and requires 3..8 images when submitting',
        () {
      const placeholder = ProductImageItem(
        id: '1',
        url: 'https://via.placeholder.com/400',
      );
      expect(
        ProductValidators.validateImagesForSubmit(
          images: const <ProductImageItem>[placeholder],
          isDraft: true,
        ),
        contains('Placeholder URLs are not permitted'),
      );

      final twoValid = List<ProductImageItem>.generate(
        2,
        (i) => ProductImageItem(
          id: 'pimg-$i',
          url: 'https://cdn.buildora.in/products/wire-$i.jpg',
        ),
      );
      expect(
        ProductValidators.validateImagesForSubmit(
          images: twoValid,
          isDraft: true,
        ),
        isNull,
      );
      expect(
        ProductValidators.validateImagesForSubmit(
          images: twoValid,
          isDraft: false,
        ),
        contains('at least 3 product images'),
      );
    });

    test('enforces price <= mrp, return window 2..30 days, and strips scripts',
        () {
      expect(
        ProductValidators.validatePriceAndMrp(price: 2500, mrp: 2000),
        contains('cannot exceed MRP'),
      );
      expect(
        ProductValidators.validatePriceAndMrp(price: 1850, mrp: 2400),
        isNull,
      );

      expect(
        ProductValidators.validateReturnPolicy(
          const ProductReturnPolicy(
            policyType: ReturnExchangePolicyType.returnOnly,
            returnWindowDays: 1,
          ),
        ),
        contains('between 2 and 30 days'),
      );

      final cleaned = ProductValidators.sanitizeDescriptionHtml(
        '<p onclick="evil()">Pure copper</p><script>alert(1)</script>',
      );
      expect(cleaned, isNot(contains('<script')));
      expect(cleaned, isNot(contains('onclick')));
      expect(ProductValidators.stripHtmlToText(cleaned), 'Pure copper');
    });

    test('generates cartesian Variant Matrix and validates dynamic fields', () {
      final variants = ProductValidators.generateVariantMatrix(
        groups: const <ProductAttributeOptionGroup>[
          ProductAttributeOptionGroup(
            name: 'Size',
            values: <String>['1.5 sq.mm', '2.5 sq.mm'],
          ),
          ProductAttributeOptionGroup(
            name: 'Color',
            values: <String>['Red', 'Black'],
          ),
        ],
        baseSku: 'SKU-BLR-6166',
        basePrice: 1850,
        baseMrp: 2400,
        defaultStock: 40,
      );
      expect(variants, hasLength(4));
      expect(variants.first.sku, startsWith('SKU-BLR-6166-'));
      expect(variants.first.price, 1850);

      final attrErr = ProductValidators.validateDynamicCategoryAttributes(
        schemas: const <CategoryFieldSchemaModel>[
          CategoryFieldSchemaModel(
            fieldKey: 'conductor_grade',
            label: 'Conductor Grade',
            fieldType: 'dropdown',
            isRequired: true,
            options: <String>['Electrolytic Copper', 'Aluminium'],
          ),
          CategoryFieldSchemaModel(
            fieldKey: 'voltage_rating',
            label: 'Voltage Rating',
            fieldType: 'number',
            min: 220,
            max: 1100,
          ),
        ],
        values: const <String, dynamic>{'voltage_rating': 110},
        isDraft: false,
      );
      expect(attrErr, contains('Conductor Grade is required'));
    });

    test('parses VendorProductModel lifecycle fields and revision flags', () {
      final model = VendorProductModel.fromJson(const <String, dynamic>{
        'id': 'vp-prod-6166',
        'vendorId': 'vendor-1',
        'name': 'Polycab Electrical Wires and Cables',
        'sku': 'SKU-BLR-6166',
        'brand': 'Polycab',
        'price': 1850,
        'mrp': 2400,
        'stockCount': 120,
        'approvalStatus': 'APPROVED',
        'isActive': true,
        'hasPendingChanges': true,
        'revisionStatus': 'PENDING_APPROVAL',
        'rejectionHistory': <Map<String, dynamic>>[
          <String, dynamic>{
            'reason': 'Upload clearer reel label image',
            'rejectedAt': '2026-11-28T10:00:00Z',
            'version': 1,
          },
        ],
      });

      expect(model.displayStatus, ProductDisplayStatus.active);
      expect(model.canToggleActive, isTrue);
      expect(model.isRevisionPending, isTrue);
      expect(model.discountPercent, 23);
      expect(model.rejectionHistory.single.reason,
          'Upload clearer reel label image');
      expect(model.rewardPointsPerUnit, 0);
    });

    test(
        'validates Reward Points Per Unit and parses rewardPointsPerUnit on VendorProductModel',
        () {
      expect(ProductValidators.validateRewardPointsPerUnit(''), isNull);
      expect(ProductValidators.validateRewardPointsPerUnit('0'), isNull);
      expect(ProductValidators.validateRewardPointsPerUnit('25'), isNull);
      expect(
        ProductValidators.validateRewardPointsPerUnit('-5'),
        contains('whole number'),
      );
      expect(
        ProductValidators.validateRewardPointsPerUnit('12.5'),
        contains('whole number'),
      );
      expect(
        ProductValidators.validateRewardPointsPerUnit('100001'),
        contains('between 0 and'),
      );

      final withPoints = VendorProductModel.fromJson(const <String, dynamic>{
        'id': 'vp-pts-1',
        'vendorId': 'vendor-1',
        'name': 'UltraTech Cement 50kg',
        'sku': 'SKU-CEM-50',
        'price': 390,
        'mrp': 420,
        'rewardPointsPerUnit': 10,
      });
      expect(withPoints.rewardPointsPerUnit, 10);

      final fallbackPoints =
          VendorProductModel.fromJson(const <String, dynamic>{
        'id': 'vp-pts-2',
        'vendorId': 'vendor-1',
        'name': 'Astral CPVC Pipe',
        'sku': 'SKU-CPVC-1',
        'price': 250,
        'mrp': 280,
        'rewardPoints': 7,
      });
      expect(fallbackPoints.rewardPointsPerUnit, 7);
    });
  });
}
