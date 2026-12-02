import '../../domain/entities/checkout_entities.dart';
import '../../domain/repositories/checkout_repository.dart';
import '../datasources/checkout_remote_datasource.dart';

class CheckoutRepositoryImpl implements CheckoutRepository {
  final CheckoutRemoteDataSource _remoteDataSource;

  CheckoutRepositoryImpl({required CheckoutRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) =>
      _remoteDataSource.validateCheckout(request);

  @override
  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) =>
          _remoteDataSource.validateCoupon(
              code: code, cartSubtotal: cartSubtotal);

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) =>
      _remoteDataSource.placeCodOrder(
        request: request,
        validatedSnapshot: validatedSnapshot,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() =>
      _remoteDataSource.fetchRecentOrders();
}
