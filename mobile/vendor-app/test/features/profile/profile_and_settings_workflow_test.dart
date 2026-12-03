import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/notifications/firebase_push_service.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/kyc/data/kyc_file_picker.dart';
import 'package:vendor_app/features/kyc/data/kyc_repository.dart';
import 'package:vendor_app/features/kyc/data/models/kyc_models.dart';
import 'package:vendor_app/features/profile/data/models/vendor_profile_models.dart';
import 'package:vendor_app/features/profile/data/profile_api_service.dart';
import 'package:vendor_app/features/profile/data/profile_repository.dart';
import 'package:vendor_app/features/profile/presentation/providers/profile_controller.dart';
import 'package:vendor_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:vendor_app/features/profile/presentation/screens/vendor_kyc_documents_screen.dart';
import 'package:vendor_app/features/profile/presentation/screens/vendor_profile_edit_screen.dart';
import 'package:vendor_app/features/profile/presentation/screens/vendor_profile_hub_screen.dart';
import 'package:vendor_app/features/settings/presentation/screens/vendor_security_settings_screen.dart';
import 'package:vendor_app/features/settings/presentation/screens/vendor_settings_screen.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockKycRepository extends Mock implements KycRepository {}

class _MockFilePicker extends Mock implements KycFilePickerService {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockPushService extends Mock implements PushNotificationService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

class _FakeAuthSessionNotifier extends AuthSessionNotifier {
  _FakeAuthSessionNotifier(this._initial);

  final AuthState _initial;
  bool signedOutCalled = false;

  @override
  AuthState build() => _initial;

  @override
  Future<VendorSessionSummary?> refreshVendorProfile() async => state.vendor;

