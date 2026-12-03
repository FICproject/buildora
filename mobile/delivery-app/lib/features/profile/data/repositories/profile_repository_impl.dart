import 'dart:typed_data';
import '../../domain/entities/profile_entities.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_datasource.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileRemoteDataSource _remote;

  const ProfileRepositoryImpl(this._remote);

  @override
  Future<PartnerProfileSnapshot> fetchProfile() => _remote.fetchProfile();

  @override
  Future<PartnerProfileSnapshot> updatePersonalProfile({
    String? fullName,
    String? email,
    String? residentialAddress,
    String? district,
    String? city,
    String? state,
    String? pincode,
  }) =>
      _remote.updatePersonalProfile(
        fullName: fullName,
        email: email,
        residentialAddress: residentialAddress,
        district: district,
        city: city,
        state: state,
        pincode: pincode,
      );

  @override
  Future<PartnerProfileSnapshot> uploadProfilePhoto({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) =>
      _remote.uploadProfilePhoto(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );

  @override
  Future<PartnerProfileSnapshot> removeProfilePhoto() =>
      _remote.removeProfilePhoto();

  @override
  Future<Uint8List?> fetchOwnProfilePhotoBytes() =>
      _remote.fetchOwnProfilePhotoBytes();
}
