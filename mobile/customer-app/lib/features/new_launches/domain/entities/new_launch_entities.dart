import 'package:equatable/equatable.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../home/domain/entities/home_entities.dart';

/// Category / Product-type shortcut pill curated inside a New Launch collection.
class NewLaunchShortcut extends Equatable {
  final String label;
  final String slug;
  final String? categoryId;
  final String? childCategoryId;
  final String? productTypeId;
  final String? categoryGroupSlug;
  final String? childCategorySlug;
  final String? childCategoryName;
  final String targetType;
  final int productCount;

  const NewLaunchShortcut({
    required this.label,
    required this.slug,
    this.categoryId,
    this.childCategoryId,
    this.productTypeId,
    this.categoryGroupSlug,
    this.childCategorySlug,
    this.childCategoryName,
    this.targetType = 'CHILD',
    this.productCount = 0,
  });

  @override
  List<Object?> get props => [
        label,
        slug,
        categoryId,
        childCategoryId,
        productTypeId,
        categoryGroupSlug,
        childCategorySlug,
        childCategoryName,
        targetType,
        productCount,
      ];
}

/// Curated promotional New Launch collection (`/api/v1/new-launches`).
class NewLaunchCollection extends Equatable {
  final String id;
  final String title;
  final String slug;
  final String subtitle;
  final String description;
  final String badgeText;
  final String bannerImageUrl;
  final int displayOrder;
  final int productCount;
  final List<NewLaunchShortcut> shortcuts;
  final List<HomeProduct> previewProducts;

  const NewLaunchCollection({
    required this.id,
    required this.title,
    required this.slug,
    this.subtitle = '',
    this.description = '',
    this.badgeText = 'NEW LAUNCH',
    this.bannerImageUrl = '',
    this.displayOrder = 0,
    this.productCount = 0,
    this.shortcuts = const [],
    this.previewProducts = const [],
  });

  @override
  List<Object?> get props => [
        id,
        title,
        slug,
        subtitle,
        description,
        badgeText,
        bannerImageUrl,
        displayOrder,
        productCount,
        shortcuts,
        previewProducts,
      ];
}

/// Overview payload returned by `GET /api/v1/new-launches`.
class NewLaunchesOverviewData extends Equatable {
  final List<NewLaunchCollection> collections;
  final List<HomeProduct> products;

  const NewLaunchesOverviewData({
    this.collections = const [],
    this.products = const [],
  });

  @override
  List<Object?> get props => [collections, products];
}

/// Paginated & filterable response returned by `GET /api/v1/new-launches/:slug`.
class NewLaunchCollectionDetailData extends Equatable {
  final NewLaunchCollection collection;
  final List<NewLaunchCollection> collections;
  final List<NewLaunchShortcut> shortcuts;
  final NewLaunchShortcut? activeShortcut;
  final List<HomeProduct> products;
  final int allCollectionProductsCount;
  final List<String> availableBrands;
  final int page;
  final int totalPages;
  final bool hasMore;
  final List<DynamicFilterDimension> filterDimensions;

  const NewLaunchCollectionDetailData({
    required this.collection,
    this.collections = const [],
    this.shortcuts = const [],
    this.activeShortcut,
    this.products = const [],
    this.allCollectionProductsCount = 0,
    this.availableBrands = const [],
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
    this.filterDimensions = const [],
  });

  @override
  List<Object?> get props => [
        collection,
        collections,
        shortcuts,
        activeShortcut,
        products,
        allCollectionProductsCount,
        availableBrands,
        page,
        totalPages,
        hasMore,
        filterDimensions,
      ];
}
