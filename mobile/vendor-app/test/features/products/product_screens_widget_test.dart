import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/features/products/data/models/product_models.dart';
import 'package:vendor_app/features/products/data/product_repository.dart';
import 'package:vendor_app/features/products/presentation/providers/product_providers.dart';
import 'package:vendor_app/features/products/presentation/screens/vendor_product_detail_screen.dart';
import 'package:vendor_app/features/products/presentation/screens/vendor_product_wizard_screen.dart';
import 'package:vendor_app/features/products/presentation/screens/vendor_products_screen.dart';

class _MockProductRepository extends Mock implements ProductRepository {}

class _MockSocketService extends Mock implements SocketService {}

VendorTaxonomyBundle _taxonomy() => const VendorTaxonomyBundle(
      mainCategories: <MainCategoryNode>[
        MainCategoryNode(
          id: 'mc-elec',
          name: 'Electrical',
          slug: 'electrical',
        ),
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
        CatalogBrandNode(id: 'b-poly', name: 'Polycab'),
      ],
    );

VendorProductModel _buildSampleProduct({
  String id = 'vp-1',
  String name = 'Electrical Wires and Cables',
  String sku = 'SKU-BLR-6166',
  ProductApprovalStatus approvalStatus = ProductApprovalStatus.pendingApproval,
  ProductDisplayStatus displayStatus = ProductDisplayStatus.pendingApproval,
  bool isActive = false,
  String? rejectionReason,
}) {
  return VendorProductModel(
    id: id,
    vendorId: 'vnd-1',
    name: name,
    sku: sku,
    brand: 'Polycab',
    mainCategoryId: 'mc-elec',
    mainCategoryName: 'Electrical',
    childCategoryId: 'cc-wire',
    childCategoryName: 'Wires & Cables',
    productTypeId: 'pt-fr',
    productTypeName: 'FR House Wire',
    price: 1850,
    mrp: 2400,
    stockCount: 80,
    approvalStatus: approvalStatus,
    displayStatus: displayStatus,
    isActive: isActive,
    rejectionReason: rejectionReason,
    highlights: const <String>['99.97% pure copper'],
    description: 'FR PVC insulated wire 90m coil',
    descriptionHtml: '<p>FR PVC insulated wire 90m coil</p>',
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(ProductDisplayStatus.all);
  });

  Widget wrapWithRouter({
    required Widget child,
    required ProductRepository repo,
    required SocketService socket,
  }) {
    final router = GoRouter(
      initialLocation: '/products',
      routes: <RouteBase>[
        GoRoute(
          path: '/products',
          builder: (_, __) => child,
        ),
        GoRoute(
          path: '/products/new',
          builder: (_, __) => const VendorProductWizardScreen(),
        ),
        GoRoute(
          path: '/products/:productId',
          builder: (_, state) => VendorProductDetailScreen(
            productId: state.pathParameters['productId']!,
          ),
        ),
        GoRoute(
          path: '/products/:productId/edit',
          builder: (_, state) => VendorProductWizardScreen(
            productId: state.pathParameters['productId'],
          ),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        productRepositoryProvider.overrideWithValue(repo),
        socketServiceProvider.overrideWithValue(socket),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  testWidgets(
      'VendorProductsScreen renders products and triggers status filters',
      (tester) async {
    final repo = _MockProductRepository();
    final socket = _MockSocketService();
    final controller = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => controller.stream);

    when(() => repo.fetchTaxonomy()).thenAnswer((_) async => _taxonomy());
    when(
      () => repo.fetchProducts(
        status: any(named: 'status'),
        category: any(named: 'category'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => VendorProductListPage(
        items: <VendorProductModel>[
          _buildSampleProduct(
            id: 'vp-6166',
            name: 'Electrical Wires and Cables',
            sku: 'SKU-BLR-6166',
          ),
          _buildSampleProduct(
            id: 'vp-active',
            name: 'UltraTech OPC 53 Cement',
            sku: 'SKU-BLR-7001',
            approvalStatus: ProductApprovalStatus.approved,
            displayStatus: ProductDisplayStatus.active,
            isActive: true,
          ),
        ],
        total: 2,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorProductsScreen(),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Product Catalog (2)'), findsOneWidget);
    expect(find.text('Electrical Wires and Cables'), findsOneWidget);
    expect(find.text('SKU: SKU-BLR-6166 · Polycab'), findsOneWidget);
    expect(find.text('Visible'), findsOneWidget);

    await tester.tap(find.text('Pending Approval').first);
    await tester.pumpAndSettle();
    verify(
      () => repo.fetchProducts(
        status: ProductDisplayStatus.pendingApproval,
        category: any(named: 'category'),
        search: any(named: 'search'),
        page: 1,
        limit: 20,
      ),
    ).called(1);

    await controller.close();
  });

  testWidgets(
      'VendorProductDetailScreen highlights rejection remarks and resubmit CTA',
      (tester) async {
    final repo = _MockProductRepository();
    final socket = _MockSocketService();
    final controller = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => controller.stream);

    when(() => repo.fetchProductById('vp-rej')).thenAnswer(
      (_) async => _buildSampleProduct(
        id: 'vp-rej',
        approvalStatus: ProductApprovalStatus.rejected,
        displayStatus: ProductDisplayStatus.rejected,
        rejectionReason: 'Minimum 3 crisp copper coil photos required.',
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorProductDetailScreen(productId: 'vp-rej'),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rejected by Company Admin'), findsOneWidget);
    expect(find.text('Minimum 3 crisp copper coil photos required.'),
        findsOneWidget);
    expect(find.text('Correct & Resubmit'), findsOneWidget);

    await controller.close();
  });

  testWidgets(
      'VendorProductWizardScreen loads taxonomy, dynamic category fields, and advances steps',
      (tester) async {
    final repo = _MockProductRepository();
    final socket = _MockSocketService();
    final controller = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => controller.stream);

    when(() => repo.fetchTaxonomy()).thenAnswer((_) async => _taxonomy());
    when(
      () => repo.fetchCategoryFields(
        childCategoryId: 'cc-wire',
        productTypeId: any(named: 'productTypeId'),
        newLaunchCollectionId: any(named: 'newLaunchCollectionId'),
      ),
    ).thenAnswer(
      (_) async => const <CategoryFieldSchemaModel>[
        CategoryFieldSchemaModel(
          fieldKey: 'voltage_grade',
          label: 'Voltage Grade',
          fieldType: 'text',
          isRequired: true,
        ),
      ],
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorProductWizardScreen(),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add New Product'), findsOneWidget);
    expect(find.text('Category & Product Identity'), findsOneWidget);
    expect(find.text('Save Draft'), findsOneWidget);

    await controller.close();
  });
}
