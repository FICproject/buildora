import 'dart:typed_data';
import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../datasources/dashboard_remote_datasource.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDataSource _remote;

  const DashboardRepositoryImpl(this._remote);

  @override
  Future<PartnerDashboardSnapshot> fetchDashboard() => _remote.fetchDashboard();

  @override
  Future<PartnerDashboardSnapshot> updateAvailability({
    required bool online,
    required bool locationReady,
  }) =>
      _remote.updateAvailability(
        online: online,
        locationReady: locationReady,
      );

  @override
  Future<Uint8List> fetchProfilePhotoBytes(String photoPath) =>
      _remote.fetchProfilePhotoBytes(photoPath);
}
