import 'dart:math' as math;

/// Matching entry from Website `locationService.ts` / `BENGALURU_LOCATIONS_DATABASE`.
class BengaluruLocationSuggestion {
  final String id;
  final String mainText;
  final String secondaryText;
  final String fullAddress;
  final String pincode;
  final String locality;
  final String area;
  final String city;
  final String state;
  final double latitude;
  final double longitude;

  const BengaluruLocationSuggestion({
    required this.id,
    required this.mainText,
    required this.secondaryText,
    required this.fullAddress,
    required this.pincode,
    required this.locality,
    required this.area,
    this.city = 'Bengaluru',
    this.state = 'Karnataka',
    required this.latitude,
    required this.longitude,
  });
}

/// Coordinates & reverse-geocoded locality returned by OSM pin picker / GPS detection.
class GeocodedPinLocation {
  final double latitude;
  final double longitude;
  final String pincode;
  final String locality;
  final String area;
  final String city;
  final String state;
  final String fullAddress;

  const GeocodedPinLocation({
    required this.latitude,
    required this.longitude,
    required this.pincode,
    required this.locality,
    required this.area,
    required this.city,
    required this.state,
    required this.fullAddress,
  });
}

/// Offline-first high-precision Bengaluru geocoding & landmark directory aligned with
/// Customer Website `locationService.ts` across Bengaluru `560xxx` & `562xxx` delivery zones.
class BengaluruLocationDirectory {
  BengaluruLocationDirectory._();

  static const double defaultLat = 12.9647;
  static const double defaultLng = 77.5113;

  static const List<BengaluruLocationSuggestion> suggestions = [
    BengaluruLocationSuggestion(
      id: 'blr-560072-main',
      mainText: '560072 • Nagarabhavi',
      secondaryText: 'Nagarabhavi 2nd Stage, Outer Ring Road, Bengaluru',
      fullAddress: 'Nagarabhavi 2nd Stage, Bengaluru, Karnataka 560072',
      pincode: '560072',
      locality: 'Nagarabhavi 2nd Stage',
      area: 'Nagarabhavi',
      latitude: 12.9647,
      longitude: 77.5113,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560072-chandra',
      mainText: 'Chandra Layout • 560072',
      secondaryText: '2nd Cross Road, Jyothi Nagar, Chandra Layout, Bengaluru',
      fullAddress: 'Jyothi Nagar, Chandra Layout, Bengaluru, Karnataka 560072',
      pincode: '560072',
      locality: 'Chandra Layout',
      area: 'Chandra Layout',
      latitude: 12.9582,
      longitude: 77.5255,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560038-indiranagar',
      mainText: 'Indiranagar • 560038',
      secondaryText: '100 Feet Road, HAL 2nd Stage, Indiranagar, Bengaluru',
      fullAddress: '100 Feet Road, Indiranagar, Bengaluru, Karnataka 560038',
      pincode: '560038',
      locality: 'Indiranagar',
      area: 'HAL 2nd Stage',
      latitude: 12.9716,
      longitude: 77.6412,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560034-koramangala',
      mainText: 'Koramangala • 560034',
      secondaryText: '80 Feet Road, 4th Block, Koramangala, Bengaluru',
      fullAddress: 'Koramangala 4th Block, Bengaluru, Karnataka 560034',
      pincode: '560034',
      locality: 'Koramangala',
      area: 'Koramangala 4th Block',
      latitude: 12.9352,
      longitude: 77.6245,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560066-whitefield',
      mainText: 'Whitefield • 560066',
      secondaryText: 'ITPL Main Road, Brookefield, Whitefield, Bengaluru',
      fullAddress: 'ITPL Main Road, Whitefield, Bengaluru, Karnataka 560066',
      pincode: '560066',
      locality: 'Whitefield',
      area: 'Whitefield',
      latitude: 12.9698,
      longitude: 77.7500,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560064-yelahanka',
      mainText: 'Yelahanka • 560064',
      secondaryText: 'Yelahanka New Town, Doddaballapur Road, Bengaluru',
      fullAddress: 'Yelahanka New Town, Bengaluru, Karnataka 560064',
      pincode: '560064',
      locality: 'Yelahanka',
      area: 'Yelahanka New Town',
      latitude: 13.1007,
      longitude: 77.5963,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560024-hebbal',
      mainText: 'Hebbal • 560024',
      secondaryText: 'Outer Ring Road Junction, Hebbal Kempapura, Bengaluru',
      fullAddress: 'Hebbal Kempapura, Bengaluru, Karnataka 560024',
      pincode: '560024',
      locality: 'Hebbal',
      area: 'Hebbal',
      latitude: 13.0354,
      longitude: 77.5988,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560032-rtnagar',
      mainText: 'RT Nagar • 560032',
      secondaryText: 'HMT Layout, Sulthanpalya Main Road, RT Nagar, Bengaluru',
      fullAddress: 'RT Nagar, Bengaluru, Karnataka 560032',
      pincode: '560032',
      locality: 'RT Nagar',
      area: 'RT Nagar',
      latitude: 13.0247,
      longitude: 77.5948,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560102-hsr',
      mainText: 'HSR Layout • 560102',
      secondaryText: '27th Main Road, Sector 1, HSR Layout, Bengaluru',
      fullAddress: 'Sector 1, HSR Layout, Bengaluru, Karnataka 560102',
      pincode: '560102',
      locality: 'HSR Layout',
      area: 'HSR Layout',
      latitude: 12.9121,
      longitude: 77.6446,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560100-ecity',
      mainText: 'Electronic City • 560100',
      secondaryText: 'Hosur Road, Phase 1, Electronic City, Bengaluru',
      fullAddress: 'Electronic City Phase 1, Bengaluru, Karnataka 560100',
      pincode: '560100',
      locality: 'Electronic City',
      area: 'Electronic City Phase 1',
      latitude: 12.8452,
      longitude: 77.6602,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560041-jayanagar',
      mainText: 'Jayanagar • 560041',
      secondaryText: '11th Main, 4th T Block, Jayanagar, Bengaluru',
      fullAddress: 'Jayanagar 4th T Block, Bengaluru, Karnataka 560041',
      pincode: '560041',
      locality: 'Jayanagar',
      area: 'Jayanagar 4th T Block',
      latitude: 12.9299,
      longitude: 77.5838,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560037-marathahalli',
      mainText: 'Marathahalli • 560037',
      secondaryText: 'Outer Ring Road, Spice Garden, Marathahalli, Bengaluru',
      fullAddress: 'Marathahalli, Bengaluru, Karnataka 560037',
      pincode: '560037',
      locality: 'Marathahalli',
      area: 'Marathahalli',
      latitude: 12.9591,
      longitude: 77.6974,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560058-peenya',
      mainText: 'Peenya Industrial Area • 560058',
      secondaryText: 'Phase 2, Tumkur Road, Peenya, Bengaluru',
      fullAddress: 'Peenya Industrial Area, Bengaluru, Karnataka 560058',
      pincode: '560058',
      locality: 'Peenya Industrial Area',
      area: 'Peenya',
      latitude: 13.0285,
      longitude: 77.5197,
    ),
    BengaluruLocationSuggestion(
      id: 'blr-560035-sarjapur',
      mainText: 'Sarjapur Road • 560035',
      secondaryText: 'Carmelaram Post, Kasavanahalli, Sarjapur Road, Bengaluru',
      fullAddress: 'Sarjapur Road, Bengaluru, Karnataka 560035',
      pincode: '560035',
      locality: 'Sarjapur Road',
      area: 'Carmelaram',
      latitude: 12.9081,
      longitude: 77.6844,
    ),
  ];

