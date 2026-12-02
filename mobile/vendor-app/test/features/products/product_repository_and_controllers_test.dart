import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/file_upload_models.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/products/data/models/product_models.dart';
import 'package:vendor_app/features/products/data/product_api_service.dart';
import 'package:vendor_app/features/products/data/product_repository.dart';
import 'package:vendor_app/features/products/presentation/providers/product_providers.dart';

class _MockProductRepository extends Mock implements ProductRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

Uint8List _validPngBytes() {
  final bytes = Uint8List(32);
  bytes.setRange(0, 8, <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final bd = ByteData.sublistView(bytes);
  bd.setUint32(16, 600, Endian.big);
  bd.setUint32(20, 600, Endian.big);
  return bytes;
}

VendorTaxonomyBundle _sampleTaxonomy() {
  return const VendorTaxonomyBundle(
    mainCategories: <MainCategoryNode>[
      MainCategoryNode(id: 'mc-elec', name: 'Electrical', slug: 'electrical'),
    ],
    childCategories: <ChildCategoryNode>[
      ChildCategoryNode(
        id: 'cc-wire',
        mainCategoryId: 'mc-elec',
        name: 'Wires & Cables',
        slug: 'wires-cables',
      ),
    ],
    productTypes: <ProductTypeNode>[
      ProductTypeNode(
        id: 'pt-fr',
        childCategoryId: 'cc-wire',
        name: 'FR House Wire',
        slug: 'fr-house-wire',
      ),
    ],
    brands: <CatalogBrandNode>[
      CatalogBrandNode(id: 'br-polycab', name: 'Polycab'),
    ],
    warehouses: <CatalogWarehouseNode>[
      CatalogWarehouseNode(id: 'wh-1', name: 'Peenya Hub', city: 'Bengaluru'),
    ],
  );
}

VendorProductModel _sampleProduct({
  String id = 'vp-6166',
  ProductApprovalStatus approvalStatus = ProductApprovalStatus.pendingApproval,
  ProductDisplayStatus displayStatus = ProductDisplayStatus.pendingApproval,
  bool isActive = false,
  String? rejectionReason,
}) {
  return VendorProductModel(
    id: id,
    vendorId: 'vnd-1',
    name: 'Electrical Wires and Cables',
    sku: 'SKU-BLR-6166',
    brand: 'Polycab',
    brandId: 'br-polycab',
    mainCategoryId: 'mc-elec',
    mainCategoryName: 'Electrical',
    childCategoryId: 'cc-wire',
    childCategoryName: 'Wires & Cables',
    productTypeId: 'pt-fr',
    productTypeName: 'FR House Wire',
    price: 1850,
    mrp: 2400,
    gstRate: 18,
    unit: 'Coil',
    stockCount: 50,
    moq: 1,
    imageItems: const <ProductImageItem>[
      ProductImageItem(id: 'i1', url: 'https://cdn.buildora.in/1.jpg'),
      ProductImageItem(id: 'i2', url: 'https://cdn.buildora.in/2.jpg'),
      ProductImageItem(id: 'i3', url: 'https://cdn.buildora.in/3.jpg'),
    ],
    highlights: const <String>['99.97% pure copper conductor'],
    description: 'IS:694 flame-retardant house wire',
    descriptionHtml: '<p>IS:694 flame-retardant house wire</p>',
    approvalStatus: approvalStatus,
    displayStatus: displayStatus,
    isActive: isActive,
    rejectionReason: rejectionReason,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(ProductDisplayStatus.all);
  });

  group('RemoteProductRepository security boundary', () {
    test('strips Admin-only approval keys before create/update calls',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-123');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      Map<String, dynamic>? capturedBody;
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/vendor/products') {
              capturedBody = Map<String, dynamic>.from(options.data as Map);
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 201,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Submitted',
                    'data': _sampleProduct().toMapForTest(),
                  },
                ),
              );
              return;
            }
            handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
        config: const AppConfig(
          environment: AppEnvironment.development,
          appName: 'BUILDORA Vendor Test',
          apiBaseUrl: 'https://test.local',
          socketOriginUrl: 'https://test.local',
          defaultTenantId: 'tenant-1',
          requestTimeout: Duration(seconds: 10),
          uploadTimeout: Duration(seconds: 20),
          enableDebugLogs: false,
          enableSocketRealtime: false,
        ),
        secureStorage: secure,
        preferences: prefs,
        logger: AppLogger(enabled: false),
        onSessionExpired: () async {},
        dioOverride: dio,
        refreshDioOverride: dio,
      );
      final repo = RemoteProductRepository(
        ProductApiService(
          apiClient: apiClient,
          uploadService: VendorFileUploadService(apiClient),
        ),
      );

      await repo.createProduct(
        idempotencyKey: 'idem-1',
        payload: <String, dynamic>{
          'name': 'Wire',
          'sku': 'SKU-BLR-6166',
          'approvalStatus': 'APPROVED',
          'approvedBy': 'spoofed-admin',
          'isSuspended': false,
        },
      );

      expect(capturedBody, isNotNull);
      expect(capturedBody!.containsKey('approvedBy'), isFalse);
      expect(capturedBody!.containsKey('approvalStatus'), isFalse);
      expect(capturedBody!.containsKey('isSuspended'), isFalse);
    });
  });

  group('ProductListController & ProductDetailController', () {
    test(
        'filters products, toggles approved visibility, and refreshes on Socket.IO event',
        () async {
      final mockRepo = _MockProductRepository();
      final mockSocket = _MockSocketService();
      final socketStream = StreamController<SocketEventEnvelope>.broadcast();
      when(() => mockSocket.events).thenAnswer((_) => socketStream.stream);

      final approvedProd = _sampleProduct(
        id: 'vp-approved',
        approvalStatus: ProductApprovalStatus.approved,
        displayStatus: ProductDisplayStatus.active,
        isActive: true,
      );
      final hiddenProd = _sampleProduct(
        id: 'vp-approved',
        approvalStatus: ProductApprovalStatus.approved,
        displayStatus: ProductDisplayStatus.inactive,
        isActive: false,
      );

      when(
        () => mockRepo.fetchProducts(
          status: any(named: 'status'),
          category: any(named: 'category'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => VendorProductListPage(
          items: <VendorProductModel>[approvedProd],
          total: 1,
        ),
      );
      when(
        () => mockRepo.toggleProductActive(id: 'vp-approved', isActive: false),
      ).thenAnswer(
        (_) async => VendorProductMutationResult(
          product: hiddenProd,
          message: 'Updated',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          productRepositoryProvider.overrideWithValue(mockRepo),
          socketServiceProvider.overrideWithValue(mockSocket),
        ],
      );
      addTearDown(() async {
        await socketStream.close();
        container.dispose();
      });

      final ctrl = container.read(productListControllerProvider.notifier);
      await ctrl.initialize();
      expect(container.read(productListControllerProvider).items, hasLength(1));

      await ctrl.toggleProductActive(approvedProd);
      expect(
        container.read(productListControllerProvider).items.single.isActive,
        isFalse,
      );

      socketStream.add(
        SocketEventEnvelope(
          eventName: SocketEvents.productApproved,
          payload: const <String, dynamic>{'productId': 'vp-approved'},
          receivedAt: DateTime(2026, 12, 2),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(
        () => mockRepo.fetchProducts(
          status: any(named: 'status'),
          category: any(named: 'category'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).called(2);
    });
  });

  group('ProductWizardController lifecycle', () {
    test(
        'blocks submit with <3 photos, uploads 3 images, and submits with Idempotency-Key',
        () async {
      final mockRepo = _MockProductRepository();
      when(() => mockRepo.fetchTaxonomy())
          .thenAnswer((_) async => _sampleTaxonomy());
      when(
        () => mockRepo.fetchCategoryFields(
          childCategoryId: 'cc-wire',
          productTypeId: any(named: 'productTypeId'),
          newLaunchCollectionId: any(named: 'newLaunchCollectionId'),
        ),
      ).thenAnswer(
        (_) async => const <CategoryFieldSchemaModel>[
          CategoryFieldSchemaModel(
            fieldKey: 'conductor',
            label: 'Conductor',
            fieldType: 'text',
            isRequired: true,
          ),
        ],
      );

      var uploadSeq = 0;
      when(
        () => mockRepo.uploadProductImage(
          bytes: any(named: 'bytes'),
          fileName: any(named: 'fileName'),
          onProgress: any(named: 'onProgress'),
        ),
      ).thenAnswer((_) async {
        uploadSeq++;
        return UploadedAssetResult(
          url: 'https://cdn.buildora.in/img-$uploadSeq.png',
          publicId: 'img-$uploadSeq',
          width: 600,
          height: 600,
          bytes: 32,
          format: 'png',
        );
      });

      final createdCompleter = Completer<VendorProductMutationResult>();
      when(
        () => mockRepo.createProduct(
          payload: any(named: 'payload'),
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      ).thenAnswer((_) => createdCompleter.future);
      when(
        () => mockRepo.fetchProducts(
          status: any(named: 'status'),
          category: any(named: 'category'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const VendorProductListPage(
            items: <VendorProductModel>[], total: 0),
      );

      final container = ProviderContainer(
        overrides: [
          productRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);

      final provider = productWizardControllerProvider(null);
      final ctrl = container.read(provider.notifier);
      await ctrl.initialize();

      await ctrl.selectMainCategory('mc-elec');
      ctrl.updateForm(
        (f) => f.copyWith(
          name: 'Electrical Wires and Cables',
          sku: 'SKU-BLR-6166',
          brand: 'Polycab',
          priceText: '1850',
          mrpText: '2400',
          stockCountText: '100',
          highlights: const <String>['99.97% pure electrolytic copper'],
          descriptionHtml: '<p>IS:694 certified copper house wire.</p>',
        ),
      );
      ctrl.setCategoryAttribute('conductor', 'Electrolytic Copper');

      // Attempt submit before uploading 3 images -> fails on step 3 (Media & Policy)
      final blocked = await ctrl.submitForApproval();
      expect(blocked, isFalse);
      expect(container.read(provider).errorMessage,
          contains('at least 3 product images'));

      // Upload 3 valid PNG images
      final png = _validPngBytes();
      await ctrl.uploadImages(<({Uint8List bytes, String fileName})>[
        (bytes: png, fileName: 'wire1.png'),
        (bytes: png, fileName: 'wire2.png'),
        (bytes: png, fileName: 'wire3.png'),
      ]);
      expect(container.read(provider).form.imageItems, hasLength(3));

      // Trigger concurrent submissions -> duplicate submit lock allows only 1 call
      final f1 = ctrl.submitForApproval();
      final f2 = ctrl.submitForApproval();
      expect(await f2, isFalse);

      createdCompleter.complete(
        VendorProductMutationResult(
          product: _sampleProduct(),
          message: 'Submitted for Company Admin approval.',
        ),
      );
      expect(await f1, isTrue);
      verify(
        () => mockRepo.createProduct(
          payload: any(named: 'payload'),
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      ).called(1);
    });

    test('pre-fills rejected product and calls updateProduct on resubmission',
        () async {
      final mockRepo = _MockProductRepository();
      final rejected = _sampleProduct(
        id: 'vp-rej-1',
        approvalStatus: ProductApprovalStatus.rejected,
        displayStatus: ProductDisplayStatus.rejected,
        rejectionReason: 'Update MRP to match invoice',
      );
      when(() => mockRepo.fetchTaxonomy())
          .thenAnswer((_) async => _sampleTaxonomy());
      when(() => mockRepo.fetchProductById('vp-rej-1'))
          .thenAnswer((_) async => rejected);
      when(
        () => mockRepo.fetchCategoryFields(
          childCategoryId: 'cc-wire',
          productTypeId: any(named: 'productTypeId'),
          newLaunchCollectionId: any(named: 'newLaunchCollectionId'),
        ),
      ).thenAnswer((_) async => const <CategoryFieldSchemaModel>[]);
      when(
        () => mockRepo.updateProduct(
          id: 'vp-rej-1',
          payload: any(named: 'payload'),
        ),
      ).thenAnswer(
        (_) async => VendorProductMutationResult(
          product: _sampleProduct(id: 'vp-rej-1'),
          message: 'Product resubmitted for approval.',
        ),
      );
      when(
        () => mockRepo.fetchProducts(
          status: any(named: 'status'),
          category: any(named: 'category'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const VendorProductListPage(
            items: <VendorProductModel>[], total: 0),
      );

      final container = ProviderContainer(
        overrides: [
          productRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);

      final provider = productWizardControllerProvider('vp-rej-1');
      final ctrl = container.read(provider.notifier);
      await ctrl.initialize();

      expect(container.read(provider).isRejectedResubmission, isTrue);
      ctrl.updateForm((f) => f.copyWith(mrpText: '2300'));
      final ok = await ctrl.submitForApproval();
      expect(ok, isTrue);
      verify(
        () => mockRepo.updateProduct(
          id: 'vp-rej-1',
          payload: any(named: 'payload'),
        ),
      ).called(1);
    });
  });
}

extension on VendorProductModel {
  Map<String, dynamic> toMapForTest() => <String, dynamic>{
        'id': id,
        'vendorId': vendorId,
        'name': name,
        'sku': sku,
        'brand': brand,
        'price': price,
        'mrp': mrp,
        'stockCount': stockCount,
        'approvalStatus': approvalStatus.apiValue,
        'status': displayStatus.apiValue,
        'isActive': isActive,
      };
}
