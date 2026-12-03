import '../../auth/data/models/auth_models.dart';
import 'models/warehouse_models.dart';
import 'warehouse_api_service.dart';

/// Contract abstracting vendor-owned dispatch warehouses, PIN code resolution,
/// default dispatch assignment, and activation guards.
abstract class WarehouseRepository {
  Future<WarehouseListPage> fetchWarehouses({
    WarehouseFilterStatus status = WarehouseFilterStatus.all,
    String? search,
    int page = 1,
    int limit = 25,
  });

  Future<WarehouseMutationResult> createWarehouse({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  });

  Future<WarehouseMutationResult> updateWarehouse({
    required String id,
    required Map<String, dynamic> payload,
  });

  Future<WarehouseMutationResult> setPrimaryWarehouse(String id);

  Future<WarehouseMutationResult> setWarehouseActive({
    required String id,
    required bool isActive,
  });

  Future<WarehouseDeleteResult> deleteWarehouse(String id);

  Future<PincodeLookupResult> lookupPincode(String pincode);
}

class RemoteWarehouseRepository implements WarehouseRepository {
  RemoteWarehouseRepository(this._apiService);

  final WarehouseApiService _apiService;

  @override
  Future<WarehouseListPage> fetchWarehouses({
    WarehouseFilterStatus status = WarehouseFilterStatus.all,
    String? search,
    int page = 1,
    int limit = 25,
  }) {
    return _apiService.fetchWarehouses(
      status: status,
      search: search,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<WarehouseMutationResult> createWarehouse({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) {
    return _apiService.createWarehouse(
      payload: _stripSystemManagedFields(payload),
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<WarehouseMutationResult> updateWarehouse({
    required String id,
    required Map<String, dynamic> payload,
  }) {
    return _apiService.updateWarehouse(
      id: id,
      payload: _stripSystemManagedFields(payload),
    );
  }

  @override
  Future<WarehouseMutationResult> setPrimaryWarehouse(String id) {
    return _apiService.updateWarehouse(
      id: id,
      payload: const <String, dynamic>{'isPrimary': true},
    );
  }

  @override
  Future<WarehouseMutationResult> setWarehouseActive({
    required String id,
    required bool isActive,
  }) {
    return _apiService.updateWarehouse(
      id: id,
      payload: <String, dynamic>{'isActive': isActive},
    );
  }

  @override
  Future<WarehouseDeleteResult> deleteWarehouse(String id) =>
      _apiService.deleteWarehouse(id);

  @override
  Future<PincodeLookupResult> lookupPincode(String pincode) =>
      _apiService.lookupPincode(pincode);

  /// Defense-in-depth: Vendor app can never mutate Admin/system verification or ownership fields.
  Map<String, dynamic> _stripSystemManagedFields(
    Map<String, dynamic> payload,
  ) {
    final copy = Map<String, dynamic>.from(payload);
    copy.remove('vendorId');
    copy.remove('tenantId');
    copy.remove('ownershipType');
    copy.remove('verificationStatus');
    copy.remove('verifiedBy');
    copy.remove('verifiedAt');
    copy.remove('rejectionReason');
    copy.remove('needsManualReview');
    return copy;
  }
}
