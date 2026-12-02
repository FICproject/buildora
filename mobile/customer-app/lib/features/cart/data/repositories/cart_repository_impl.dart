import 'package:dio/dio.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../domain/entities/cart_entities.dart';
import '../../domain/repositories/cart_repository.dart';
import '../datasources/cart_remote_datasource.dart';
import '../models/cart_models.dart';

class CartRepositoryImpl implements CartRepository {
  final CartRemoteDataSource _remoteDataSource;
  final LocalCacheService _localCache;

  CartRepositoryImpl({
    required CartRemoteDataSource remoteDataSource,
    required LocalCacheService localCache,
  })  : _remoteDataSource = remoteDataSource,
        _localCache = localCache;

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) =>
      _remoteDataSource.fetchServerCart(cancelToken: cancelToken);

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) =>
      _remoteDataSource.addServerCartItem(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
        expectedUnitPrice: expectedUnitPrice,
      );

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) =>
      _remoteDataSource.updateServerCartItemQuantity(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
      );

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) =>
      _remoteDataSource.removeServerCartItem(
        productId: productId,
        variantId: variantId,
      );

  @override
  Future<CartSnapshot> clearServerCart() => _remoteDataSource.clearServerCart();

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) =>
      _remoteDataSource.mergeGuestCart(
        guestItems: guestItems,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async {
    if (guestItems.isEmpty) {
      return const CartSnapshot(isGuest: true);
    }

    final val = await _remoteDataSource.validateCartItems(guestItems);
    final issueMap = <String, CartValidationIssue>{
      for (final i in val.issues) i.lineKey: i,
    };
    final validatedByLine = <String, CartItemEntity>{
      for (final v in val.validatedItems) v.lineKey: v,
    };

    final activeItems = <CartItemEntity>[];
    final unavailableItems = <CartItemEntity>[];
    final adjustments = <String>[];

    for (final guestLine in guestItems) {
      final issue = issueMap[guestLine.lineKey];
      final verified = validatedByLine[guestLine.lineKey];

      if (verified == null) {
        unavailableItems.add(
          guestLine.copyWith(
            isAvailable: false,
            inStock: false,
            maxStock: 0,
            issueCode:
                issue?.code ?? CartValidationIssueCode.productUnavailable,
            issueMessage:
                issue?.message ?? '${guestLine.name} is currently unavailable.',
          ),
        );
        if (issue != null && issue.message.isNotEmpty) {
          adjustments.add(issue.message);
        }
        continue;
      }

      final priceChanged =
          (verified.effectiveUnitPrice - guestLine.effectiveUnitPrice).abs() >=
              1;
      if (priceChanged && issue == null) {
        adjustments.add(
          '${verified.name} price updated from ₹${guestLine.effectiveUnitPrice.round()} to ₹${verified.effectiveUnitPrice.round()}.',
        );
      } else if (issue != null && issue.message.isNotEmpty) {
        adjustments.add(issue.message);
      }

      activeItems.add(
        verified.copyWith(
          quantity: guestLine.quantity,
          totalPrice: verified.effectiveUnitPrice * guestLine.quantity,
          previousUnitPrice: priceChanged ? guestLine.effectiveUnitPrice : null,
          issueCode: issue?.code ??
              (priceChanged ? CartValidationIssueCode.priceChanged : null),
          issueMessage: issue?.message ??
              (priceChanged
                  ? 'Unit price updated to ₹${verified.effectiveUnitPrice.round()}.'
                  : null),
        ),
      );
    }

    final summary = activeItems.isNotEmpty
        ? await _remoteDataSource.calculateSummary(activeItems)
        : const CartPriceSummary();

    return CartSnapshot(
      items: activeItems,
      unavailableItems: unavailableItems,
      issues: val.issues,
      adjustments: adjustments,
      summary: summary,
      isGuest: true,
    );
  }

  @override
  List<CartItemEntity> loadLocalGuestCart() {
    final raw = _localCache.getGuestCartItems();
    final parsed = <CartItemEntity>[];
    for (final entry in raw) {
      final item = CartItemModel.tryFromJson(entry);
      if (item != null) parsed.add(item);
    }
    return parsed;
  }

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) {
    final serialized =
        items.map(CartItemModel.toGuestCacheJson).toList(growable: false);
    return _localCache.saveGuestCartItems(serialized);
  }

  @override
  Future<void> clearLocalGuestCart() => _localCache.clearGuestCart();
}
