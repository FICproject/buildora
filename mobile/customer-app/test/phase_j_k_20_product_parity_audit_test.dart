import 'package:customer_app/common/widgets/product_card.dart';
import 'package:customer_app/features/products/data/models/product_models.dart';
import 'package:customer_app/features/search/data/models/search_models.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phase J–K Verification: 20 Customer Website Seeded SKUs (`packages/constants/src/seed-data.ts`)
/// verified against Mobile `CatalogProductModel.tryFromJson` and `ProductModels.tryFromJson`
/// + rendered cleanly via `BuildoraProductCard`.
void main() {
  final seededProducts = <Map<String, dynamic>>[
    {
      'id': 'prod-cem-1',
      'name': 'UltraTech Super Cement (PPC)',
      'slug': 'ultratech-super-cement-ppc-50kg',
      'sku': 'CEM-ULT-PPC-50KG',
      'brand': 'UltraTech',
      'categorySlug': 'cement-concrete',
      'price': 395,
      'mrp': 440,
      'unit': '50 kg Bag',
      'gstRate': 28,
      'stockCount': 500,
      'isAsap60': true,
      'rewardPointsPerUnit': 4,
      'bulkPricing': [
        {'minQuantity': 20, 'discountPercentage': 4, 'unitPrice': 379},
        {'minQuantity': 100, 'discountPercentage': 8, 'unitPrice': 363},
      ],
      'specifications': {'Grade': 'IS 1489 Part 1 PPC'},
      'images': ['https://example.com/cem1.jpg', 'https://example.com/cem2.jpg'],
    },
    {
      'id': 'prod-cem-2',
      'name': 'UltraTech Weather Plus Waterproof Cement',
      'slug': 'ultratech-weather-plus-waterproof-cement-50kg',
      'sku': 'CEM-ULT-WTR-50KG',
      'brand': 'UltraTech',
      'categorySlug': 'cement-concrete',
      'price': 435,
      'mrp': 480,
      'unit': '50 kg Bag',
      'gstRate': 28,
      'stockCount': 250,
      'isAsap60': true,
      'rewardPointsPerUnit': 5,
      'images': ['https://example.com/cemw.jpg'],
    },
    {
      'id': 'prod-cem-3',
      'name': 'Birla White Cement',
      'slug': 'birla-white-cement',
      'sku': 'CEM-BIR-WHT-50KG',
      'brand': 'Birla White',
      'categorySlug': 'cement-concrete',
      'price': 1240,
      'mrp': 1350,
      'unit': '1 Kg',
      'gstRate': 28,
      'hasVariants': true,
      'variants': [
        {'id': 'v1', 'sku': 'B1', 'name': '50 Kg', 'price': 1240, 'mrp': 1350, 'stock': 40, 'inStock': true},
        {'id': 'v2', 'sku': 'B2', 'name': '5 Kg', 'price': 140, 'mrp': 150, 'stock': 60, 'inStock': true},
      ],
      'images': ['https://example.com/birla.jpg'],
    },
    {
      'id': 'prod-tile-1',
      'name': 'Kajaria Double Charge Glazed Vitrified Tiles (2x2 ft)',
      'slug': 'kajaria-double-charge-vitrified-tiles-600x600',
      'sku': 'TIL-KAJ-DC-600',
      'brand': 'Kajaria',
      'categorySlug': 'tiling-tile-adhesives',
      'price': 880,
      'mrp': 1100,
      'unit': 'Box (4 Tiles / 15.5 Sq.ft)',
      'gstRate': 18,
      'stockCount': 120,
      'specifications': {'Tile Dimensions': '600 x 600 mm'},
      'images': ['https://example.com/tile1.jpg'],
    },
    {
      'id': 'prod-tile-2',
      'name': 'Roff T01 NCA Tile Adhesive, Grey, 30 Kg Bag',
      'slug': 'roff-t01-nca-tile-adhesive-30kg',
      'sku': 'TIL-ROF-T01-30KG',
      'brand': 'Roff',
      'categorySlug': 'tiling-tile-adhesives',
      'price': 430,
      'mrp': 460,
      'unit': '30 Kg Bag',
      'gstRate': 18,
      'stockCount': 90,
      'images': ['https://example.com/roff.jpg'],
    },
    {
      'id': 'prod-tile-3',
      'name': 'MYK Laticrete 303 Grey Tile Adhesive, 20Kg Bag',
      'slug': 'myk-laticrete-303-grey-tile-adhesive-20kg',
      'sku': 'TIL-MYK-303-20KG',
      'brand': 'MYK Laticrete',
      'categorySlug': 'tiling-tile-adhesives',
      'price': 255,
      'mrp': 300,
      'unit': '20 kg Bag',
      'gstRate': 18,
      'stockCount': 150,
      'images': ['https://example.com/myk1.jpg'],
    },
    {
      'id': 'prod-tile-4',
      'name': 'MYK Laticrete DWA 215 Tile Adhesive, 10 Kg',
      'slug': 'myk-laticrete-dwa-215-tile-adhesive-10kg',
      'sku': 'TIL-MYK-DWA-10KG',
      'brand': 'MYK Laticrete',
      'categorySlug': 'tiling-tile-adhesives',
      'price': 2025,
      'mrp': 3165,
      'unit': '10 kg Bucket',
      'gstRate': 18,
      'stockCount': 45,
      'images': ['https://example.com/myk2.jpg'],
    },
    {
      'id': 'prod-ply-century-sainik',
      'name': 'Century Sainik MR 303 Plywood',
      'slug': 'century-sainik-mr-303-plywood',
      'sku': 'PLY-CEN-SAINIK-303',
      'brand': 'CenturyPly',
      'categorySlug': 'plywood-mdf-hdhmr',
      'price': 1455,
      'mrp': 1547,
      'unit': 'Sheet',
      'gstRate': 18,
      'stockCount': 200,
      'specifications': {'Thickness': '19mm'},
      'images': ['https://example.com/ply1.jpg'],
    },
    {
      'id': 'prod-ply-1',
      'name': 'Greenply Club BWP Marine Grade Plywood (19mm, 8x4 ft)',
      'slug': 'greenply-club-bwp-marine-plywood-19mm-8x4',
      'sku': 'PLY-GRE-BWP-19MM',
      'brand': 'Greenply',
      'categorySlug': 'plywood-mdf-hdhmr',
      'price': 3150,
      'mrp': 3600,
      'unit': 'Sheet (8x4 ft)',
      'gstRate': 18,
      'stockCount': 220,
      'bulkPricing': [
        {'minQuantity': 5, 'discountPercentage': 4, 'unitPrice': 3024},
        {'minQuantity': 15, 'discountPercentage': 7, 'unitPrice': 2929},
      ],
      'images': ['https://example.com/greenply.jpg'],
    },
    {
      'id': 'prod-ply-2',
      'name': 'Action TESA HDHMR Moisture Resistant Board (18mm, 8x4 ft)',
      'slug': 'action-tesa-hdhmr-moisture-resistant-18mm',
      'sku': 'PLY-TES-HDHMR-18MM',
      'brand': 'Action TESA',
      'categorySlug': 'plywood-mdf-hdhmr',
      'price': 2180,
      'mrp': 2450,
      'unit': 'Sheet (8x4 ft)',
      'gstRate': 18,
      'stockCount': 85,
      'images': ['https://example.com/tesa.jpg'],
    },
    {
      'id': 'prod-adh-1',
      'name': 'Fevicol Marine Waterproof Wood Adhesive (5 kg)',
      'slug': 'fevicol-marine-waterproof-wood-adhesive-5kg',
      'sku': 'ADH-FEV-MAR-5KG',
      'brand': 'Fevicol',
      'categorySlug': 'adhesives',
      'price': 1390,
      'mrp': 1560,
      'unit': '5 kg Bucket',
      'gstRate': 18,
      'stockCount': 140,
      'images': ['https://example.com/fev.jpg'],
    },
    {
      'id': 'prod-wat-1',
      'name': 'Dr. Fixit 101 LW+ Integral Liquid Waterproofing Compound (5 Litre)',
      'slug': 'dr-fixit-101-lw-plus-integral-waterproofing-5l',
      'sku': 'WAT-FIX-101LW-5L',
      'brand': 'Dr. Fixit',
      'categorySlug': 'waterproofing',
      'price': 740,
      'mrp': 870,
      'unit': '5 Litre Can',
      'gstRate': 18,
      'stockCount': 110,
      'images': ['https://example.com/drfixit.jpg'],
    },
    {
      'id': 'prod-pnt-1',
      'name': 'Asian Paints Apex Ultima Weatherproof Exterior Emulsion (20 Litre)',
      'slug': 'asian-paints-apex-ultima-exterior-emulsion-20l',
      'sku': 'PNT-AP-ULT-20L',
      'brand': 'Asian Paints',
      'categorySlug': 'painting-finishes',
      'price': 6850,
      'mrp': 7800,
      'unit': '20 Litre Bucket',
      'gstRate': 18,
      'stockCount': 180,
      'images': ['https://example.com/paint.jpg'],
    },
    {
      'id': 'prod-elec-1',
      'name': 'Havells Life Line Plus S3 FRLS Single Core Copper Wire (2.5 sq mm, 90m)',
      'slug': 'havells-lifeline-plus-frls-copper-wire-2-5sqmm-90m',
      'sku': 'ELE-HAV-2.5-RED',
      'brand': 'Havells',
      'categorySlug': 'wires-mcb-distribution-boards',
      'price': 2680,
      'mrp': 3150,
      'unit': 'Coil (90 Metres)',
      'gstRate': 18,
      'stockCount': 320,
      'images': ['https://example.com/havells.jpg'],
    },
    {
      'id': 'prod-plumb-1',
      'name': 'Astral CPVC PRO SDR 11 Hot & Cold Water Pipe (1 Inch, 3 Metres)',
      'slug': 'astral-cpvc-pro-sdr11-pipe-1inch-3m',
      'sku': 'PLM-AST-CPVC-1IN-3M',
      'brand': 'Astral Pipes',
      'categorySlug': 'cpvc-pipes-overhead-tanks',
      'price': 385,
      'mrp': 450,
      'unit': 'Pipe (3 Metres / 10 ft)',
      'gstRate': 18,
      'stockCount': 400,
      'images': ['https://example.com/astral.jpg'],
    },
    {
      'id': 'prod-tool-1',
      'name': 'Bosch GBH 2-26 DRE Professional Rotary Hammer Drill (800W)',
      'slug': 'bosch-gbh-2-26-dre-rotary-hammer-drill-800w',
      'sku': 'TOL-BOS-GBH226-800W',
      'brand': 'Bosch',
      'categorySlug': 'power-tools-accessories',
      'price': 7850,
      'mrp': 9600,
      'unit': 'Unit (with Carrying Case)',
      'gstRate': 18,
      'stockCount': 30,
      'images': ['https://example.com/bosch.jpg'],
    },
    {
      'id': 'prod-lock-1',
      'name': 'Godrej Nav-Tal 8 Levers Brass Padlock (Heavy Duty)',
      'slug': 'godrej-nav-tal-8-levers-brass-padlock',
      'sku': 'LCK-GDJ-NAVTAL-8L',
      'brand': 'Godrej',
      'categorySlug': 'door-locks-hardware',
      'price': 640,
      'mrp': 750,
      'unit': 'Unit (3 Brass Keys)',
      'gstRate': 18,
      'stockCount': 190,
      'images': ['https://example.com/lock.jpg'],
    },
    {
      'id': 'prod-tank-1',
      'name': 'Supreme Silpulin 4-Layer Anti-Bacterial Overhead Water Tank (1000 Litres)',
      'slug': 'supreme-silpulin-4-layer-overhead-water-tank-1000l',
      'sku': 'TNK-SUP-1000L-4L',
      'brand': 'Supreme',
      'categorySlug': 'water-storage-tanks',
      'price': 7200,
      'mrp': 8500,
      'unit': '1000 Litre Tank',
      'gstRate': 18,
      'stockCount': 25,
      'images': ['https://example.com/tank.jpg'],
    },
    {
      'id': 'prod-cctv-1',
      'name': 'Hikvision 4MP ColorVu Outdoor IP PoE Bullet Surveillance Camera',
      'slug': 'hikvision-4mp-colorvu-outdoor-ip-poe-bullet-camera',
      'sku': 'SEC-HIK-CLR-4MP-BLT',
      'brand': 'Hikvision',
      'categorySlug': 'cctv-networking',
      'price': 3450,
      'mrp': 4200,
      'unit': 'Unit',
      'gstRate': 18,
      'stockCount': 55,
      'images': ['https://example.com/hik.jpg'],
    },
    {
      'id': 'prod-safe-1',
      'name': 'Karam FS 05 Steel-Toe Genuine Leather Industrial Safety Shoes (Size 8)',
      'slug': 'karam-fs05-steel-toe-leather-safety-shoes-size8',
      'sku': 'SAF-KRM-SHO-SZ8',
      'brand': 'Karam',
      'categorySlug': 'safety-workwear',
      'price': 1290,
      'mrp': 1650,
      'unit': 'Pair',
      'gstRate': 18,
      'stockCount': 120,
      'images': ['https://example.com/shoes.jpg'],
    },
  ];

  test('20 seeded Website products parse accurately across CatalogProductModel & ProductModels', () {
    expect(seededProducts.length, 20);
    for (final raw in seededProducts) {
      final cardItem = CatalogProductModel.tryFromJson(raw);
      final pdpItem = ProductDetailModel.tryFromJson(raw);

      expect(cardItem, isNotNull, reason: 'Card parse failed: ${raw['slug']}');
      expect(pdpItem, isNotNull, reason: 'PDP parse failed: ${raw['slug']}');

      expect(cardItem!.id, raw['id']);
      expect(cardItem.name, raw['name']);
      expect(cardItem.price, (raw['price'] as num).toDouble());
      expect(cardItem.mrp, (raw['mrp'] as num).toDouble());
      expect(cardItem.gstRate, (raw['gstRate'] as num).toDouble());
      expect(cardItem.unit, raw['unit']);

      expect(pdpItem!.id, raw['id']);
      expect(pdpItem.price, (raw['price'] as num).toDouble());
      expect(pdpItem.gstRate, (raw['gstRate'] as num).toDouble());
    }
  });

  testWidgets('BuildoraProductCard renders multi-image + bulk + rewards SKU cleanly at 320px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ultraTech = CatalogProductModel.tryFromJson(seededProducts.first)!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 175,
            child: BuildoraProductCard(
              name: ultraTech.name,
              unit: ultraTech.unit,
              specSubtitle: ultraTech.specSubtitle,
              sellingPrice: ultraTech.price,
              mrp: ultraTech.mrp,
              imageUrls: ultraTech.imageUrls,
              isAsap60: ultraTech.isAsap60,
              bulkPricing: ultraTech.bulkPricing,
              rewardPointsPerUnit: ultraTech.rewardPointsPerUnit,
              onAddToCart: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('UltraTech'), findsOneWidget);
  });

  testWidgets(
      'All 20 products + large/decimal prices render cleanly in 2-col grid without truncation, gap, or overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final parsedAll = seededProducts
        .map(CatalogProductModel.tryFromJson)
        .whereType<CatalogProductItem>()
        .toList();
    expect(parsedAll.length, 20);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayoutBuilder(
            builder: (ctx, constraints) {
              const cols = 2;
              final cardWidth = (constraints.maxWidth - 24 - 12) / cols;
              final extent = BuildoraProductCard.preferredGridExtent(
                cardWidth: cardWidth,
                textScale: MediaQuery.textScalerOf(ctx).scale(1.0),
              );
              return GridView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: parsedAll.length + 2,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: extent,
                ),
                itemBuilder: (_, idx) {
                  if (idx == parsedAll.length) {
                    return const BuildoraProductCard(
                      key: Key('large_price_card'),
                      name: 'Commercial Steel Truss Bundle',
                      brand: 'JSW Steel',
                      sellingPrice: 125000,
                      mrp: 145000,
                      unit: 'Tonne',
                      freeDeliveryThreshold: 1000,
                    );
                  }
                  if (idx == parsedAll.length + 1) {
                    return const BuildoraProductCard(
                      key: Key('decimal_price_card'),
                      name: 'Precision Tile Spacer Pack',
                      brand: 'Roff',
                      sellingPrice: 1250.50,
                      mrp: 1499.50,
                      unit: 'Box',
                      isAsap60: false,
                    );
                  }
                  final p = parsedAll[idx];
                  return BuildoraProductCard(
                    name: p.name,
                    brand: p.brand.isNotEmpty ? p.brand : null,
                    imageUrl: p.imageUrl,
                    imageUrls: p.imageUrls,
                    sellingPrice: p.price,
                    mrp: p.mrp,
                    discountPercent: p.discount > 0 ? p.discount : null,
                    unit: p.unit.isNotEmpty ? p.unit : 'unit',
                    availableStock: p.availableStock,
                    isAsap60: p.isAsap60,
                    bulkPricing: p.bulkPricing,
                    freeDeliveryThreshold: 1000,
                    specSubtitle:
                        p.specSubtitle.isNotEmpty ? p.specSubtitle : null,
                  );
                },
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Scroll to verify large & decimal price cards also render cleanly without overflow/truncation
    await tester.scrollUntilVisible(
      find.byKey(const Key('decimal_price_card')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(find.text('₹1,25,000'), findsOneWidget);
    expect(find.text('₹1,45,000'), findsOneWidget);
    expect(find.text('₹1,250.50'), findsOneWidget);
    expect(find.text('₹1,499.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
