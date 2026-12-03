import '../../../earnings/data/models/earnings_models.dart';
import '../../../kyc/domain/entities/kyc_entities.dart';
import '../../domain/entities/profile_entities.dart';

class ProfilePayloadParser {
  ProfilePayloadParser._();

  static PartnerProfileSnapshot parseProfile(Map<String, dynamic> raw) {
    final data = raw['data'] is Map ? _asMap(raw['data']) : _asMap(raw);
    final partnerMap = _asMap(data['partner']);
    final personalMap = _asMap(data['personalInfo']);
    final idMap = _asMap(data['identitySummary']);
    final dlMap = _asMap(data['drivingLicence']);
    final vehMap = _asMap(data['vehicleDetails']);
    final kycMap = _asMap(data['kycSummary']);
    final bankMap = _asMap(data['bankDetails']);
    final secMap = _asMap(data['security']);
    final capMap = _asMap(data['capabilities']);

    final photoDocRaw = partnerMap['profilePhotoDocument'];
    final photoDoc =
        photoDocRaw is Map ? parseKycDoc(_asMap(photoDocRaw)) : null;

    final partner = ProfileCorePartner(
      id: _str(partnerMap['id']),
      tenantId: _str(partnerMap['tenantId']),
      fullName: _str(partnerMap['fullName']),
      phone: _str(partnerMap['phone']),
      email: _optStr(partnerMap['email']),
      city: _str(partnerMap['city']),
      state: _str(partnerMap['state']),
      pincode: _str(partnerMap['pincode']),
      referralCode: _optStr(partnerMap['referralCode']),
      role: _str(partnerMap['role'], fallback: 'DELIVERY_PARTNER'),
      status: _str(partnerMap['status'], fallback: 'KYC_PENDING'),
      kycStatus: _str(partnerMap['kycStatus'], fallback: 'NOT_SUBMITTED'),
      availabilityStatus:
          _str(partnerMap['availabilityStatus'], fallback: 'OFFLINE'),
      availabilityUpdatedAt: _optStr(partnerMap['availabilityUpdatedAt']),
      isPhoneVerified: partnerMap['isPhoneVerified'] != false,
      termsAccepted: partnerMap['termsAccepted'] != false,
      termsAcceptedAt: _optStr(partnerMap['termsAcceptedAt']),
      lastLoginAt: _optStr(partnerMap['lastLoginAt']),
      createdAt: _optStr(partnerMap['createdAt']),
      updatedAt: _optStr(partnerMap['updatedAt']),
      rejectionReason: _optStr(partnerMap['rejectionReason']),
      suspensionReason: _optStr(partnerMap['suspensionReason']),
      adminRemarks: _optStr(partnerMap['adminRemarks']),
      profilePhotoPath: _optStr(partnerMap['profilePhotoPath']),
      profilePhotoDocument: photoDoc,
    );

    final personal = ProfilePersonalDetails(
      fullName: _str(personalMap['fullName'], fallback: partner.fullName),
      phone: _str(personalMap['phone'], fallback: partner.phone),
      email: _optStr(personalMap['email']) ?? partner.email,
      dateOfBirth: _optStr(personalMap['dateOfBirth']),
      gender: _optStr(personalMap['gender']),
      residentialAddress: _optStr(personalMap['residentialAddress']),
      district: _optStr(personalMap['district']),
      city: _str(personalMap['city'], fallback: partner.city),
      state: _str(personalMap['state'], fallback: partner.state),
      pincode: _str(personalMap['pincode'], fallback: partner.pincode),
    );

    final identity = ProfileIdentitySummary(
      hasAadhaar: idMap['hasAadhaar'] == true,
      aadhaarNumberMasked: _optStr(idMap['aadhaarNumberMasked']),
      hasPan: idMap['hasPan'] == true,
      panNumberMasked: _optStr(idMap['panNumberMasked']),
      hasLicence: dlMap['hasLicenceNumber'] == true,
      licenceNumberMasked: _optStr(dlMap['licenceNumberMasked']),
      licenceExpiryDate: _optStr(dlMap['expiryDate']),
      licenceCategory: _optStr(dlMap['category']),
    );

    final vehDocs = (vehMap['documents'] is List)
        ? (vehMap['documents'] as List)
            .whereType<Map>()
            .map((d) => parseKycDoc(Map<String, dynamic>.from(d)))
            .toList()
        : const <KycUploadedDocument>[];

    final vehicle = ProfileVehicleSummary(
      vehicleType: _optStr(vehMap['vehicleType']),
      vehicleLabel: _optStr(vehMap['vehicleLabel']),
      vehicleCategory: _optStr(vehMap['vehicleCategory']),
      maxWeightKg: (vehMap['maxWeightKg'] as num?)?.toInt(),
      suitability: _optStr(vehMap['suitability']),
      registrationNumber: _optStr(vehMap['registrationNumber']),
      registrationNumberMasked: _optStr(vehMap['registrationNumberMasked']),
      makeModel: _optStr(vehMap['makeModel']),
      ownershipType: _optStr(vehMap['ownershipType']),
      verificationStatus:
          _str(vehMap['verificationStatus'], fallback: 'NOT_SUBMITTED'),
      canEditInKyc: vehMap['canEditInKyc'] == true,
      editLockReason: _optStr(vehMap['editLockReason']),
      documents: vehDocs,
    );

    final kycDocs = (kycMap['documents'] is List)
        ? (kycMap['documents'] as List)
            .whereType<Map>()
            .map((d) => parseKycDoc(Map<String, dynamic>.from(d)))
            .toList()
        : const <KycUploadedDocument>[];

    final kyc = ProfileKycSummary(
      kycStatus: _str(kycMap['kycStatus'], fallback: partner.kycStatus),
      accountStatus: _str(kycMap['accountStatus'], fallback: partner.status),
      canEdit: kycMap['canEdit'] == true,
      canSubmit: kycMap['canSubmit'] == true,
      canResubmit: kycMap['canResubmit'] == true,
      submissionVersion: (kycMap['submissionVersion'] as num?)?.toInt() ?? 0,
      submittedAt: _optStr(kycMap['submittedAt']),
      reviewedAt: _optStr(kycMap['reviewedAt']),
      rejectionReason: _optStr(kycMap['rejectionReason']),
      adminRemarks: _optStr(kycMap['adminRemarks']),
      missingRequirements: _strList(kycMap['missingRequirements']),
      documents: kycDocs,
    );

    final security = ProfileSecuritySummary(
      authMethod: _str(secMap['authMethod'], fallback: 'MOBILE_OTP'),
      isPhoneVerified: secMap['isPhoneVerified'] != false,
      passwordAuthSupported: secMap['passwordAuthSupported'] == true,
      changePasswordSupported: secMap['changePasswordSupported'] == true,
      multiSessionSupported: secMap['multiSessionSupported'] == true,
      deactivationSupported: secMap['deactivationSupported'] == true,
      accountDeletionSupported: secMap['accountDeletionSupported'] == true,
      lastLoginAt: _optStr(secMap['lastLoginAt']) ?? partner.lastLoginAt,
      termsAccepted: secMap['termsAccepted'] != false,
      termsAcceptedAt:
          _optStr(secMap['termsAcceptedAt']) ?? partner.termsAcceptedAt,
    );

    final capabilities = ProfileCapabilities(
      canEditProfile: capMap['canEditProfile'] != false,
      canEditFullName: capMap['canEditFullName'] == true,
      editableFields: _strList(capMap['editableFields']),
      lockedFields: _strList(capMap['lockedFields']),
      profilePhotoReplaceSupported:
          capMap['profilePhotoReplaceSupported'] != false,
      profilePhotoRemoveSupported:
          capMap['profilePhotoRemoveSupported'] == true,
      supportedLocales: capMap['supportedLocales'] is List
          ? _strList(capMap['supportedLocales'])
          : const <String>['en'],
      deactivationPolicyNotice: _str(capMap['deactivationPolicyNotice']),
    );

    return PartnerProfileSnapshot(
      partner: partner,
      personalInfo: personal,
      identitySummary: identity,
      vehicleDetails: vehicle,
      kycSummary: kyc,
      security: security,
      capabilities: capabilities,
      bankDetails: EarningsPayloadParser.parseBankAccount(bankMap),
    );
  }

