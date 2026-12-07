import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/features/addresses/data/models/address_models.dart';
import 'package:customer_app/features/addresses/data/services/bengaluru_location_directory.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/addresses/presentation/screens/address_form_screen.dart';
import 'package:customer_app/features/addresses/presentation/screens/addresses_screen.dart';
import 'package:customer_app/features/addresses/presentation/screens/serviceability_zones_screen.dart';
import 'package:customer_app/features/addresses/presentation/widgets/osm_location_pin_picker.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PhaseGAuthNotifier extends AuthFoundationNotifier {
  final bool authed;
  _PhaseGAuthNotifier({this.authed = true});

  @override
  AuthFoundationState build() => authed
      ? const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-g',
          displayName: 'Karthik Rao',
        )
      : const AuthFoundationState(status: AuthStatus.unauthenticated);
}

class _PhaseGFakeAddressRepo implements AddressRepository {
  final List<CustomerAddress> stored = [
    const CustomerAddress(
      id: 'addr-g1',
      type: DeliveryAddressType.other,
      recipientName: 'Site Engineer',
      mobile: '9876543210',
      building: 'Plot 12',
      street: '100 Feet Road',
      area: 'Indiranagar',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560038',
      isDefault: true,
      isConstructionSite: true,
      latitude: 12.9716,
      longitude: 77.6412,
    ),
  ];

