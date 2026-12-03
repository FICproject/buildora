import 'package:equatable/equatable.dart';
import '../../../earnings/domain/entities/earnings_entities.dart';
import '../../../kyc/domain/entities/kyc_entities.dart';

class ProfileCorePartner extends Equatable {
  final String id;
  final String tenantId;
  final String fullName;
  final String phone;
  final String? email;
  final String city;
  final String state;
  final String pincode;
  final String? referralCode;
  final String role;
  final String status;
  final String kycStatus;
  final String availabilityStatus;
  final String? availabilityUpdatedAt;
  final bool isPhoneVerified;
  final bool termsAccepted;
  final String? termsAcceptedAt;
  final String? lastLoginAt;
  final String? createdAt;
  final String? updatedAt;
  final String? rejectionReason;
  final String? suspensionReason;
  final String? adminRemarks;
  final String? profilePhotoPath;
  final KycUploadedDocument? profilePhotoDocument;

  const ProfileCorePartner({
    required this.id,
    this.tenantId = '',
    required this.fullName,
    required this.phone,
    this.email,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.referralCode,
    this.role = 'DELIVERY_PARTNER',
    required this.status,
    required this.kycStatus,
    this.availabilityStatus = 'OFFLINE',
    this.availabilityUpdatedAt,
    this.isPhoneVerified = true,
    this.termsAccepted = true,
    this.termsAcceptedAt,
    this.lastLoginAt,
    this.createdAt,
    this.updatedAt,
    this.rejectionReason,
    this.suspensionReason,
    this.adminRemarks,
    this.profilePhotoPath,
    this.profilePhotoDocument,
  });

  bool get isOperationalApproved =>
      (status.toUpperCase() == 'APPROVED' ||
          status.toUpperCase() == 'ACTIVE') &&
      (kycStatus.toUpperCase() == 'APPROVED' ||
          kycStatus.toUpperCase() == 'VERIFIED');

  @override
  List<Object?> get props => [
        id,
        tenantId,
        fullName,
        phone,
        email,
        city,
        state,
        pincode,
        referralCode,
        role,
        status,
        kycStatus,
        availabilityStatus,
        availabilityUpdatedAt,
        isPhoneVerified,
        termsAccepted,
        termsAcceptedAt,
        lastLoginAt,
        createdAt,
        updatedAt,
        rejectionReason,
        suspensionReason,
        adminRemarks,
        profilePhotoPath,
        profilePhotoDocument,
      ];
}

class ProfilePersonalDetails extends Equatable {
  final String fullName;
  final String phone;
  final String? email;
  final String? dateOfBirth;
  final String? gender;
  final String? residentialAddress;
  final String? district;
  final String city;
  final String state;
  final String pincode;

  const ProfilePersonalDetails({
    required this.fullName,
    required this.phone,
    this.email,
    this.dateOfBirth,
    this.gender,
    this.residentialAddress,
    this.district,
    this.city = '',
    this.state = '',
    this.pincode = '',
  });

  @override
  List<Object?> get props => [
        fullName,
        phone,
        email,
        dateOfBirth,
        gender,
        residentialAddress,
        district,
        city,
        state,
        pincode,
      ];
}

class ProfileIdentitySummary extends Equatable {
  final bool hasAadhaar;
  final String? aadhaarNumberMasked;
  final bool hasPan;
  final String? panNumberMasked;
  final bool hasLicence;
  final String? licenceNumberMasked;
  final String? licenceExpiryDate;
  final String? licenceCategory;

  const ProfileIdentitySummary({
    this.hasAadhaar = false,
    this.aadhaarNumberMasked,
    this.hasPan = false,
    this.panNumberMasked,
    this.hasLicence = false,
    this.licenceNumberMasked,
    this.licenceExpiryDate,
    this.licenceCategory,
  });

  @override
  List<Object?> get props => [
        hasAadhaar,
        aadhaarNumberMasked,
        hasPan,
        panNumberMasked,
        hasLicence,
        licenceNumberMasked,
        licenceExpiryDate,
        licenceCategory,
      ];
}

class ProfileVehicleSummary extends Equatable {
  final String? vehicleType;
  final String? vehicleLabel;
  final String? vehicleCategory;
  final int? maxWeightKg;
  final String? suitability;
  final String? registrationNumber;
  final String? registrationNumberMasked;
  final String? makeModel;
  final String? ownershipType;
  final String verificationStatus;
  final bool canEditInKyc;
  final String? editLockReason;
  final List<KycUploadedDocument> documents;

  const ProfileVehicleSummary({
    this.vehicleType,
    this.vehicleLabel,
    this.vehicleCategory,
    this.maxWeightKg,
    this.suitability,
    this.registrationNumber,
    this.registrationNumberMasked,
    this.makeModel,
    this.ownershipType,
    this.verificationStatus = 'NOT_SUBMITTED',
    this.canEditInKyc = false,
    this.editLockReason,
    this.documents = const <KycUploadedDocument>[],
  });

