import 'package:equatable/equatable.dart';

class VehicleCatalogSpec extends Equatable {
  final String code;
  final String label;
  final int maxWeightKg;
  final String suitability;
  final bool requiresDrivingLicence;
  final bool requiresRcDocument;
  final List<String> allowedLicenceCategories;

  const VehicleCatalogSpec({
    required this.code,
    required this.label,
    required this.maxWeightKg,
    required this.suitability,
    this.requiresDrivingLicence = true,
    this.requiresRcDocument = true,
    this.allowedLicenceCategories = const ['LMV', 'TRANS'],
  });

  @override
  List<Object?> get props => [
        code,
        label,
        maxWeightKg,
        suitability,
        requiresDrivingLicence,
        requiresRcDocument,
        allowedLicenceCategories,
      ];
}

class KycUploadLimits extends Equatable {
  final int maxFileSizeBytes;
  final int maxFileSizeMb;
  final List<String> allowedMimeTypes;
  final List<String> allowedExtensions;

  const KycUploadLimits({
    this.maxFileSizeBytes = 5 * 1024 * 1024,
    this.maxFileSizeMb = 5,
    this.allowedMimeTypes = const [
      'image/jpeg',
      'image/png',
      'image/webp',
      'application/pdf',
    ],
    this.allowedExtensions = const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
  });

  @override
  List<Object?> get props => [
        maxFileSizeBytes,
        maxFileSizeMb,
        allowedMimeTypes,
        allowedExtensions,
      ];
}

class KycRequirementsConfig extends Equatable {
  final String? estimatedProcessingTime;
  final KycUploadLimits uploadLimits;
  final bool aadhaarFrontRequired;
  final bool aadhaarBackRequired;
  final bool panRequired;
  final bool profilePhotoRequired;
  final bool drivingLicenceRequired;
  final List<String> supportedLicenceCategories;
  final List<VehicleCatalogSpec> vehicleCatalog;
  final bool bankDetailsRequired;
  final bool bankProofRequired;
  final List<String> mandatoryDocTypes;

  const KycRequirementsConfig({
    this.estimatedProcessingTime,
    this.uploadLimits = const KycUploadLimits(),
    this.aadhaarFrontRequired = true,
    this.aadhaarBackRequired = true,
    this.panRequired = true,
    this.profilePhotoRequired = true,
    this.drivingLicenceRequired = true,
    this.supportedLicenceCategories = const [
      'MCWOG',
      'MCWG',
      'LMV',
      'LMV-TR',
      'TRANS',
      'HGV',
    ],
    this.vehicleCatalog = const [],
    this.bankDetailsRequired = true,
    this.bankProofRequired = true,
    this.mandatoryDocTypes = const [
      'PROFILE_PHOTO',
      'AADHAAR_FRONT',
      'AADHAAR_BACK',
      'PAN_CARD',
      'DRIVING_LICENCE_FRONT',
      'VEHICLE_RC',
      'BANK_PROOF',
    ],
  });

  @override
  List<Object?> get props => [
        estimatedProcessingTime,
        uploadLimits,
        aadhaarFrontRequired,
        aadhaarBackRequired,
        panRequired,
        profilePhotoRequired,
        drivingLicenceRequired,
        supportedLicenceCategories,
        vehicleCatalog,
        bankDetailsRequired,
        bankProofRequired,
        mandatoryDocTypes,
      ];
}

class PartnerPersonalInfo extends Equatable {
  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String phone;
  final String email;
  final String residentialAddress;
  final String state;
  final String district;
  final String city;
  final String pincode;

  const PartnerPersonalInfo({
    this.fullName = '',
    this.dateOfBirth = '',
    this.gender = '',
    this.phone = '',
    this.email = '',
    this.residentialAddress = '',
    this.state = '',
    this.district = '',
    this.city = '',
    this.pincode = '',
  });

  PartnerPersonalInfo copyWith({
    String? fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? email,
    String? residentialAddress,
    String? state,
    String? district,
    String? city,
    String? pincode,
  }) {
    return PartnerPersonalInfo(
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      residentialAddress: residentialAddress ?? this.residentialAddress,
      state: state ?? this.state,
      district: district ?? this.district,
      city: city ?? this.city,
      pincode: pincode ?? this.pincode,
    );
  }

