import '../../../../core/auth/auth_state.dart';

String? _readStr(Map<String, dynamic> map, List<String> keys) {
  for (final k in keys) {
    final v = map[k];
    if (v != null) {
      final s = v.toString().trim();
      if (s.isNotEmpty) return s;
    }
  }
  return null;
}

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(Object? raw) {
  if (raw is! List) return const <Map<String, dynamic>>[];
  return raw
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList(growable: false);
}

class VendorBusinessAddress {
  const VendorBusinessAddress({
    this.building = '',
    this.street = '',
    this.area = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.country = 'India',
  });

  final String building;
  final String street;
  final String area;
  final String city;
  final String state;
  final String pincode;
  final String country;

  factory VendorBusinessAddress.fromJson(
    Map<String, dynamic> addr, {
    Map<String, dynamic> regData = const <String, dynamic>{},
  }) {
    final complete = _readStr(regData, <String>['completeAddress']) ?? '';
    final street = _readStr(addr, <String>['street']) ??
        _readStr(regData, <String>['area']) ??
        '';
    final building = _readStr(addr, <String>['building']) ?? complete;
    return VendorBusinessAddress(
      building: building,
      street: street,
      area: _readStr(addr, <String>['area']) ??
          _readStr(regData, <String>['area']) ??
          '',
      city: _readStr(addr, <String>['city']) ??
          _readStr(regData, <String>['city']) ??
          '',
      state: _readStr(addr, <String>['state']) ??
          _readStr(regData, <String>['state']) ??
          '',
      pincode: _readStr(addr, <String>['pincode']) ??
          _readStr(regData, <String>['pincode']) ??
          '',
      country: _readStr(addr, <String>['country']) ??
          _readStr(regData, <String>['country']) ??
          'India',
    );
  }

  String get streetLine {
    if (building.isNotEmpty && street.isNotEmpty && building != street) {
      return '$building, $street';
    }
    return building.isNotEmpty ? building : street;
  }

  String get formattedSummary {
    final parts = <String>[
      if (streetLine.isNotEmpty) streetLine,
      if (city.isNotEmpty) city,
      if (state.isNotEmpty) state,
      if (pincode.isNotEmpty) pincode,
      if (country.isNotEmpty) country,
    ];
    return parts.join(', ');
  }
}

class VendorBankAccountSummary {
  const VendorBankAccountSummary({
    this.accountHolderName = '',
    this.bankName = '',
    this.accountNumberMasked = '',
    this.ifsc = '',
    this.accountType = 'CURRENT',
    this.branch = '',
    this.isVerified = false,
    this.verificationStatus = 'PENDING',
    this.rejectionReason,
  });

  final String accountHolderName;
  final String bankName;
  final String accountNumberMasked;
  final String ifsc;
  final String accountType;
  final String branch;
  final bool isVerified;
  final String verificationStatus;
  final String? rejectionReason;

  factory VendorBankAccountSummary.fromJson(Map<String, dynamic> map) {
    final rawVerified = map['isVerified'] == true;
    final status = _readStr(map, <String>['verificationStatus']) ??
        (rawVerified ? 'VERIFIED' : 'PENDING');
    return VendorBankAccountSummary(
      accountHolderName:
          _readStr(map, <String>['accountHolderName', 'beneficiaryName']) ?? '',
      bankName: _readStr(map, <String>['bankName']) ?? '',
      accountNumberMasked:
          _readStr(map, <String>['accountNumberMasked', 'accountNumber']) ?? '',
      ifsc: (_readStr(map, <String>['ifsc', 'ifscCode']) ?? '').toUpperCase(),
      accountType:
          (_readStr(map, <String>['accountType']) ?? 'CURRENT').toUpperCase(),
      branch: _readStr(map, <String>['branch']) ?? '',
      isVerified: rawVerified || status.toUpperCase() == 'VERIFIED',
      verificationStatus: status.toUpperCase(),
      rejectionReason: _readStr(map, <String>['rejectionReason']),
    );
  }

  bool get hasDetails =>
      bankName.isNotEmpty || accountNumberMasked.isNotEmpty || ifsc.isNotEmpty;
}

class VendorWarehouseSummary {
  const VendorWarehouseSummary({
    required this.id,
    required this.name,
    this.address = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.isPrimary = false,
    this.isActive = true,
    this.verificationStatus = 'VERIFIED',
  });

  final String id;
  final String name;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final bool isPrimary;
  final bool isActive;
  final String verificationStatus;

