import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class PickedUploadFile {
  const PickedUploadFile({
    required this.fileName,
    required this.bytes,
  });

  final String fileName;
  final Uint8List bytes;
}

/// Abstracts native image/document picking so screens and controllers stay 100% testable.
abstract class KycFilePickerService {
  Future<PickedUploadFile?> pickLogoImage();
  Future<PickedUploadFile?> pickKycDocument();
}

class PlatformKycFilePickerService implements KycFilePickerService {
  PlatformKycFilePickerService({
    ImagePicker? imagePicker,
  }) : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  @override
  Future<PickedUploadFile?> pickLogoImage() async {
    final xFile = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 92,
    );
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return PickedUploadFile(fileName: xFile.name, bytes: bytes);
  }

  @override
  Future<PickedUploadFile?> pickKycDocument() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) {
      return null;
    }
    final file = files.first;
    Uint8List? bytes = await file.readAsBytes();
    if (bytes.isEmpty && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes.isEmpty) {
      return null;
    }
    return PickedUploadFile(fileName: file.name, bytes: bytes);
  }
}
