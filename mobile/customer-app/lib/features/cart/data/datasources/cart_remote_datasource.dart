import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/cart_entities.dart';
import '../../domain/repositories/cart_repository.dart';
import '../models/cart_models.dart';

class CartRemoteDataSource {
  final BuildoraApiClient _apiClient;

  CartRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  CartFailure _mapError(Object err) {
    if (err is CartFailure) return err;
    if (err is ApiException) {
      return CartFailure(
        err.message,
        code: err.code ?? 'CART_ERROR',
      );
    }
    return const CartFailure(
      'Unable to update your cart right now. Please try again.',
    );
  }

  Map<String, dynamic> _asMap(dynamic raw) =>
      raw is Map<String, dynamic> ? raw : <String, dynamic>{};

  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.cart,
        cancelToken: cancelToken,
      );
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.cartItems,
        data: <String, dynamic>{
          'productId': productId,
          if (variantId != null && variantId.isNotEmpty) 'variantId': variantId,
          if (quantity != null) 'quantity': quantity,
          if (expectedUnitPrice != null) 'expectedUnitPrice': expectedUnitPrice,
        },
      );
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async {
    try {
      final raw = await _apiClient.patch<dynamic>(
        ApiEndpoints.cartItems,
        data: <String, dynamic>{
          'productId': productId,
          if (variantId != null && variantId.isNotEmpty) 'variantId': variantId,
          'quantity': quantity,
        },
      );
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async {
    try {
      final path = Uri(
        path: ApiEndpoints.cartItems,
        queryParameters: <String, String>{
          'productId': productId,
          if (variantId != null && variantId.isNotEmpty) 'variantId': variantId,
        },
      ).toString();
      final raw = await _apiClient.delete<dynamic>(path);
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartSnapshot> clearServerCart() async {
    try {
      final raw = await _apiClient.delete<dynamic>(ApiEndpoints.cart);
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async {
    try {
      final payloadItems = guestItems
          .map(
            (i) => <String, dynamic>{
              'productId': i.productId,
              if (i.variantId != null) 'variantId': i.variantId,
              'quantity': i.quantity,
              'effectiveUnitPrice': i.effectiveUnitPrice,
              'name': i.name,
            },
          )
          .toList(growable: false);
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.cartMerge,
        data: <String, dynamic>{
          'guestItems': payloadItems,
          'idempotencyKey': idempotencyKey,
        },
      );
      return CartSnapshotModel.fromServerPayload(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<
      ({
        bool isValid,
        List<CartValidationIssue> issues,
        List<CartItemEntity> validatedItems
      })> validateCartItems(List<CartItemEntity> items) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.cartValidate,
        unwrap: false,
        data: <String, dynamic>{
          'items': items
              .map(
                (i) => <String, dynamic>{
                  'productId': i.productId,
                  if (i.variantId != null) 'variantId': i.variantId,
                  'quantity': i.quantity,
                  'unitPrice': i.effectiveUnitPrice,
                },
              )
              .toList(growable: false),
        },
      );
      final map = _asMap(raw);
      final issues = <CartValidationIssue>[];
      if (map['issues'] is List) {
        for (final issueRaw in map['issues'] as List) {
          if (issueRaw is Map<String, dynamic>) {
            issues.add(CartValidationIssueModel.fromJson(issueRaw));
          }
        }
      }
      final validated = <CartItemEntity>[];
      if (map['validatedItems'] is List) {
        final prevByLine = {for (final it in items) it.lineKey: it};
        for (final vRaw in map['validatedItems'] as List) {
          if (vRaw is! Map<String, dynamic>) continue;
          final parsed = CartItemModel.tryFromJson(vRaw);
          if (parsed == null) continue;
          final prev = prevByLine[parsed.lineKey];
          final effUnit = parsed.effectiveUnitPrice;
          validated.add(
            prev != null
                ? parsed.copyWith(
                    quantity: prev.quantity,
                    totalPrice: effUnit * prev.quantity,
                  )
                : parsed,
          );
        }
      }
      return (
        isValid: map['isValid'] as bool? ?? issues.isEmpty,
        issues: issues,
        validatedItems: validated,
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CartPriceSummary> calculateSummary(List<CartItemEntity> items) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.cartCalculate,
        data: <String, dynamic>{
          'items': items
              .map(
                (i) => <String, dynamic>{
                  'productId': i.productId,
                  if (i.variantId != null) 'variantId': i.variantId,
                  'name': i.name,
                  'price': i.price,
                  'effectiveUnitPrice': i.effectiveUnitPrice,
                  'quantity': i.quantity,
                  'gstRate': i.gstRate,
                  'bulkDiscountPercentage': i.bulkDiscountPercentage,
                  'unit': i.unit,
                },
              )
              .toList(growable: false),
        },
      );
      final map = _asMap(raw);
      // Mark delivery fee as checkout-calculated until address & serviceability exist (Phase 9).
      final normalized = <String, dynamic>{
        ...map,
        'deliveryFee': null,
        'deliveryFeeStatus': 'CALCULATED_AT_CHECKOUT',
        'estimatedTotal': map['discountedSubtotal'] ?? map['subtotal'],
      };
      return CartSummaryModel.fromJson(normalized, fallbackItems: items);
    } catch (_) {
      return CartSummaryModel.computeFallbackSummary(items);
    }
  }
}
