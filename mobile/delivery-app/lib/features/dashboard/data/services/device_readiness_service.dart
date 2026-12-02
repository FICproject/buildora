import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/dashboard_entities.dart';

/// Foreground readiness checker for internet, location services, location permission,
/// and notification status. Does NOT start continuous or background GPS tracking (Phase 9).
class DeviceReadinessService {
  final NetworkInfo _networkInfo;

  const DeviceReadinessService(this._networkInfo);

  Future<DeviceReadinessSnapshot> checkReadiness() async {
    final connected = await _networkInfo.isConnected;

    bool serviceEnabled = false;
    bool locGranted = false;
    bool locForeverDenied = false;
    bool notifGranted = false;

    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      locGranted = perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always;
      locForeverDenied = perm == LocationPermission.deniedForever;
    } catch (_) {
      // Safe fallback on unsupported desktop/test platforms
    }

    try {
      final nStatus = await Permission.notification.status;
      notifGranted = nStatus.isGranted || nStatus.isProvisional;
    } catch (_) {
      notifGranted = false;
    }

    return DeviceReadinessSnapshot(
      networkConnected: connected,
      locationServiceEnabled: serviceEnabled,
      locationPermissionGranted: locGranted,
      locationPermissionPermanentlyDenied: locForeverDenied,
      notificationPermissionGranted: notifGranted,
    );
  }

  Future<DeviceReadinessSnapshot> requestLocationPermission() async {
    try {
      final current = await Geolocator.checkPermission();
      if (current == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}
    return checkReadiness();
  }

  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openDeviceAppSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