  factory VendorWarehouseSummary.fromJson(Map<String, dynamic> map, int index) {
    return VendorWarehouseSummary(
      id: _readStr(map, <String>['id', '_id']) ?? 'wh-$index',
      name: _readStr(map, <String>['name', 'label']) ??
          'Warehouse Hub ${index + 1}',
      address: _readStr(map, <String>['address', 'addressLine']) ?? '',
      city: _readStr(map, <String>['city']) ?? '',
      state: _readStr(map, <String>['state']) ?? '',
      pincode: _readStr(map, <String>['pincode']) ?? '',
      isPrimary: map['isPrimary'] == true || map['isDefault'] == true,
      isActive: map['isActive'] != false,
      verificationStatus:
          (_readStr(map, <String>['verificationStatus']) ?? 'VERIFIED')
              .toUpperCase(),
    );
  }

  String get formattedAddress {
    return <String>[address, city, state, pincode]
        .where((part) => part.isNotEmpty)
        .join(', ');
  }
}

class VendorProfileDetails {
  const VendorProfileDetails({
    required this.vendorId,
    required this.tenantId,
    required this.accountStatus,
    this.rawStatus = 'PENDING',
    this.applicationId,
    this.storeName = '',
    this.legalName = '',
    this.ownerName = '',
    this.email = '',
    this.phone = '',
    this.logoUrl,
    this.logoFileName,
    this.businessType = '',
    this.businessRegistrationType = '',
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    this.gstStatus = 'NOT_REGISTERED',
    this.gstin = '',
    this.gstApplicationNumber = '',
    this.panMasked = '',
    this.aadhaarMasked = '',
    this.msmeStatus = 'NOT_REGISTERED',
    this.udyamNumber = '',
    this.msmeApplicationNumber = '',
    this.isEmailVerified = false,
    this.isPhoneVerified = false,
    this.rejectionReason,
    this.resubmissionReason,
    this.suspendedReason,
    this.submittedAt,
    this.approvedAt,
    this.address = const VendorBusinessAddress(),
    this.bankDetails = const VendorBankAccountSummary(),
    this.warehouses = const <VendorWarehouseSummary>[],
    this.kycDocumentsCount = 0,
    this.kycPendingRequestsCount = 0,
    this.kycSummary,
  });

  final String vendorId;
  final String tenantId;
  final VendorAccountStatus accountStatus;
  final String rawStatus;
  final String? applicationId;
  final String storeName;
  final String legalName;
  final String ownerName;
  final String email;
  final String phone;
  final String? logoUrl;
  final String? logoFileName;
  final String businessType;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;
  final String gstStatus;
  final String gstin;
  final String gstApplicationNumber;
  final String panMasked;
  final String aadhaarMasked;
  final String msmeStatus;
  final String udyamNumber;
  final String msmeApplicationNumber;
  final bool isEmailVerified;
  final bool isPhoneVerified;
  final String? rejectionReason;
  final String? resubmissionReason;
  final String? suspendedReason;
  final DateTime? submittedAt;
  final DateTime? approvedAt;
  final VendorBusinessAddress address;
  final VendorBankAccountSummary bankDetails;
  final List<VendorWarehouseSummary> warehouses;
  final int kycDocumentsCount;
  final int kycPendingRequestsCount;
  final Map<String, dynamic>? kycSummary;

  bool get isRestricted =>
      accountStatus == VendorAccountStatus.suspended ||
      accountStatus == VendorAccountStatus.disabled;

