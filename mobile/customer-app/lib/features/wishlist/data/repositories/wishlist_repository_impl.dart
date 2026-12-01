import 'package:dio/dio.dart';
import '../../domain/entities/wishlist_entities.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../datasources/wishlist_remote_datasource.dart';

class WishlistRepositoryImpl implements WishlistRepository {
  final WishlistRemoteDataSource _remoteDataSource;

  WishlistRepositoryImpl({required WishlistRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<List<WishlistProductItem>> fetchWishlist({CancelToken? cancelToken}) =>
      _remoteDataSource.fetchWishlist(cancelToken: cancelToken);

  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) =>
      _remoteDataSource.addWishlistItem(productId);

  @override
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) =>
      _remoteDataSource.removeWishlistItem(productId);

  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) =>
      _remoteDataSource.moveWishlistItemToCart(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
      );
}
