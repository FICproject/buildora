import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/notifications/customer_push_notification_provider.dart';
import 'package:customer_app/core/notifications/customer_push_notification_service.dart';
import 'package:customer_app/core/realtime/order_socket_provider.dart';
import 'package:customer_app/core/realtime/order_socket_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/membership/domain/entities/membership_entities.dart';
import 'package:customer_app/features/membership/domain/repositories/membership_repository.dart';
import 'package:customer_app/features/membership/presentation/providers/membership_providers.dart';
import 'package:customer_app/features/notifications/domain/entities/notification_entities.dart';
import 'package:customer_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:customer_app/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:customer_app/features/profile/data/profile_repository.dart';
import 'package:customer_app/features/profile/data/profile_security_repository.dart';
import 'package:customer_app/features/profile/domain/entities/customer_profile.dart';
import 'package:customer_app/features/profile/domain/entities/profile_security_entities.dart';
import 'package:customer_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:customer_app/features/profile/presentation/screens/change_phone_screen.dart';
import 'package:customer_app/features/profile/presentation/screens/customer_profile_screen.dart';
import 'package:customer_app/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:customer_app/features/profile/presentation/screens/legal_policy_screen.dart';
import 'package:customer_app/features/profile/presentation/screens/settings_screen.dart';
import 'package:customer_app/features/support/domain/entities/support_entities.dart';
import 'package:customer_app/features/support/domain/repositories/support_repository.dart';
import 'package:customer_app/features/support/presentation/providers/support_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemorySecureStorage extends SecureStorageService {
  String? _access;
  String? _refresh;
  String? _user;

  _InMemorySecureStorage({
    String? accessToken,
    String? refreshToken,
    String? userJson,
  })  : _access = accessToken,
        _refresh = refreshToken,
        _user = userJson;

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<String?> getUserJson() async => _user;

  @override
  Future<void> saveAccessToken(String token) async => _access = token;

  @override
  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    _access = accessToken;
    if (refreshToken != null) _refresh = refreshToken;
    if (userJson != null) _user = userJson;
  }

  @override
  Future<void> clearSession() async {
    _access = null;
    _refresh = null;
    _user = null;
  }
}

class _TestAuthNotifier extends AuthFoundationNotifier {
  final AuthFoundationState _initial;

  _TestAuthNotifier({bool authenticated = true})
      : _initial = AuthFoundationState(
          status: authenticated
              ? AuthStatus.authenticated
              : AuthStatus.unauthenticated,
          customerId: authenticated ? 'cust-9876543210' : null,
          displayName: authenticated ? 'Arjun Verma' : null,
        );

  @override
  AuthFoundationState build() => _initial;
}

class _SpySocketClient implements OrderSocketClient {
  bool disconnectCalled = false;

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {}

  @override
  OrderSocketConnectionStatus get currentStatus =>
      OrderSocketConnectionStatus.connected;

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus =>
      const Stream.empty();

  @override
  void disconnect() {
    disconnectCalled = true;
  }

  @override
  void dispose() {}

  @override
  Stream<OrderRealtimeEvent> get events => const Stream.empty();
}

class _MockFcmGateway extends Mock implements FcmGateway {}

class _FakeProfileRepo implements ProfileRepository {
  CustomerProfileEntity profile = CustomerProfileEntity(
    id: 'cust-9876543210',
    name: 'Arjun Verma',
    phone: '9876543210',
    email: 'arjun.verma@buildora.com',
    avatarUrl: '',
    isPhoneVerified: true,
    isEmailVerified: true,
    gstin: '29AABCB1234F1Z8',
    businessName: 'Apex Infra Construction Ltd',
    walletBalance: 1250,
    rewardPoints: 480,
    status: 'ACTIVE',
    createdAt: '2026-01-15T10:00:00.000Z',
    membership: MembershipStatusSummary(
      hasMembership: true,
      status: 'ACTIVE',
      planCode: 'DIAMOND',
      planName: 'Buildora Diamond',
      startedAt: DateTime(2026, 2, 1),
      expiresAt: DateTime(2027, 2, 1),
      daysRemaining: 60,
      activeBenefits: const [
        'Zero delivery fee on orders above ₹1000',
        '3% Wallet Cashback'
      ],
    ),
  );

  bool failOnFetch = false;
  bool throwDuplicateEmailOnSave = false;