  static List<BengaluruLocationSuggestion> searchSuggestions(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return suggestions.take(6).toList();
    return suggestions
        .where(
          (s) =>
              s.pincode.contains(q) ||
              s.mainText.toLowerCase().contains(q) ||
              s.secondaryText.toLowerCase().contains(q) ||
              s.locality.toLowerCase().contains(q) ||
              s.area.toLowerCase().contains(q),
        )
        .take(8)
        .toList();
  }

  static GeocodedPinLocation reverseGeocode(double lat, double lng) {
    BengaluruLocationSuggestion closest = suggestions.first;
    var bestDist = double.infinity;

    for (final s in suggestions) {
      final dLat = s.latitude - lat;
      final dLng = s.longitude - lng;
      final dist = math.sqrt(dLat * dLat + dLng * dLng);
      if (dist < bestDist) {
        bestDist = dist;
        closest = s;
      }
    }

    return GeocodedPinLocation(
      latitude: double.parse(lat.toStringAsFixed(6)),
      longitude: double.parse(lng.toStringAsFixed(6)),
      pincode: closest.pincode,
      locality: closest.locality,
      area: closest.area,
      city: closest.city,
      state: closest.state,
      fullAddress: '${closest.area}, ${closest.city}, ${closest.state} ${closest.pincode}',
    );
  }

  static GeocodedPinLocation? coordinatesForPincode(String pincode) {
    final pin = pincode.trim();
    for (final s in suggestions) {
      if (s.pincode == pin) {
        return GeocodedPinLocation(
          latitude: s.latitude,
          longitude: s.longitude,
          pincode: s.pincode,
          locality: s.locality,
          area: s.area,
          city: s.city,
          state: s.state,
          fullAddress: s.fullAddress,
        );
      }
    }
    return null;
  }
}
