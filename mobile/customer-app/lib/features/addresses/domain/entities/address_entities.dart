enum DeliveryAddressType {
  home,
  work,
  other;

  String get backendValue => switch (this) {
        DeliveryAddressType.home => 'HOME',
        DeliveryAddressType.work => 'WORK',
        DeliveryAddressType.other => 'CONSTRUCTION_SITE',
      };

  String get displayLabel => switch (this) {
        DeliveryAddressType.home => 'Home',
        DeliveryAddressType.work => 'Work',
        DeliveryAddressType.other => 'Other / Site',
      };

  static DeliveryAddressType fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    if (upper == 'WORK' || upper == 'OFFICE') return DeliveryAddressType.work;
    if (upper == 'CONSTRUCTION_SITE' || upper == 'OTHER' || upper == 'SITE') {
      return DeliveryAddressType.other;
    }
    return DeliveryAddressType.home;
  }
}

class CustomerAddress {
  final String id;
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
  final bool isConstructionSite;
  final String fullAddress;
  final double? latitude;
  final double? longitude;

  const CustomerAddress({
    required this.id,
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
    this.isConstructionSite = false,
    this.fullAddress = '',
    this.latitude,
    this.longitude,
  });

  String get typeDisplayLabel {
    final custom = customLabel?.trim() ?? '';
    if (type == DeliveryAddressType.other && custom.isNotEmpty) {
      return custom;
    }
    return type.displayLabel;
  }

  String get formattedAddressLine {
    final parts = <String>[
      building,
      street,
      area,
      if (landmark != null && landmark!.trim().isNotEmpty)
        'Near ${landmark!.trim()}',
      city,
      if (district != null &&
          district!.trim().isNotEmpty &&
          district!.trim().toLowerCase() != city.trim().toLowerCase())
        district!.trim(),
      state,
      pincode,
      if (country.trim().isNotEmpty) country.trim(),
    ].where((p) => p.trim().isNotEmpty).toList();
    return parts.join(', ');
  }

  String get shortLocationLabel {
    final areaPart = area.trim().isNotEmpty ? area.trim() : city.trim();
    if (areaPart.isNotEmpty && pincode.isNotEmpty) {
      return '$areaPart • $pincode';
    }
    return pincode.isNotEmpty ? pincode : city;
  }

  CustomerAddress copyWith({
    String? id,
    DeliveryAddressType? type,
    String? customLabel,
    String? recipientName,
    String? mobile,
    String? alternatePhone,
    String? building,
    String? street,
    String? area,
    String? landmark,
    String? city,
    String? district,
    String? state,
    String? pincode,
    String? country,
    String? deliveryInstructions,
    bool? isDefault,
    bool? isConstructionSite,
    String? fullAddress,
    double? latitude,
    double? longitude,
  }) {
    return CustomerAddress(
      id: id ?? this.id,
      type: type ?? this.type,
      customLabel: customLabel ?? this.customLabel,
      recipientName: recipientName ?? this.recipientName,
      mobile: mobile ?? this.mobile,
      alternatePhone: alternatePhone ?? this.alternatePhone,
      building: building ?? this.building,
      street: street ?? this.street,
      area: area ?? this.area,
      landmark: landmark ?? this.landmark,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      country: country ?? this.country,
      deliveryInstructions: deliveryInstructions ?? this.deliveryInstructions,
      isDefault: isDefault ?? this.isDefault,
      isConstructionSite: isConstructionSite ?? this.isConstructionSite,
      fullAddress: fullAddress ?? this.fullAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}

class PincodeServiceabilityInfo {
  final String pincode;
  final String country;
  final String state;
  final String city;
  final String district;
  final String locality;
  final String zone;
  final String? assignedWarehouse;
  final String? warehouseId;
  final List<String> localities;
  final bool isServiceable;
  final int etaMinutes;
  final String etaText;
  final bool expressAvailable;
  final double? deliveryCharge;
  final double? freeDeliveryThreshold;
  final bool? codEnabled;
  final double? codMaxOrderValue;
  final String message;

  const PincodeServiceabilityInfo({
    required this.pincode,
    this.country = 'India',
    this.state = '',
    this.city = '',
    this.district = '',
    this.locality = '',
    this.zone = '',
    this.assignedWarehouse,
    this.warehouseId,
    this.localities = const [],
    required this.isServiceable,
    this.etaMinutes = 0,
    this.etaText = '',
    this.expressAvailable = false,
    this.deliveryCharge,
    this.freeDeliveryThreshold,
    this.codEnabled,
    this.codMaxOrderValue,
    this.message = '',
  });
}