  @override
  Future<void> signOut() async {
    signedOutCalled = true;
    state = const AuthState.unauthenticated();
  }
}

VendorSessionSummary _sampleSessionVendor() {
  return const VendorSessionSummary(
    vendorId: 'vnd-apex-01',
    tenantId: 'tenant-buildora-blr',
    accountStatus: VendorAccountStatus.approved,
    rawStatus: 'APPROVED',
    applicationId: 'APP-2026-001',
    ownerName: 'Ramesh Kumar',
    businessName: 'Apex Construction Supplies Pvt Ltd',
    storeName: 'Apex Steel & Cement',
    email: 'apex@buildora.in',
    phone: '9845012345',
    isEmailVerified: true,
    isPhoneVerified: true,
  );
}

VendorProfileDetails _sampleProfile({
  String storeName = 'Apex Steel & Cement',
  String? logoUrl,
  VendorAccountStatus status = VendorAccountStatus.approved,
}) {
  return VendorProfileDetails(
    vendorId: 'vnd-apex-01',
    tenantId: 'tenant-buildora-blr',
    accountStatus: status,
    rawStatus: status.name.toUpperCase(),
    applicationId: 'APP-2026-001',
    storeName: storeName,
    legalName: 'Apex Construction Supplies Pvt Ltd',
    ownerName: 'Ramesh Kumar',
    email: 'apex@buildora.in',
    phone: '9845012345',
    logoUrl: logoUrl,
    businessRegistrationType: 'Private Limited',
    yearOfEstablishment: '2016',
    website: 'https://apexconstruction.in',
    description: 'Verified steel, cement & aggregate supplier.',
    gstStatus: 'REGISTERED',
    gstin: '29AABCA1234D1Z5',
    panMasked: 'AABCAXXXXD',
    aadhaarMasked: 'XXXX-XXXX-8910',
    msmeStatus: 'REGISTERED',
    udyamNumber: 'UDYAM-KR-03-0011223',
    isEmailVerified: true,
    isPhoneVerified: true,
    address: const VendorBusinessAddress(
      building: 'Plot 42, Peenya Industrial Area',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560058',
      country: 'India',
    ),
    bankDetails: const VendorBankAccountSummary(
      accountHolderName: 'Apex Construction Supplies Pvt Ltd',
      bankName: 'HDFC Bank',
      accountNumberMasked: 'XXXXXX4321',
      ifsc: 'HDFC0001234',
      accountType: 'CURRENT',
      isVerified: true,
      verificationStatus: 'VERIFIED',
    ),
    warehouses: const <VendorWarehouseSummary>[
      VendorWarehouseSummary(
        id: 'wh-peenya',
        name: 'Peenya Central Yard',
        address: 'Plot 42, Peenya Phase 2',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560058',
        isPrimary: true,
      ),
    ],
    kycDocumentsCount: 4,
    kycPendingRequestsCount: 1,
  );
}

ApiClient _buildTestApiClient(Dio dio) {
  final secure = _MockSecureStorage();
  final prefs = _MockPreferences();
  when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-profile');
  return ApiClient(
    config: const AppConfig(
      environment: AppEnvironment.development,
      appName: 'BUILDORA Test',
      apiBaseUrl: 'https://test.local',
      socketOriginUrl: 'https://test.local',
      defaultTenantId: 'tenant-buildora-blr',
      requestTimeout: Duration(seconds: 10),
      uploadTimeout: Duration(seconds: 20),
      enableDebugLogs: false,
      enableSocketRealtime: false,
    ),
    secureStorage: secure,
    preferences: prefs,
    logger: AppLogger(enabled: false),
    onSessionExpired: () async {},
    dioOverride: dio,
    refreshDioOverride: dio,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const VendorProfileUpdatePayload(
        storeName: 'Fallback',
        legalName: 'Fallback Pvt Ltd',
        ownerName: 'Owner',
        email: 'owner@test.com',
        phone: '9845012345',
      ),
    );
    registerFallbackValue(const VendorSecurityUpdatePayload());
    registerFallbackValue(Uint8List.fromList(<int>[1, 2, 3]));
  });

  group('Phase 14 Models & API Service', () {
    test('VendorProfileDetails.fromJson parses masked tax/bank & warehouses',
        () {
      final details = VendorProfileDetails.fromJson(<String, dynamic>{
        'vendor': <String, dynamic>{
          'id': 'vnd-1',
          'tenantId': 'tenant-blr',
          'status': 'APPROVED',
          'storeName': 'BuildMart Depot',
          'name': 'Suresh Rao',
          'email': 'suresh@buildmart.in',
          'phone': '9845098765',
          'aadhaarMasked': 'XXXX-XXXX-4411',
          'panMasked': 'ABCPXXXX1Z',
          'gstStatus': 'REGISTERED',
          'businessInfo': <String, dynamic>{
            'businessName': 'BuildMart Materials LLP',
            'gstin': '29AABCB1234A1Z9',
            'address': <String, dynamic>{
              'building': '12 MG Road',
              'city': 'Bengaluru',
              'state': 'Karnataka',
              'pincode': '560001',
            },
            'bankDetails': <String, dynamic>{
              'accountHolderName': 'BuildMart LLP',
              'bankName': 'ICICI Bank',
              'accountNumberMasked': 'XXXX7788',
              'ifsc': 'ICIC0000100',
              'isVerified': true,
            },
          },
          'warehouses': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'wh-1',
              'name': 'Yeshwanthpur Hub',
              'city': 'Bengaluru',
              'pincode': '560022',
              'isPrimary': true,
            },
          ],
          'kycDocuments': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'doc-1'},
          ],
        },
      });

      expect(details.vendorId, 'vnd-1');
      expect(details.storeName, 'BuildMart Depot');
      expect(details.aadhaarMasked, 'XXXX-XXXX-4411');
      expect(details.panMasked, 'ABCPXXXX1Z');
      expect(details.bankDetails.accountNumberMasked, 'XXXX7788');
      expect(details.bankDetails.isVerified, true);
      expect(details.warehouses.single.name, 'Yeshwanthpur Hub');
      expect(details.warehouses.single.isPrimary, true);
      expect(details.kycDocumentsCount, 1);
    });

    test(
        'ProfileApiService fetches profile, updates security, and validates logo signature',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/vendor/profile' && options.method == 'GET') {
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'vendor': <String, dynamic>{
                      'id': 'vnd-apex-01',
                      'status': 'APPROVED',
                      'storeName': 'Apex Steel',
                    },
                  },
                ),
              );
            }
            if (options.path == '/vendor/settings/security' &&
                options.method == 'PUT') {
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Password changed successfully.',
                    'twoFactorEnabled': true,
                  },
                ),
              );
            }
            return handler.next(options);
          },
        ),
      );

      final api = ProfileApiService(_buildTestApiClient(dio));
      final profile = await api.fetchProfile();
      expect(profile.storeName, 'Apex Steel');

      final sec = await api.updateSecuritySettings(
        const VendorSecurityUpdatePayload(
          currentPassword: 'OldPass@123',
          newPassword: 'NewPass@123',
          confirmPassword: 'NewPass@123',
          enable2FA: true,
        ),
      );
      expect(sec.twoFactorEnabled, true);
      expect(sec.message, 'Password changed successfully.');

      // Reject bogus bytes locally in RemoteProfileRepository
      final prefs = _MockPreferences();
      when(() => prefs.getTenantId()).thenReturn('tenant-buildora-blr');
      final repo = RemoteProfileRepository(
        apiService: api,
        preferences: prefs,
        config: const AppConfig(
          environment: AppEnvironment.development,
          appName: 'BUILDORA Test',
          apiBaseUrl: 'https://test.local',
          socketOriginUrl: 'https://test.local',
          defaultTenantId: 'tenant-buildora-blr',
          requestTimeout: Duration(seconds: 10),
          uploadTimeout: Duration(seconds: 20),
          enableDebugLogs: false,
          enableSocketRealtime: false,
        ),
      );
      expect(
        () => repo.uploadLogo(
          bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
          fileName: 'fake.png',
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('Phase 14 Controller & Widget Workflows', () {
    test(
        'ProfileController loads, saves profile, and toggles security settings',
        () async {
      final mockRepo = _MockProfileRepository();
      when(() => mockRepo.fetchProfile())
          .thenAnswer((_) async => _sampleProfile());
      when(() => mockRepo.fetchSettings()).thenAnswer(
        (_) async => const VendorSettingsSnapshot(
          twoFactorEnabled: false,
          deliverySettings: VendorDeliverySettings(
            dispatchCutoff: '18:00',
            preparationTimeMins: 25,
          ),
        ),
      );
      when(() => mockRepo.fetchDeliverySettings()).thenAnswer(
        (_) async => const VendorDeliverySettings(
          dispatchCutoff: '18:00',
          preparationTimeMins: 25,
        ),
      );
      when(() => mockRepo.updateProfile(any())).thenAnswer(
        (_) async => _sampleProfile(storeName: 'Apex Updated Store'),
      );
      when(() => mockRepo.updateSecuritySettings(any())).thenAnswer(
        (_) async => (
          message: 'Two-factor authentication preference saved.',
          twoFactorEnabled: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(mockRepo),
          authRepositoryProvider.overrideWithValue(_MockAuthRepository()),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(profileControllerProvider.notifier);
      await ctrl.loadAll();
      expect(
        container.read(profileControllerProvider).profile?.storeName,
        'Apex Steel & Cement',
      );

      final saved = await ctrl.saveProfile(
        const VendorProfileUpdatePayload(
          storeName: 'Apex Updated Store',
          legalName: 'Apex Construction Supplies Pvt Ltd',
          ownerName: 'Ramesh Kumar',
          email: 'apex@buildora.in',
          phone: '9845012345',
        ),
      );
      expect(saved, true);
      expect(
        container.read(profileControllerProvider).profile?.storeName,
        'Apex Updated Store',
      );

      final secSaved = await ctrl.updateSecuritySettings(
        const VendorSecurityUpdatePayload(enable2FA: true),
      );
      expect(secSaved, true);
      expect(
        container.read(profileControllerProvider).settings?.twoFactorEnabled,
        true,
      );
    });

    testWidgets(
        'VendorProfileHubScreen renders profile details & navigates to edit',
        (tester) async {
      final mockRepo = _MockProfileRepository();
      when(() => mockRepo.fetchProfile())
          .thenAnswer((_) async => _sampleProfile());
      when(() => mockRepo.fetchSettings())
          .thenAnswer((_) async => const VendorSettingsSnapshot());
      when(() => mockRepo.fetchDeliverySettings())
          .thenAnswer((_) async => const VendorDeliverySettings());

      final router = GoRouter(
        initialLocation: RoutePaths.businessProfile,
        routes: <RouteBase>[
          GoRoute(
            path: RoutePaths.businessProfile,
            builder: (_, __) => const VendorProfileHubScreen(),
          ),
          GoRoute(
            path: RoutePaths.businessProfileEdit,
            builder: (_, __) => const VendorProfileEditScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(mockRepo),
            kycFilePickerProvider.overrideWithValue(_MockFilePicker()),
            authSessionProvider.overrideWith(
              () => _FakeAuthSessionNotifier(
                AuthState.authenticated(_sampleSessionVendor()),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final mainScrollable = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;

      expect(find.text('Apex Steel & Cement'), findsAtLeastNWidgets(1));
      await tester.scrollUntilVisible(
        find.text('29AABCA1234D1Z5'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('29AABCA1234D1Z5'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('HDFC Bank (CURRENT)'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('HDFC Bank (CURRENT)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Peenya Central Yard'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('Peenya Central Yard'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Edit Profile'),
        -300,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Business Profile'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Save Business Profile'),
        300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('Save Business Profile'), findsOneWidget);
    });

    testWidgets(
        'VendorSettingsScreen changes theme, opens help sheet, and calls signOut',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final mockRepo = _MockProfileRepository();
      when(() => mockRepo.fetchProfile())
          .thenAnswer((_) async => _sampleProfile());
      when(() => mockRepo.fetchSettings()).thenAnswer(
        (_) async => const VendorSettingsSnapshot(twoFactorEnabled: true),
      );
      when(() => mockRepo.fetchDeliverySettings()).thenAnswer(
        (_) async => const VendorDeliverySettings(
          assignedDarkStoreId: 'WH-BLR-04',
          assignedWarehouseName: 'Peenya Dark Store',
          dispatchCutoff: '18:00',
          preparationTimeMins: 25,
        ),
      );

      final fakeAuth = _FakeAuthSessionNotifier(
        AuthState.authenticated(_sampleSessionVendor()),
      );
      final mockPush = _MockPushService();
      when(() => mockPush.status).thenReturn(PushServiceStatus.ready);
      final mockSecure = _MockSecureStorage();
      when(() => mockSecure.readAccessToken()).thenAnswer((_) async => null);

      final router = GoRouter(
        initialLocation: RoutePaths.settings,
        routes: <RouteBase>[
          GoRoute(
            path: RoutePaths.settings,
            builder: (_, __) => VendorSettingsScreen(
              packageInfoLoader: () async => PackageInfo(
                appName: 'BUILDORA 60 Vendor',
                packageName: 'in.buildora.vendor',
                version: '2.4.0',
                buildNumber: '42',
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.securitySettings,
            builder: (_, __) => const VendorSecuritySettingsScreen(),
          ),
          GoRoute(
            path: RoutePaths.support,
            builder: (_, __) => const Scaffold(body: Text('Support Tickets')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            profileRepositoryProvider.overrideWithValue(mockRepo),
            pushNotificationServiceProvider.overrideWithValue(mockPush),
            secureStorageServiceProvider.overrideWithValue(mockSecure),
            socketServiceProvider.overrideWithValue(_MockSocketService()),
            authSessionProvider.overrideWith(() => fakeAuth),
          ],
          child: Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              routerConfig: router,
              themeMode: ref.watch(themeModeProvider),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mainScrollable = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;

      expect(find.text('2FA On'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(prefs.getString('buildora_vendor_theme_mode'), 'dark');

      await tester.scrollUntilVisible(
        find.text('v2.4.0 (42) · DEVELOPMENT · Region India (INR)'),
        250,
        scrollable: mainScrollable,
      );
      expect(
        find.text('v2.4.0 (42) · DEVELOPMENT · Region India (INR)'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Help & Support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help & Support'));
      await tester.pumpAndSettle();
      expect(find.text('Help & Partner Support'), findsOneWidget);
      expect(find.text('Open Support Ticket Center'), findsOneWidget);

      // Dismiss sheet & scroll to Sign Out
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign Out'),
        250,
        scrollable: mainScrollable,
      );
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
      await tester.pumpAndSettle();
      expect(fakeAuth.signedOutCalled, true);
    });

    testWidgets(
        'VendorSecuritySettingsScreen validates mismatch & renders closure policy',
        (tester) async {
      final mockRepo = _MockProfileRepository();
      when(() => mockRepo.fetchProfile())
          .thenAnswer((_) async => _sampleProfile());
      when(() => mockRepo.fetchSettings()).thenAnswer(
        (_) async => const VendorSettingsSnapshot(twoFactorEnabled: false),
      );
      when(() => mockRepo.fetchDeliverySettings())
          .thenAnswer((_) async => const VendorDeliverySettings());

      final mockSecure = _MockSecureStorage();
      when(() => mockSecure.readAccessToken()).thenAnswer((_) async => null);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(mockRepo),
            secureStorageServiceProvider.overrideWithValue(mockSecure),
            authSessionProvider.overrideWith(
              () => _FakeAuthSessionNotifier(
                AuthState.authenticated(_sampleSessionVendor()),
              ),
            ),
          ],
          child: const MaterialApp(home: VendorSecuritySettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final mainScrollable = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'OldPass@123',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'StrongPass@1',
      );
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Different@1',
      );
      await tester.scrollUntilVisible(
        find.text('Update Password'),
        200,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(find.text('Update Password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match.'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Account Deactivation & Closure'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('Account Deactivation & Closure'), findsOneWidget);
    });

    testWidgets('VendorKycDocumentsScreen embeds KYC status & tax summary',
        (tester) async {
      final mockProfileRepo = _MockProfileRepository();
      final mockKycRepo = _MockKycRepository();
      when(() => mockProfileRepo.fetchProfile())
          .thenAnswer((_) async => _sampleProfile());
      when(() => mockProfileRepo.fetchSettings())
          .thenAnswer((_) async => const VendorSettingsSnapshot());
      when(() => mockProfileRepo.fetchDeliverySettings())
          .thenAnswer((_) async => const VendorDeliverySettings());
      when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
        (_) async => const KycRegistrationStatusSnapshot(
          accountStatus: VendorAccountStatus.approved,
          rawStatus: 'APPROVED',
          registrationStep: 5,
          kycDocuments: <KycDocumentRecord>[],
          kycDocumentRequests: <KycDocumentRequest>[],
        ),
      );
      when(() => mockKycRepo.fetchOwnKycDocuments())
          .thenAnswer((_) async => const <KycDocumentRecord>[]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(mockProfileRepo),
            kycRepositoryProvider.overrideWithValue(mockKycRepo),
            authSessionProvider.overrideWith(
              () => _FakeAuthSessionNotifier(
                AuthState.authenticated(_sampleSessionVendor()),
              ),
            ),
          ],
          child: const MaterialApp(home: VendorKycDocumentsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KYC & Business Verification'), findsOneWidget);
      expect(find.text('Registered Tax & Compliance IDs'), findsOneWidget);
      expect(find.text('XXXX-XXXX-8910'), findsOneWidget);
    });
  });
}
