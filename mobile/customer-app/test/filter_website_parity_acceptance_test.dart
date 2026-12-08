import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/category_detail_screen.dart';
import 'package:customer_app/features/filters/data/models/filter_models.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/filters/presentation/widgets/filter_bottom_sheet.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemCart implements CartRepository {
  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      const CartSnapshot();
  @override
  Future<void> clearLocalGuestCart() async {}
  @override
  Future<CartSnapshot> clearServerCart() async => const CartSnapshot();
  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      const CartSnapshot();
  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];
  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      const CartSnapshot();
  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      const CartSnapshot();
  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}
  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      const CartSnapshot();
  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      const CartSnapshot();
}

class _MemWish implements WishlistRepository {
  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async =>
      const [];
  @override
  Future<List<WishlistProductItem>> fetchWishlist({
    CancelToken? cancelToken,
  }) async =>
      const [];
  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async =>
      const WishlistMoveToCartResult(wishlist: [], cart: CartSnapshot());
  @override
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async =>
      const [];
}

TaxonomyHierarchySnapshot _buildWebsiteParityTaxonomy() {
  const switchesChild = ChildCategoryNode(
    id: 'cat-12',
    name: 'Switches & Sockets',
    slug: 'switches-sockets',
    sortOrder: 1,
    productCount: 6,
    mainCategoryId: 'mc-3',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );
  const wiresChild = ChildCategoryNode(
    id: 'cat-11',
    name: 'Wires, MCB & Distribution Boards',
    slug: 'wires-mcb-distribution-boards',
    sortOrder: 2,
    productCount: 4,
    mainCategoryId: 'mc-3',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );
  const cementChild = ChildCategoryNode(
    id: 'cat-1',
    name: 'Cement',
    slug: 'cement',
    sortOrder: 1,
    productCount: 3,
    mainCategoryId: 'mc-1',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
  );
  const paintingChild = ChildCategoryNode(
    id: 'cat-6',
    name: 'Painting',
    slug: 'painting',
    sortOrder: 2,
    productCount: 2,
    mainCategoryId: 'mc-1',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
  );
  const hingesChild = ChildCategoryNode(
    id: 'cat-7',
    name: 'Hinges, Channels & Handles',
    slug: 'hinges-channels-handles',
    sortOrder: 1,
    productCount: 2,
    mainCategoryId: 'mc-2',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );
  const emptyMiscChild = ChildCategoryNode(
    id: 'cat-empty-misc',
    name: 'Unconfigured Custom Category',
    slug: 'unconfigured-misc',
    sortOrder: 3,
    productCount: 1,
    mainCategoryId: 'mc-2',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );

  const electricalMain = MainCategoryNode(
    id: 'mc-3',
    name: 'Electrical',
    slug: 'electrical',
    sortOrder: 1,
    productCount: 10,
    showInNavigation: true,
    isActive: true,
    childCategories: [switchesChild, wiresChild],
  );
  const civilMain = MainCategoryNode(
    id: 'mc-1',
    name: 'Civil & Interiors',
    slug: 'civil-interiors',
    sortOrder: 2,
    productCount: 5,
    showInNavigation: true,
    isActive: true,
    childCategories: [cementChild, paintingChild],
  );
  const furnitureMain = MainCategoryNode(
    id: 'mc-2',
    name: 'Furniture & Architectural Hardware',
    slug: 'furniture-hardware',
    sortOrder: 3,
    productCount: 3,
    showInNavigation: true,
    isActive: true,
    childCategories: [hingesChild, emptyMiscChild],
  );

  return TaxonomyHierarchySnapshot(
    mainCategories: const [electricalMain, civilMain, furnitureMain],
    childCategories: const [
      switchesChild,
      wiresChild,
      cementChild,
      paintingChild,
      hingesChild,
      emptyMiscChild,
    ],
    productTypes: const [],
    fetchedAt: DateTime(2026, 12, 8),
  );
}

