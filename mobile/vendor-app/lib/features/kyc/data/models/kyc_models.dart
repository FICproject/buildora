import 'package:equatable/equatable.dart';

import '../../../../core/auth/auth_state.dart';

enum VendorGstStatus {
  registered('REGISTERED', 'Registered'),
  notRegistered('NOT_REGISTERED', 'Not Registered'),
  applied('APPLIED', 'Applied for Registration');

  const VendorGstStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VendorGstStatus fromBackend(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    return switch (clean) {
      'NOT_REGISTERED' => VendorGstStatus.notRegistered,
      'APPLIED' => VendorGstStatus.applied,
      _ => VendorGstStatus.registered,
    };
  }
}

enum VendorMsmeStatus {
  registered('REGISTERED', 'Yes – MSME Registered'),
  notRegistered('NOT_REGISTERED', 'No – Not MSME Registered'),
  applied('APPLIED', 'Applied for MSME Registration');

  const VendorMsmeStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VendorMsmeStatus fromBackend(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    return switch (clean) {
      'REGISTERED' => VendorMsmeStatus.registered,
      'APPLIED' => VendorMsmeStatus.applied,
      _ => VendorMsmeStatus.notRegistered,
    };
  }
}

enum VendorBankAccountType {
  current('CURRENT', 'Current Account (Recommended for B2B)'),
  savings('SAVINGS', 'Savings Account');

  const VendorBankAccountType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VendorBankAccountType fromBackend(String? raw) {
    return (raw ?? '').trim().toUpperCase() == 'SAVINGS'
        ? VendorBankAccountType.savings
        : VendorBankAccountType.current;
  }
}

enum KycDocumentType {
  aadhaarCard('AADHAAR_CARD', 'Aadhaar Card Document'),
  panCard('PAN_CARD', 'PAN Card Document'),
  gstCertificate('GST_CERTIFICATE', 'GST Registration Certificate (REG-06)'),
  gstAcknowledgement('GST_ACKNOWLEDGEMENT', 'GST Application Acknowledgement'),
  udyamCertificate('UDYAM_CERTIFICATE', 'Udyam Registration Certificate'),
  msmeCertificate('MSME_CERTIFICATE', 'MSME Registration Certificate'),
  msmeAcknowledgement(
      'MSME_ACKNOWLEDGEMENT', 'MSME Application Acknowledgement'),
  businessRegistration(
    'BUSINESS_REGISTRATION',
    'Trade License / Incorporation Certificate',
  ),
  authorizedId('AUTHORIZED_ID', 'Authorized Signatory Identity Proof'),
  cancelledCheque('CANCELLED_CHEQUE', 'Bank Passbook / Cancelled Cheque'),
  catalogue('CATALOGUE', 'Product Catalogue'),
  other('OTHER', 'Additional Compliance Document');

  const KycDocumentType(this.apiValue, this.defaultTitle);
  final String apiValue;
  final String defaultTitle;

  static KycDocumentType fromBackend(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    for (final value in KycDocumentType.values) {
      if (value.apiValue == clean) return value;
    }
    return KycDocumentType.other;
  }
}

enum KycVerificationStatus {
  pending('PENDING', 'Submitted'),
  submitted('SUBMITTED', 'Submitted'),
  underReview('UNDER_REVIEW', 'Under Review'),
  verified('VERIFIED', 'Verified'),
  rejected('REJECTED', 'Rejected'),
  resubmissionRequired('RESUBMISSION_REQUIRED', 'Resubmission Required'),
  resubmitted('RESUBMITTED', 'Resubmitted'),
  notUploaded('NOT_UPLOADED', 'Action Required');

  const KycVerificationStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static KycVerificationStatus fromBackend(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    return switch (clean) {
      'VERIFIED' || 'APPROVED' => KycVerificationStatus.verified,
      'REJECTED' => KycVerificationStatus.rejected,
      'RESUBMISSION_REQUIRED' => KycVerificationStatus.resubmissionRequired,
      'UNDER_REVIEW' => KycVerificationStatus.underReview,
      'RESUBMITTED' => KycVerificationStatus.resubmitted,
      'SUBMITTED' => KycVerificationStatus.submitted,
      'NOT_UPLOADED' || 'ACTION_REQUIRED' => KycVerificationStatus.notUploaded,
      _ => KycVerificationStatus.pending,
    };
  }

