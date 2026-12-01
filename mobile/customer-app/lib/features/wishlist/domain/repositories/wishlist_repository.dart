import 'package:dio/dio.dart';
import '../../../cart/domain/entities/cart_entities.dart';
import '../entities/wishlist_entities.dart';

class WishlistFailure implements Exception {
  final String message;
  final String code;

  const WishlistFailure(this.message, {this.code = 'WISHLIST_ERROR'});

  @override
  String toString() => message;
}

class WishlistMoveToCartResult {
  final List<WishlistProductItem> wishlist;
  final CartSnapshot cart;

  const WishlistMoveToCartResult({
    required this.wishlist,
    required this.cart,
  });
}

abstract class WishlistRepository {
  Future<List<WishlistProductItem>> fetchWishlist({CancelToken? cancelToken});

  Future<List<WishlistProductItem>> addWishlistItem(String productId);

  Future<List<WishlistProductItem>> removeWishlistItem(String productId);

  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  });
}
