import 'package:equatable/equatable.dart';

enum FailedDeliveryCategory {
  customerUnavailable(
    'CUSTOMER_UNAVAILABLE',
    'Customer Unavailable',
    'Customer or site contact was unavailable at delivery site',
  ),
  customerNotReachable(
    'CUSTOMER_NOT_REACHABLE',
    'Phone Unreachable',
    'Customer phone switched off or did not answer',
  ),
  incorrectAddress(
    'INCORRECT_ADDRESS',
    'Incorrect Address',
    'Delivery address incomplete, wrong PIN, or untraceable site',
  ),
  customerRefused(
    'CUSTOMER_REFUSED',
    'Customer Refused Delivery',
    'Customer or site engineer declined handover',
  ),
  locationInaccessible(
    'LOCATION_INACCESSIBLE',
    'Site Inaccessible',
    'Site gate locked or unloading vehicle entry restricted',
  ),
  verificationFailed(
    'VERIFICATION_FAILED',
    'OTP Verification Failed',
    'Customer could not provide valid 4-digit handover OTP',
  ),
  packageDamaged(
    'PACKAGE_DAMAGED',
    'Package Damaged',
    'Material/package damage discovered at delivery site',
  ),
  otherIssue(
    'OTHER_ISSUE',
    'Other Delivery Exception',
    'Other site issue requiring Dispatch Admin coordination',
  );

  final String wireValue;
  final String label;
  final String subtitle;

  const FailedDeliveryCategory(this.wireValue, this.label, this.subtitle);

  static FailedDeliveryCategory fromWire(String? raw) {
    final upper = (raw ?? '').trim().toUpperCase();
    for (final cat in values) {
      if (cat.wireValue == upper) return cat;
    }
    return FailedDeliveryCategory.otherIssue;
  }
}

class PodEvidenceUploadResult extends Equatable {
  final String id;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final String uploadedAt;
  final String evidenceUrl;

  const PodEvidenceUploadResult({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    required this.uploadedAt,
    required this.evidenceUrl,
  });

  @override
  List<Object?> get props => [
        id,
        fileName,
        mimeType,
        fileSize,
        uploadedAt,
        evidenceUrl,
      ];
}