  factory VendorProfileDetails.fromJson(
    Map<String, dynamic> json, {
    String fallbackTenantId = 'tenant-buildora-blr',
  }) {
    final v = json['vendor'] is Map
        ? _asMap(json['vendor'])
        : json['data'] is Map
            ? _asMap(json['data'])
            : json;
    final biz = _asMap(v['businessInfo']);
    final reg = _asMap(v['registrationData']);
    final addrMap = _asMap(biz['address']);
    final bankMap = biz['bankDetails'] is Map
        ? _asMap(biz['bankDetails'])
        : reg['bankDetails'] is Map
            ? _asMap(reg['bankDetails'])
            : _asMap(v['bankDetails']);
    final logoMeta = _asMap(v['logoMetadata']).isNotEmpty
        ? _asMap(v['logoMetadata'])
        : _asMap(biz['logoMetadata']).isNotEmpty
            ? _asMap(biz['logoMetadata'])
            : _asMap(reg['logoMetadata']);

    final rawDocs = _asMapList(v['kycDocuments']).isNotEmpty
        ? _asMapList(v['kycDocuments'])
        : _asMapList(reg['documents']).isNotEmpty
            ? _asMapList(reg['documents'])
            : _asMapList(biz['documents']);
    final rawReqs = _asMapList(v['additionalDocumentRequests']).isNotEmpty
        ? _asMapList(v['additionalDocumentRequests'])
        : _asMapList(v['kycDocumentRequests']);
    final pendingReqCount = rawReqs
        .where(
          (r) =>
              (_readStr(r, <String>['status']) ?? 'PENDING').toUpperCase() !=
              'FULFILLED',
        )
        .length;

    final rawWh = _asMapList(v['warehouses']).isNotEmpty
        ? _asMapList(v['warehouses'])
        : _asMapList(reg['warehouses']);

    final statusRaw = _readStr(
          v,
          <String>['approvalStatus', 'accountStatus', 'status'],
        ) ??
        'PENDING';
    final gstRaw = _readStr(v, <String>['gstin']) ??
        _readStr(biz, <String>['gstin']) ??
        _readStr(reg, <String>['gstin']) ??
        '';
    final gstStatusRaw = _readStr(v, <String>['gstStatus']) ??
        _readStr(biz, <String>['gstStatus']) ??
        _readStr(reg, <String>['gstStatus']) ??
        (gstRaw.isNotEmpty ? 'REGISTERED' : 'NOT_REGISTERED');
    final udyamRaw = _readStr(v, <String>['udyamNumber']) ??
        _readStr(biz, <String>['udyamNumber']) ??
        _readStr(reg, <String>['udyamNumber']) ??
        '';
    final msmeStatusRaw = _readStr(v, <String>['msmeStatus']) ??
        _readStr(biz, <String>['msmeStatus']) ??
        _readStr(reg, <String>['msmeStatus']) ??
        (udyamRaw.isNotEmpty ? 'REGISTERED' : 'NOT_REGISTERED');

    return VendorProfileDetails(
      vendorId: _readStr(v, <String>['id', '_id', 'vendorId']) ?? '',
      tenantId: _readStr(v, <String>['tenantId']) ?? fallbackTenantId,
      accountStatus: VendorAccountStatus.fromBackend(statusRaw),
      rawStatus: statusRaw.toUpperCase(),
      applicationId: _readStr(v, <String>['applicationId']),
      storeName: _readStr(v, <String>['storeName']) ??
          _readStr(biz, <String>['storeName']) ??
          _readStr(reg, <String>['storeName']) ??
          '',
      legalName: _readStr(biz, <String>['businessName']) ??
          _readStr(reg, <String>['legalBusinessName']) ??
          _readStr(v, <String>['storeName']) ??
          '',
      ownerName: _readStr(v, <String>['name']) ??
          _readStr(biz, <String>['contactPerson']) ??
          _readStr(reg, <String>['ownerName']) ??
          '',
      email: _readStr(v, <String>['email']) ??
          _readStr(biz, <String>['email']) ??
          _readStr(reg, <String>['email']) ??
          '',
      phone: _readStr(v, <String>['phone']) ??
          _readStr(biz, <String>['phone']) ??
          _readStr(reg, <String>['phone']) ??
          '',
      logoUrl: _readStr(v, <String>['logoUrl']) ??
          _readStr(biz, <String>['logo']) ??
          _readStr(reg, <String>['logoUrl']),
      logoFileName: _readStr(logoMeta, <String>['fileName']),
      businessType: _readStr(biz, <String>['businessType']) ??
          _readStr(reg, <String>['businessType']) ??
          '',
      businessRegistrationType:
          _readStr(biz, <String>['businessRegistrationType']) ??
              _readStr(reg, <String>['businessRegistrationType']) ??
              _readStr(biz, <String>['businessType']) ??
              '',
      yearOfEstablishment: _readStr(biz, <String>['yearOfEstablishment']) ??
          _readStr(reg, <String>['yearOfEstablishment']) ??
          '',
      website: _readStr(biz, <String>['website']) ??
          _readStr(reg, <String>['website']) ??
          '',
      description: _readStr(biz, <String>['description']) ??
          _readStr(reg, <String>['description']) ??
          '',
      gstStatus: gstStatusRaw.toUpperCase(),
      gstin: gstRaw.toUpperCase(),
      gstApplicationNumber: _readStr(v, <String>['gstApplicationNumber']) ??
          _readStr(biz, <String>['gstApplicationNumber']) ??
          _readStr(reg, <String>['gstApplicationNumber']) ??
          '',
      panMasked: _readStr(v, <String>['panMasked']) ??
          _readStr(biz, <String>['panMasked', 'pan']) ??
          _readStr(reg, <String>['pan']) ??
          '',
      aadhaarMasked: _readStr(v, <String>['aadhaarMasked']) ??
          _readStr(biz, <String>['aadhaarMasked']) ??
          '',
      msmeStatus: msmeStatusRaw.toUpperCase(),
      udyamNumber: udyamRaw.toUpperCase(),
      msmeApplicationNumber: _readStr(v, <String>['msmeApplicationNumber']) ??
          _readStr(biz, <String>['msmeApplicationNumber']) ??
          _readStr(reg, <String>['msmeApplicationNumber']) ??
          '',
      isEmailVerified: v['isEmailVerified'] == true,
      isPhoneVerified: v['isPhoneVerified'] == true,
      rejectionReason: _readStr(v, <String>['rejectionReason']),
      resubmissionReason: _readStr(v, <String>['resubmissionReason']),
      suspendedReason: _readStr(v, <String>['suspendedReason']),
      submittedAt: v['submittedAt'] != null
          ? DateTime.tryParse(v['submittedAt'].toString())
          : null,
      approvedAt: v['approvedAt'] != null
          ? DateTime.tryParse(v['approvedAt'].toString())
          : null,
      address: VendorBusinessAddress.fromJson(addrMap, regData: reg),
      bankDetails: VendorBankAccountSummary.fromJson(bankMap),
      warehouses: rawWh
          .asMap()
          .entries
          .map((e) => VendorWarehouseSummary.fromJson(e.value, e.key))
          .toList(growable: false),
      kycDocumentsCount: rawDocs.length,
      kycPendingRequestsCount: pendingReqCount,
      kycSummary:
          _asMap(v['kycSummary']).isNotEmpty ? _asMap(v['kycSummary']) : null,
    );
  }
}