  Map<String, dynamic> toUploadJson() => {
        'fullName': fullName.trim(),
        if (dateOfBirth.trim().isNotEmpty) 'dateOfBirth': dateOfBirth.trim(),
        if (gender.trim().isNotEmpty) 'gender': gender.trim(),
        if (residentialAddress.trim().isNotEmpty)
          'residentialAddress': residentialAddress.trim(),
        'state': state.trim(),
        if (district.trim().isNotEmpty) 'district': district.trim(),
        'city': city.trim(),
        'pincode': pincode.trim(),
      };

  @override
  List<Object?> get props => [
        fullName,
        dateOfBirth,
        gender,
        phone,
        email,
        residentialAddress,
        state,
        district,
        city,
        pincode,
      ];
}

class PartnerIdentityInfo extends Equatable {
  final bool hasAadhaar;
  final String aadhaarNumberMasked;
  final bool hasPan;
  final String panNumberMasked;

  const PartnerIdentityInfo({
    this.hasAadhaar = false,
    this.aadhaarNumberMasked = '',
    this.hasPan = false,
    this.panNumberMasked = '',
  });

  @override
  List<Object?> get props =>
      [hasAadhaar, aadhaarNumberMasked, hasPan, panNumberMasked];
}

class PartnerDrivingLicence extends Equatable {
  final bool hasLicenceNumber;
  final String licenceNumberMasked;
  final String holderName;
  final String issueDate;
  final String expiryDate;
  final String category;

  const PartnerDrivingLicence({
    this.hasLicenceNumber = false,
    this.licenceNumberMasked = '',
    this.holderName = '',
    this.issueDate = '',
    this.expiryDate = '',
    this.category = '',
  });

  @override
  List<Object?> get props => [
        hasLicenceNumber,
        licenceNumberMasked,
        holderName,
        issueDate,
        expiryDate,
        category,
      ];
}

class PartnerVehicleDetails extends Equatable {
  final String vehicleType;
  final String vehicleLabel;
  final int? maxWeightKg;
  final String registrationNumber;
  final String makeModel;
  final String ownershipType;

  const PartnerVehicleDetails({
    this.vehicleType = '',
    this.vehicleLabel = '',
    this.maxWeightKg,
    this.registrationNumber = '',
    this.makeModel = '',
    this.ownershipType = 'OWNED',
  });

  @override
  List<Object?> get props => [
        vehicleType,
        vehicleLabel,
        maxWeightKg,
        registrationNumber,
        makeModel,
        ownershipType,
      ];
}

class PartnerBankDetails extends Equatable {
  final String accountHolderName;
  final String bankName;
  final bool hasAccountNumber;
  final String accountNumberMasked;
  final String ifsc;
  final String accountType;

  const PartnerBankDetails({
    this.accountHolderName = '',
    this.bankName = '',
    this.hasAccountNumber = false,
    this.accountNumberMasked = '',
    this.ifsc = '',
    this.accountType = 'SAVINGS',
  });

  @override
  List<Object?> get props => [
        accountHolderName,
        bankName,
        hasAccountNumber,
        accountNumberMasked,
        ifsc,
        accountType,
      ];
}

class KycUploadedDocument extends Equatable {
  final String id;
  final String docType;
  final String title;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final String? docNumberMasked;
  final String? requestId;
  final int version;
  final String uploadedAt;
  final String verificationStatus; // PENDING | APPROVED | REJECTED
  final String? rejectionReason;
  final String? reviewedAt;
  final int previousVersionCount;
  final String downloadPath;

  const KycUploadedDocument({
    required this.id,
    required this.docType,
    required this.title,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    this.docNumberMasked,
    this.requestId,
    required this.version,
    required this.uploadedAt,
    required this.verificationStatus,
    this.rejectionReason,
    this.reviewedAt,
    required this.previousVersionCount,
    required this.downloadPath,
  });

  bool get isRejected =>
      verificationStatus == 'REJECTED' ||
      verificationStatus == 'REUPLOAD_REQUIRED';
  bool get isResubmitted => verificationStatus == 'RESUBMITTED';
  bool get isApproved => verificationStatus == 'APPROVED';

  @override
  List<Object?> get props => [
        id,
        docType,
        title,
        fileName,
        fileSize,
        mimeType,
        docNumberMasked,
        requestId,
        version,
        uploadedAt,
        verificationStatus,
        rejectionReason,
        reviewedAt,
        previousVersionCount,
        downloadPath,
      ];
}