  @override
  List<Object?> get props => [
        vehicleType,
        vehicleLabel,
        vehicleCategory,
        maxWeightKg,
        suitability,
        registrationNumber,
        registrationNumberMasked,
        makeModel,
        ownershipType,
        verificationStatus,
        canEditInKyc,
        editLockReason,
        documents,
      ];
}

class ProfileKycSummary extends Equatable {
  final String kycStatus;
  final String accountStatus;
  final bool canEdit;
  final bool canSubmit;
  final bool canResubmit;
  final int submissionVersion;
  final String? submittedAt;
  final String? reviewedAt;
  final String? rejectionReason;
  final String? adminRemarks;
  final List<String> missingRequirements;
  final List<KycUploadedDocument> documents;

  const ProfileKycSummary({
    required this.kycStatus,
    required this.accountStatus,
    this.canEdit = false,
    this.canSubmit = false,
    this.canResubmit = false,
    this.submissionVersion = 0,
    this.submittedAt,
    this.reviewedAt,
    this.rejectionReason,
    this.adminRemarks,
    this.missingRequirements = const <String>[],
    this.documents = const <KycUploadedDocument>[],
  });

  @override
  List<Object?> get props => [
        kycStatus,
        accountStatus,
        canEdit,
        canSubmit,
        canResubmit,
        submissionVersion,
        submittedAt,
        reviewedAt,
        rejectionReason,
        adminRemarks,
        missingRequirements,
        documents,
      ];
}

class ProfileSecuritySummary extends Equatable {
  final String authMethod;
  final bool isPhoneVerified;
  final bool passwordAuthSupported;
  final bool changePasswordSupported;
  final bool multiSessionSupported;
  final bool deactivationSupported;
  final bool accountDeletionSupported;
  final String? lastLoginAt;
  final bool termsAccepted;
  final String? termsAcceptedAt;

  const ProfileSecuritySummary({
    this.authMethod = 'MOBILE_OTP',
    this.isPhoneVerified = true,
    this.passwordAuthSupported = false,
    this.changePasswordSupported = false,
    this.multiSessionSupported = false,
    this.deactivationSupported = false,
    this.accountDeletionSupported = false,
    this.lastLoginAt,
    this.termsAccepted = true,
    this.termsAcceptedAt,
  });

  @override
  List<Object?> get props => [
        authMethod,
        isPhoneVerified,
        passwordAuthSupported,
        changePasswordSupported,
        multiSessionSupported,
        deactivationSupported,
        accountDeletionSupported,
        lastLoginAt,
        termsAccepted,
        termsAcceptedAt,
      ];
}

class ProfileCapabilities extends Equatable {
  final bool canEditProfile;
  final bool canEditFullName;
  final List<String> editableFields;
  final List<String> lockedFields;
  final bool profilePhotoReplaceSupported;
  final bool profilePhotoRemoveSupported;
  final List<String> supportedLocales;
  final String deactivationPolicyNotice;

  const ProfileCapabilities({
    this.canEditProfile = true,
    this.canEditFullName = false,
    this.editableFields = const <String>[],
    this.lockedFields = const <String>[],
    this.profilePhotoReplaceSupported = true,
    this.profilePhotoRemoveSupported = false,
    this.supportedLocales = const <String>['en'],
    this.deactivationPolicyNotice = '',
  });

  @override
  List<Object?> get props => [
        canEditProfile,
        canEditFullName,
        editableFields,
        lockedFields,
        profilePhotoReplaceSupported,
        profilePhotoRemoveSupported,
        supportedLocales,
        deactivationPolicyNotice,
      ];
}

class PartnerProfileSnapshot extends Equatable {
  final ProfileCorePartner partner;
  final ProfilePersonalDetails personalInfo;
  final ProfileIdentitySummary identitySummary;
  final ProfileVehicleSummary vehicleDetails;
  final ProfileKycSummary kycSummary;
  final ProfileSecuritySummary security;
  final ProfileCapabilities capabilities;
  final MaskedBankAccountInfo bankDetails;

  const PartnerProfileSnapshot({
    required this.partner,
    required this.personalInfo,
    this.identitySummary = const ProfileIdentitySummary(),
    this.vehicleDetails = const ProfileVehicleSummary(),
    required this.kycSummary,
    this.security = const ProfileSecuritySummary(),
    this.capabilities = const ProfileCapabilities(),
    this.bankDetails = const MaskedBankAccountInfo(
      isRegistered: false,
      verificationStatus: 'NOT_SUBMITTED',
      kycStatus: 'NOT_SUBMITTED',
      canEditInKyc: false,
    ),
  });

  @override
  List<Object?> get props => [
        partner,
        personalInfo,
        identitySummary,
        vehicleDetails,
        kycSummary,
        security,
        capabilities,
        bankDetails,
      ];
}
