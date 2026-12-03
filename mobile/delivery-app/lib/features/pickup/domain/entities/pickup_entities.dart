import 'package:equatable/equatable.dart';

enum PickupIssueCategory {
  missingItem('MISSING_ITEM', 'Missing Product(s)'),
  quantityMismatch('QUANTITY_MISMATCH', 'Incorrect Quantity'),
  damagedPackaging('DAMAGED_PACKAGING', 'Damaged Packaging'),
  wrongItem('WRONG_ITEM', 'Wrong Item Staged'),
  packageCountMismatch('PACKAGE_COUNT_MISMATCH', 'Package Count Mismatch'),
  otherDiscrepancy('OTHER_DISCREPANCY', 'Other Pickup Discrepancy');

  final String wireValue;
  final String label;

  const PickupIssueCategory(this.wireValue, this.label);
}

class PickupEvidenceUploadResult extends Equatable {
  final String id;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final String uploadedAt;

  const PickupEvidenceUploadResult({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    required this.uploadedAt,
  });

  @override
  List<Object?> get props => [id, fileName, mimeType, fileSize, uploadedAt];
}