  @override
  Future<CustomerProfileEntity> fetchProfile() async {
    if (failOnFetch) {
      throw Exception('Network connection unavailable while fetching profile.');
    }
    return profile;
  }

  @override
  Future<CustomerProfileEntity> updateProfile({
    required String name,
    required String email,
    required String gstin,
    required String businessName,
  }) async {
    if (throwDuplicateEmailOnSave) {
      throw Exception(
        'This email address is already registered with another BUILDORA account.',
      );
    }
    profile = profile.copyWith(
      name: name,
      email: email,
      gstin: gstin,
      businessName: businessName,
      isEmailVerified: email.isNotEmpty,
    );
    return profile;
  }
}

class _FakeProfileSecurityRepo implements ProfileSecurityRepository {
  final _FakeProfileRepo profileRepo;
  int confirmCalls = 0;
  bool uploadShouldFail = false;

  _FakeProfileSecurityRepo(this.profileRepo);

  @override
  Future<CustomerProfileEntity> uploadAvatar({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  }) async {
    if (uploadShouldFail) {
      throw Exception('Upload rejected: invalid image signature.');
    }
    onProgress?.call(1.0);
    profileRepo.profile = profileRepo.profile.copyWith(
      avatarUrl: '/api/v1/customer/profile/avatar/$fileName',
    );
    return profileRepo.profile;
  }

  @override
  Future<CustomerProfileEntity> removeAvatar() async {
    profileRepo.profile = profileRepo.profile.copyWith(avatarUrl: '');
    return profileRepo.profile;
  }

  @override
  Future<PhoneChangeInitiateResult> initiatePhoneChange({
    required String newPhone,
    String? currentPhone,
  }) async {
    return PhoneChangeInitiateResult(
      success: true,
      message: 'Security OTP sent.',
      sessionId: 'pcs-test-1',
      maskedOldPhone: '******3210',
      maskedNewPhone: '******${newPhone.substring(6)}',
      cooldownSeconds: 30,
      devOtpHint: '6060',
    );
  }

  @override
  Future<PhoneChangeStepResult> verifyOldPhone({
    required String sessionId,
    required String otp,
  }) async {
    if (otp != '6060') {
      return const PhoneChangeStepResult(
        success: false,
        message: 'Incorrect OTP. You have 2 attempt(s) remaining.',
      );
    }
    return const PhoneChangeStepResult(
      success: true,
      message: 'Current phone verified.',
      cooldownSeconds: 30,
      devOtpHint: '6060',
    );
  }

  @override
  Future<PhoneChangeStepResult> verifyNewPhone({
    required String sessionId,
    required String otp,
  }) async {
    if (otp != '6060') {
      return const PhoneChangeStepResult(
        success: false,
        message: 'Incorrect OTP.',
      );
    }
    return const PhoneChangeStepResult(
      success: true,
      message: 'New phone verified.',
      readyForConfirmation: true,
    );
  }

  @override
  Future<PhoneChangeStepResult> resendOtp({
    required String sessionId,
    required String target,
  }) async =>
      const PhoneChangeStepResult(
          success: true, message: 'Resent', cooldownSeconds: 30);

  @override
  Future<PhoneChangeStepResult> confirmPhoneChange(String sessionId) async {
    confirmCalls++;
    profileRepo.profile = profileRepo.profile.copyWith(phone: '9876501234');
    return PhoneChangeStepResult(
      success: true,
      message: 'Phone number updated successfully!',
      newPhone: '9876501234',
      updatedProfile: profileRepo.profile,
    );
  }

  @override
  Future<void> cancelPhoneChange(String sessionId) async {}

  @override
  Future<List<PhoneChangeAuditEntry>> fetchAuditLogs() async {
    if (confirmCalls == 0) return const [];
    return const [
      PhoneChangeAuditEntry(
        id: 'audit-1',
        action: 'PHONE_NUMBER_CHANGED',
        oldPhoneMasked: '******3210',
        newPhoneMasked: '******1234',
        timestamp: '2026-12-02T11:20:00.000Z',
        status: 'SUCCESS',
      ),
    ];
  }
}

class _FakeSupportRepo implements SupportRepository {
  @override
  Future<SupportContactConfig> getStoreContactConfig(
          {CancelToken? cancelToken}) async =>
      const SupportContactConfig(
        supportPhone: '+91 80 4123 6060',
        supportEmail: 'support@buildora.in',
        websiteUrl: 'https://buildora.in',
      );