class VendorProfileUpdatePayload {
  const VendorProfileUpdatePayload({
    required this.storeName,
    required this.legalName,
    required this.ownerName,
    required this.email,
    required this.phone,
    this.businessRegistrationType = '',
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    this.street = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.country = 'India',
  });

  final String storeName;
  final String legalName;
  final String ownerName;
  final String email;
  final String phone;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;
  final String street;
  final String city;
  final String state;
  final String pincode;
  final String country;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'storeName': storeName.trim(),
      'name': ownerName.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'businessInfo': <String, dynamic>{
        'storeName': storeName.trim(),
        'businessName': legalName.trim(),
        'contactPerson': ownerName.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'businessRegistrationType': businessRegistrationType.trim(),
        'yearOfEstablishment': yearOfEstablishment.trim(),
        'website': website.trim(),
        'description': description.trim(),
        'address': <String, dynamic>{
          'building': street.trim(),
          'street': street.trim(),
          'country': country.trim().isEmpty ? 'India' : country.trim(),
          'state': state.trim(),
          'city': city.trim(),
          'pincode': pincode.trim(),
        },
      },
    };
  }
}

class VendorDeliverySettings {
  const VendorDeliverySettings({
    this.warehouseAddress = '',
    this.pickupPincode = '',
    this.assignedDarkStoreId = '',
    this.assignedWarehouseName = '',
    this.dispatchCutoff = '18:00',
    this.preparationTimeMins = 25,
  });

  final String warehouseAddress;
  final String pickupPincode;
  final String assignedDarkStoreId;
  final String assignedWarehouseName;
  final String dispatchCutoff;
  final int preparationTimeMins;

  factory VendorDeliverySettings.fromJson(Map<String, dynamic> map) {
    return VendorDeliverySettings(
      warehouseAddress: _readStr(map, <String>['warehouseAddress']) ?? '',
      pickupPincode: _readStr(map, <String>['pickupPincode']) ?? '',
      assignedDarkStoreId: _readStr(map, <String>['assignedDarkStoreId']) ?? '',
      assignedWarehouseName:
          _readStr(map, <String>['assignedWarehouseName']) ?? '',
      dispatchCutoff: _readStr(map, <String>['dispatchCutoff']) ?? '18:00',
      preparationTimeMins: (map['preparationTimeMins'] as num?)?.toInt() ?? 25,
    );
  }
}

class VendorSettingsSnapshot {
  const VendorSettingsSnapshot({
    this.twoFactorEnabled = false,
    this.deliverySettings = const VendorDeliverySettings(),
  });

  final bool twoFactorEnabled;
  final VendorDeliverySettings deliverySettings;

  factory VendorSettingsSnapshot.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? _asMap(json['data']) : json;
    final dsMap = _asMap(data['deliverySettings']);
    return VendorSettingsSnapshot(
      twoFactorEnabled: data['twoFactorEnabled'] == true,
      deliverySettings: VendorDeliverySettings.fromJson(dsMap),
    );
  }
}

class VendorSecurityUpdatePayload {
  const VendorSecurityUpdatePayload({
    this.currentPassword,
    this.newPassword,
    this.confirmPassword,
    this.enable2FA,
  });

  final String? currentPassword;
  final String? newPassword;
  final String? confirmPassword;
  final bool? enable2FA;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (enable2FA != null) 'enable2FA': enable2FA,
      if (currentPassword != null && currentPassword!.isNotEmpty)
        'currentPassword': currentPassword,
      if (newPassword != null && newPassword!.isNotEmpty)
        'newPassword': newPassword,
      if (confirmPassword != null && confirmPassword!.isNotEmpty)
        'confirmPassword': confirmPassword,
    };
  }
}
