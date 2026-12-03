import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/live_tracking_entities.dart';

/// Encapsulates foreground & active-delivery background GPS permissions and
/// throttled position streams without storing historical location logs.
class GpsStreamService {
  const GpsStreamService();

  Future<GpsPermissionStatus> checkPermissionStatus() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return GpsPermissionStatus.serviceDisabled;

      final perm = await Geolocator.checkPermission();
      switch (perm) {
        case LocationPermission.always:
          return GpsPermissionStatus.grantedBackground;
        case LocationPermission.whileInUse:
          return GpsPermissionStatus.grantedForeground;
        case LocationPermission.deniedForever:
          return GpsPermissionStatus.deniedForever;
        case LocationPermission.denied:
        case LocationPermission.unableToDetermine:
          return GpsPermissionStatus.denied;
      }
    } catch (_) {
      return GpsPermissionStatus.unknown;
    }
  }

  Future<GpsPermissionStatus> requestForegroundPermission() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return GpsPermissionStatus.serviceDisabled;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
    } catch (_) {}
    return checkPermissionStatus();
  }

  /// Requests OS background location ONLY when caller already verified an
  /// active operational delivery assignment requires it.
  Future<GpsPermissionStatus> requestBackgroundPermissionIfEligible() async {
    final fg = await requestForegroundPermission();
    if (!fg.isGranted) return fg;
    if (fg == GpsPermissionStatus.grantedBackground) return fg;

    try {
      final bg = await Permission.locationAlways.status;
      if (!bg.isGranted && !bg.isPermanentlyDenied) {
        await Permission.locationAlways.request();
      }
    } catch (_) {}
    return checkPermissionStatus();
  }

  Future<LiveLocationFix?> getCurrentFix({
    LocationAccuracy accuracy = LocationAccuracy.medium,
  }) async {
    try {
      final status = await checkPermissionStatus();
      if (!status.isGranted) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: accuracy,
          timeLimit: const Duration(seconds: 6),
        ),
      );
      return _toFix(pos);
    } catch (_) {
      return null;
    }
  }

  Stream<LiveLocationFix> watchPositionStream({
    required LocationAccuracy accuracy,
    required int distanceFilterMeters,
    required bool allowBackgroundForegroundService,
  }) {
    final settings = _buildPlatformLocationSettings(
      accuracy: accuracy,
      distanceFilterMeters: distanceFilterMeters,
      allowBackgroundForegroundService: allowBackgroundForegroundService,
    );
    return Geolocator.getPositionStream(locationSettings: settings).map(_toFix);
  }

  LocationSettings _buildPlatformLocationSettings({
    required LocationAccuracy accuracy,
    required int distanceFilterMeters,
    required bool allowBackgroundForegroundService,
  }) {
    if (!kIsWeb && Platform.isAndroid && allowBackgroundForegroundService) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilterMeters,
        intervalDuration: const Duration(seconds: 8),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'BUILDORA 60 Live Delivery Tracking',
          notificationText:
              'Sharing live delivery progress for your active assignment.',
          enableWakeLock: false,
        ),
      );
    }
    if (!kIsWeb && (Platform.isIOS || Platform.isMacOS)) {
      return AppleSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilterMeters,
        pauseLocationUpdatesAutomatically: true,
        allowBackgroundLocationUpdates: allowBackgroundForegroundService,
        showBackgroundLocationIndicator: allowBackgroundForegroundService,
      );
    }
    return LocationSettings(
      accuracy: accuracy,
      distanceFilter: distanceFilterMeters,
    );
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

  /// Internal displacement helper used solely to suppress stationary/duplicate pings.
  double distanceBetweenMeters(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  LiveLocationFix _toFix(Position pos) {
    return LiveLocationFix(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy >= 0 ? pos.accuracy : null,
      heading: pos.heading >= 0 ? pos.heading : null,
      speedMps: pos.speed >= 0 ? pos.speed : null,
      recordedAt: pos.timestamp.toUtc(),
    );
  }
}