  @override
  Future<List<FaqItemEntity>> getFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<List<KnowledgeArticleEntity>> getKnowledgeArticles(
          {CancelToken? cancelToken}) async =>
      const [];

  @override
  Future<SupportTicketsPageResult> getTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async =>
      const SupportTicketsPageResult(
        items: [],
        total: 0,
        page: 1,
        totalPages: 1,
        hasMore: false,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAddressRepo implements AddressRepository {
  @override
  Future<List<CustomerAddress>> fetchAddresses(
          {CancelToken? cancelToken}) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMembershipRepo implements MembershipRepository {
  @override
  Future<List<MembershipPlan>> fetchPlans({CancelToken? cancelToken}) async =>
      const [];

  @override
  Future<List<MembershipBenefitItem>> fetchBenefits(
          {CancelToken? cancelToken}) async =>
      const [];

  @override
  Future<MembershipStatusSummary> fetchStatus(
          {CancelToken? cancelToken}) async =>
      const MembershipStatusSummary(
        hasMembership: true,
        status: 'ACTIVE',
        planCode: 'DIAMOND',
        planName: 'Buildora Diamond',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationsRepo implements NotificationsRepository {
  @override
  Future<NotificationPreferencesEntity> getPreferences(
          {CancelToken? cancelToken}) async =>
      const NotificationPreferencesEntity(
        inApp: true,
        push: true,
        email: true,
        sms: true,
        orderUpdates: true,
        paymentUpdates: true,
        membershipUpdates: true,
        promotions: true,
        announcements: true,
        updatedAt: '2026-12-02T10:00:00.000Z',
      );

  @override
  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> updates,
  ) async =>
      NotificationPreferencesEntity(
        inApp: updates['inApp'] as bool? ?? true,
        push: updates['push'] as bool? ?? true,
        email: updates['email'] as bool? ?? true,
        sms: updates['sms'] as bool? ?? false,
        orderUpdates: updates['orderUpdates'] as bool? ?? true,
        paymentUpdates: updates['paymentUpdates'] as bool? ?? true,
        membershipUpdates: updates['membershipUpdates'] as bool? ?? true,
        promotions: updates['promotions'] as bool? ?? false,
        announcements: updates['announcements'] as bool? ?? true,
        updatedAt: '2026-12-02T10:05:00.000Z',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'buildora_onboarding_completed': true,
      'buildora_selected_pincode': '560072',
      'buildora_selected_city': 'Bengaluru',
    });
  });

  group(
      'Phase 15 — Customer Profile, Edit Profile, Avatar & Membership Integration',
      () {
    testWidgets(
        'CustomerProfileScreen loads header, customer ID, status, membership tier & navigates to addresses/settings',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final profileRepo = _FakeProfileRepo();
      final secRepo = _FakeProfileSecurityRepo(profileRepo);
      final auth = _TestAuthNotifier(authenticated: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          profileSecurityRepositoryProvider.overrideWithValue(secRepo),
          addressRepositoryProvider.overrideWithValue(_FakeAddressRepo()),
          membershipRepositoryProvider.overrideWithValue(_FakeMembershipRepo()),
          notificationsRepositoryProvider
              .overrideWithValue(_FakeNotificationsRepo()),
          supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
          initialLocationProvider.overrideWithValue(RouteNames.profile),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('customer_profile_screen_root')),
          findsOneWidget);
      expect(find.text('Arjun Verma'), findsAtLeastNWidgets(1));
      expect(find.text('ID: cust-9876543210'), findsOneWidget);
      expect(find.textContaining('Buildora Diamond'), findsOneWidget);
      expect(find.text('₹1250'), findsOneWidget);

      // Navigate Profile -> Settings
      await tester
          .ensureVisible(find.byKey(const Key('profile_settings_tile')));
      await tester.tap(find.byKey(const Key('profile_settings_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_screen_root')), findsOneWidget);

      // Return to Profile -> Navigate to Saved Addresses
      container.read(appRouterProvider).go(RouteNames.profile);
      await tester.pumpAndSettle();
      await tester
          .ensureVisible(find.byKey(const Key('profile_addresses_tile')));
      await tester.tap(find.byKey(const Key('profile_addresses_tile')));
      await tester.pumpAndSettle();
      expect(container.read(appRouterProvider).state.matchedLocation,
          RouteNames.addresses);
    });

    testWidgets(
        'EditProfileScreen validates fields, handles duplicate email error, and syncs updated name',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final profileRepo = _FakeProfileRepo();
      final secRepo = _FakeProfileSecurityRepo(profileRepo);
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            profileSecurityRepositoryProvider.overrideWithValue(secRepo),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Invalid short First Name validation
      await tester.enterText(
          find.byKey(const Key('edit_first_name_field')), 'A');
      await tester
          .ensureVisible(find.byKey(const Key('edit_profile_save_btn')));
      await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text('First Name is required (minimum 2 characters).'),
        findsOneWidget,
      );

      // Valid edit but backend throws duplicate email error
      await tester.enterText(
          find.byKey(const Key('edit_first_name_field')), 'Vikram');
      await tester.enterText(
          find.byKey(const Key('edit_last_name_field')), 'Rao');
      await tester.enterText(
        find.byKey(const Key('edit_email_field')),
        'dup@buildora.com',
      );
      profileRepo.throwDuplicateEmailOnSave = true;
      await tester
          .ensureVisible(find.byKey(const Key('edit_profile_save_btn')));
      await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('already registered with another BUILDORA account'),
        findsOneWidget,
      );

