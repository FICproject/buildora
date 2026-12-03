import 'package:equatable/equatable.dart';

enum WarehouseFilterStatus {
  all('ALL', 'All Locations'),
  active('ACTIVE', 'Active'),
  inactive('INACTIVE', 'Inactive'),
  pendingVerification('PENDING_VERIFICATION', 'Pending Verification'),
  approved('APPROVED', 'Approved'),
  rejected('REJECTED', 'Rejected');

  const WarehouseFilterStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static WarehouseFilterStatus fromApi(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    return WarehouseFilterStatus.values.firstWhere(
      (s) => s.apiValue == norm,
      orElse: () => WarehouseFilterStatus.all,
    );
  }
}

enum WarehouseVerificationStatus {
  approved('APPROVED', 'Approved'),
  pendingVerification('PENDING_VERIFICATION', 'Pending Verification'),
  rejected('REJECTED', 'Rejected');

  const WarehouseVerificationStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static WarehouseVerificationStatus fromApi(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    return WarehouseVerificationStatus.values.firstWhere(
      (s) => s.apiValue == norm,
      orElse: () => WarehouseVerificationStatus.approved,
    );
  }
}

enum WarehouseLocationType {
  dispatchWarehouse('DISPATCH_WAREHOUSE', 'Dispatch Warehouse'),
  godown('GODOWN', 'Storage Godown / Yard'),
  retailOutlet('RETAIL_OUTLET', 'Retail Store / Counter'),
  factoryDepot('FACTORY_DEPOT', 'Factory / Plant Depot');

  const WarehouseLocationType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static WarehouseLocationType fromApi(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    return WarehouseLocationType.values.firstWhere(
      (s) => s.apiValue == norm,
      orElse: () => WarehouseLocationType.dispatchWarehouse,
    );
  }
}

class RegisteredBusinessAddress extends Equatable {
  const RegisteredBusinessAddress({
    this.addressLine = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.pincode = '',
    this.country = 'India',
    this.fullSnapshot = '',
  });

  final String addressLine;
  final String city;
  final String district;
  final String state;
  final String pincode;
  final String country;
  final String fullSnapshot;

  bool get isPopulated =>
      addressLine.trim().isNotEmpty && pincode.trim().isNotEmpty;

  factory RegisteredBusinessAddress.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) {
      return const RegisteredBusinessAddress();
    }
    return RegisteredBusinessAddress(
      addressLine: json['addressLine']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      country: json['country']?.toString() ?? 'India',
      fullSnapshot: json['fullSnapshot']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        addressLine,
        city,
        district,
        state,
        pincode,
        country,
        fullSnapshot,
      ];
}

class WarehouseSummary extends Equatable {
  const WarehouseSummary({
    this.totalWarehouses = 0,
    this.activeWarehouses = 0,
    this.inactiveWarehouses = 0,
    this.pendingVerification = 0,
    this.approvedLocations = 0,
    this.rejectedLocations = 0,
    this.defaultWarehouseId,
    this.defaultWarehouseName,
  });

  final int totalWarehouses;
  final int activeWarehouses;
  final int inactiveWarehouses;
  final int pendingVerification;
  final int approvedLocations;
  final int rejectedLocations;
  final String? defaultWarehouseId;
  final String? defaultWarehouseName;

  factory WarehouseSummary.fromJson(Map<String, dynamic> json) {
    return WarehouseSummary(
      totalWarehouses: _toInt(json['totalWarehouses']) ?? 0,
      activeWarehouses: _toInt(json['activeWarehouses']) ?? 0,
      inactiveWarehouses: _toInt(json['inactiveWarehouses']) ?? 0,
      pendingVerification: _toInt(json['pendingVerification']) ?? 0,
      approvedLocations: _toInt(json['approvedLocations']) ?? 0,
      rejectedLocations: _toInt(json['rejectedLocations']) ?? 0,
      defaultWarehouseId: json['defaultWarehouseId']?.toString(),
      defaultWarehouseName: json['defaultWarehouseName']?.toString(),
    );
  }

  factory WarehouseSummary.fromItems(List<VendorWarehouseModel> items) {
    VendorWarehouseModel? defaultWh;
    for (final wh in items) {
      if (wh.isPrimary && wh.isActive) {
        defaultWh = wh;
        break;
      }
      if (wh.isPrimary) {
        defaultWh ??= wh;
      }
    }
    return WarehouseSummary(
      totalWarehouses: items.length,
      activeWarehouses: items.where((w) => w.isActive).length,
      inactiveWarehouses: items.where((w) => !w.isActive).length,
      pendingVerification: items
          .where(
            (w) =>
                w.verificationStatus ==
                WarehouseVerificationStatus.pendingVerification,
          )
          .length,
      approvedLocations: items
          .where(
            (w) => w.verificationStatus == WarehouseVerificationStatus.approved,
          )
          .length,
      rejectedLocations: items
          .where(
            (w) => w.verificationStatus == WarehouseVerificationStatus.rejected,
          )
          .length,
      defaultWarehouseId: defaultWh?.id,
      defaultWarehouseName: defaultWh?.name,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalWarehouses,
        activeWarehouses,
        inactiveWarehouses,
        pendingVerification,
        approvedLocations,
        rejectedLocations,
        defaultWarehouseId,
        defaultWarehouseName,
      ];
}

class VendorWarehouseModel extends Equatable {
  const VendorWarehouseModel({
    required this.id,
    this.vendorId = '',
    required this.name,
    this.locationType = WarehouseLocationType.dispatchWarehouse,
    this.locationSource = 'vendorProvidedLocation',
    required this.address,
    this.addressLine2 = '',
    this.landmark = '',
    required this.city,
    this.district = '',
    required this.state,
    required this.pincode,
    this.country = 'India',
    this.latitude,
    this.longitude,
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.description = '',
    this.operatingDays = const <String>[
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
    ],
    this.openingTime = '08:00',
    this.closingTime = '20:00',
    this.pickupAvailable = true,
    this.loadingInstructions = '',
    this.isPrimary = false,
    this.isActive = true,
    this.verificationStatus = WarehouseVerificationStatus.approved,
    this.rejectionReason,
    this.skuCount = 0,
    this.totalUnits = 0,
    this.reservedUnits = 0,
    this.updatedAt,
  });

