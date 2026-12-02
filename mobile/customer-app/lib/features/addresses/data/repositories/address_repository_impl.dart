import 'package:dio/dio.dart';
import '../../domain/entities/address_entities.dart';
import '../../domain/repositories/address_repository.dart';
import '../datasources/address_remote_datasource.dart';

class AddressRepositoryImpl implements AddressRepository {
  final AddressRemoteDataSource _remoteDataSource;

  AddressRepositoryImpl({required AddressRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<List<CustomerAddress>> fetchAddresses({CancelToken? cancelToken}) =>
      _remoteDataSource.fetchAddresses(cancelToken: cancelToken);

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) =>
      _remoteDataSource.createAddress(payload);

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) =>
      _remoteDataSource.updateAddress(addressId, payload);

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) =>
      _remoteDataSource.deleteAddress(addressId);

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) =>
      _remoteDataSource.setDefaultAddress(addressId);

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) =>
      _remoteDataSource.lookupAndCheckPincode(
        pincode,
        cancelToken: cancelToken,
      );
}
