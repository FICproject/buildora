import 'dart:typed_data';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/kyc_entities.dart';
import '../../domain/repositories/kyc_repository.dart';
import '../datasources/kyc_remote_datasource.dart';
import '../services/document_picker_service.dart';

class KycRepositoryImpl implements KycRepository {
  final KycRemoteDataSource _remote;
  final DocumentPickerService _picker;

  const KycRepositoryImpl({
    required KycRemoteDataSource remote,
    required DocumentPickerService picker,
  })  : _remote = remote,
        _picker = picker;

  static const int _maxBytes = 5 * 1024 * 1024;
  static const Set<String> _allowedExts = {'jpg', 'jpeg', 'png', 'webp', 'pdf'};

  @override
  Future<KycStatusSnapshot> fetchKycStatus() => _remote.fetchKycStatus();

  @override
  Future<KycRequirementsConfig> fetchRequirements() =>
      _remote.fetchRequirements();

  @override
  Future<KycStatusSnapshot> saveOrSubmitOnboarding(
    OnboardingUpsertPayload payload,
  ) =>
      _remote.saveOrSubmitOnboarding(payload);

  @override
  Future<KycStatusSnapshot> uploadDocument({
    required String docType,
    required PickedDocumentFile file,
    String? docNumber,
    String? requestId,
    KycUploadLimits? limits,
    void Function(double progress)? onProgress,
  }) async {
    final maxBytes = limits?.maxFileSizeBytes ?? _maxBytes;
    final allowedExts = (limits != null && limits.allowedExtensions.isNotEmpty)
        ? limits.allowedExtensions.map((e) => e.toLowerCase()).toSet()
        : _allowedExts;

    final ext = file.fileName.toLowerCase().contains('.')
        ? file.fileName.toLowerCase().split('.').last
        : '';
    if (!allowedExts.contains(ext)) {
      throw ValidationException(
        'Unsupported file format. Upload ${allowedExts.map((e) => e.toUpperCase()).join(', ')}.',
      );
    }
    if (file.bytes.isEmpty) {
      throw const ValidationException('Selected file is empty.');
    }
    if (file.sizeBytes > maxBytes) {
      final mb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
      throw ValidationException(
        'File exceeds $mb MB limit. Compress or choose a smaller file.',
      );
    }

    try {
      return await _remote.uploadDocument(
        docType: docType,
        file: file,
        docNumber: docNumber,
        requestId: requestId,
        onProgress: onProgress,
      );
    } finally {
      await _picker.cleanupTempFile(file.localTempPath);
    }
  }

  @override
  Future<KycStatusSnapshot> deleteDraftDocument(String docId) =>
      _remote.deleteDraftDocument(docId);

  @override
  Future<Uint8List> fetchPrivateDocumentBytes(String downloadPath) =>
      _remote.fetchPrivateDocumentBytes(downloadPath);
}