  final String id;
  final String vendorId;
  final String name;
  final WarehouseLocationType locationType;
  final String locationSource;
  final String address;
  final String addressLine2;
  final String landmark;
  final String city;
  final String district;
  final String state;
  final String pincode;
  final String country;
  final double? latitude;
  final double? longitude;
  final String contactPerson;
  final String phone;
  final String email;
  final String description;
  final List<String> operatingDays;
  final String openingTime;
  final String closingTime;
  final bool pickupAvailable;
  final String loadingInstructions;
  final bool isPrimary;
  final bool isActive;
  final WarehouseVerificationStatus verificationStatus;
  final String? rejectionReason;
  final int skuCount;
  final int totalUnits;
  final int reservedUnits;
  final String? updatedAt;

  String get formattedAddress {
    return <String>[
      address,
      if (addressLine2.trim().isNotEmpty) addressLine2.trim(),
      if (landmark.trim().isNotEmpty) 'Near ${landmark.trim()}',
      city,
      if (district.trim().isNotEmpty &&
          district.trim().toLowerCase() != city.trim().toLowerCase())
        district.trim(),
      state,
      pincode,
    ].where((s) => s.trim().isNotEmpty).join(', ');
  }

  bool get hasCoordinates => latitude != null && longitude != null;

  factory VendorWarehouseModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status']?.toString().toUpperCase();
    final isAct = json['isActive'] != false && rawStatus != 'INACTIVE';
    final rawDays = json['operatingDays'];
    final days = rawDays is List
        ? rawDays.map((e) => e.toString().toUpperCase()).toList()
        : const <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

    return VendorWarehouseModel(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendorId']?.toString() ?? '',
      name: json['warehouseName']?.toString() ?? json['name']?.toString() ?? '',
      locationType:
          WarehouseLocationType.fromApi(json['locationType']?.toString()),
      locationSource:
          json['locationSource']?.toString() ?? 'vendorProvidedLocation',
      address: json['address']?.toString() ?? '',
      addressLine2: json['addressLine2']?.toString() ?? '',
      landmark: json['landmark']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      country: json['country']?.toString() ?? 'India',
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      contactPerson: json['contactPerson']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      operatingDays: days,
      openingTime: json['openingTime']?.toString() ?? '08:00',
      closingTime: json['closingTime']?.toString() ?? '20:00',
      pickupAvailable: json['pickupAvailable'] != false,
      loadingInstructions: json['loadingInstructions']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
      isActive: isAct,
      verificationStatus: WarehouseVerificationStatus.fromApi(
        json['verificationStatus']?.toString(),
      ),
      rejectionReason: json['rejectionReason']?.toString(),
      skuCount: _toInt(json['skuCount']) ?? 0,
      totalUnits: _toInt(json['totalUnits']) ?? 0,
      reservedUnits: _toInt(json['reservedUnits']) ?? 0,
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        vendorId,
        name,
        locationType,
        address,
        city,
        state,
        pincode,
        isPrimary,
        isActive,
        verificationStatus,
        pickupAvailable,
        skuCount,
        totalUnits,
        reservedUnits,
        updatedAt,
      ];
}

class WarehouseListPage extends Equatable {
  const WarehouseListPage({
    required this.summary,
    required this.registeredBusinessAddress,
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final WarehouseSummary summary;
  final RegisteredBusinessAddress registeredBusinessAddress;
  final List<VendorWarehouseModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props => <Object?>[
        summary,
        registeredBusinessAddress,
        items,
        total,
        page,
        limit,
        totalPages,
      ];
}

class WarehouseMutationResult extends Equatable {
  const WarehouseMutationResult({
    required this.warehouse,
    required this.message,
    this.idempotentReplay = false,
  });

  final VendorWarehouseModel warehouse;
  final String message;
  final bool idempotentReplay;

  @override
  List<Object?> get props => <Object?>[warehouse, message, idempotentReplay];
}

class WarehouseDeleteResult extends Equatable {
  const WarehouseDeleteResult({
    required this.deactivatedInstead,
    required this.message,
  });

  final bool deactivatedInstead;
  final String message;

  @override
  List<Object?> get props => <Object?>[deactivatedInstead, message];
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}