class KycAdditionalRequest extends Equatable {
  final String id;
  final String documentName;
  final String? instructions;
  final bool isMandatory;
  final String status; // NOT_UPLOADED | UPLOADED | APPROVED | REJECTED
  final String? latestDocumentId;
  final String? rejectionReason;

  const KycAdditionalRequest({
    required this.id,
    required this.documentName,
    this.instructions,
    required this.isMandatory,
    required this.status,
    this.latestDocumentId,
    this.rejectionReason,
  });

  @override
  List<Object?> get props => [
        id,
        documentName,
        instructions,
        isMandatory,
        status,
        latestDocumentId,
        rejectionReason,
      ];
}

class KycSubmissionHistoryEntry extends Equatable {
  final int version;
  final String submittedAt;
  final String status;
  final String? reviewedAt;
  final String? rejectionReason;
  final String? adminRemarks;

  const KycSubmissionHistoryEntry({
    required this.version,
    required this.submittedAt,
    required this.status,
    this.reviewedAt,
    this.rejectionReason,
    this.adminRemarks,
  });

  @override
  List<Object?> get props => [
        version,
        submittedAt,
        status,
        reviewedAt,
        rejectionReason,
        adminRemarks,
      ];
}

String kycDocUploadKey(String docType, {String? requestId}) {
  final req = (requestId ?? '').trim();
  return req.isNotEmpty ? '$docType:$req' : docType;
}

class KycStatusSnapshot extends Equatable {
  final String partnerId;
  final String accountStatus;
  final String kycStatus;
  final int submissionVersion;
  final List<KycSubmissionHistoryEntry> submissionHistory;
  final String? submittedAt;
  final String? reviewedAt;
  final String? updatedAt;
  final String? rejectionReason;
  final String? suspensionReason;
  final String? adminRemarks;
  final bool canEdit;
  final bool canSubmit;
  final bool canResubmit;
  final List<String> missingRequirements;
  final KycRequirementsConfig requirements;
  final PartnerPersonalInfo personalInfo;
  final PartnerIdentityInfo identityInfo;
  final PartnerDrivingLicence drivingLicence;
  final PartnerVehicleDetails vehicleDetails;
  final PartnerBankDetails bankDetails;
  final bool termsAccepted;
  final List<KycUploadedDocument> documents;
  final List<KycAdditionalRequest> additionalRequests;

  const KycStatusSnapshot({
    required this.partnerId,
    required this.accountStatus,
    required this.kycStatus,
    this.submissionVersion = 0,
    this.submissionHistory = const [],
    this.submittedAt,
    this.reviewedAt,
    this.updatedAt,
    this.rejectionReason,
    this.suspensionReason,
    this.adminRemarks,
    required this.canEdit,
    required this.canSubmit,
    required this.canResubmit,
    required this.missingRequirements,
    required this.requirements,
    required this.personalInfo,
    required this.identityInfo,
    required this.drivingLicence,
    required this.vehicleDetails,
    required this.bankDetails,
    required this.termsAccepted,
    required this.documents,
    required this.additionalRequests,
  });

  KycUploadedDocument? documentForType(String docType, {String? requestId}) {
    for (final doc in documents) {
      if (requestId != null && doc.requestId == requestId) return doc;
      if (requestId == null &&
          doc.docType == docType &&
          doc.requestId == null) {
        return doc;
      }
    }
    return null;
  }

  bool get isNotStarted =>
      (kycStatus == 'NOT_STARTED' || kycStatus == 'NOT_SUBMITTED') &&
      documents.isEmpty &&
      personalInfo.dateOfBirth.isEmpty &&
      personalInfo.residentialAddress.isEmpty;

  @override
  List<Object?> get props => [
        partnerId,
        accountStatus,
        kycStatus,
        submissionVersion,
        submissionHistory,
        submittedAt,
        reviewedAt,
        updatedAt,
        rejectionReason,
        suspensionReason,
        adminRemarks,
        canEdit,
        canSubmit,
        canResubmit,
        missingRequirements,
        requirements,
        personalInfo,
        identityInfo,
        drivingLicence,
        vehicleDetails,
        bankDetails,
        termsAccepted,
        documents,
        additionalRequests,
      ];
}
