import 'dart:typed_data';
import '../entities/profile_entities.dart';

abstract class ProfileRepository {
  Future<PartnerProfileSnapshot> fetchProfile();

  Future<PartnerProfileSnapshot> updatePersonalProfile({
    String? fullName,
    String? email,
    String? residentialAddress,
    String? district,
    String? city,
    String? state,
    String? pincode,
  });

  Future<PartnerProfileSnapshot> uploadProfilePhoto({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  });

  Future<PartnerProfileSnapshot> removeProfilePhoto();

  Future<Uint8List?> fetchOwnProfilePhotoBytes();
}
