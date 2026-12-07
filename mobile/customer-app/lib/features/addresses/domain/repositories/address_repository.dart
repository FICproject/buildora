import 'package:dio/dio.dart';
import '../entities/address_entities.dart';

class AddressFailure implements Exception {
  final String message;
  final String code;
  final Map<String, String> fieldErrors;

  const AddressFailure(
    this.message, {
    this.code = 'ADDRESS_ERROR',
    this.fieldErrors = const {},
  });

  @override
  String toString() => message;
}

class AddressInputPayload {
  final DeliveryAddressType type;
  final String? customLabel;
  final String recipientName;
  final String mobile;
  final String? alternatePhone;
  final String building;
  final String street;
  final String area;
  final String? landmark;
  final String city;
  final String? district;
  final String state;
  final String pincode;
  final String country;
  final String? deliveryInstructions;
  final bool isDefault;
  final double? latitude;
  final double? longitude;

  const AddressInputPayload({
    required this.type,
    this.customLabel,
    required this.recipientName,
    required this.mobile,
    this.alternatePhone,
    required this.building,
    required this.street,
    required this.area,
    this.landmark,
    required this.city,
    this.district,
    required this.state,
    required this.pincode,
    this.country = 'India',
    this.deliveryInstructions,
    this.isDefault = false,
    this.latitude,
    this.longitude,
  });
}

abstract class AddressRepository {
  Future<List<CustomerAddress>> fetchAddresses({CancelToken? cancelToken});

  Future<CustomerAddress> createAddress(AddressInputPayload payload);

  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  );

  Future<List<CustomerAddress>> deleteAddress(String addressId);

  Future<List<CustomerAddress>> setDefaultAddress(String addressId);

  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  });
}