class _ParityCatRepo implements CategoriesRepository {
  final snapshot = _buildWebsiteParityTaxonomy();

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      snapshot;

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final norm = slugOrId.trim().toLowerCase();
    final main = snapshot.findMainByIdOrSlug(norm);
    if (main != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: main,
        childCategories: main.childCategories,
        fetchedAt: DateTime(2026, 12, 8),
      );
    }
    final child = snapshot.findChildByIdOrSlug(norm);
    if (child != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.child,
        mainCategory: snapshot.findMainByIdOrSlug(child.mainCategorySlug),
        childCategory: child,
        fetchedAt: DateTime(2026, 12, 8),
      );
    }
    throw CategoryUnavailableException(slugOrId: slugOrId);
  }

  @override
  void clearCache() {}
}

class _ParityProductRow {
  final String mainSlug;
  final String childSlug;
  final Map<String, String> specs;
  final CatalogProductItem item;

  const _ParityProductRow({
    required this.mainSlug,
    required this.childSlug,
    required this.specs,
    required this.item,
  });
}

class _ParitySearchRepo implements SearchRepository {
  final List<ActiveCatalogFilters> requests = [];

  static const _rows = <_ParityProductRow>[
    _ParityProductRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      specs: {
        'type': 'Cover Plate Frame',
        'size': '2 Module',
        'colour': 'Pure White',
        'material': 'Polycarbonate FR Grade',
      },
      item: CatalogProductItem(
        id: 'sw-1',
        name: 'Anchor Tresa Plate with Frame, White',
        slug: 'anchor-tresa-plate',
        brand: 'Anchor',
        price: 92,
        mrp: 191,
        discount: 52,
        unit: 'Piece',
        availableStock: 100,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      specs: {
        'type': 'Modular Switch',
        'size': '1 Module',
        'colour': 'Anthracite Matt Grey',
        'material': 'UV Stabilized Polycarbonate',
      },
      item: CatalogProductItem(
        id: 'sw-2',
        name: 'Legrand Myrius NextGen Plate',
        slug: 'legrand-myrius-plate',
        brand: 'Legrand',
        price: 134,
        mrp: 220,
        discount: 39,
        unit: 'Piece',
        availableStock: 80,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      specs: {
        'type': 'Cover Plate Frame',
        'size': '4 Module',
        'colour': 'Pure White',
        'material': 'Polycarbonate FR Grade',
      },
      item: CatalogProductItem(
        id: 'sw-3',
        name: 'Hi-Fi Modular Switch Plate 4M',
        slug: 'hifi-switch-plate',
        brand: 'Hi-Fi',
        price: 78,
        mrp: 110,
        discount: 29,
        unit: 'Piece',
        availableStock: 0,
        inStock: false,
        isAsap60: true,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'civil-interiors',
      childSlug: 'cement',
      specs: {
        'type': 'White Portland Cement',
        'grade': 'White Cement 53 Grade',
        'packSize': '50 Kg',
        'colour': 'Super White',
      },
      item: CatalogProductItem(
        id: 'cem-1',
        name: 'Birla White Architectural Cement',
        slug: 'birla-white-cement',
        brand: 'Birla White',
        price: 1240,
        mrp: 1350,
        discount: 8,
        unit: '50 Kg Bag',
        availableStock: 60,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'civil-interiors',
      childSlug: 'cement',
      specs: {
        'type': 'OPC 53 Grade',
        'grade': 'Grade 53',
        'packSize': '50 Kg',
        'colour': 'Grey',
      },
      item: CatalogProductItem(
        id: 'cem-2',
        name: 'UltraTech OPC 53 Heavy Duty Cement',
        slug: 'ultratech-opc-53',
        brand: 'UltraTech',
        price: 420,
        mrp: 460,
        discount: 9,
        unit: '50 Kg Bag',
        availableStock: 90,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'furniture-hardware',
      childSlug: 'hinges-channels-handles',
      specs: {
        'type': 'Soft-Close Hydraulic Auto-Hinge',
        'material': 'Stainless Steel 304 Grade',
      },
      item: CatalogProductItem(
        id: 'hw-1',
        name: 'Hettich Soft-Close Hydraulic Auto Hinge',
        slug: 'hettich-soft-close-hinge',
        brand: 'Hettich',
        price: 290,
        mrp: 340,
        discount: 15,
        unit: 'Pair',
        availableStock: 120,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'hinges-channels-handles',
        childCategoryName: 'Hinges, Channels & Handles',
      ),
    ),
    _ParityProductRow(
      mainSlug: 'furniture-hardware',
      childSlug: 'unconfigured-misc',
      specs: {},
      item: CatalogProductItem(
        id: 'misc-1',
        name: 'Custom Brass Architectural Bracket',
        slug: 'custom-brass-bracket',
        brand: 'Generic',
        price: 199,
        mrp: 249,
        discount: 20,
        unit: 'Piece',
        availableStock: 10,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'unconfigured-misc',
        childCategoryName: 'Unconfigured Custom Category',
      ),
    ),
  ];

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    requests.add(filters);
    var matches = List<_ParityProductRow>.from(_rows);
    if (filters.mainCategorySlug != null &&
        filters.mainCategorySlug!.isNotEmpty) {
      matches = matches
          .where((r) => r.mainSlug == filters.mainCategorySlug)
          .toList();
    }
    if (filters.categorySlug != null && filters.categorySlug!.isNotEmpty) {
      matches = matches
          .where((r) => r.childSlug == filters.categorySlug)
          .toList();
    }
    if (filters.selectedChildCategories.isNotEmpty) {
      matches = matches
          .where((r) => filters.selectedChildCategories.contains(r.childSlug))
          .toList();
    }
    if (filters.selectedBrands.isNotEmpty) {
      matches = matches
          .where((r) => filters.selectedBrands.contains(r.item.brand))
          .toList();
    }
    if (filters.inStockOnly) {
      matches = matches.where((r) => r.item.inStock).toList();
    }
    if (filters.asapOnly) {
      matches = matches.where((r) => r.item.isAsap60).toList();
    }
    if (filters.minPrice != null) {
      matches = matches.where((r) => r.item.price >= filters.minPrice!).toList();
    }
    if (filters.maxPrice != null) {
      matches = matches.where((r) => r.item.price <= filters.maxPrice!).toList();
    }
    for (final entry in filters.specifications.entries) {
      if (entry.value.isEmpty) continue;
      matches = matches.where((r) {
        final actual = r.specs[entry.key];
        return actual != null && entry.value.contains(actual);
      }).toList();
    }
    final items = matches.map((r) => r.item).toList();
    if (filters.sortBy == CatalogSortOption.priceLowToHigh) {
      items.sort((a, b) => a.price.compareTo(b.price));
    } else if (filters.sortBy == CatalogSortOption.priceHighToLow) {
      items.sort((a, b) => b.price.compareTo(a.price));
    }
    return PaginatedProductsResult(
      items: items,
      total: items.length,
      page: page,
      limit: limit,
      totalPages: 1,
    );
  }

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      SearchSuggestionsBundle(query: query);

  @override
  List<String> loadRecentSearches() => const [];
  @override
  Future<void> saveRecentSearch(String term) async {}
  @override
  Future<void> removeRecentSearch(String term) async {}
  @override
  Future<void> clearRecentSearches() async {}
}

class _WebsiteParityFilterRepo implements FilterRepository {
  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final child = (contextFilters.categorySlug ?? '').toLowerCase();
    final main = (contextFilters.mainCategorySlug ?? '').toLowerCase();

    if (child == 'switches-sockets') {
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 3,
        'availableFilters': [
          {
            'id': 'brand',
            'name': 'Brand',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': 'Anchor', 'label': 'Anchor', 'count': 3},
              {'value': 'Hi-Fi', 'label': 'Hi-Fi', 'count': 1},
              {'value': 'Legrand', 'label': 'Legrand', 'count': 2},
              {'value': 'Schneider', 'label': 'Schneider', 'count': 1},
              {'value': 'Havells', 'label': 'Havells', 'count': 1},
            ],
          },
          {
            'id': 'type',
            'name': 'Type',
            'type': 'checkbox',
            'selectionMode': 'SINGLE',
            'options': [
              {'value': 'Cover Plate Frame', 'label': 'Cover Plate Frame', 'count': 2},
              {'value': 'Modular Switch', 'label': 'Modular Switch', 'count': 1},
            ],
          },
          {
            'id': 'size',
            'name': 'Size',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': '1 Module', 'label': '1 Module', 'count': 1},
              {'value': '2 Module', 'label': '2 Module', 'count': 1},
              {'value': '4 Module', 'label': '4 Module', 'count': 1},
            ],
          },
          {
            'id': 'colour',
            'name': 'Colors',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': 'Pure White', 'label': 'Pure White', 'count': 2},
              {'value': 'Anthracite Matt Grey', 'label': 'Anthracite Matt Grey', 'count': 1},
            ],
          },
          {
            'id': 'material',
            'name': 'Material',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': 'Polycarbonate FR Grade', 'label': 'Polycarbonate FR Grade', 'count': 2},
              {'value': 'UV Stabilized Polycarbonate', 'label': 'UV Stabilized Polycarbonate', 'count': 1},
            ],
          },
          {
            'id': 'price',
            'name': 'Price',
            'type': 'range',
            'minPrice': 70,
            'maxPrice': 200,
          },
        ],
      });
    }

    if (child == 'cement') {
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 2,
        'availableFilters': [
          {
            'id': 'brand',
            'name': 'Brand',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': 'UltraTech', 'label': 'UltraTech', 'count': 1},
              {'value': 'Birla White', 'label': 'Birla White', 'count': 1},
            ],
          },
          {
            'id': 'grade',
            'name': 'Grade',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': 'Grade 53', 'label': 'Grade 53', 'count': 1},
              {'value': 'White Cement 53 Grade', 'label': 'White Cement 53 Grade', 'count': 1},
            ],
          },
          {
            'id': 'packSize',
            'name': 'Pack Size',
            'type': 'checkbox',
            'selectionMode': 'MULTI',
            'options': [
              {'value': '50 Kg', 'label': '50 Kg', 'count': 2},
            ],
          },
          {
            'id': 'price',
            'name': 'Price',
            'type': 'range',
            'minPrice': 400,
            'maxPrice': 1300,
          },
        ],
      });
    }

    if (child == 'unconfigured-misc') {
      // Zero configured filters -> must NOT invent Brand / Type / Colors / Material
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 1,
        'availableFilters': const [],
      });
    }

    if (main == 'electrical') {
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 3,
        'availableFilters': [
          {
            'id': 'childCategory',
            'name': 'Child Category',
            'type': 'checkbox',
            'options': [
              {'value': 'switches-sockets', 'label': 'Switches & Sockets', 'count': 3},
            ],
          },
          {
            'id': 'brand',
            'name': 'Brand',
            'type': 'checkbox',
            'options': [
              {'value': 'Anchor', 'label': 'Anchor', 'count': 1},
              {'value': 'Legrand', 'label': 'Legrand', 'count': 1},
              {'value': 'Hi-Fi', 'label': 'Hi-Fi', 'count': 1},
            ],
          },
          // Rating omitted on mobile even if backend includes rating metadata in main fallback
          {
            'id': 'rating',
            'name': 'Rating',
            'type': 'checkbox',
            'options': [
              {'value': '4★ & above', 'label': '4★ & above', 'count': 2},
            ],
          },
          {
            'id': 'price',
            'name': 'Price',
            'type': 'range',
            'minPrice': 70,
            'maxPrice': 200,
          },
        ],
      });
    }

    return FilterConfigurationModel.fromJson({
      'hasFilterConfiguration': true,
      'filterConfigVersion': 1,
      'totalMatchingProducts': 2,
      'availableFilters': [
        {
          'id': 'brand',
          'name': 'Brand',
          'type': 'checkbox',
          'options': [
            {'value': 'Hettich', 'label': 'Hettich', 'count': 1},
          ],
        },
        {
          'id': 'material',
          'name': 'Material',
          'type': 'checkbox',
          'options': [
            {'value': 'Stainless Steel 304 Grade', 'label': 'Stainless Steel 304 Grade', 'count': 1},
          ],
        },
        {
          'id': 'price',
          'name': 'Price',
          'type': 'range',
          'minPrice': 250,
          'maxPrice': 350,
        },
      ],
    });
  }

  @override
  void clearCache() {}
}

