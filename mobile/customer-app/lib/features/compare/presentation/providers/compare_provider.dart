import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../products/domain/entities/product_entities.dart';

class CompareProductItem {
  final String id;
  final String slug;
  final String name;
  final String brand;
  final String imageUrl;
  final double price;
  final double mrp;
  final int discount;
  final double gstRate;
  final double? rating;
  final int reviewCount;
  final String unit;
  final int moq;
  final int availableStock;
  final bool inStock;
  final bool isAsap60;
  final List<String> deliverySpeedAvailable;
  final List<ProductSpecEntry> specifications;
  final String vendorId;
  final String vendorName;
  final int rewardPointsPerUnit;

  const CompareProductItem({
    required this.id,
    required this.slug,
    required this.name,
    this.brand = '',
    this.imageUrl = '',
    required this.price,
    this.mrp = 0,
    this.discount = 0,
    this.gstRate = 18,
    this.rating,
    this.reviewCount = 0,
    this.unit = 'unit',
    this.moq = 1,
    this.availableStock = 0,
    this.inStock = true,
    this.isAsap60 = false,
    this.deliverySpeedAvailable = const [],
    this.specifications = const [],
    this.vendorId = '',
    this.vendorName = '',
    this.rewardPointsPerUnit = 0,
  });

  factory CompareProductItem.fromProductDetail(
    ProductDetail p, {
    ProductVariantItem? selectedVariant,
  }) {
    return CompareProductItem(
      id: p.id,
      slug: p.slug,
      name: p.name,
      brand: p.brand,
      imageUrl: selectedVariant != null && selectedVariant.imageUrl.isNotEmpty
          ? selectedVariant.imageUrl
          : (p.imageUrls.isNotEmpty ? p.imageUrls.first : ''),
      price: selectedVariant?.price ?? p.price,
      mrp: selectedVariant?.mrp ?? p.mrp,
      discount: selectedVariant?.discountPercent ?? p.discount,
      gstRate: p.gstRate ?? 18,
      rating: p.rating,
      reviewCount: p.reviewCount,
      unit: p.unit.isNotEmpty ? p.unit : 'unit',
      moq: selectedVariant?.moq ?? p.moq,
      availableStock: selectedVariant?.stock ?? p.availableStock,
      inStock: selectedVariant != null ? selectedVariant.hasStock : p.inStock,
      isAsap60: p.isAsap60,
      deliverySpeedAvailable: p.deliverySpeedAvailable,
      specifications: p.specifications,
      vendorId: p.vendorId,
      vendorName: p.vendorName,
      rewardPointsPerUnit:
          selectedVariant?.rewardPointsPerUnit ?? p.rewardPointsPerUnit,
    );
  }
}

class CompareNotifier extends Notifier<List<CompareProductItem>> {
  static const int maxCompareItems = 4;

  @override
  List<CompareProductItem> build() => const [];

  bool isInCompare(String productId) => state.any((e) => e.id == productId);

  ({bool success, String message}) addItem(CompareProductItem item) {
    if (state.any((e) => e.id == item.id)) {
      return (success: false, message: 'Product already in comparison.');
    }
    if (state.length >= maxCompareItems) {
      return (
        success: false,
        message: 'Maximum $maxCompareItems products can be compared at once.',
      );
    }
    state = [...state, item];
    return (success: true, message: 'Added "${item.name}" to comparison.');
  }

  void removeItem(String productId) {
    state = state.where((e) => e.id != productId).toList();
  }

  void clear() {
    state = const [];
  }
}

final compareProvider =
    NotifierProvider<CompareNotifier, List<CompareProductItem>>(
  CompareNotifier.new,
);
