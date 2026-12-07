import 'package:dio/dio.dart';
import '../entities/cart_entities.dart';

class CartFailure implements Exception {
  final String message;
  final String code;
  final int? availableStock;
  final double? currentPrice;

  const CartFailure(
    this.message, {
    this.code = 'CART_ERROR',
    this.availableStock,
    this.currentPrice,
  });

  @override
  String toString() => message;
}

class CartAddRequest {
  final String productId;
  final String? variantId;
  final int? quantity;
  final double? expectedUnitPrice;

  // Non-sensitive snapshot metadata used when building a guest cart item
  // before backend validation reconciles authoritative pricing/stock.
  final String name;
  final String slug;
  final String brand;
  final String imageUrl;
  final String unit;
  final double price;
  final double mrp;
  final double gstRate;
  final int moq;
  final int rewardPointsPerUnit;
  final int? maxOrderQuantity;
  final int maxStock;
  final bool isAsap60;
  final String vendorId;
  final String vendorName;
  final String? variantName;
  final Map<String, String> selectedOptions;

  const CartAddRequest({
    required this.productId,
    this.variantId,
    this.quantity,
    this.expectedUnitPrice,
    required this.name,
    required this.slug,
    this.brand = '',
    this.imageUrl = '',
    this.unit = 'unit',
    required this.price,
    this.mrp = 0,
    this.gstRate = 18,
    this.moq = 1,
    this.rewardPointsPerUnit = 0,
    this.maxOrderQuantity,
    this.maxStock = 0,
    this.isAsap60 = false,
    this.vendorId = 'vnd-apex-01',
    this.vendorName = 'Buildora Verified Supplier',
    this.variantName,
    this.selectedOptions = const {},
  });
}

abstract class CartRepository {
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken});

  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  });

  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  });

  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  });

  Future<CartSnapshot> clearServerCart();

  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  });

  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  });

  List<CartItemEntity> loadLocalGuestCart();

  Future<void> saveLocalGuestCart(List<CartItemEntity> items);

  Future<void> clearLocalGuestCart();
}