  AddressInputPayload? lastCreated;

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) async {
    lastCreated = payload;
    final created = CustomerAddress(
      id: 'addr-new',
      type: payload.type,
      recipientName: payload.recipientName,
      mobile: payload.mobile,
      building: payload.building,
      street: payload.street,
      area: payload.area,
      city: payload.city,
      state: payload.state,
      pincode: payload.pincode,
      isDefault: payload.isDefault,
      latitude: payload.latitude,
      longitude: payload.longitude,
    );
    stored.add(created);
    return created;
  }

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) async => stored;

  @override
  Future<List<CustomerAddress>> fetchAddresses({CancelToken? cancelToken}) async =>
      stored;

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async {
    return PincodeServiceabilityInfo(
      pincode: pincode,
      city: 'Bengaluru',
      state: 'Karnataka',
      district: 'Bengaluru Urban',
      localities: const ['Indiranagar'],
      isServiceable: pincode.startsWith('560'),
      etaMinutes: 45,
      etaText: 'Delivery in 45 mins',
      expressAvailable: true,
      message: pincode.startsWith('560')
          ? '60-min express available'
          : 'Outside delivery network',
    );
  }

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async =>
      stored;

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async =>
      stored.first;
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('LocalCacheService persists full location metadata across cold restart', () async {
    final cache = LocalCacheService(prefs);
    await cache.saveLocation(
      pincode: '560066',
      city: 'Bengaluru',
      addressId: 'addr-w1',
      label: 'Job Site',
      locality: 'Whitefield',
      etaMinutes: 45,
      etaText: 'Delivery in 45 mins',
      isServiceable: true,
    );

    final rehydratedContainer = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(rehydratedContainer.dispose);

    final shell = rehydratedContainer.read(appShellProvider);
    expect(shell.pincode, '560066');
    expect(shell.city, 'Bengaluru');
    expect(shell.selectedAddressId, 'addr-w1');
    expect(shell.locality, 'Whitefield');
    expect(shell.locationLabel, 'Job Site');
    expect(shell.etaMinutes, 45);
    expect(shell.etaText, 'Delivery in 45 mins');
    expect(shell.isServiceable, isTrue);

    final homeLoc = rehydratedContainer.read(homeProvider).deliveryLocation;
    expect(homeLoc.pincode, '560066');
    expect(homeLoc.locality, 'Whitefield');
    expect(homeLoc.etaMinutes, 45);
    expect(homeLoc.compactEtaBadge, '45m');
    expect(homeLoc.shortDisplayText, 'Bengaluru • 560066');
  });

  test('BengaluruLocationDirectory & CustomerAddressModel coordinate serialization', () {
    final matches = BengaluruLocationDirectory.searchSuggestions('Indiranagar');
    expect(matches, isNotEmpty);
    expect(matches.first.pincode, '560038');

    final geo = BengaluruLocationDirectory.reverseGeocode(12.9716, 77.6412);
    expect(geo.pincode, '560038');
    expect(geo.city, 'Bengaluru');

    final reqJson = CustomerAddressModel.toRequestJson(
      const AddressInputPayload(
        type: DeliveryAddressType.other,
        recipientName: 'SiteLead',
        mobile: '9876543210',
        building: 'Gate 2',
        street: '100ft Rd',
        area: 'Indiranagar',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560038',
        latitude: 12.9716,
        longitude: 77.6412,
      ),
    );
    expect(reqJson['latitude'], 12.9716);
    expect(reqJson['longitude'], 77.6412);

    final parsed = CustomerAddressModel.tryFromJson({
      'id': 'addr-9',
      'type': 'CONSTRUCTION_SITE',
      'recipientName': 'SiteLead',
      'mobile': '9876543210',
      'building': 'Gate 2',
      'street': '100ft Rd',
      'area': 'Indiranagar',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560038',
      'latitude': 12.9716,
      'longitude': 77.6412,
    });
    expect(parsed?.latitude, 12.9716);
    expect(parsed?.longitude, 77.6412);
  });

  testWidgets(
      'OsmLocationPinPickerSheet supports area jump search, pan/zoom & confirm pin location',
      (tester) async {
    GeocodedPinLocation? confirmed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OsmLocationPinPickerSheet(
            enableOsmNetworkTiles: false,
            initialLatitude: BengaluruLocationDirectory.defaultLat,
            initialLongitude: BengaluruLocationDirectory.defaultLng,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('osm_pin_picker_sheet')), findsOneWidget);
    expect(find.byKey(const Key('osm_confirm_pin_btn')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('osm_picker_search_input')),
      'Whitefield',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Whitefield • 560066'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Site Location (560066)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('osm_zoom_in_btn')));
    await tester.pumpAndSettle();

    // Also test inside navigator modal return value
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                confirmed = await OsmLocationPinPickerSheet.show(
                  ctx,
                  enableOsmNetworkTiles: false,
                );
              },
              child: const Text('Open Picker'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('osm_confirm_pin_btn')));
    await tester.pumpAndSettle();
    expect(confirmed, isNotNull);
    expect(confirmed?.pincode, '560072');
  });

  testWidgets(
      'AddressesScreen renders SERVICEABLE & MAP PIN SAVED badges cleanly; AddressFormScreen captures GPS pin',
      (tester) async {
    final repo = _PhaseGFakeAddressRepo();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => _PhaseGAuthNotifier()),
          addressRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: AddressesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('addresses_serviceability_link')),
        findsOneWidget);
    expect(find.textContaining('SERVICEABLE'), findsWidgets);
    expect(find.text('MAP PIN SAVED'), findsOneWidget);

    // Verify AddressFormScreen renders Pin Site on Map control cleanly on 320x640
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => _PhaseGAuthNotifier()),
          addressRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: AddressFormScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('address_pick_map_pin_btn')), findsOneWidget);
  });

  testWidgets(
      'ServiceabilityZonesScreen (/serviceability) loads dispatch hubs, verifies pincode & fits 320x640',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repo = _PhaseGFakeAddressRepo();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        addressRepositoryProvider.overrideWithValue(repo),
        serviceabilityZonesProvider.overrideWith(
          (_) async => (
            city: 'Bengaluru',
            hubs: const [
              ServiceabilityHub(
                id: 'hub-1',
                name: 'Nagarabhavi Dark Store',
                pincode: '560072',
                status: 'ONLINE',
                capacity: 'HIGH',
                avgTurnaroundMins: 35,
              ),
            ],
          ),
        ),
        initialLocationProvider.overrideWithValue(RouteNames.serviceability),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ServiceabilityZonesScreen), findsOneWidget);
    expect(find.text('Nagarabhavi Dark Store'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('serviceability_pin_input')),
      '560038',
    );
    await tester.tap(find.byKey(const Key('serviceability_check_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('serviceability_result_card')), findsOneWidget);
    expect(find.textContaining('560038'), findsWidgets);
  });
}
