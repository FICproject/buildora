import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
import 'package:buildora_delivery_partner/app/router/route_guards.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/app/theme/app_theme.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/auth_state.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/providers/profile_providers.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/app_settings_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/bank_account_details_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/personal_information_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/privacy_security_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/profile_dashboard_screen.dart';
import 'package:buildora_delivery_partner/features/profile/presentation/screens/vehicle_details_screen.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _MemStorage implements FlutterSecureStorage {
  final Map<String, String> data = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data[key];

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data.remove(key);

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data.clear();

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      Map<String, String>.from(data);

  @override
  Future<bool> containsKey({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data.containsKey(key);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSocket extends SocketService {
  final StreamController<SocketConnectionState> _ctrl =
      StreamController<SocketConnectionState>.broadcast();
  final Map<String, List<void Function(dynamic)>> _handlers = {};

  _FakeSocket(super.config);

  @override
  SocketConnectionState get currentState => SocketConnectionState.connected;

  @override
  Stream<SocketConnectionState> get stateStream => _ctrl.stream;

  @override
  void connect({required String authToken}) {
    _ctrl.add(SocketConnectionState.connected);
  }

  @override
  void disconnect() {}

  @override
  void on(String event, void Function(dynamic data) handler) {
    _handlers.putIfAbsent(event, () => []).add(handler);
  }

  @override
  void off(String event, [void Function(dynamic data)? handler]) {
    if (handler == null) {
      _handlers.remove(event);
    } else {
      _handlers[event]?.remove(handler);
    }
  }

  void emitServer(String event, dynamic payload) {
    for (final h in List.of(_handlers[event] ?? const [])) {
      h(payload);
    }
  }

  Future<void> closeFake() => _ctrl.close();
}

class _Phase13Harness {
  late ProviderContainer container;
  late _FakeSocket socket;
  late _MemStorage storage;
  late SharedPreferences prefs;

  bool logoutCalled = false;
  int patchCalls = 0;
  int photoUploadCalls = 0;
  int photoRemoveCalls = 0;
  bool sparseMode = false;

  Map<String, dynamic> partnerState = {
    'id': 'dp-p13-1',
    'tenantId': AppConstants.defaultTenantId,
    'fullName': 'Ramesh Steel',
    'phone': '9876543210',
    'email': 'ramesh@buildora.in',
    'city': 'Bengaluru',
    'state': 'Karnataka',
    'pincode': '560001',
    'role': 'DELIVERY_PARTNER',
    'status': 'APPROVED',
    'kycStatus': 'APPROVED',
    'availabilityStatus': 'ONLINE',
    'isPhoneVerified': true,
    'termsAccepted': true,
    'termsAcceptedAt': '2026-03-01T10:00:00Z',
    'lastLoginAt': '2026-12-03T06:00:00Z',
    'profilePhotoPath': null,
  };

  Map<String, dynamic> personalInfoState = {
    'fullName': 'Ramesh Steel',
    'phone': '9876543210',
    'email': 'ramesh@buildora.in',
    'dateOfBirth': '1993-04-12',
    'gender': 'MALE',
    'residentialAddress': '12 Whitefield Main Road',
    'district': 'Bengaluru Urban',
    'city': 'Bengaluru',
    'state': 'Karnataka',
    'pincode': '560001',
  };

  Future<void> init({
    bool approved = true,
    bool sparse = false,
  }) async {
    sparseMode = sparse;
    if (!approved) {
      partnerState['status'] = 'KYC_PENDING';
      partnerState['kycStatus'] = 'DRAFT';
    }

    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefOnboardingCompletedKey: true,
    });
    prefs = await SharedPreferences.getInstance();
    storage = _MemStorage();
    final tokens = TokenStorage(SecureStorageService(storage: storage));

    await tokens.saveSession(
      accessToken: 'jwt-p13-access',
      refreshToken: 'jwt-p13-refresh',
      profileJson: jsonEncode(partnerState),
    );

    const cfg = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'https://test-api.buildora.in/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: false,
      enableDebugLogs: false,
    );

    final dio = Dio(BaseOptions(baseUrl: cfg.apiBaseUrl));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = options.path;
          final method = options.method.toUpperCase();

          if (path == ApiEndpoints.authSession) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'authenticated': true,
                  'role': 'DELIVERY_PARTNER',
                  'accountStatus': partnerState['status'],
                  'partner': partnerState,
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.authLogout && method == 'POST') {
            logoutCalled = true;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.profile && method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': _buildProfilePayload()},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.profile && method == 'PATCH') {
            patchCalls += 1;
            final body = Map<String, dynamic>.from(options.data as Map);
            if (body.containsKey('phone') ||
                body.containsKey('dateOfBirth') ||
                (approved && body.containsKey('fullName'))) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 409,
                    data: {
                      'message':
                          'Field is verification-bound and cannot be modified.',
                    },
                  ),
                ),
              );
              return;
            }
            for (final key in [
              'email',
              'residentialAddress',
              'district',
              'city',
              'state',
              'pincode',
            ]) {
              if (body.containsKey(key)) {
                personalInfoState[key] = body[key];
                if (partnerState.containsKey(key)) {
                  partnerState[key] = body[key];
                }
              }
            }
            if (!approved && body['fullName'] != null) {
              partnerState['fullName'] = body['fullName'];
              personalInfoState['fullName'] = body['fullName'];
            }
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': _buildProfilePayload()},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.profilePhoto && method == 'POST') {
            photoUploadCalls += 1;
            partnerState['profilePhotoPath'] = ApiEndpoints.profilePhotoFile;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': _buildProfilePayload()},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.profilePhoto && method == 'DELETE') {
            if (approved) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 409,
                    data: {
                      'message':
                          'Mandatory profile photo can only be replaced, not removed.',
                    },
                  ),
                ),
              );
              return;
            }
            photoRemoveCalls += 1;
            partnerState['profilePhotoPath'] = null;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': _buildProfilePayload()},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.profilePhotoFile && method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: [0x89, 0x50, 0x4E, 0x47],
              ),
            );
            return;
          }

          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 404,
                data: {'message': 'Unhandled $method $path'},
              ),
            ),
          );
        },
      ),
    );

    final client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));

    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(tokens),
        apiClientProvider.overrideWithValue(client),
        socketServiceProvider.overrideWithValue(socket),
        profileEnableSocketProvider.overrideWithValue(true),
        packageVersionInfoProvider.overrideWithValue(
          const AsyncValue.data(
            AppVersionInfo(version: '0.1.0', buildNumber: '42'),
          ),
        ),
      ],
    );
    await container.read(authSessionProvider.notifier).restoreSession();
  }

  Map<String, dynamic> _buildProfilePayload() {
    final approved = partnerState['kycStatus'] == 'APPROVED';
    return {
      'partner': partnerState,
      'personalInfo': sparseMode
          ? {
              'fullName': partnerState['fullName'],
              'phone': partnerState['phone'],
              'city': '',
              'state': '',
              'pincode': '',
            }
          : personalInfoState,
      'identitySummary': sparseMode
          ? <String, dynamic>{}
          : {
              'hasAadhaar': true,
              'aadhaarNumberMasked': 'XXXX XXXX 1122',
              'hasPan': true,
              'panNumberMasked': 'ABCDEXXXXF',
            },
      'drivingLicence': sparseMode
          ? <String, dynamic>{}
          : {
              'hasLicenceNumber': true,
              'licenceNumberMasked': 'KA01XXXXXXXX234',
              'expiryDate': '2036-01-09',
              'category': 'LMV',
            },
      'vehicleDetails': sparseMode
          ? <String, dynamic>{}
          : {
              'vehicleType': 'TATA_ACE',
              'vehicleLabel': 'Tata Ace / Mini Pickup',
              'vehicleCategory': 'LMV / LMV-TR / TRANS',
              'maxWeightKg': 750,
              'suitability': 'Cement bags, steel rods, tiles, plumbing loads',
              'registrationNumber': 'KA01AB4567',
              'registrationNumberMasked': 'KA01XX567',
              'makeModel': 'Tata Ace Gold',
              'ownershipType': 'OWNED',
              'verificationStatus':
                  approved ? 'VERIFIED' : 'PENDING_VERIFICATION',
              'canEditInKyc': !approved,
              'editLockReason': approved
                  ? 'Vehicle details are locked after KYC approval.'
                  : null,
              'documents': [
                {
                  'id': 'doc-rc-1',
                  'docType': 'VEHICLE_RC',
                  'title': 'Vehicle Registration Certificate (RC)',
                  'fileName': 'rc.png',
                  'fileSize': 1234,
                  'mimeType': 'image/png',
                  'version': 1,
                  'uploadedAt': '2026-03-01T10:00:00Z',
                  'verificationStatus': approved ? 'APPROVED' : 'PENDING',
                  'downloadPath':
                      '/delivery-partner/kyc/documents/doc-rc-1/file',
                },
              ],
            },
      'kycSummary': {
        'kycStatus': partnerState['kycStatus'],
        'accountStatus': partnerState['status'],
        'canEdit': !approved,
        'canSubmit': false,
        'canResubmit': false,
        'submissionVersion': approved ? 1 : 0,
      },
      'bankDetails': sparseMode
          ? <String, dynamic>{'isRegistered': false}
          : {
              'isRegistered': true,
              'accountHolderName': 'Ramesh Steel',
              'bankName': 'HDFC Bank',
              'accountNumberMasked': 'XXXX XXXX 7788',
              'ifsc': 'HDFC0000123',
              'accountType': 'SAVINGS',
              'verificationStatus':
                  approved ? 'VERIFIED' : 'PENDING_VERIFICATION',
              'canEditInKyc': !approved,
              'editLockReason': approved
                  ? 'Bank details are locked after KYC approval.'
                  : null,
            },
      'security': {
        'authMethod': 'MOBILE_OTP',
        'isPhoneVerified': true,
        'passwordAuthSupported': false,
        'changePasswordSupported': false,
        'multiSessionSupported': false,
        'deactivationSupported': false,
        'accountDeletionSupported': false,
        'lastLoginAt': partnerState['lastLoginAt'],
        'termsAccepted': true,
      },
      'capabilities': {
        'canEditProfile': partnerState['status'] != 'SUSPENDED',
        'canEditFullName': !approved,
        'editableFields': [
          if (!approved) 'fullName',
          'email',
          'residentialAddress',
          'district',
          'city',
          'state',
          'pincode',
        ],
        'lockedFields': ['phone', if (approved) 'fullName', 'bankDetails'],
        'profilePhotoReplaceSupported': partnerState['status'] != 'SUSPENDED',
        'profilePhotoRemoveSupported':
            !approved && partnerState['profilePhotoPath'] != null,
        'supportedLocales': ['en'],
        'deactivationPolicyNotice':
            'Self-service deactivation is not supported; request deactivation via Support.',
      },
    };
  }

  Future<void> dispose() async {
    await socket.closeFake();
    container.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      '1, 14, 15, 18 & 20. Profile Dashboard loads backend details, syncs Socket.IO status, handles sparse payload & 320x568 responsiveness',
      (tester) async {
    final h = _Phase13Harness();
    await tester.runAsync(() => h.init());
    addTearDown(h.dispose);

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProfileDashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Ramesh Steel'), findsOneWidget);
    expect(find.text('Partner ID: dp-p13-1'), findsOneWidget);
    expect(find.text('+91 9876543210'), findsOneWidget);
    expect(find.text('Tata Ace / Mini Pickup'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('profile_menu_bank')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Socket.IO admin suspension event refreshes profile cleanly
    h.partnerState['status'] = 'SUSPENDED';
    h.partnerState['suspensionReason'] = 'Policy audit lock';
    h.socket.emitServer(SocketConfig.eventDeliveryPartnerKycUpdated, {});
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Account Operational Restriction'), findsOneWidget);
    expect(
      h.container.read(authSessionProvider).status,
      AuthStatus.suspended,
    );

    // Sparse optional profile fields render cleanly without crash
    final sparseH = _Phase13Harness();
    await tester.runAsync(() => sparseH.init(approved: false, sparse: true));
    addTearDown(sparseH.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: const Key('sparse_profile_scope'),
        container: sparseH.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProfileDashboardScreen(key: Key('sparse_profile_screen')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Steel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '2, 3, 4. Personal Info, Edit Profile permitted update, locked fields & photo upload/removal rules',
      (tester) async {
    final h = _Phase13Harness();
    await tester.runAsync(() => h.init(approved: true));
    addTearDown(h.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PersonalInformationScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('XXXX XXXX 1122'), findsOneWidget);
    expect(find.text('ABCDEXXXXF'), findsOneWidget);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const EditProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    // Locked fields disabled for approved partner
    final TextFormField phoneField = tester.widget(
      find.descendant(
        of: find.byKey(const Key('edit_profile_phone_readonly')),
        matching: find.byType(TextFormField),
      ),
    );
    final TextFormField nameField = tester.widget(
      find.descendant(
        of: find.byKey(const Key('edit_profile_fullname_field')),
        matching: find.byType(TextFormField),
      ),
    );
    expect(phoneField.enabled, isFalse);
    expect(nameField.enabled, isFalse);

    // Approved partner cannot remove profile photo
    expect(find.byKey(const Key('photo_remove_btn')), findsNothing);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('edit_profile_email_field')),
        matching: find.byType(TextFormField),
      ),
      'ramesh.new@buildora.in',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('edit_profile_pincode_field')),
        matching: find.byType(TextFormField),
      ),
      '560037',
    );
    await tester.dragUntilVisible(
      find.byKey(const Key('edit_profile_save_btn')),
      find.byType(SingleChildScrollView),
      const Offset(0, -150),
    );
    await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(h.patchCalls, 1);
    expect(
      h.container
          .read(profileControllerProvider)
          .snapshot
          ?.personalInfo
          .pincode,
      '560037',
    );
    expect(
      find.text('Personal profile details saved successfully.'),
      findsOneWidget,
    );

    // Photo upload & draft removal verified at controller/backend boundary
    await tester.runAsync(() async {
      final okUp = await h.container
          .read(profileControllerProvider.notifier)
          .uploadProfilePhoto(
            fileName: 'avatar.png',
            bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
            mimeType: 'image/png',
          );
      expect(okUp, isTrue);
      expect(h.photoUploadCalls, 1);

      final rejectedDel = await h.container
          .read(profileControllerProvider.notifier)
          .removeProfilePhoto();
      expect(rejectedDel, isFalse);

      final draftH = _Phase13Harness();
      await draftH.init(approved: false);
      try {
        await draftH.container
            .read(profileControllerProvider.notifier)
            .initialize();
        await draftH.container
            .read(profileControllerProvider.notifier)
            .uploadProfilePhoto(
              fileName: 'draft.png',
              bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
              mimeType: 'image/png',
            );
        final draftDel = await draftH.container
            .read(profileControllerProvider.notifier)
            .removeProfilePhoto();
        expect(draftDel, isTrue);
        expect(draftH.photoRemoveCalls, 1);
      } finally {
        await draftH.dispose();
      }
    });
  });

  testWidgets(
      '5, 6, 8 & 10. Vehicle Details, Masked Bank Details & App Settings persistence',
      (tester) async {
    final h = _Phase13Harness();
    await tester.runAsync(() => h.init(approved: true));
    addTearDown(h.dispose);

    // Vehicle Details screen shows backend capacity, masked RC, DL category & lock
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VehicleDetailsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('750 kg'), findsOneWidget);
    expect(find.text('KA01XX567'), findsOneWidget);
    expect(find.text('KA01XXXXXXXX234'), findsOneWidget);
    expect(
      find.byKey(const Key('vehicle_request_change_support_btn')),
      findsOneWidget,
    );

    // Bank Account Details shows masked digits cleanly
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const BankAccountDetailsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.text('XXXX XXXX 7788'), findsOneWidget);
    expect(find.text('HDFC0000123'), findsOneWidget);

    // App Settings switches theme & persists via LocalStorageService
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AppSettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('English (Default · Active)'), findsOneWidget);
    expect(find.text('Version 0.1.0 · Build 42'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings_theme_dark')));
    await tester.pumpAndSettle();
    expect(h.container.read(themeModeProvider), ThemeMode.dark);
    expect(
      h.prefs.getString(AppConstants.prefThemeModeKey),
      'dark',
    );
  });

  testWidgets(
      '11, 12, 13 & 16. Privacy & Security, deactivation honesty, secure logout & unauthenticated router redirect',
      (tester) async {
    final h = _Phase13Harness();
    await tester.runAsync(() => h.init(approved: true));
    addTearDown(h.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PrivacySecurityScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
          'Password login and password changes are not enabled'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('security_request_deactivation_btn')),
      findsOneWidget,
    );

    // Trigger secure logout via dialog
    await tester.tap(find.byKey(const Key('security_logout_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout Securely').last);
    await tester.pumpAndSettle();

    expect(h.logoutCalled, isTrue);
    expect(h.storage.data, isEmpty);
    expect(h.container.read(profileControllerProvider).snapshot, isNull);
    expect(
      h.container.read(authSessionProvider).status,
      AuthStatus.unauthenticated,
    );

    // RouteGuards redirects unauthenticated profile & settings paths to /login
    expect(
      RouteGuards.evaluateRedirect(
        matchedPath: RoutePaths.profile,
        authState: const AuthSessionState(status: AuthStatus.unauthenticated),
        onboardingCompleted: true,
      ),
      RoutePaths.login,
    );
    expect(
      RouteGuards.evaluateRedirect(
        matchedPath: RoutePaths.settings,
        authState: const AuthSessionState(status: AuthStatus.unauthenticated),
        onboardingCompleted: true,
      ),
      RoutePaths.login,
    );
  });

  testWidgets('Router wires Phase 13 /profile & /settings without placeholders',
      (tester) async {
    final h = _Phase13Harness();
    await tester.runAsync(() => h.init(approved: true));
    addTearDown(h.dispose);

    final router = h.container.read(appRouterProvider);
    router.go(RoutePaths.profile);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Phase 13 Placeholder'), findsNothing);
    expect(find.byType(ProfileDashboardScreen), findsOneWidget);

    router.go(RoutePaths.settings);
    await tester.pumpAndSettle();
    expect(find.byType(AppSettingsScreen), findsOneWidget);
  });
}
