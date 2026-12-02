import 'dart:typed_data';
import '../entities/kyc_entities.dart';

class OnboardingUpsertPayload {
  final String mode; // 'DRAFT' | 'SUBMIT'
  final PartnerPersonalInfo? personalInfo;
  final String? aadhaarNumber;
  final String? panNumber;
  final String? licenceNumber;
  final String? licenceHolderName;
  final String? licenceIssueDate;
  final String? licenceExpiryDate;
  final String? licenceCategory;
  final String? vehicleType;
  final String? vehicleRegistrationNumber;
  final String? vehicleMakeModel;
  final String? vehicleOwnershipType;
  final String? bankAccountHolderName;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankIfsc;
  final String? bankAccountType;
  final bool? termsAccepted;

  const OnboardingUpsertPayload({
    required this.mode,
    this.personalInfo,
    this.aadhaarNumber,
    this.panNumber,
    this.licenceNumber,
    this.licenceHolderName,
    this.licenceIssueDate,
    this.licenceExpiryDate,
    this.licenceCategory,
    this.vehicleType,
    this.vehicleRegistrationNumber,
    this.vehicleMakeModel,
    this.vehicleOwnershipType,
    this.bankAccountHolderName,
    this.bankName,
    this.bankAccountNumber,
    this.bankIfsc,
    this.bankAccountType,
    this.termsAccepted,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode,
        if (personalInfo != null) 'personalInfo': personalInfo!.toUploadJson(),
        if (aadhaarNumber != null || panNumber != null)
          'identityInfo': {
            if (aadhaarNumber != null && aadhaarNumber!.trim().isNotEmpty)
              'aadhaarNumber': aadhaarNumber!.trim(),
            if (panNumber != null && panNumber!.trim().isNotEmpty)
              'panNumber': panNumber!.trim().toUpperCase(),
          },
        if (licenceNumber != null ||
            licenceHolderName != null ||
            licenceIssueDate != null ||
            licenceExpiryDate != null ||
            licenceCategory != null)
          'drivingLicence': {
            if (licenceNumber != null && licenceNumber!.trim().isNotEmpty)
              'licenceNumber': licenceNumber!.trim().toUpperCase(),
            if (licenceHolderName != null)
              'holderName': licenceHolderName!.trim(),
            if (licenceIssueDate != null) 'issueDate': licenceIssueDate!.trim(),
            if (licenceExpiryDate != null)
              'expiryDate': licenceExpiryDate!.trim(),
            if (licenceCategory != null && licenceCategory!.trim().isNotEmpty)
              'category': licenceCategory!.trim().toUpperCase(),
          },
        if (vehicleType != null ||
            vehicleRegistrationNumber != null ||
            vehicleMakeModel != null ||
            vehicleOwnershipType != null)
          'vehicleDetails': {
            if (vehicleType != null && vehicleType!.trim().isNotEmpty)
              'vehicleType': vehicleType!.trim(),
            if (vehicleRegistrationNumber != null &&
                vehicleRegistrationNumber!.trim().isNotEmpty)
              'registrationNumber':
                  vehicleRegistrationNumber!.trim().toUpperCase(),
            if (vehicleMakeModel != null) 'makeModel': vehicleMakeModel!.trim(),
            if (vehicleOwnershipType != null)
              'ownershipType': vehicleOwnershipType!.trim(),
          },
        if (bankAccountHolderName != null ||
            bankName != null ||
            bankAccountNumber != null ||
            bankIfsc != null ||
            bankAccountType != null)
          'bankDetails': {
            if (bankAccountHolderName != null)
              'accountHolderName': bankAccountHolderName!.trim(),
            if (bankName != null && bankName!.trim().isNotEmpty)
              'bankName': bankName!.trim(),
            if (bankAccountNumber != null &&
                bankAccountNumber!.trim().isNotEmpty)
              'accountNumber': bankAccountNumber!.trim(),
            if (bankIfsc != null && bankIfsc!.trim().isNotEmpty)
              'ifsc': bankIfsc!.trim().toUpperCase(),
            if (bankAccountType != null) 'accountType': bankAccountType!.trim(),
          },
        if (termsAccepted != null) 'termsAccepted': termsAccepted,
      };
}

class PickedDocumentFile {
  final String fileName;
  final String mimeType;
  final Uint8List bytes;
  final String? localTempPath;

  const PickedDocumentFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
    this.localTempPath,
  });

  int get sizeBytes => bytes.length;
}

abstract class KycRepository {
  Future<KycStatusSnapshot> fetchKycStatus();

  Future<KycRequirementsConfig> fetchRequirements();

  Future<KycStatusSnapshot> saveOrSubmitOnboarding(
      OnboardingUpsertPayload payload);

  Future<KycStatusSnapshot> uploadDocument({
    required String docType,
    required PickedDocumentFile file,
    String? docNumber,
    String? requestId,
    KycUploadLimits? limits,
    void Function(double progress)? onProgress,
  });

  Future<KycStatusSnapshot> deleteDraftDocument(String docId);

  Future<Uint8List> fetchPrivateDocumentBytes(String downloadPath);
}