Widget _buildHost({
  required SharedPreferences prefs,
  required _ParityCatRepo catRepo,
  required _ParitySearchRepo searchRepo,
  required _WebsiteParityFilterRepo filterRepo,
  String initialLocation = '/categories/electrical/switches-sockets',
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/categories/:slug',
        builder: (_, s) => CategoryDetailScreen(
          slugOrId: s.pathParameters['slug'] ?? 'electrical',
        ),
      ),
      GoRoute(
        path: '/categories/:slug/:childSlug',
        builder: (_, s) => CategoryDetailScreen(
          slugOrId: s.pathParameters['slug'] ?? 'electrical',
          initialChildSlugOrId: s.pathParameters['childSlug'],
        ),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      categoriesRepositoryProvider.overrideWithValue(catRepo),
      searchRepositoryProvider.overrideWithValue(searchRepo),
      filterRepositoryProvider.overrideWithValue(filterRepo),
      cartRepositoryProvider.overrideWithValue(_MemCart()),
      wishlistRepositoryProvider.overrideWithValue(_MemWish()),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('Website Filter Parity & Redesigned Two-Column Filter UI Acceptance', () {
    testWidgets(
      'Switches & Sockets: split layout, category-specific groups (Brand/Type/Size/Colors/Material/Price), searchable Brand, single-select Type, color swatches, Delivery & Stock, Sort, Show Products & Clear All',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final catRepo = _ParityCatRepo();
        final searchRepo = _ParitySearchRepo();
        final filterRepo = _WebsiteParityFilterRepo();

        await tester.pumpWidget(
          _buildHost(
            prefs: prefs,
            catRepo: catRepo,
            searchRepo: searchRepo,
            filterRepo: filterRepo,
          ),
        );
        await tester.pumpAndSettle();

        // PART 1: Only Filter button in toolbar
        expect(find.byKey(const Key('cat_filter_btn')), findsOneWidget);
        expect(find.byKey(const Key('cat_sort_btn')), findsNothing);
        expect(find.byKey(const Key('cat_asap_btn')), findsNothing);
        expect(find.text('3 items'), findsOneWidget);

        // Open Filters -> verify two-column layout matching Screenshot 3
        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_bottom_sheet_root')), findsOneWidget);
        expect(find.byKey(const Key('filter_left_group_list')), findsOneWidget);
        expect(find.byKey(const Key('filter_right_options_pane')), findsOneWidget);
        expect(find.text('Filters'), findsOneWidget);
        expect(find.text('Clear All'), findsOneWidget);
        expect(find.text('Show Products'), findsOneWidget);

        // Switches & Sockets groups on left (no Pack Size or Grade fabricated here)
        expect(find.byKey(const Key('filter_group_brand')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_type')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_size')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_colour')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_material')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_price')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_availability')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_sort')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_packSize')), findsNothing);
        expect(find.byKey(const Key('filter_group_grade')), findsNothing);

        // Default left selection = Brand; Brand has 5 options so Search Brand... is visible
        expect(find.byKey(const Key('filter_search_brand')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('filter_search_brand')),
          'Anc',
        );
        await tester.pumpAndSettle();
        expect(find.text('Anchor (3)'), findsOneWidget);
        expect(find.text('Legrand (2)'), findsNothing);

        await tester.tap(find.byKey(const Key('filter_opt_brand_Anchor')));
        await tester.pumpAndSettle();

        // Switch to Type (SINGLE select radio): tapping Modular Switch then Cover Plate Frame leaves only Cover Plate Frame
        await tester.tap(find.byKey(const Key('filter_group_type')));
        await tester.pumpAndSettle();
        expect(find.text('Choose one'), findsOneWidget);
        await tester.tap(find.byKey(const Key('filter_radio_type_Modular Switch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_radio_type_Cover Plate Frame')));
        await tester.pumpAndSettle();

        // Switch to Colors: color options + swatches visible
        await tester.tap(find.byKey(const Key('filter_group_colour')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_opt_colour_Pure White')));
        await tester.pumpAndSettle();

        // Switch to Price: numeric inputs work without losing Brand/Type/Color drafts
        await tester.tap(find.byKey(const Key('filter_group_price')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('filter_min_price_input')), '80');
        await tester.enterText(find.byKey(const Key('filter_max_price_input')), '150');
        await tester.pumpAndSettle();

        // Switch to Delivery & Stock + Sort By (no unnecessary product API requests while exploring!)
        final apiCallsBeforeApply = searchRepo.requests.length;
        await tester.tap(find.byKey(const Key('filter_group_availability')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_toggle_asap60')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('filter_group_sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_sort_price_asc')));
        await tester.pumpAndSettle();
        expect(searchRepo.requests.length, apiCallsBeforeApply);

        // Tap Show Products -> closes panel & refreshes filtered results + product count
        await tester.tap(find.byKey(const Key('filter_sheet_apply')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_bottom_sheet_root')), findsNothing);
        expect(find.text('1 item'), findsOneWidget);
        expect(find.text('Anchor Tresa Plate with Frame, White'), findsOneWidget);
        expect(find.text('Legrand Myrius NextGen Plate'), findsNothing);
        expect(searchRepo.requests.last.selectedBrands, ['Anchor']);
        expect(searchRepo.requests.last.asapOnly, isTrue);
        expect(searchRepo.requests.last.sortBy, CatalogSortOption.priceLowToHigh);
        expect(searchRepo.requests.last.specifications['type'], ['Cover Plate Frame']);
        expect(searchRepo.requests.last.specifications['colour'], ['Pure White']);

        // Reopen Filters -> selected filter state preserved!
        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);

        // Tap Clear All + Show Products -> resets filters while keeping Switches & Sockets category intact
        await tester.tap(find.byKey(const Key('filter_sheet_clear_all')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_sheet_apply')));
        await tester.pumpAndSettle();
        expect(find.text('3 items'), findsOneWidget);
        expect(searchRepo.requests.last.categorySlug, 'switches-sockets');
        expect(searchRepo.requests.last.hasAnyFilter, isFalse);
      },
    );

    testWidgets(
      'Switching categories dynamically swaps configured filter groups & Main Category hides star ratings and Unconfigured category fabricates zero filters',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final catRepo = _ParityCatRepo();
        final searchRepo = _ParitySearchRepo();
        final filterRepo = _WebsiteParityFilterRepo();

        // 1. Open Electrical Main Category -> Child Category + Brand + Price shown; Rating omitted
        await tester.pumpWidget(
          _buildHost(
            prefs: prefs,
            catRepo: catRepo,
            searchRepo: searchRepo,
            filterRepo: filterRepo,
            initialLocation: '/categories/electrical',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_group_childCategory')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_brand')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_price')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_rating')), findsNothing);
        await tester.tap(find.byKey(const Key('filter_sheet_close')));
        await tester.pumpAndSettle();

        // 2. Switch Main Category to Civil & Interiors -> Cement -> displays Cement filters (Grade, Pack Size)
        await tester.tap(find.byKey(const Key('split_main_cat_civil-interiors')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cat_nav_child_cement')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_group_grade')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_packSize')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_size')), findsNothing);
        await tester.tap(find.byKey(const Key('filter_sheet_close')));
        await tester.pumpAndSettle();

        // 3. Switch to Unconfigured Custom Category -> ZERO fabricated Brand/Size/Material groups
        await tester.tap(find.byKey(const Key('split_left_category_heading')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('split_main_cat_furniture-hardware')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cat_nav_child_unconfigured-misc')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_group_brand')), findsNothing);
        expect(find.byKey(const Key('filter_group_type')), findsNothing);
        expect(find.byKey(const Key('filter_group_availability')), findsOneWidget);
        expect(find.byKey(const Key('filter_group_sort')), findsOneWidget);
      },
    );

    testWidgets(
      'FilterBottomSheet responsive layout fits 320x640, 360x780, 390x844, and 800x1100 with zero overflow',
      (tester) async {
        final filterConfig =
            await _WebsiteParityFilterRepo().loadFilters(
          contextFilters: const ActiveCatalogFilters(
            categorySlug: 'switches-sockets',
          ),
        );

        for (final size in [
          const Size(320, 640),
          const Size(360, 780),
          const Size(390, 844),
          const Size(800, 1100),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(size),
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    key: const Key('open_test_sheet'),
                    onPressed: () => FilterBottomSheet.show(
                      context,
                      initialFilters: const ActiveCatalogFilters(
                        categorySlug: 'switches-sockets',
                      ),
                      filterConfig: filterConfig,
                      includeSortGroup: true,
                      onApply: (_) {},
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('open_test_sheet')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('filter_left_group_list')), findsOneWidget);
          expect(find.byKey(const Key('filter_right_options_pane')), findsOneWidget);
          expect(find.text('Clear All'), findsOneWidget);
          expect(find.text('Show Products'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const Key('filter_sheet_close')));
          await tester.pumpAndSettle();
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
