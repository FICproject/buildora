import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/address_entities.dart';
import '../../domain/repositories/address_repository.dart';
import '../models/address_models.dart';

class AddressRemoteDataSource {
  final BuildoraApiClient _apiClient;

  AddressRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  AddressFailure _mapError(Object err) {
    if (err is AddressFailure) return err;
    if (err is ApiException) {
      return AddressFailure(
        err.message,
        code: err.code ?? 'ADDRESS_ERROR',
      );
    }
    return const AddressFailure(
      'Unable to complete address request right now. Please try again.',
    );
  }

  Future<List<CustomerAddress>> fetchAddresses({
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.customerAddresses,
        cancelToken: cancelToken,
      );
      return CustomerAddressModel.parseList(raw);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CustomerAddress> createAddress(AddressInputPayload payload) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.customerAddresses,
        data: CustomerAddressModel.toRequestJson(payload),
      );
      if (raw is Map<String, dynamic>) {
        final parsed = CustomerAddressModel.tryFromJson(raw);
        if (parsed != null) return parsed;
      }
      throw const AddressFailure('Invalid address response from server.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async {
    try {
      final raw = await _apiClient.put<dynamic>(
        ApiEndpoints.customerAddressById(addressId),
        data: CustomerAddressModel.toRequestJson(payload),
      );
      if (raw is Map<String, dynamic>) {
        final parsed = CustomerAddressModel.tryFromJson(raw);
        if (parsed != null) return parsed;
      }
      throw const AddressFailure('Unable to update address.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<CustomerAddress>> deleteAddress(String addressId) async {
    try {
      final raw = await _apiClient.delete<dynamic>(
        ApiEndpoints.customerAddressById(addressId),
      );
      if (raw is List) {
        return CustomerAddressModel.parseList(raw);
      }
      return await fetchAddresses();
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async {
    try {
      final raw = await _apiClient.patch<dynamic>(
        ApiEndpoints.customerAddressDefault(addressId),
        data: const <String, dynamic>{},
      );
      if (raw is List) {
        return CustomerAddressModel.parseList(raw);
      }
      return await fetchAddresses();
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.serviceabilityPincodeLookup(pincode),
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return PincodeServiceabilityModel.fromJson(raw);
      }
      throw const AddressFailure('Unable to verify pincode right now.');
    } catch (e) {
      throw _mapError(e);
    }
  }
}
