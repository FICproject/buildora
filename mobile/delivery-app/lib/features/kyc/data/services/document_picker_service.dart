import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../domain/repositories/kyc_repository.dart';

enum KycDocumentSource {
  camera,
  gallery,
  file,
}

class DocumentPickerService {
  final ImagePicker _imagePicker;

  DocumentPickerService({ImagePicker? imagePicker})
      : _imagePicker = imagePicker ?? ImagePicker();

  Future<PickedDocumentFile?> pickDocument(KycDocumentSource source) async {
    switch (source) {
      case KycDocumentSource.camera:
      case KycDocumentSource.gallery:
        final picked = await _imagePicker.pickImage(
          source: source == KycDocumentSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          maxWidth: 2048,
          maxHeight: 2048,
          imageQuality: 88,
        );
        if (picked == null) return null;
        final bytes = await picked.readAsBytes();
        final ext = _extractExtension(picked.name);
        return PickedDocumentFile(
          fileName: picked.name.isNotEmpty ? picked.name : 'kyc_capture.$ext',
          mimeType: _mimeFromExtension(ext),
          bytes: bytes,
          localTempPath: kIsWeb ? null : picked.path,
        );

      case KycDocumentSource.file:
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        );
        if (files.isEmpty) return null;
        final f = files.first;
        final bytes = await f.readAsBytes();
        final ext = f.extension?.toLowerCase() ?? _extractExtension(f.name);
        return PickedDocumentFile(
          fileName: f.name,
          mimeType: _mimeFromExtension(ext),
          bytes: bytes,
          localTempPath: f.path,
        );
    }
  }

  /// Cleans up temporary cached capture files cleanly when stored in system temp dir.
  Future<void> cleanupTempFile(String? localPath) async {
    if (kIsWeb || localPath == null || localPath.isEmpty) return;
    try {
      final tmpRoot = Directory.systemTemp.path;
      if (localPath.startsWith(tmpRoot)) {
        final file = File(localPath);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (_) {
      // Non-fatal temp cleanup failure
    }
  }

  String _extractExtension(String name) {
    final parts = name.toLowerCase().split('.');
    if (parts.length > 1) return parts.last;
    return 'jpg';
  }

  String _mimeFromExtension(String ext) {
    return switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }
}
