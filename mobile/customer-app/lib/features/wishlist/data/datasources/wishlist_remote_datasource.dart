import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../cart/data/models/cart_models.dart';
import '../../domain/entities/wishlist_entities.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../models/wishlist_models.dart';

class WishlistRemoteDataSource {
  final BuildoraApiClient _apiClient;

  WishlistRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  WishlistFailure _mapError(Object err) {
    if (err is WishlistFailure) return err;
    if (err is ApiException) {
      return WishlistFailure(err.message, code: err.code ?? 'WISHLIST_ERROR');
    }
    return const WishlistFailure(
      'Unable to update your wishlist right now. Please try again.',
    );
  }

  Future<List<WishlistProductItem>> fetchWishlist({
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.wishlist,
        cancelToken: cancelToken,
      );
      return WishlistProductModel.parseList(raw);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<WishlistProductItem>> addWishlistItem(String productId) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.wishlistItems,
        data: <String, dynamic>{'productId': productId},
      );
      return WishlistProductModel.parseList(raw);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async {
    try {
      final raw = await _apiClient.delete<dynamic>(
        ApiEndpoints.wishlistItemById(productId),
      );
      return WishlistProductModel.parseList(raw);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.wishlistMoveToCart,
        data: <String, dynamic>{
          'productId': productId,
          if (variantId != null && variantId.isNotEmpty) 'variantId': variantId,
          if (quantity != null) 'quantity': quantity,
        },
      );
      final map =
          raw is Map<String, dynamic> ? raw : <String, dynamic>{};
      final wishlist = WishlistProductModel.parseList(map['wishlist']);
      final cartMap = map['cart'] is Map<String, dynamic>
          ? map['cart'] as Map<String, dynamic>
          : <String, dynamic>{};
      return WishlistMoveToCartResult(
        wishlist: wishlist,
        cart: CartSnapshotModel.fromServerPayload(cartMap),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }
}