  static KycUploadedDocument parseKycDoc(Map<String, dynamic> doc) {
    return KycUploadedDocument(
      id: _str(doc['id']),
      docType: _str(doc['docType']),
      title: _str(doc['title']),
      fileName: _str(doc['fileName']),
      fileSize: (doc['fileSize'] as num?)?.toInt() ?? 0,
      mimeType: _str(doc['mimeType']),
      docNumberMasked: _optStr(doc['docNumberMasked']),
      requestId: _optStr(doc['requestId']),
      version: (doc['version'] as num?)?.toInt() ?? 1,
      uploadedAt: _str(doc['uploadedAt']),
      verificationStatus: _str(doc['verificationStatus'], fallback: 'PENDING'),
      rejectionReason: _optStr(doc['rejectionReason']),
      reviewedAt: _optStr(doc['reviewedAt']),
      previousVersionCount: (doc['previousVersionCount'] as num?)?.toInt() ?? 0,
      downloadPath: _str(doc['downloadPath']),
    );
  }

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return const <String, dynamic>{};
  }

  static String _str(dynamic v, {String fallback = ''}) {
    if (v == null) return fallback;
    final s = v.toString().trim();
    return s.isEmpty ? fallback : s;
  }

  static String? _optStr(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  static List<String> _strList(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
}
