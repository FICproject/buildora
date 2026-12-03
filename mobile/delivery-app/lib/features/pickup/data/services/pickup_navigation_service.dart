import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

/// Handles foreground external map navigation launch and optional one-shot
/// arrival coordinates without any continuous background GPS tracking (Phase 9).
class PickupNavigationService {
  const PickupNavigationService();

  Uri? _buildMapsUri({
    double? lat,
    double? lng,
    required String primaryAddress,
    required List<String> fallbackParts,
  }) {
    if (lat != null && lng != null) {
      return Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
      );
    }
    final query = primaryAddress.isNotEmpty
        ? primaryAddress
        : fallbackParts.where((s) => s.trim().isNotEmpty).join(', ');
    if (query.trim().isEmpty) return null;
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
  }

  Uri? buildNavigationUri(DeliveryPickupInfo pickup) => _buildMapsUri(
        lat: pickup.hasValidCoordinates ? pickup.latitude : null,
        lng: pickup.hasValidCoordinates ? pickup.longitude : null,
        primaryAddress: pickup.address,
        fallbackParts: [
          pickup.warehouseName,
          pickup.area,
          pickup.city,
          pickup.state,
          pickup.pincode,
        ],
      );

  Uri? buildDestinationNavigationUri(DeliveryDestinationInfo destination) =>
      _buildMapsUri(
        lat: destination.hasValidCoordinates ? destination.latitude : null,
        lng: destination.hasValidCoordinates ? destination.longitude : null,
        primaryAddress: destination.address,
        fallbackParts: [
          destination.area,
          destination.city,
          destination.state,
          destination.pincode,
        ],
      );

  Future<bool> _launchExternalUri(Uri? uri) async {
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<bool> launchPickupNavigation(DeliveryPickupInfo pickup) =>
      _launchExternalUri(buildNavigationUri(pickup));

  Future<bool> launchDestinationNavigation(
    DeliveryDestinationInfo destination,
  ) =>
      _launchExternalUri(buildDestinationNavigationUri(destination));

  Future<bool> callPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.length < 6) return false;
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  Future<bool> callVendorContact(String phone) => callPhone(phone);

  Future<bool> callCustomerContact(String phone) => callPhone(phone);

  /// One-shot foreground coordinate check ONLY when GPS & permission are granted.
  /// Returns `(null, null)` safely if denied or disabled without blocking arrival.
  Future<(double? lat, double? lng)>
      readForegroundCoordinatesIfPermitted() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return (null, null);
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.whileInUse &&
          perm != LocationPermission.always) {
        return (null, null);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return (pos.latitude, pos.longitude);
    } catch (_) {
      return (null, null);
    }
  }
}