      // Clear error flag & succeed
      profileRepo.throwDuplicateEmailOnSave = false;
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('edit_profile_screen_root'))),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester
          .ensureVisible(find.byKey(const Key('edit_profile_save_btn')));
      await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
      await tester.pumpAndSettle();
      expect(profileRepo.profile.name, 'Vikram Rao');
      expect(profileRepo.profile.email, 'dup@buildora.com');
    });

    test(
        'ProfileSecurityRepository validates avatar types/size & state handles upload failure safely',
        () async {
      expect(
        ProfileSecurityRepository.validateAvatarFile(
          fileName: 'malware.exe',
          fileSizeBytes: 1024,
        ),
        contains('JPG, PNG, or WEBP'),
      );
      expect(
        ProfileSecurityRepository.validateAvatarFile(
          fileName: 'large.png',
          fileSizeBytes: 6 * 1024 * 1024,
        ),
        contains('5 MB'),
      );

      final prefs = await SharedPreferences.getInstance();
      final profileRepo = _FakeProfileRepo();
      final secRepo = _FakeProfileSecurityRepo(profileRepo);
      final auth = _TestAuthNotifier(authenticated: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          profileSecurityRepositoryProvider.overrideWithValue(secRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(customerProfileProvider.notifier).loadProfile();

      secRepo.uploadShouldFail = true;
      final failOk = await container
          .read(customerProfileProvider.notifier)
          .uploadProfilePhoto(
            fileName: 'photo.jpg',
            fileSizeBytes: 128,
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
          );
      expect(failOk, isFalse);
      expect(
          container.read(customerProfileProvider).profile?.avatarUrl, isEmpty);

      secRepo.uploadShouldFail = false;
      final passOk = await container
          .read(customerProfileProvider.notifier)
          .uploadProfilePhoto(
            fileName: 'avatar.jpg',
            fileSizeBytes: 128,
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
          );
      expect(passOk, isTrue);
      expect(
        container.read(customerProfileProvider).profile?.avatarUrl,
        contains('avatar.jpg'),
      );
    });
  });

  group('Phase 15 — Dual-OTP Phone Change, Settings, Legal & Logout Security',
      () {
    testWidgets(
        'ChangePhoneScreen enforces validation and completes Dual-OTP update + audit log',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final profileRepo = _FakeProfileRepo();
      final secRepo = _FakeProfileSecurityRepo(profileRepo);
      final auth = _TestAuthNotifier(authenticated: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          profileSecurityRepositoryProvider.overrideWithValue(secRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ChangePhoneScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Reject identical current number
      await tester.enterText(
        find.byKey(const Key('phone_change_new_phone_field')),
        '9876543210',
      );
      await tester.tap(find.byKey(const Key('phone_change_initiate_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'New mobile number must be different from your current number.'),
        findsOneWidget,
      );

      // Step 1: Valid new number
      await tester.enterText(
        find.byKey(const Key('phone_change_new_phone_field')),
        '9876501234',
      );
      await tester.tap(find.byKey(const Key('phone_change_initiate_btn')));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const Key('phone_change_old_otp_field')), findsOneWidget);

      // Step 2: Verify old OTP
      await tester.enterText(
        find.byKey(const Key('phone_change_old_otp_field')),
        '6060',
      );
      await tester.tap(find.byKey(const Key('phone_change_verify_old_btn')));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const Key('phone_change_new_otp_field')), findsOneWidget);

      // Step 3: Verify new OTP
      await tester.enterText(
        find.byKey(const Key('phone_change_new_otp_field')),
        '6060',
      );
      await tester.tap(find.byKey(const Key('phone_change_verify_new_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('phone_change_confirm_btn')), findsOneWidget);

      // Step 4: Confirm update
      await tester.tap(find.byKey(const Key('phone_change_confirm_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Mobile Number Updated'), findsOneWidget);
      expect(profileRepo.profile.phone, '9876501234');
      expect(find.text('******3210 → ******1234'), findsOneWidget);

      container.read(phoneChangeProvider.notifier).resetSession();
    });

    testWidgets(
        'SettingsScreen persists theme, opens policies & account deletion notice, and performs secure logout',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
        'buildora_selected_pincode': '560072',
        'buildora_selected_city': 'Bengaluru',
        'buildora_selected_address_id': 'addr-1',
        'buildora_guest_cart_json': jsonEncode([
          {'productId': 'p1', 'quantity': 2},
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemorySecureStorage(
        accessToken: 'jwt-access-1',
        refreshToken: 'jwt-refresh-1',
        userJson: jsonEncode({'id': 'cust-9876543210'}),
      );
      final socket = _SpySocketClient();
      final profileRepo = _FakeProfileRepo();

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      final adapter = DioAdapter(dio: dio);
      var logoutCalled = false;
      var deviceTokenDeleted = false;
      adapter.onPost(
        '/auth/logout',
        (server) {
          logoutCalled = true;
          server.reply(200, {'success': true});
        },
        data: Matchers.any,
      );
      adapter.onDelete(
        '/notifications/device-token',
        (server) {
          deviceTokenDeleted = true;
          server.reply(200, {'success': true});
        },
      );

      final apiClient = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
          firebaseConfigured: true,
        ),
        secureStorage: storage,
        customDio: dio,
      );
      final fcmMock = _MockFcmGateway();
      when(() => fcmMock.deleteToken()).thenAnswer((_) async {});
      final pushService = CustomerPushNotificationService(
        apiClient: apiClient,
        appConfig: apiClient.config,
        fcmGateway: fcmMock,
      );

      final auth = _TestAuthNotifier(authenticated: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(apiClient),
          customerPushNotificationServiceProvider
              .overrideWithValue(pushService),
          orderSocketClientProvider.overrideWithValue(socket),
          authFoundationProvider.overrideWith(() => auth),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
          initialLocationProvider.overrideWithValue(RouteNames.settings),
        ],
      );
      addTearDown(container.dispose);

      // Ensure socket notifier attaches before logout
      container.read(orderSocketProvider);
      container.read(appShellProvider.notifier).setCartCount(3);
      container.read(appShellProvider.notifier).setUnreadNotifications(2);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Switch theme to Dark & verify SharedPreferences persistence
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(prefs.getString('buildora_theme_mode'), 'dark');

      // Check Account Deactivation policy sheet (never fakes self-service deletion)
      await tester.ensureVisible(
          find.byKey(const Key('settings_account_deletion_tile')));
      await tester.tap(find.byKey(const Key('settings_account_deletion_tile')));
      await tester.pumpAndSettle();
      expect(find.text('SELF-SERVICE PENDING BACKEND API'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Sign Out with confirmation -> wipes tokens/cache, disconnects Socket.IO, redirects to /login
      await tester
          .ensureVisible(find.byKey(const Key('settings_sign_out_btn')));
      await tester.tap(find.byKey(const Key('settings_sign_out_btn')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
            'Are you sure you want to sign out of BUILDORA 60?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Sign Out').last);
      await tester.pumpAndSettle();

      expect(logoutCalled, isTrue);
      expect(deviceTokenDeleted, isTrue);
      expect(socket.disconnectCalled, isTrue);
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
      expect(prefs.containsKey('buildora_selected_address_id'), isFalse);
      expect(prefs.containsKey('buildora_guest_cart_json'), isFalse);
      // Preserves non-sensitive theme & onboarding state
      expect(prefs.getBool('buildora_onboarding_completed'), isTrue);
      expect(prefs.getString('buildora_theme_mode'), 'dark');
      expect(container.read(appShellProvider).cartCount, 0);
      expect(container.read(appShellProvider).unreadNotifications, 0);
      expect(container.read(authFoundationProvider).isAuthenticated, isFalse);
      expect(container.read(appRouterProvider).state.matchedLocation,
          RouteNames.login);
    });

    testWidgets(
        'Route guards block unauthenticated access to profile & settings while permitting legal policies',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final auth = _TestAuthNotifier(authenticated: false);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
          initialLocationProvider.overrideWithValue(RouteNames.settings),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(appRouterProvider).state.matchedLocation,
          RouteNames.login);

      for (final protectedRoute in [
        RouteNames.profile,
        RouteNames.editProfile,
        RouteNames.changePhone,
      ]) {
        container.read(appRouterProvider).go(protectedRoute);
        await tester.pumpAndSettle();
        expect(
          container.read(appRouterProvider).state.matchedLocation,
          RouteNames.login,
          reason: '$protectedRoute must redirect unauthenticated users',
        );
      }

      // Guest CAN read Privacy Policy
      container
          .read(appRouterProvider)
          .go(RouteNames.legalPolicyPage('privacy'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('legal_policy_screen_root')), findsOneWidget);
      expect(find.text('Privacy & Data Protection Policy'),
          findsAtLeastNWidgets(1));
    });

    test(
        'Handles expired token 401 session cleanup cleanly via BuildoraApiClient',
        () async {
      final storage = _InMemorySecureStorage(accessToken: 'expired-jwt');
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      final adapter = DioAdapter(dio: dio);
      adapter.onGet(
        '/customer/profile',
        (server) => server.reply(401, {'message': 'Token expired'}),
      );

      var sessionExpiredTriggered = false;
      final client = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
        ),
        secureStorage: storage,
        customDio: dio,
        onSessionExpired: () async {
          sessionExpiredTriggered = true;
        },
      );

      final repo = ProfileRepository(apiClient: client);
      await expectLater(repo.fetchProfile(), throwsException);
      expect(sessionExpiredTriggered, isTrue);
      expect(await storage.getAccessToken(), isNull);
    });

    testWidgets(
        'CustomerProfileScreen shows error state on fetch failure and recovers on Try Again',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final fakeRepo = _FakeProfileRepo()..failOnFetch = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
            profileRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: const MaterialApp(home: CustomerProfileScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Network connection unavailable'),
        findsOneWidget,
      );

      fakeRepo.failOnFetch = false;
      await tester.tap(find.text('Try Again'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Arjun Verma'), findsAtLeastNWidgets(1));
    });

    testWidgets(
        'Responsive overflow check at 320x640 and 800x1100 across all Phase 15 screens',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final profileRepo = _FakeProfileRepo();
      final secRepo = _FakeProfileSecurityRepo(profileRepo);
      final screens = <Widget>[
        const CustomerProfileScreen(),
        const EditProfileScreen(),
        const ChangePhoneScreen(),
        const SettingsScreen(),
        const LegalPolicyScreen(policyType: 'privacy'),
      ];

      for (final viewport in const [Size(320, 640), Size(800, 1100)]) {
        await tester.binding.setSurfaceSize(viewport);
        for (final screen in screens) {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
                profileRepositoryProvider.overrideWithValue(profileRepo),
                profileSecurityRepositoryProvider.overrideWithValue(secRepo),
                supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
              ],
              child: MaterialApp(home: screen),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} overflowed on $viewport',
          );
        }
      }
      await tester.binding.setSurfaceSize(null);
    });

    test(
        'Security scan: Phase 15 profile & settings modules store no secrets or sensitive PII in SharedPreferences',
        () {
      final dir = Directory('lib/features/profile');
      expect(dir.existsSync(), isTrue);
      for (final file in dir.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final body = file.readAsStringSync();
        expect(body.contains('rzp_live_'), isFalse, reason: file.path);
        expect(body.contains('key_secret'), isFalse, reason: file.path);
        expect(body.contains('deleteAccount'), isFalse, reason: file.path);
        expect(body.contains('SharedPreferences'), isFalse, reason: file.path);
      }
    });
  });
}
