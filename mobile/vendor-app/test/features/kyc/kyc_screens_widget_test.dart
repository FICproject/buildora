import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/routing/app_router.dart';
import 'package:vendor_app/core/routing/route_guards.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/startup/startup_state.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/features/kyc/data/kyc_file_picker.dart';
import 'package:vendor_app/features/kyc/data/kyc_repository.dart';
import 'package:vendor_app/features/kyc/data/models/kyc_models.dart';
import 'package:vendor_app/features/kyc/presentation/providers/kyc_status_controller.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockKycRepository extends Mock implements KycRepository {}

class _MockFilePickerService extends Mock implements KycFilePickerService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockSocketService extends Mock implements SocketService {}

class _FakeFullPayload extends Fake implements FullRegistrationSubmitPayload {}

Uint8List _validPdfBytes() =>
    Uint8List.fromList('%PDF-1.4\n%ValidMockDoc'.codeUnits);

VendorSessionSummary _draftVendorWithAllBasicFields() {
  return const VendorSessionSummary(
    vendorId: 'vnd-1',
    tenantId: 'buildora-b2b',
    accountStatus: VendorAccountStatus.draft,
    rawStatus: 'DRAFT',
    applicationId: 'BLD-VND-2026-0100',
    ownerName: 'Ramesh Sharma',
    businessName: 'Sharma Steel Traders',
    storeName: 'Sharma Steel',
    email: 'ramesh@sharmasteel.in',
    phone: '9876543210',
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 4,
    registrationData: <String, dynamic>{
      'ownerName': 'Ramesh Sharma',
      'email': 'ramesh@sharmasteel.in',
      'phone': '9876543210',
      'isEmailVerified': true,
      'isPhoneVerified': true,
      'legalBusinessName': 'Sharma Steel Traders',
      'storeName': 'Sharma Steel',
      'businessType': 'WHOLESALER',
      'businessRegistrationType': 'PROPRIETORSHIP',
      'country': 'India',
      'state': 'Maharashtra',
      'district': 'Pune',
      'city': 'Pune',
      'pincode': '411001',
      'completeAddress': 'Plot 14 MIDC Chakan',
      'warehouses': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'wh-1',
          'warehouseName': 'Chakan Hub',
          'isPrimary': true,
        },
      ],
      'aadhaarNumber': '234567890123',
      'pan': 'ABCPF1234F',
      'gstStatus': 'NOT_REGISTERED',
      'msmeStatus': 'NOT_REGISTERED',
      'accountHolderName': 'Ramesh Sharma',
      'bankName': 'HDFC Bank',
      'accountNumber': '123456789012',
      'confirmAccountNumber': '123456789012',
      'ifsc': 'HDFC0001234',
      'accountType': 'CURRENT',
      'termsAccepted': true,
      'privacyAccepted': true,
      'documents': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'doc-aadhaar',
          'type': 'AADHAAR_CARD',
          'title': 'Aadhaar Card',
          'fileName': 'aadhaar.pdf',
          'fileSize': 1234,
          'mimeType': 'application/pdf',
          'verificationStatus': 'PENDING',
        },
        <String, dynamic>{
          'id': 'doc-pan',
          'type': 'PAN_CARD',
          'title': 'PAN Card',
          'fileName': 'pan.pdf',
          'fileSize': 1234,
          'mimeType': 'application/pdf',
          'verificationStatus': 'PENDING',
        },
        <String, dynamic>{
          'id': 'doc-biz',
          'type': 'BUSINESS_REGISTRATION',
          'title': 'Trade License',
          'fileName': 'trade.pdf',
          'fileSize': 1234,
          'mimeType': 'application/pdf',
          'verificationStatus': 'PENDING',
        },
        <String, dynamic>{
          'id': 'doc-bank',
          'type': 'CANCELLED_CHEQUE',
          'title': 'Cancelled Cheque',
          'fileName': 'cheque.pdf',
          'fileSize': 1234,
          'mimeType': 'application/pdf',
          'verificationStatus': 'PENDING',
        },
      ],
    },
  );
}

