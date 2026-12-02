import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/routing/app_router.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/features/auth/data/models/auth_models.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockSocketService extends Mock implements SocketService {}

class _FakeStep1Request extends Fake implements RegistrationStep1Request {}

class _FakeDraftPayload extends Fake implements RegistrationDraftPayload {}

void main() {
  late _MockAuthRepository mockAuthRepo;
  late _MockSecureStorage mockSecureStorage;
  late _MockSocketService mockSocketService;

  setUpAll(() {
    registerFallbackValue(VendorOtpType.login);
    registerFallbackValue(_FakeStep1Request());
    registerFallbackValue(_FakeDraftPayload());
  });

  setUp(() {
    mockAuthRepo = _MockAuthRepository();
    mockSecureStorage = _MockSecureStorage();
    mockSocketService = _MockSocketService();

    when(() => mockAuthRepo.hasStoredSessionTokens())
        .thenAnswer((_) async => false);
    when(() => mockAuthRepo.clearLocalSession()).thenAnswer((_) async {});
    when(() => mockAuthRepo.logout()).thenAnswer((_) async {});
    when(() => mockSecureStorage.readAccessToken())
        .thenAnswer((_) async => null);
    when(() => mockSecureStorage.readRefreshToken())
        .thenAnswer((_) async => null);
    when(
      () => mockSocketService.connect(
        accessToken: any(named: 'accessToken'),
        tenantId: any(named: 'tenantId'),
      ),
    ).thenReturn(null);
    when(() => mockSocketService.disconnect()).thenReturn(null);
    when(() => mockSocketService.dispose()).thenReturn(null);
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    bool onboardingCompleted = true,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (onboardingCompleted) 'buildora_vendor_onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageServiceProvider.overrideWithValue(mockSecureStorage),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        socketServiceProvider.overrideWithValue(mockSocketService),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const VendorApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('VendorLoginScreen', () {
    testWidgets('validates empty login fields and prevents submission',
        (tester) async {
      await pumpApp(tester);

      expect(find.text('Vendor Login'), findsWidgets);

      final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Please enter your registered email or 10-digit mobile number.',
        ),
        findsOneWidget,
      );
      expect(find.text('Please enter your account password.'), findsOneWidget);
      verifyNever(
        () => mockAuthRepo.loginWithPassword(
          identifier: any(named: 'identifier'),
          password: any(named: 'password'),
          rememberMe: any(named: 'rememberMe'),
        ),
      );
    });

    testWidgets(
        'logs in with password, prefills approved vendor dashboard, and logs out',
        (tester) async {
      when(
        () => mockAuthRepo.loginWithPassword(
          identifier: 'vendor@buildora.in',
          password: 'Password@1',
          rememberMe: true,
        ),
      ).thenAnswer(
        (_) async => const AuthSessionResult(
          accessToken: 'jwt-valid',
          refreshToken: 'rf-valid',
          vendor: VendorSessionSummary(
            vendorId: 'vnd-apex-01',
            tenantId: 'tenant-buildora-blr',
            accountStatus: VendorAccountStatus.approved,
            rawStatus: 'APPROVED',
            businessName: 'Supreme Building Materials',
            storeName: 'Supreme Materials BLR',
            email: 'vendor@buildora.in',
            phone: '9845012345',
            isEmailVerified: true,
            isPhoneVerified: true,
          ),
        ),
      );

      await pumpApp(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'vendor@buildora.in');
      await tester.enterText(fields.at(1), 'Password@1');
      await tester.pump();

      final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      expect(find.text('Vendor Dashboard'), findsWidgets);
      expect(find.text('Supreme Materials BLR'), findsOneWidget);
      expect(find.text('vnd-apex-01'), findsOneWidget);

      final signOutBtn = find.widgetWithText(ElevatedButton, 'Sign Out');
      await tester.ensureVisible(signOutBtn);
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();

      expect(find.text('Vendor Login'), findsWidgets);
      verify(() => mockAuthRepo.logout()).called(1);
    });

    testWidgets('shows ACCOUNT_LOCKED unlock CTA and opens Forgot Password',
        (tester) async {
      when(
        () => mockAuthRepo.loginWithPassword(
          identifier: any(named: 'identifier'),
          password: any(named: 'password'),
          rememberMe: any(named: 'rememberMe'),
        ),
      ).thenThrow(
        const AppException(
          kind: AppErrorKind.accountLocked,
          statusCode: 429,
          errorCode: 'ACCOUNT_LOCKED',
          message: 'Account locked for 15 minutes.',
        ),
      );

      await pumpApp(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'vendor@buildora.in');
      await tester.enterText(fields.at(1), 'Wrong@123');
      await tester.pump();

      final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      expect(find.text('Account locked for 15 minutes.'), findsOneWidget);
      final unlockCta = find.text('Unlock via Forgot Password OTP');
      expect(unlockCta, findsOneWidget);

      await tester.ensureVisible(unlockCta);
      await tester.tap(unlockCta);
      await tester.pumpAndSettle();

      expect(find.text('Reset Password'), findsOneWidget);
    });

    testWidgets('supports OTP Login tab send and verification', (tester) async {
      when(
        () => mockAuthRepo.sendOtp(
          identifier: '9845012345',
          type: VendorOtpType.login,
        ),
      ).thenAnswer(
        (_) async => const OtpRequestResponse(
          success: true,
          message: 'OTP sent',
          cooldownSeconds: 0,
        ),
      );

      when(
        () => mockAuthRepo.loginWithOtp(
          identifier: '9845012345',
          otp: '654321',
        ),
      ).thenAnswer(
        (_) async => const AuthSessionResult(
          accessToken: 'jwt-otp',
          refreshToken: 'rf-otp',
          vendor: VendorSessionSummary(
            vendorId: 'vnd-pending-01',
            tenantId: 'tenant-buildora-blr',
            accountStatus: VendorAccountStatus.pendingReview,
            rawStatus: 'UNDER_REVIEW',
            applicationId: 'APP-BLR-999',
          ),
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.text('OTP Login'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '9845012345');
      await tester.pump();

      final sendOtpBtn = find.widgetWithText(ElevatedButton, 'Send OTP');
      await tester.ensureVisible(sendOtpBtn);
      await tester.tap(sendOtpBtn);
      await tester.pumpAndSettle();

      expect(find.text('6-Digit Verification Code'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), '654321');
      await tester.pump();

      final verifyBtn = find.widgetWithText(ElevatedButton, 'Verify and Login');
      await tester.ensureVisible(verifyBtn);
      await tester.tap(verifyBtn);
      await tester.pumpAndSettle();

      expect(find.text('Application Status'), findsOneWidget);
      expect(find.text('APP-BLR-999'), findsOneWidget);
    });

    testWidgets('opens Terms of Partnership modal sheet', (tester) async {
      await pumpApp(tester);

      final termsLink = find.text('Terms of Partnership');
      await tester.ensureVisible(termsLink);
      await tester.tap(termsLink);
      await tester.pumpAndSettle();

      expect(
        find.text('BUILDORA 60 Vendor Terms of Partnership'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Close'));
      await tester.pumpAndSettle();
    });
  });

  group('ForgotPasswordScreen', () {
    testWidgets('completes 3-step password recovery flow', (tester) async {
      when(
        () => mockAuthRepo.forgotPasswordSendOtp(
          identifier: 'vendor@buildora.in',
        ),
      ).thenAnswer(
        (_) async => const OtpRequestResponse(
          success: true,
          message: 'Sent',
          cooldownSeconds: 0,
        ),
      );
      when(
        () => mockAuthRepo.forgotPasswordReset(
          identifier: 'vendor@buildora.in',
          otp: '123456',
          newPassword: 'NewPassword@1',
          confirmPassword: 'NewPassword@1',
        ),
      ).thenAnswer((_) async => 'Password reset successfully.');

      final container = await pumpApp(tester);
      container.read(appRouterProvider).go(RoutePaths.forgotPassword);
      await tester.pumpAndSettle();

      expect(find.text('Reset Password'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'vendor@buildora.in',
      );
      await tester.pump();

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Send Verification Code'),
      );
      await tester.pumpAndSettle();

      expect(find.text('6-Digit Verification Code'), findsOneWidget);
      final resetFields = find.byType(TextFormField);
      await tester.enterText(resetFields.at(0), '123456');
      await tester.enterText(resetFields.at(1), 'NewPassword@1');
      await tester.enterText(resetFields.at(2), 'NewPassword@1');
      await tester.pump();

      final resetBtn = find.widgetWithText(ElevatedButton, 'Reset Password');
      await tester.ensureVisible(resetBtn);
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();

      expect(find.text('Password Reset Complete'), findsOneWidget);
      expect(find.text('Password reset successfully.'), findsOneWidget);
    });
  });

  group('VendorRegisterScreen', () {
    testWidgets(
        'completes Steps 1-3 with Email/Mobile OTP, Pincode lookup, and Draft Save while preserving values',
        (tester) async {
      when(
        () => mockAuthRepo.sendOtp(
          identifier: 'owner@apex.in',
          type: VendorOtpType.registrationEmail,
        ),
      ).thenAnswer(
        (_) async => const OtpRequestResponse(
          success: true,
          message: 'Sent',
          cooldownSeconds: 0,
        ),
      );
      when(
        () => mockAuthRepo.verifyOtp(
          identifier: 'owner@apex.in',
          type: VendorOtpType.registrationEmail,
          otp: '111222',
        ),
      ).thenAnswer(
        (_) async => const OtpVerifyResponse(
          success: true,
          message: 'Verified',
          isVerified: true,
        ),
      );
      when(
        () => mockAuthRepo.sendOtp(
          identifier: '9845012345',
          type: VendorOtpType.registrationMobile,
        ),
      ).thenAnswer(
        (_) async => const OtpRequestResponse(
          success: true,
          message: 'Sent',
          cooldownSeconds: 0,
        ),
      );
      when(
        () => mockAuthRepo.verifyOtp(
          identifier: '9845012345',
          type: VendorOtpType.registrationMobile,
          otp: '333444',
        ),
      ).thenAnswer(
        (_) async => const OtpVerifyResponse(
          success: true,
          message: 'Verified',
          isVerified: true,
        ),
      );

      when(() => mockAuthRepo.registerStep1(any())).thenAnswer(
        (_) async => const AuthSessionResult(
          accessToken: 'jwt-draft',
          refreshToken: 'rf-draft',
          vendor: VendorSessionSummary(
            vendorId: 'vnd-draft-1',
            tenantId: 'tenant-buildora-blr',
            accountStatus: VendorAccountStatus.draft,
            rawStatus: 'DRAFT',
            ownerName: 'Rajesh Sharma',
            email: 'owner@apex.in',
            phone: '9845012345',
            isEmailVerified: true,
            isPhoneVerified: true,
            registrationStep: 2,
          ),
        ),
      );

      when(
        () => mockAuthRepo.saveRegistrationDraft(
          any(),
          vendorId: any(named: 'vendorId'),
        ),
      ).thenAnswer(
        (_) async => const VendorSessionSummary(
          vendorId: 'vnd-draft-1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.draft,
          rawStatus: 'DRAFT',
          businessName: 'Apex Supplies Pvt Ltd',
          storeName: 'Apex Materials',
          email: 'owner@apex.in',
          phone: '9845012345',
          isEmailVerified: true,
          isPhoneVerified: true,
          registrationStep: 4,
        ),
      );

      when(() => mockAuthRepo.lookupPincode('560058')).thenAnswer(
        (_) async => const PincodeLookupResult(
          pincode: '560058',
          country: 'India',
          state: 'Karnataka',
          city: 'Bengaluru',
          district: 'Bengaluru Urban',
          localities: <String>['Peenya', 'Jalahalli'],
        ),
      );

      final container = await pumpApp(tester);
      container.read(appRouterProvider).go(RoutePaths.register);
      await tester.pumpAndSettle();

      // Step 1
      await tester.enterText(find.byType(TextFormField).at(0), 'Rajesh Sharma');
      await tester.enterText(find.byType(TextFormField).at(1), 'owner@apex.in');
      await tester.pump();

      final sendEmailOtpBtn =
          find.widgetWithText(OutlinedButton, 'Send Email OTP');
      await tester.ensureVisible(sendEmailOtpBtn);
      await tester.tap(sendEmailOtpBtn);
      await tester.pumpAndSettle();

      // Enter Email OTP (field at index 2 now appears)
      await tester.enterText(find.byType(TextFormField).at(2), '111222');
      await tester.pump();
      final verifyEmailBtn =
          find.widgetWithText(ElevatedButton, 'Verify Email Code');
      await tester.ensureVisible(verifyEmailBtn);
      await tester.tap(verifyEmailBtn);
      await tester.pumpAndSettle();
      expect(find.text('Email Verified'), findsOneWidget);

      // Mobile phone (now at index 2 after email OTP collapsed)
      await tester.enterText(find.byType(TextFormField).at(2), '9845012345');
      await tester.pump();
      final sendMobileOtpBtn =
          find.widgetWithText(OutlinedButton, 'Send Mobile OTP');
      await tester.ensureVisible(sendMobileOtpBtn);
      await tester.tap(sendMobileOtpBtn);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(3), '333444');
      await tester.pump();
      final verifyMobileBtn =
          find.widgetWithText(ElevatedButton, 'Verify Mobile Code');
      await tester.ensureVisible(verifyMobileBtn);
      await tester.tap(verifyMobileBtn);
      await tester.pumpAndSettle();
      expect(find.text('Mobile Verified'), findsOneWidget);

      // Password & Confirm Password (indexes 3 and 4)
      await tester.enterText(find.byType(TextFormField).at(3), 'Vendor@123');
      await tester.enterText(find.byType(TextFormField).at(4), 'Vendor@123');
      await tester.pump();

      final continueBtn = find.widgetWithText(
        ElevatedButton,
        'Continue to Business Details',
      );
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      // Verifies RouteGuards keeps DRAFT vendor on /register Step 2
      expect(
        find.text('Step 2 of 3 · Business Information'),
        findsOneWidget,
      );

      // Step 2 fields
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Apex Supplies Pvt Ltd',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Apex Materials',
      );
      await tester.pump();

      final dropdowns = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(dropdowns.at(0));
      await tester.tap(dropdowns.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manufacturer').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(dropdowns.at(1));
      await tester.tap(dropdowns.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Private Limited').last);
      await tester.pumpAndSettle();

      final step2NextBtn =
          find.widgetWithText(ElevatedButton, 'Save & Continue');
      await tester.ensureVisible(step2NextBtn);
      await tester.tap(step2NextBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Step 3 of 3 · Business Address & Terms'),
        findsOneWidget,
      );

      // Step 3 Pincode lookup + auto-fill
      await tester.enterText(find.byType(TextFormField).at(0), '560058');
      await tester.pumpAndSettle();
      expect(find.text('Karnataka'), findsWidgets);
      expect(find.text('Bengaluru'), findsWidgets);

      // Navigate Back to Step 2 and verify values preserved
      final backBtn = find.widgetWithText(OutlinedButton, 'Back');
      await tester.ensureVisible(backBtn);
      await tester.tap(backBtn);
      await tester.pumpAndSettle();
      expect(find.text('Apex Supplies Pvt Ltd'), findsOneWidget);

      // Forward to Step 3 again
      final saveStep2Again =
          find.widgetWithText(ElevatedButton, 'Save & Continue');
      await tester.ensureVisible(saveStep2Again);
      await tester.tap(saveStep2Again);
      await tester.pumpAndSettle();

      // Enter complete address (index 4 because locality is dropdown)
      await tester.enterText(
        find.byType(TextFormField).at(4),
        'Plot 88, 2nd Stage, Peenya Industrial Estate',
      );
      await tester.pump();

      final checkboxes = find.byType(Checkbox);
      await tester.ensureVisible(checkboxes.at(0));
      await tester.tap(checkboxes.at(0));
      await tester.ensureVisible(checkboxes.at(1));
      await tester.tap(checkboxes.at(1));
      await tester.pump();

      final saveProfileBtn = find.widgetWithText(
        ElevatedButton,
        'Save Registration Profile',
      );
      await tester.ensureVisible(saveProfileBtn);
      await tester.tap(saveProfileBtn);
      await tester.pumpAndSettle();

      expect(find.text('Application Status'), findsOneWidget);
      expect(find.text('Registration Draft Saved'), findsOneWidget);
    });
  });

  group('VendorAccountStatus gate screens', () {
    testWidgets('routes REJECTED and SUSPENDED vendors to status gate screens',
        (tester) async {
      final container = await pumpApp(tester);

      await container.read(authSessionProvider.notifier).setAuthenticatedVendor(
            const VendorSessionSummary(
              vendorId: 'vnd-rej-1',
              tenantId: 'tenant-buildora-blr',
              accountStatus: VendorAccountStatus.rejected,
              rawStatus: 'REJECTED',
              rejectionReason: 'Blurred GST certificate.',
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('Application Rejected'), findsOneWidget);
      expect(find.text('Blurred GST certificate.'), findsOneWidget);

      await container.read(authSessionProvider.notifier).setAuthenticatedVendor(
            const VendorSessionSummary(
              vendorId: 'vnd-sus-1',
              tenantId: 'tenant-buildora-blr',
              accountStatus: VendorAccountStatus.suspended,
              rawStatus: 'SUSPENDED',
              rejectionReason: 'Compliance freeze.',
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('Account Restricted'), findsOneWidget);
      expect(find.text('Compliance freeze.'), findsOneWidget);
      expect(find.textContaining('compliance@buildora.in'), findsOneWidget);
    });
  });
}
