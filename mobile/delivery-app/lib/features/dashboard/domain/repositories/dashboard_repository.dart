import 'dart:typed_data';
import '../entities/dashboard_entities.dart';

abstract class DashboardRepository {
  Future<PartnerDashboardSnapshot> fetchDashboard();

  Future<PartnerDashboardSnapshot> updateAvailability({
    required bool online,
    required bool locationReady,
  });

  Future<Uint8List> fetchProfilePhotoBytes(String photoPath);
}