  bool get isVerified => this == KycVerificationStatus.verified;
  bool get isRejected =>
      this == KycVerificationStatus.rejected ||
      this == KycVerificationStatus.resubmissionRequired;
}

class KycDocumentVersion extends Equatable {
  const KycDocumentVersion({
    required this.id,
    required this.version,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    required this.verificationStatus,
    this.storageKey,
    this.storageProvider,
    this.identificationNumberMasked,
    this.uploadedAt,
    this.rejectionReason,
    this.reviewedAt,
    this.reviewedBy,
    this.replacedAt,
  });

  final String id;
  final int version;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final String? storageKey;
  final String? storageProvider;
  final String? identificationNumberMasked;
  final String? uploadedAt;
  final KycVerificationStatus verificationStatus;
  final String? rejectionReason;
  final String? reviewedAt;
  final String? reviewedBy;
  final String? replacedAt;

  factory KycDocumentVersion.fromJson(Map<String, dynamic> json) {
    return KycDocumentVersion(
      id: json['id']?.toString() ?? '',
      version: (json['version'] as num?)?.toInt() ?? 1,
      fileName: json['fileName']?.toString() ?? 'document',
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
      storageKey: json['storageKey']?.toString(),
      storageProvider: json['storageProvider']?.toString(),
      identificationNumberMasked:
          json['identificationNumberMasked']?.toString(),
      uploadedAt: json['uploadedAt']?.toString(),
      verificationStatus: KycVerificationStatus.fromBackend(
        json['verificationStatus']?.toString(),
      ),
      rejectionReason: json['rejectionReason']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      reviewedBy: json['reviewedBy']?.toString(),
      replacedAt: json['replacedAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        version,
        fileName,
        fileSize,
        mimeType,
        storageKey,
        verificationStatus,
        rejectionReason,
        replacedAt,
      ];
}

class KycDocumentAuditEntry extends Equatable {
  const KycDocumentAuditEntry({
    required this.action,
    this.id,
    this.version,
    this.actor,
    this.timestamp,
    this.notes,
  });

  final String? id;
  final int? version;
  final String action;
  final String? actor;
  final String? timestamp;
  final String? notes;

  factory KycDocumentAuditEntry.fromJson(Map<String, dynamic> json) {
    return KycDocumentAuditEntry(
      id: json['id']?.toString(),
      version: (json['version'] as num?)?.toInt(),
      action: json['action']?.toString() ?? 'UPDATED',
      actor: json['actor']?.toString() ?? json['performedBy']?.toString(),
      timestamp:
          json['timestamp']?.toString() ?? json['performedAt']?.toString(),
      notes: json['notes']?.toString() ?? json['details']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        version,
        action,
        actor,
        timestamp,
        notes,
      ];
}

class KycDocumentRecord extends Equatable {
  const KycDocumentRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    this.storageKey,
    this.storageProvider,
    this.identificationNumberMasked,
    this.version = 1,
    this.uploadedAt,
    this.verificationStatus = KycVerificationStatus.pending,
    this.displayStatus,
    this.rejectionReason,
    this.additionalInstructions,
    this.rejectedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.isAdditionalDocument = false,
    this.requestId,
    this.isRequestCancelled = false,
    this.previousVersions = const <KycDocumentVersion>[],
    this.auditHistory = const <KycDocumentAuditEntry>[],
  });

  final String id;
  final KycDocumentType type;
  final String title;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final String? storageKey;
  final String? storageProvider;
  final String? identificationNumberMasked;
  final int version;
  final String? uploadedAt;
  final KycVerificationStatus verificationStatus;
  final String? displayStatus;
  final String? rejectionReason;
  final String? additionalInstructions;
  final String? rejectedAt;
  final String? reviewedAt;
  final String? reviewedBy;
  final bool isAdditionalDocument;
  final String? requestId;
  final bool isRequestCancelled;
  final List<KycDocumentVersion> previousVersions;
  final List<KycDocumentAuditEntry> auditHistory;

  bool get isPdf =>
      mimeType.toLowerCase().contains('pdf') ||
      fileName.toLowerCase().endsWith('.pdf');

  bool get isRejected => verificationStatus.isRejected;

  factory KycDocumentRecord.fromJson(Map<String, dynamic> json) {
    final rawPrev = json['previousVersions'];
    final prevVersions = rawPrev is List
        ? rawPrev
            .whereType<Map>()
            .map(
              (m) => KycDocumentVersion.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList()
        : const <KycDocumentVersion>[];

    final rawHistory = json['auditHistory'];
    final auditHistory = rawHistory is List
        ? rawHistory
            .whereType<Map>()
            .map(
              (m) =>
                  KycDocumentAuditEntry.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList()
        : const <KycDocumentAuditEntry>[];

    return KycDocumentRecord(
      id: json['id']?.toString() ?? '',
      type: KycDocumentType.fromBackend(json['type']?.toString()),
      title: json['title']?.toString() ??
          json['name']?.toString() ??
          json['fileName']?.toString() ??
          'Document',
      fileName: json['fileName']?.toString() ?? 'document',
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
      storageKey: json['storageKey']?.toString(),
      storageProvider: json['storageProvider']?.toString(),
      identificationNumberMasked:
          json['identificationNumberMasked']?.toString(),
      version: (json['version'] as num?)?.toInt() ?? 1,
      uploadedAt: json['uploadedAt']?.toString(),
      verificationStatus: KycVerificationStatus.fromBackend(
        json['verificationStatus']?.toString() ?? json['status']?.toString(),
      ),
      displayStatus: json['displayStatus']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      additionalInstructions: json['additionalInstructions']?.toString(),
      rejectedAt: json['rejectedAt']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      reviewedBy: json['reviewedBy']?.toString(),
      isAdditionalDocument: json['isAdditionalDocument'] == true,
      requestId: json['requestId']?.toString(),
      isRequestCancelled: json['isRequestCancelled'] == true,
      previousVersions: prevVersions,
      auditHistory: auditHistory,
    );
  }

  Map<String, dynamic> toWizardJson() => <String, dynamic>{
        'id': id,
        'type': type.apiValue,
        'title': title,
        'fileName': fileName,
        'fileSize': fileSize,
        'mimeType': mimeType,
        if (storageKey != null) 'storageKey': storageKey,
        if (storageProvider != null) 'storageProvider': storageProvider,
        if (identificationNumberMasked != null)
          'identificationNumberMasked': identificationNumberMasked,
        'version': version,
        if (uploadedAt != null) 'uploadedAt': uploadedAt,
        'verificationStatus': verificationStatus.apiValue,
      };

  @override
  List<Object?> get props => <Object?>[
        id,
        type,
        title,
        fileName,
        fileSize,
        mimeType,
        storageKey,
        identificationNumberMasked,
        version,
        verificationStatus,
        rejectionReason,
        requestId,
        previousVersions,
      ];
}

class KycDocumentRequest extends Equatable {
  const KycDocumentRequest({
    required this.id,
    required this.documentName,
    this.description,
    this.reasonForRequest,
    this.instructions,
    this.isMandatory = true,
    this.documentNumberRequired = false,
    this.status = 'NOT_UPLOADED',
    this.isCancelled = false,
    this.dueDate,
    this.requestedAt,
    this.latestDocumentId,
    this.rejectionReason,
    this.additionalInstructions,
    this.reviewedAt,
    this.document,
  });

  final String id;
  final String documentName;
  final String? description;
  final String? reasonForRequest;
  final String? instructions;
  final bool isMandatory;
  final bool documentNumberRequired;
  final String status;
  final bool isCancelled;
  final String? dueDate;
  final String? requestedAt;
  final String? latestDocumentId;
  final String? rejectionReason;
  final String? additionalInstructions;
  final String? reviewedAt;
  final KycDocumentRecord? document;

  bool get isActive =>
      !isCancelled &&
      status.toUpperCase() != 'CANCELLED' &&
      status.toUpperCase() != 'WITHDRAWN';

  factory KycDocumentRequest.fromJson(Map<String, dynamic> json) {
    return KycDocumentRequest(
      id: json['id']?.toString() ?? '',
      documentName:
          json['documentName']?.toString() ?? 'Requested KYC Document',
      description: json['description']?.toString(),
      reasonForRequest: json['reasonForRequest']?.toString(),
      instructions: json['instructions']?.toString(),
      isMandatory: json['isMandatory'] != false,
      documentNumberRequired: json['documentNumberRequired'] == true,
      status: json['status']?.toString() ?? 'NOT_UPLOADED',
      isCancelled: json['isCancelled'] == true,
      dueDate: json['dueDate']?.toString(),
      requestedAt: json['requestedAt']?.toString(),
      latestDocumentId: json['latestDocumentId']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      additionalInstructions: json['additionalInstructions']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      document: json['document'] is Map
          ? KycDocumentRecord.fromJson(
              Map<String, dynamic>.from(json['document'] as Map),
            )
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        documentName,
        isMandatory,
        documentNumberRequired,
        status,
        isCancelled,
        latestDocumentId,
        document,
      ];
}

class KycSummary extends Equatable {
  const KycSummary({
    this.verifiedCount = 0,
    this.totalApplicable = 0,
    this.rejectedCount = 0,
    this.pendingCount = 0,
    this.notUploadedCount = 0,
    this.optionalRequestedCount = 0,
    this.isFullyVerified = false,
  });

  final int verifiedCount;
  final int totalApplicable;
  final int rejectedCount;
  final int pendingCount;
  final int notUploadedCount;
  final int optionalRequestedCount;
  final bool isFullyVerified;

  factory KycSummary.fromJson(Map<String, dynamic> json) {
    return KycSummary(
      verifiedCount: (json['verifiedCount'] as num?)?.toInt() ?? 0,
      totalApplicable: (json['totalApplicable'] as num?)?.toInt() ??
          (json['totalRequired'] as num?)?.toInt() ??
          0,
      rejectedCount: (json['rejectedCount'] as num?)?.toInt() ?? 0,
      pendingCount: (json['pendingCount'] as num?)?.toInt() ?? 0,
      notUploadedCount: (json['notUploadedCount'] as num?)?.toInt() ?? 0,
      optionalRequestedCount:
          (json['optionalRequestedCount'] as num?)?.toInt() ?? 0,
      isFullyVerified: json['isFullyVerified'] == true,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        verifiedCount,
        totalApplicable,
        rejectedCount,
        pendingCount,
        notUploadedCount,
        optionalRequestedCount,
        isFullyVerified,
      ];
}

class VendorWarehouseDraft extends Equatable {
  const VendorWarehouseDraft({
    required this.id,
    required this.warehouseName,
    this.locationSource = 'registeredBusinessAddress',
    this.address = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.pincode = '',
    this.country = 'India',
    this.isPrimary = false,
    this.isActive = true,
    this.status = 'ACTIVE',
  });

  final String id;
  final String warehouseName;
  final String locationSource;
  final String address;
  final String city;
  final String district;
  final String state;
  final String pincode;
  final String country;
  final bool isPrimary;
  final bool isActive;
  final String status;

  VendorWarehouseDraft copyWith({
    String? warehouseName,
    String? address,
    String? city,
    String? district,
    String? state,
    String? pincode,
    bool? isPrimary,
  }) {
    return VendorWarehouseDraft(
      id: id,
      warehouseName: warehouseName ?? this.warehouseName,
      locationSource: locationSource,
      address: address ?? this.address,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      country: country,
      isPrimary: isPrimary ?? this.isPrimary,
      isActive: isActive,
      status: status,
    );
  }

  factory VendorWarehouseDraft.fromJson(Map<String, dynamic> json) {
    return VendorWarehouseDraft(
      id: json['id']?.toString() ??
          'wh-${DateTime.now().millisecondsSinceEpoch}',
      warehouseName:
          json['warehouseName']?.toString() ?? json['name']?.toString() ?? '',
      locationSource:
          json['locationSource']?.toString() ?? 'registeredBusinessAddress',
      address: json['address']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      country: json['country']?.toString() ?? 'India',
      isPrimary: json['isPrimary'] == true,
      isActive: json['isActive'] != false,
      status: json['status']?.toString() ?? 'ACTIVE',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': warehouseName.trim(),
        'warehouseName': warehouseName.trim(),
        'locationSource': locationSource,
        'address': address.trim(),
        'city': city.trim(),
        'district': district.trim(),
        'state': state.trim(),
        'pincode': pincode.trim(),
        'country': country,
        'isPrimary': isPrimary,
        'isActive': isActive,
        'status': status,
      };

  @override
  List<Object?> get props => <Object?>[
        id,
        warehouseName,
        address,
        city,
        state,
        pincode,
        isPrimary,
      ];
}

class VendorLogoUploadResult extends Equatable {
  const VendorLogoUploadResult({
    required this.logoUrl,
    this.logoMetadata,
  });

  final String logoUrl;
  final Map<String, dynamic>? logoMetadata;

  factory VendorLogoUploadResult.fromJson(Map<String, dynamic> json) {
    return VendorLogoUploadResult(
      logoUrl: json['logoUrl']?.toString() ?? '',
      logoMetadata: json['logoMetadata'] is Map
          ? Map<String, dynamic>.from(json['logoMetadata'] as Map)
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[logoUrl, logoMetadata];
}

class KycRegistrationStatusSnapshot extends Equatable {
  const KycRegistrationStatusSnapshot({
    required this.accountStatus,
    this.rawStatus,
    this.applicationId,
    this.submittedAt,
    this.updatedAt,
    this.approvedAt,
    this.rejectionReason,
    this.resubmissionReason,
    this.suspendedReason,
    this.registrationStep = 1,
    this.storeName,
    this.legalName,
    this.email,
    this.phone,
    this.logoUrl,
    this.maskedPan,
    this.maskedAadhaar,
    this.maskedBankAcc,
    this.gstStatus,
    this.gstin,
    this.gstApplicationNumber,
    this.msmeStatus,
    this.udyamNumber,
    this.msmeApplicationNumber,
    this.bankVerificationStatus,
    this.kycDocuments = const <KycDocumentRecord>[],
    this.kycDocumentRequests = const <KycDocumentRequest>[],
    this.kycSummary,
    this.auditLogs = const <KycDocumentAuditEntry>[],
    this.redirectTo,
  });

  final VendorAccountStatus accountStatus;
  final String? rawStatus;
  final String? applicationId;
  final String? submittedAt;
  final String? updatedAt;
  final String? approvedAt;
  final String? rejectionReason;
  final String? resubmissionReason;
  final String? suspendedReason;
  final int registrationStep;
  final String? storeName;
  final String? legalName;
  final String? email;
  final String? phone;
  final String? logoUrl;
  final String? maskedPan;
  final String? maskedAadhaar;
  final String? maskedBankAcc;
  final VendorGstStatus? gstStatus;
  final String? gstin;
  final String? gstApplicationNumber;
  final VendorMsmeStatus? msmeStatus;
  final String? udyamNumber;
  final String? msmeApplicationNumber;
  final String? bankVerificationStatus;
  final List<KycDocumentRecord> kycDocuments;
  final List<KycDocumentRequest> kycDocumentRequests;
  final KycSummary? kycSummary;
  final List<KycDocumentAuditEntry> auditLogs;
  final String? redirectTo;

  factory KycRegistrationStatusSnapshot.fromJson(Map<String, dynamic> json) {
    final rawDocs = json['kycDocuments'] ?? json['documents'];
    final docs = rawDocs is List
        ? rawDocs
            .whereType<Map>()
            .map(
              (m) => KycDocumentRecord.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList()
        : const <KycDocumentRecord>[];

    final rawReqs =
        json['additionalDocumentRequests'] ?? json['kycDocumentRequests'];
    final reqs = rawReqs is List
        ? rawReqs
            .whereType<Map>()
            .map(
              (m) => KycDocumentRequest.fromJson(Map<String, dynamic>.from(m)),
            )
            .where((r) => r.isActive)
            .toList()
        : const <KycDocumentRequest>[];

    final rawLogs = json['auditLogs'];
    final logs = rawLogs is List
        ? rawLogs
            .whereType<Map>()
            .map(
              (m) =>
                  KycDocumentAuditEntry.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList()
        : const <KycDocumentAuditEntry>[];

    final statusStr = json['status']?.toString();

    return KycRegistrationStatusSnapshot(
      accountStatus: VendorAccountStatus.fromBackend(statusStr),
      rawStatus: statusStr?.toUpperCase(),
      applicationId: json['applicationId']?.toString(),
      submittedAt: json['submittedAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      approvedAt: json['approvedAt']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      resubmissionReason: json['resubmissionReason']?.toString(),
      suspendedReason: json['suspendedReason']?.toString(),
      registrationStep: (json['registrationStep'] as num?)?.toInt() ?? 1,
      storeName: json['storeName']?.toString(),
      legalName: json['legalName']?.toString(),
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      logoUrl: json['logoUrl']?.toString(),
      maskedPan: json['maskedPan']?.toString(),
      maskedAadhaar: json['maskedAadhaar']?.toString(),
      maskedBankAcc: json['maskedBankAcc']?.toString(),
      gstStatus: json['gstStatus'] != null
          ? VendorGstStatus.fromBackend(json['gstStatus']?.toString())
          : null,
      gstin: json['gstin']?.toString(),
      gstApplicationNumber: json['gstApplicationNumber']?.toString(),
      msmeStatus: json['msmeStatus'] != null
          ? VendorMsmeStatus.fromBackend(json['msmeStatus']?.toString())
          : null,
      udyamNumber: json['udyamNumber']?.toString(),
      msmeApplicationNumber: json['msmeApplicationNumber']?.toString(),
      bankVerificationStatus: json['bankVerificationStatus']?.toString(),
      kycDocuments: docs,
      kycDocumentRequests: reqs,
      kycSummary: json['kycSummary'] is Map
          ? KycSummary.fromJson(
              Map<String, dynamic>.from(json['kycSummary'] as Map),
            )
          : null,
      auditLogs: logs,
      redirectTo: json['redirectTo']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        accountStatus,
        rawStatus,
        applicationId,
        submittedAt,
        updatedAt,
        rejectionReason,
        resubmissionReason,
        suspendedReason,
        kycDocuments,
        kycDocumentRequests,
        kycSummary,
      ];
}

class FullRegistrationSubmitPayload {
  const FullRegistrationSubmitPayload({
    required this.ownerName,
    required this.email,
    required this.phone,
    required this.isEmailVerified,
    required this.isPhoneVerified,
    required this.legalBusinessName,
    required this.storeName,
    required this.businessType,
    required this.businessRegistrationType,
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    this.logoUrl = '',
    this.logoMetadata,
    this.country = 'India',
    this.state = '',
    this.district = '',
    this.city = '',
    this.area = '',
    this.pincode = '',
    this.completeAddress = '',
    this.warehouses = const <VendorWarehouseDraft>[],
    this.aadhaarNumber = '',
    this.gstStatus = VendorGstStatus.registered,
    this.gstin = '',
    this.gstApplicationNumber = '',
    this.pan = '',
    this.msmeStatus = VendorMsmeStatus.notRegistered,
    this.udyamNumber = '',
    this.msmeApplicationNumber = '',
    this.documents = const <KycDocumentRecord>[],
    this.accountHolderName = '',
    this.bankName = '',
    this.accountNumber = '',
    this.confirmAccountNumber = '',
    this.ifsc = '',
    this.accountType = VendorBankAccountType.current,
    this.termsAccepted = false,
    this.privacyAccepted = false,
    required this.currentStep,
  });

  final String ownerName;
  final String email;
  final String phone;
  final bool isEmailVerified;
  final bool isPhoneVerified;
  final String legalBusinessName;
  final String storeName;
  final String businessType;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;
  final String logoUrl;
  final Map<String, dynamic>? logoMetadata;
  final String country;
  final String state;
  final String district;
  final String city;
  final String area;
  final String pincode;
  final String completeAddress;
  final List<VendorWarehouseDraft> warehouses;
  final String aadhaarNumber;
  final VendorGstStatus gstStatus;
  final String gstin;
  final String gstApplicationNumber;
  final String pan;
  final VendorMsmeStatus msmeStatus;
  final String udyamNumber;
  final String msmeApplicationNumber;
  final List<KycDocumentRecord> documents;
  final String accountHolderName;
  final String bankName;
  final String accountNumber;
  final String confirmAccountNumber;
  final String ifsc;
  final VendorBankAccountType accountType;
  final bool termsAccepted;
  final bool privacyAccepted;
  final int currentStep;

  Map<String, dynamic> toWizardDataJson() {
    KycDocumentRecord? bankDoc;
    for (final doc in documents) {
      if (doc.type == KycDocumentType.cancelledCheque) {
        bankDoc = doc;
        break;
      }
    }

    return <String, dynamic>{
      'ownerName': ownerName.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'isEmailVerified': isEmailVerified,
      'isPhoneVerified': isPhoneVerified,
      if (legalBusinessName.trim().isNotEmpty)
        'legalBusinessName': legalBusinessName.trim(),
      if (storeName.trim().isNotEmpty) 'storeName': storeName.trim(),
      if (businessType.isNotEmpty) 'businessType': businessType,
      if (businessRegistrationType.isNotEmpty)
        'businessRegistrationType': businessRegistrationType,
      'yearOfEstablishment': yearOfEstablishment.trim(),
      'website': website.trim(),
      'description': description.trim(),
      'logoUrl': logoUrl,
      if (logoMetadata != null) 'logoMetadata': logoMetadata,
      'country': country,
      if (state.trim().isNotEmpty) 'state': state.trim(),
      if (district.trim().isNotEmpty) 'district': district.trim(),
      if (city.trim().isNotEmpty) 'city': city.trim(),
      if (area.trim().isNotEmpty) 'area': area.trim(),
      if (pincode.trim().isNotEmpty) 'pincode': pincode.trim(),
      if (completeAddress.trim().isNotEmpty)
        'completeAddress': completeAddress.trim(),
      'warehouses': warehouses.map((w) => w.toJson()).toList(),
      if (aadhaarNumber.trim().isNotEmpty)
        'aadhaarNumber': aadhaarNumber.trim(),
      'gstStatus': gstStatus.apiValue,
      if (gstStatus == VendorGstStatus.registered && gstin.trim().isNotEmpty)
        'gstin': gstin.trim().toUpperCase(),
      if (gstStatus == VendorGstStatus.applied &&
          gstApplicationNumber.trim().isNotEmpty)
        'gstApplicationNumber': gstApplicationNumber.trim().toUpperCase(),
      if (pan.trim().isNotEmpty) 'pan': pan.trim().toUpperCase(),
      'msmeStatus': msmeStatus.apiValue,
      if (msmeStatus == VendorMsmeStatus.registered &&
          udyamNumber.trim().isNotEmpty)
        'udyamNumber': udyamNumber.trim().toUpperCase(),
      if (msmeStatus == VendorMsmeStatus.applied &&
          msmeApplicationNumber.trim().isNotEmpty)
        'msmeApplicationNumber': msmeApplicationNumber.trim().toUpperCase(),
      'documents': documents.map((d) => d.toWizardJson()).toList(),
      'bankDetails': <String, dynamic>{
        'accountHolderName': accountHolderName.trim(),
        'bankName': bankName.trim(),
        'accountNumber': accountNumber.trim(),
        'confirmAccountNumber': confirmAccountNumber.trim(),
        'ifsc': ifsc.trim().toUpperCase(),
        'accountType': accountType.apiValue,
        if (bankDoc != null) ...<String, dynamic>{
          'chequeDocUrl': bankDoc.id,
          'proofDocumentId': bankDoc.id,
          'proofFileName': bankDoc.fileName,
        },
      },
      'termsAccepted': termsAccepted,
      'privacyAccepted': privacyAccepted,
      'currentStep': currentStep,
    };
  }
}

class KycSubmitResponse extends Equatable {
  const KycSubmitResponse({
    required this.applicationId,
    required this.message,
    required this.vendor,
    this.accessToken,
    this.refreshToken,
    this.redirectTo,
  });

  final String applicationId;
  final String message;
  final VendorSessionSummary vendor;
  final String? accessToken;
  final String? refreshToken;
  final String? redirectTo;

  factory KycSubmitResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackTenantId,
  }) {
    final vendor = VendorSessionSummary.fromJson(
      json,
      fallbackTenantId: fallbackTenantId,
      fallbackStatus: json['status']?.toString(),
      fallbackRedirectTo: json['redirectTo']?.toString(),
    );
    return KycSubmitResponse(
      applicationId:
          json['applicationId']?.toString() ?? vendor.applicationId ?? '',
      message: json['message']?.toString() ?? 'Application submitted.',
      vendor: vendor,
      accessToken: json['token']?.toString() ?? json['accessToken']?.toString(),
      refreshToken: json['refreshToken']?.toString(),
      redirectTo: json['redirectTo']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        applicationId,
        message,
        vendor,
        accessToken,
        refreshToken,
        redirectTo,
      ];
}