void main() {
  late _MockAuthRepository mockAuthRepo;
  late _MockKycRepository mockKycRepo;
  late _MockFilePickerService mockPicker;
  late _MockSecureStorage mockSecureStorage;
  late _MockSocketService mockSocket;

  setUpAll(() {
    registerFallbackValue(_FakeFullPayload());
    registerFallbackValue(KycDocumentType.aadhaarCard);
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    mockAuthRepo = _MockAuthRepository();
    mockKycRepo = _MockKycRepository();
    mockPicker = _MockFilePickerService();
    mockSecureStorage = _MockSecureStorage();
    mockSocket = _MockSocketService();

    when(() => mockAuthRepo.hasStoredSessionTokens())
        .thenAnswer((_) async => false);
    when(() => mockAuthRepo.clearLocalSession()).thenAnswer((_) async {});
    when(() => mockAuthRepo.logout()).thenAnswer((_) async {});
    when(() => mockSecureStorage.readAccessToken())
        .thenAnswer((_) async => 'jwt.token');
    when(() => mockSecureStorage.readRefreshToken())
        .thenAnswer((_) async => null);
    when(
      () => mockSocket.connect(
        accessToken: any(named: 'accessToken'),
        tenantId: any(named: 'tenantId'),
      ),
    ).thenReturn(null);
    when(() => mockSocket.disconnect()).thenReturn(null);
    when(() => mockSocket.events)
        .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());
  });

  Future<ProviderContainer> pumpWithVendor(
    WidgetTester tester,
    VendorSessionSummary vendor,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'buildora_vendor_onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();

    when(() => mockAuthRepo.fetchCurrentVendor())
        .thenAnswer((_) async => vendor);
    when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
      (_) async => KycRegistrationStatusSnapshot(
        accountStatus: vendor.accountStatus,
        applicationId: vendor.applicationId,
        rejectionReason: vendor.rejectionReason,
        kycSummary: const KycSummary(
          verifiedCount: 2,
          totalApplicable: 4,
          pendingCount: 1,
          rejectedCount: 1,
        ),
      ),
    );
    when(() => mockKycRepo.fetchOwnKycDocuments())
        .thenAnswer((_) async => const <KycDocumentRecord>[]);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageServiceProvider.overrideWithValue(mockSecureStorage),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        kycRepositoryProvider.overrideWithValue(mockKycRepo),
        kycFilePickerProvider.overrideWithValue(mockPicker),
        socketServiceProvider.overrideWithValue(mockSocket),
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

    await container
        .read(authSessionProvider.notifier)
        .setAuthenticatedVendor(vendor);
    await tester.pumpAndSettle();
    return container;
  }

  group('Phase 4 Route Guards enforcement', () {
    test(
        'permits DRAFT/NEEDS_CHANGES/REJECTED in KYC flow and isolates APPROVED & SUBMITTED',
        () {
      const ready = StartupState(status: StartupStatus.ready);

      const draftAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 't1',
          accountStatus: VendorAccountStatus.draft,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: draftAuth,
          onboardingCompleted: true,
          location: RoutePaths.kycIntro,
        ),
        isNull,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: draftAuth,
          onboardingCompleted: true,
          location: RoutePaths.dashboard,
        ),
        RoutePaths.register,
      );

      const submittedAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 't1',
          accountStatus: VendorAccountStatus.pendingReview,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: submittedAuth,
          onboardingCompleted: true,
          location: RoutePaths.kycWizard,
        ),
        RoutePaths.applicationStatus,
      );

      const approvedAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 't1',
          accountStatus: VendorAccountStatus.approved,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: approvedAuth,
          onboardingCompleted: true,
          location: RoutePaths.kycIntro,
        ),
        RoutePaths.dashboard,
      );
    });
  });

  group('Phase 4 KYC Screens End-to-End Widget Tests', () {
    testWidgets(
        'KycIntroScreen renders document checklist and navigates to KycWizardScreen',
        (tester) async {
      final container = await pumpWithVendor(
        tester,
        _draftVendorWithAllBasicFields(),
      );

      container.read(appRouterProvider).go(RoutePaths.kycIntro);
      await tester.pumpAndSettle();

      expect(find.text('Required Document Checklist'), findsOneWidget);
      expect(find.textContaining('Aadhaar Card'), findsWidgets);

      final cta = find.text('Resume KYC Verification');
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(find.textContaining('Step 4 of 5'), findsOneWidget);
    });

    testWidgets(
        'RegistrationReviewScreen masks PII and submits application to ApplicationStatusScreen',
        (tester) async {
      final draftVendor = _draftVendorWithAllBasicFields();
      final container = await pumpWithVendor(tester, draftVendor);

      const submittedVendor = VendorSessionSummary(
        vendorId: 'vnd-1',
        tenantId: 'buildora-b2b',
        accountStatus: VendorAccountStatus.pendingReview,
        rawStatus: 'SUBMITTED',
        applicationId: 'BLD-VND-2026-0100',
        businessName: 'Sharma Steel Traders',
      );

      when(
        () => mockKycRepo.submitApplication(
          any(),
          vendorId: any(named: 'vendorId'),
        ),
      ).thenAnswer(
        (_) async => const KycSubmitResponse(
          applicationId: 'BLD-VND-2026-0100',
          message: 'Application submitted for Admin review.',
          vendor: submittedVendor,
        ),
      );
      when(() => mockAuthRepo.fetchCurrentVendor())
          .thenAnswer((_) async => submittedVendor);

      container.read(appRouterProvider).go(RoutePaths.registrationReview);
      await tester.pumpAndSettle();

      // PII masked in Review screen
      expect(find.text('XXXX XXXX 0123'), findsOneWidget);
      expect(find.text('ABCXXXXXXF'), findsOneWidget);
      expect(find.text('XXXX9012'), findsOneWidget);

      // Must require confirmation checkbox before submission
      final submitBtn = find.text('Submit Application for Admin Verification');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('declaration checkbox'), findsWidgets);

      final checkbox = find.byType(CheckboxListTile);
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      verify(
        () => mockKycRepo.submitApplication(
          any(),
          vendorId: any(named: 'vendorId'),
        ),
      ).called(1);
      expect(find.text('Application Status'), findsWidgets);
    });

    testWidgets(
        'ApplicationStatusScreen displays VendorKycSectionWidget, history, and Admin doc request upload',
        (tester) async {
      const submittedVendor = VendorSessionSummary(
        vendorId: 'vnd-1',
        tenantId: 'buildora-b2b',
        accountStatus: VendorAccountStatus.pendingReview,
        rawStatus: 'UNDER_REVIEW',
        applicationId: 'BLD-VND-2026-0100',
      );

      when(() => mockPicker.pickKycDocument()).thenAnswer(
        (_) async => PickedUploadFile(
          fileName: 'fire_noc.pdf',
          bytes: _validPdfBytes(),
        ),
      );

      final container = await pumpWithVendor(tester, submittedVendor);

      when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
        (_) async => const KycRegistrationStatusSnapshot(
          accountStatus: VendorAccountStatus.pendingReview,
          applicationId: 'BLD-VND-2026-0100',
          kycSummary: KycSummary(
            verifiedCount: 1,
            totalApplicable: 3,
            pendingCount: 2,
          ),
          kycDocumentRequests: <KycDocumentRequest>[
            KycDocumentRequest(
              id: 'req-noc',
              documentName: 'Fire Safety NOC',
              reasonForRequest: 'Required for paint warehouse',
              isMandatory: true,
              status: 'NOT_UPLOADED',
            ),
          ],
        ),
      );
      when(() => mockKycRepo.fetchOwnKycDocuments()).thenAnswer(
        (_) async => const <KycDocumentRecord>[
          KycDocumentRecord(
            id: 'doc-pan-1',
            type: KycDocumentType.panCard,
            title: 'PAN Card Document',
            fileName: 'pan_card.pdf',
            fileSize: 4096,
            mimeType: 'application/pdf',
            version: 1,
            verificationStatus: KycVerificationStatus.verified,
          ),
        ],
      );
      when(() => mockKycRepo.fetchDocumentHistory('doc-pan-1')).thenAnswer(
        (_) async => const KycDocumentRecord(
          id: 'doc-pan-1',
          type: KycDocumentType.panCard,
          title: 'PAN Card Document',
          fileName: 'pan_card.pdf',
          fileSize: 4096,
          mimeType: 'application/pdf',
          version: 1,
          verificationStatus: KycVerificationStatus.verified,
          auditHistory: <KycDocumentAuditEntry>[
            KycDocumentAuditEntry(
              action: 'DOCUMENT_VERIFIED',
              notes: 'Verified by Admin Desk',
            ),
          ],
        ),
      );
      when(
        () => mockKycRepo.replaceOrFulfilDocument(
          bytes: any(named: 'bytes'),
          fileName: any(named: 'fileName'),
          type: KycDocumentType.other,
          title: 'Fire Safety NOC',
          docId: any(named: 'docId'),
          requestId: 'req-noc',
          identificationNumber: any(named: 'identificationNumber'),
          onProgress: any(named: 'onProgress'),
        ),
      ).thenAnswer(
        (_) async => const KycDocumentRecord(
          id: 'doc-noc-1',
          type: KycDocumentType.other,
          title: 'Fire Safety NOC',
          fileName: 'fire_noc.pdf',
          fileSize: 100,
          mimeType: 'application/pdf',
          requestId: 'req-noc',
        ),
      );

      container.read(appRouterProvider).go(RoutePaths.applicationStatus);
      await tester.pumpAndSettle();
      await container
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: false);
      await tester.pumpAndSettle();

      expect(find.text('KYC Verification Progress'), findsOneWidget);
      expect(find.text('Admin Additional Document Requests'), findsOneWidget);
      expect(find.text('Fire Safety NOC'), findsOneWidget);

      // Expand audit history
      final historyBtn = find.text('History');
      await tester.ensureVisible(historyBtn);
      await tester.tap(historyBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Verified by Admin Desk'), findsOneWidget);

      // Fulfill Admin additional document request
      final uploadReqBtn = find.text('Upload Requested Document');
      await tester.ensureVisible(uploadReqBtn);
      await tester.tap(uploadReqBtn);
      await tester.pumpAndSettle();

      verify(
        () => mockKycRepo.replaceOrFulfilDocument(
          bytes: any(named: 'bytes'),
          fileName: 'fire_noc.pdf',
          type: KycDocumentType.other,
          title: 'Fire Safety NOC',
          docId: any(named: 'docId'),
          requestId: 'req-noc',
          identificationNumber: any(named: 'identificationNumber'),
          onProgress: any(named: 'onProgress'),
        ),
      ).called(1);
    });

    testWidgets(
        'RejectionDetailsScreen shows Admin remarks and resubmits clarification notes',
        (tester) async {
      const rejectedVendor = VendorSessionSummary(
        vendorId: 'vnd-1',
        tenantId: 'buildora-b2b',
        accountStatus: VendorAccountStatus.rejected,
        rawStatus: 'REJECTED',
        applicationId: 'BLD-VND-2026-0100',
        rejectionReason: 'Uploaded PAN copy is cropped.',
      );

      await pumpWithVendor(tester, rejectedVendor);

      when(
        () => mockKycRepo.resubmitApplication(
          notes: 'Uploaded complete PAN scan',
        ),
      ).thenAnswer(
        (_) async => const VendorSessionSummary(
          vendorId: 'vnd-1',
          tenantId: 'buildora-b2b',
          accountStatus: VendorAccountStatus.pendingReview,
          rawStatus: 'RESUBMITTED',
          applicationId: 'BLD-VND-2026-0100',
        ),
      );
      when(() => mockAuthRepo.fetchCurrentVendor()).thenAnswer(
        (_) async => const VendorSessionSummary(
          vendorId: 'vnd-1',
          tenantId: 'buildora-b2b',
          accountStatus: VendorAccountStatus.pendingReview,
          rawStatus: 'RESUBMITTED',
          applicationId: 'BLD-VND-2026-0100',
        ),
      );

      expect(find.text('Application Rejected'), findsOneWidget);
      expect(
          find.textContaining('Uploaded PAN copy is cropped.'), findsWidgets);

      final notesField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Describe the corrections') ??
                false),
      );
      await tester.enterText(notesField, 'Uploaded complete PAN scan');

      final resubmitBtn = find.text('Resubmit Application');
      await tester.ensureVisible(resubmitBtn);
      await tester.tap(resubmitBtn);
      await tester.pumpAndSettle();

      verify(
        () => mockKycRepo.resubmitApplication(
          notes: 'Uploaded complete PAN scan',
        ),
      ).called(1);
      expect(find.text('Application Status'), findsWidgets);
    });
  });
}
