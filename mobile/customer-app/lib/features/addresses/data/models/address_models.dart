import '../../domain/entities/address_entities.dart';
import '../../domain/repositories/address_repository.dart';

class CustomerAddressModel {
  CustomerAddressModel._();

  static CustomerAddress? tryFromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    if (id.isEmpty) return null;

    final type = DeliveryAddressType.fromBackend(json['type']);
    return CustomerAddress(
      id: id,
      type: type,
      customLabel: json['customLabel']?.toString().trim(),
      recipientName: (json['recipientName'] ?? '').toString().trim(),
      mobile: (json['mobile'] ?? '').toString().trim(),
      alternatePhone: json['alternatePhone']?.toString().trim(),
      building: (json['building'] ?? '').toString().trim(),
      street: (json['street'] ?? '').toString().trim(),
      area: (json['area'] ?? '').toString().trim(),
      landmark: json['landmark']?.toString().trim(),
      city: (json['city'] ?? '').toString().trim(),
      district: json['district']?.toString().trim(),
      state: (json['state'] ?? '').toString().trim(),
      pincode: (json['pincode'] ?? '').toString().trim(),
      country: (json['country'] ?? 'India').toString().trim(),
      deliveryInstructions: json['deliveryInstructions']?.toString().trim(),
      isDefault: json['isDefault'] as bool? ?? false,
      isConstructionSite: json['isConstructionSite'] as bool? ??
          (type == DeliveryAddressType.other),
      fullAddress: (json['fullAddress'] ?? '').toString().trim(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  static List<CustomerAddress> parseList(dynamic raw) {
    if (raw is! List) return const [];
    final list = <CustomerAddress>[];
    for (final entry in raw) {
      if (entry is! Map<String, dynamic>) continue;
      final parsed = tryFromJson(entry);
      if (parsed != null) list.add(parsed);
    }
    return list;
  }

  static Map<String, dynamic> toRequestJson(AddressInputPayload payload) {
    return <String, dynamic>{
      'type': payload.type.backendValue,
      if (payload.customLabel != null && payload.customLabel!.trim().isNotEmpty)
        'customLabel': payload.customLabel!.trim(),
      'recipientName': payload.recipientName.trim(),
      'mobile': payload.mobile.trim(),
      if (payload.alternatePhone != null &&
          payload.alternatePhone!.trim().isNotEmpty)
        'alternatePhone': payload.alternatePhone!.trim(),
      'building': payload.building.trim(),
      'street': payload.street.trim(),
      'area': payload.area.trim(),
      if (payload.landmark != null && payload.landmark!.trim().isNotEmpty)
        'landmark': payload.landmark!.trim(),
      'city': payload.city.trim(),
      if (payload.district != null && payload.district!.trim().isNotEmpty)
        'district': payload.district!.trim(),
      'state': payload.state.trim(),
      'pincode': payload.pincode.trim(),
      'country':
          payload.country.trim().isNotEmpty ? payload.country.trim() : 'India',
      if (payload.deliveryInstructions != null &&
          payload.deliveryInstructions!.trim().isNotEmpty)
        'deliveryInstructions': payload.deliveryInstructions!.trim(),
      'isDefault': payload.isDefault,
      'isConstructionSite': payload.type == DeliveryAddressType.other,
      if (payload.latitude != null) 'latitude': payload.latitude,
      if (payload.longitude != null) 'longitude': payload.longitude,
    };
  }

  static Map<String, dynamic> toCheckoutAddressJson(CustomerAddress addr) {
    return <String, dynamic>{
      'id': addr.id,
      'type': addr.type.backendValue,
      'recipientName': addr.recipientName,
      'mobile': addr.mobile,
      'building': addr.building,
      'street': addr.street,
      'area': addr.area,
      'city': addr.city,
      if (addr.district != null && addr.district!.isNotEmpty)
        'district': addr.district,
      'state': addr.state,
      'pincode': addr.pincode,
      if (addr.landmark != null && addr.landmark!.isNotEmpty)
        'landmark': addr.landmark,
      if (addr.deliveryInstructions != null &&
          addr.deliveryInstructions!.isNotEmpty)
        'deliveryInstructions': addr.deliveryInstructions,
      'isDefault': addr.isDefault,
      'isConstructionSite': addr.isConstructionSite,
      if (addr.latitude != null) 'latitude': addr.latitude,
      if (addr.longitude != null) 'longitude': addr.longitude,
    };
  }
}

class PincodeServiceabilityModel {
  PincodeServiceabilityModel._();

  static PincodeServiceabilityInfo fromJson(Map<String, dynamic> json) {
    final localitiesRaw = json['localities'];
    final localities = localitiesRaw is List
        ? localitiesRaw
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final rawWarehouse =
        (json['assignedWarehouse'] ?? json['warehouseName'] ?? '')
            .toString()
            .trim();
    final rawWarehouseId =
        (json['warehouseId'] ?? json['warehouse'] ?? '').toString().trim();

    return PincodeServiceabilityInfo(
      pincode: (json['pincode'] ?? '').toString().trim(),
      country: (json['country'] ?? 'India').toString().trim(),
      state: (json['state'] ?? '').toString().trim(),
      city: (json['city'] ?? '').toString().trim(),
      district: (json['district'] ?? '').toString().trim(),
      locality: (json['locality'] ?? json['area'] ?? '').toString().trim(),
      zone: (json['zone'] ?? json['deliveryZone'] ?? '').toString().trim(),
      assignedWarehouse: rawWarehouse.isNotEmpty ? rawWarehouse : null,
      warehouseId: rawWarehouseId.isNotEmpty ? rawWarehouseId : null,
      localities: localities,
      isServiceable: json['isServiceable'] as bool? ?? false,
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
      etaText: (json['etaText'] ?? '').toString().trim(),
      expressAvailable: json['expressAvailable'] as bool? ?? false,
      deliveryCharge: json['deliveryCharge'] is num
          ? (json['deliveryCharge'] as num).toDouble()
          : null,
      freeDeliveryThreshold: json['freeDeliveryThreshold'] is num
          ? (json['freeDeliveryThreshold'] as num).toDouble()
          : null,
      codEnabled: json['codEnabled'] is bool ? json['codEnabled'] as bool : null,
      codMaxOrderValue: json['codMaxOrderValue'] is num
          ? (json['codMaxOrderValue'] as num).toDouble()
          : null,
      message: (json['message'] ?? '').toString().trim(),
    );
  }
}
