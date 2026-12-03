import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import '../../auth/data/models/auth_models.dart';
import 'models/warehouse_models.dart';

/// Direct REST API transport for BUILDORA Vendor Warehouse & Dispatch Location endpoints.
class WarehouseApiService {
  WarehouseApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<WarehouseListPage> fetchWarehouses({
    WarehouseFilterStatus status = WarehouseFilterStatus.all,
    String? search,
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorWarehouses,
        queryParameters: <String, dynamic>{
          if (status != WarehouseFilterStatus.all) 'status': status.apiValue,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final rawList = raw['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map(
              (e) =>
                  VendorWarehouseModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        final summary = raw['summary'] is Map
            ? WarehouseSummary.fromJson(
                Map<String, dynamic>.from(raw['summary'] as Map),
              )
            : WarehouseSummary.fromItems(items);
        final regAddr = raw['registeredBusinessAddress'] is Map
            ? RegisteredBusinessAddress.fromJson(
                Map<String, dynamic>.from(
                  raw['registeredBusinessAddress'] as Map,
                ),
              )
            : const RegisteredBusinessAddress();
        return WarehouseListPage(
          summary: summary,
          registeredBusinessAddress: regAddr,
          items: items,
          total: (raw['total'] as num?)?.toInt() ?? items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const WarehouseListPage(
        summary: WarehouseSummary(),
        registeredBusinessAddress: RegisteredBusinessAddress(),
        items: <VendorWarehouseModel>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<WarehouseMutationResult> createWarehouse({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorWarehouses,
        data: payload,
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Warehouse added successfully.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<WarehouseMutationResult> updateWarehouse({
    required String id,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final response = await _apiClient.rawDio.put<dynamic>(
        ApiEndpoints.vendorWarehouseDetail(id),
        data: payload,
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Warehouse updated successfully.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<WarehouseDeleteResult> deleteWarehouse(String id) async {
    try {
      final response = await _apiClient.rawDio.delete<dynamic>(
        ApiEndpoints.vendorWarehouseDetail(id),
      );
      final raw = response.data;
      if (raw is Map) {
        return WarehouseDeleteResult(
          deactivatedInstead: raw['deactivatedInstead'] == true,
          message:
              raw['message']?.toString() ?? 'Warehouse removed successfully.',
        );
      }
      return const WarehouseDeleteResult(
        deactivatedInstead: false,
        message: 'Warehouse removed successfully.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<PincodeLookupResult> lookupPincode(String pincode) async {
    return _apiClient.get<PincodeLookupResult>(
      ApiEndpoints.pincodeLookup(pincode),
      parser: (data) => PincodeLookupResult.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  WarehouseMutationResult _parseMutation(
    dynamic rawBody, {
    required String fallbackMessage,
  }) {
    if (rawBody is Map) {
      final map = Map<String, dynamic>.from(rawBody);
      final dataMap = map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : map;
      return WarehouseMutationResult(
        warehouse: VendorWarehouseModel.fromJson(dataMap),
        message: map['message']?.toString() ?? fallbackMessage,
        idempotentReplay: map['idempotentReplay'] == true,
      );
    }
    throw const FormatException('Unexpected server response for warehouse.');
  }
}
