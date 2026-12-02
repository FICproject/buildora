import '../../domain/entities/kyc_entities.dart';

class KycPayloadParser {
  KycPayloadParser._();

  static KycRequirementsConfig parseRequirements(Map<String, dynamic> json) {
    final limitsJson = json['uploadLimits'];
    final limits = limitsJson is Map<String, dynamic>
        ? KycUploadLimits(
            maxFileSizeBytes:
                (limitsJson['maxFileSizeBytes'] as num?)?.toInt() ??
                    5 * 1024 * 1024,
            maxFileSizeMb: (limitsJson['maxFileSizeMb'] as num?)?.toInt() ?? 5,
            allowedMimeTypes: _stringList(limitsJson['allowedMimeTypes']),
            allowedExtensions: _stringList(limitsJson['allowedExtensions']),
          )
        : const KycUploadLimits();

    final idRules = json['identityRules'] as Map<String, dynamic>? ?? const {};
    final dlRules =
        json['drivingLicenceRules'] as Map<String, dynamic>? ?? const {};
    final vehRules = json['vehicleRules'] as Map<String, dynamic>? ?? const {};
    final bankRules = json['bankRules'] as Map<String, dynamic>? ?? const {};

    final catalogRaw = vehRules['vehicleCatalog'];
    final catalog = <VehicleCatalogSpec>[];
    if (catalogRaw is List) {
      for (final item in catalogRaw) {
        if (item is Map<String, dynamic>) {
          catalog.add(
            VehicleCatalogSpec(
              code: (item['code'] ?? '').toString(),
              label: (item['label'] ?? '').toString(),
              maxWeightKg: (item['maxWeightKg'] as num?)?.toInt() ?? 0,
              suitability: (item['suitability'] ?? '').toString(),
              requiresDrivingLicence: item['requiresDrivingLicence'] != false,
              requiresRcDocument: item['requiresRcDocument'] != false,
              allowedLicenceCategories:
                  _stringList(item['allowedLicenceCategories']),
            ),
          );
        }
      }
    }

    return KycRequirementsConfig(
      estimatedProcessingTime: json['estimatedProcessingTime']?.toString(),
      uploadLimits: limits,
      aadhaarFrontRequired: idRules['aadhaarFrontRequired'] != false,
      aadhaarBackRequired: idRules['aadhaarBackRequired'] != false,
      panRequired: idRules['panRequired'] != false,
      profilePhotoRequired: idRules['profilePhotoRequired'] != false,
      drivingLicenceRequired: dlRules['required'] != false,
      supportedLicenceCategories: _stringList(dlRules['supportedCategories']),
      vehicleCatalog: catalog,
      bankDetailsRequired: bankRules['required'] != false,
      bankProofRequired: bankRules['proofRequired'] != false,
      mandatoryDocTypes: _stringList(json['mandatoryDocTypes']),
    );
  }

  static KycStatusSnapshot parseStatusSnapshot(Map<String, dynamic> json) {
    final partnerMap = json['partner'] as Map<String, dynamic>? ?? const {};
    final onboarding = json['onboarding'] as Map<String, dynamic>? ?? const {};
    final personalMap =
        onboarding['personalInfo'] as Map<String, dynamic>? ?? const {};
    final identityMap =
        onboarding['identityInfo'] as Map<String, dynamic>? ?? const {};
    final dlMap =
        onboarding['drivingLicence'] as Map<String, dynamic>? ?? const {};
    final vehicleMap =
        onboarding['vehicleDetails'] as Map<String, dynamic>? ?? const {};
    final bankMap =
        onboarding['bankDetails'] as Map<String, dynamic>? ?? const {};

    final reqsMap = json['requirements'] as Map<String, dynamic>? ?? const {};
    final docsRaw = json['documents'] as List<dynamic>? ?? const [];
    final reqListRaw = json['additionalRequests'] as List<dynamic>? ?? const [];
    final historyRaw = json['submissionHistory'] as List<dynamic>? ?? const [];

    return KycStatusSnapshot(
      partnerId: (partnerMap['id'] ?? '').toString(),
      accountStatus:
          (json['accountStatus'] ?? partnerMap['status'] ?? 'KYC_PENDING')
              .toString(),
      kycStatus:
          (json['kycStatus'] ?? partnerMap['kycStatus'] ?? 'NOT_SUBMITTED')
              .toString(),
      submissionVersion: (json['submissionVersion'] as num?)?.toInt() ?? 0,
      submissionHistory: historyRaw
          .whereType<Map<String, dynamic>>()
          .map(_parseHistoryEntry)
          .toList(),
      submittedAt: json['submittedAt']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      suspensionReason: json['suspensionReason']?.toString(),
      adminRemarks: json['adminRemarks']?.toString(),
      canEdit: json['canEdit'] == true,
      canSubmit: json['canSubmit'] == true,
      canResubmit: json['canResubmit'] == true,
      missingRequirements: _stringList(json['missingRequirements']),
      requirements: parseRequirements(reqsMap),
      personalInfo: PartnerPersonalInfo(
        fullName: (personalMap['fullName'] ?? partnerMap['fullName'] ?? '')
            .toString(),
        dateOfBirth: (personalMap['dateOfBirth'] ?? '').toString(),
        gender: (personalMap['gender'] ?? '').toString(),
        phone: (personalMap['phone'] ?? partnerMap['phone'] ?? '').toString(),
        email: (personalMap['email'] ?? partnerMap['email'] ?? '').toString(),
        residentialAddress:
            (personalMap['residentialAddress'] ?? '').toString(),
        state: (personalMap['state'] ?? partnerMap['state'] ?? '').toString(),
        district: (personalMap['district'] ?? '').toString(),
        city: (personalMap['city'] ?? partnerMap['city'] ?? '').toString(),
        pincode:
            (personalMap['pincode'] ?? partnerMap['pincode'] ?? '').toString(),
      ),
      identityInfo: PartnerIdentityInfo(
        hasAadhaar: identityMap['hasAadhaar'] == true,
        aadhaarNumberMasked:
            (identityMap['aadhaarNumberMasked'] ?? '').toString(),
        hasPan: identityMap['hasPan'] == true,
        panNumberMasked: (identityMap['panNumberMasked'] ?? '').toString(),
      ),
      drivingLicence: PartnerDrivingLicence(
        hasLicenceNumber: dlMap['hasLicenceNumber'] == true,
        licenceNumberMasked: (dlMap['licenceNumberMasked'] ?? '').toString(),
        holderName: (dlMap['holderName'] ?? '').toString(),
        issueDate: (dlMap['issueDate'] ?? '').toString(),
        expiryDate: (dlMap['expiryDate'] ?? '').toString(),
        category: (dlMap['category'] ?? '').toString(),
      ),
      vehicleDetails: PartnerVehicleDetails(
        vehicleType: (vehicleMap['vehicleType'] ?? '').toString(),
        vehicleLabel: (vehicleMap['vehicleLabel'] ?? '').toString(),
        maxWeightKg: (vehicleMap['maxWeightKg'] as num?)?.toInt(),
        registrationNumber: (vehicleMap['registrationNumber'] ?? '').toString(),
        makeModel: (vehicleMap['makeModel'] ?? '').toString(),
        ownershipType: (vehicleMap['ownershipType'] ?? 'OWNED').toString(),
      ),
      bankDetails: PartnerBankDetails(
        accountHolderName: (bankMap['accountHolderName'] ?? '').toString(),
        bankName: (bankMap['bankName'] ?? '').toString(),
        hasAccountNumber: bankMap['hasAccountNumber'] == true,
        accountNumberMasked: (bankMap['accountNumberMasked'] ?? '').toString(),
        ifsc: (bankMap['ifsc'] ?? '').toString(),
        accountType: (bankMap['accountType'] ?? 'SAVINGS').toString(),
      ),
      termsAccepted: onboarding['termsAccepted'] == true,
      documents: docsRaw
          .whereType<Map<String, dynamic>>()
          .map(_parseDocument)
          .toList(),
      additionalRequests: reqListRaw
          .whereType<Map<String, dynamic>>()
          .map(_parseRequest)
          .toList(),
    );
  }

  static KycUploadedDocument _parseDocument(Map<String, dynamic> doc) {
    return KycUploadedDocument(
      id: (doc['id'] ?? '').toString(),
      docType: (doc['docType'] ?? '').toString(),
      title: (doc['title'] ?? '').toString(),
      fileName: (doc['fileName'] ?? '').toString(),
      fileSize: (doc['fileSize'] as num?)?.toInt() ?? 0,
      mimeType: (doc['mimeType'] ?? '').toString(),
      docNumberMasked: doc['docNumberMasked']?.toString(),
      requestId: doc['requestId']?.toString(),
      version: (doc['version'] as num?)?.toInt() ?? 1,
      uploadedAt: (doc['uploadedAt'] ?? '').toString(),
      verificationStatus: (doc['verificationStatus'] ?? 'PENDING').toString(),
      rejectionReason: doc['rejectionReason']?.toString(),
      reviewedAt: doc['reviewedAt']?.toString(),
      previousVersionCount: (doc['previousVersionCount'] as num?)?.toInt() ?? 0,
      downloadPath: (doc['downloadPath'] ?? '').toString(),
    );
  }

  static KycAdditionalRequest _parseRequest(Map<String, dynamic> req) {
    return KycAdditionalRequest(
      id: (req['id'] ?? '').toString(),
      documentName: (req['documentName'] ?? '').toString(),
      instructions: req['instructions']?.toString(),
      isMandatory: req['isMandatory'] != false,
      status: (req['status'] ?? 'NOT_UPLOADED').toString(),
      latestDocumentId: req['latestDocumentId']?.toString(),
      rejectionReason: req['rejectionReason']?.toString(),
    );
  }

  static KycSubmissionHistoryEntry _parseHistoryEntry(
      Map<String, dynamic> item) {
    return KycSubmissionHistoryEntry(
      version: (item['version'] as num?)?.toInt() ?? 1,
      submittedAt: (item['submittedAt'] ?? '').toString(),
      status: (item['status'] ?? '').toString(),
      reviewedAt: item['reviewedAt']?.toString(),
      rejectionReason: item['rejectionReason']?.toString(),
      adminRemarks: item['adminRemarks']?.toString(),
    );
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }
}
