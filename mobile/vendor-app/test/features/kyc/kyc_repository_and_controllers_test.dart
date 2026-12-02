import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/constants/api_endpoints.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/features/kyc/data/kyc_file_picker.dart';
import 'package:vendor_app/features/kyc/data/kyc_repository.dart';
import 'package:vendor_app/features/kyc/data/models/kyc_models.dart';
import 'package:vendor_app/features/kyc/presentation/providers/kyc_status_controller.dart';
import 'package:vendor_app/features/kyc/presentation/providers/kyc_wizard_controller.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockKycRepository extends Mock implements KycRepository {}

class _MockFilePickerService extends Mock implements KycFilePickerService {}

class _MockSocketService extends Mock implements SocketService {}

class _FakeFormData extends Fake implements FormData {}

class _FakeFullPayload extends Fake implements FullRegistrationSubmitPayload {}

Uint8List _fakePdfBytes() =>
    Uint8List.fromList('%PDF-1.4\n%ValidMockDocument'.codeUnits);

Uint8List _fakePngBytes() => Uint8List.fromList(<int>[
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
    ]);

KycDocumentRecord _sampleDoc({
  required String id,
  required KycDocumentType type,
  String title = 'Document',
  String fileName = 'doc.pdf',
  KycVerificationStatus status = KycVerificationStatus.pending,
  String? rejectionReason,
  int version = 1,
}) {
  return KycDocumentRecord(
    id: id,
    type: type,
    title: title,
    fileName: fileName,
    fileSize: 2048,
    mimeType: 'application/pdf',
    version: version,
    verificationStatus: status,
    rejectionReason: rejectionReason,
  );
}

VendorSessionSummary _draftVendor() {
  return const VendorSessionSummary(
    vendorId: 'vnd-001',
    tenantId: 'buildora-b2b',
    accountStatus: VendorAccountStatus.draft,
    rawStatus: 'DRAFT',
    applicationId: 'BLD-VND-2026-0001',
    ownerName: 'Ramesh Sharma',
    businessName: 'Sharma Steel Traders',
    storeName: 'Sharma Steel',
    email: 'ramesh@sharmasteel.in',
    phone: '9876543210',
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 3,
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
          'warehouseName': 'Chakan Primary Yard',
          'isPrimary': true,
        },
      ],
    },
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeFormData());
    registerFallbackValue(_FakeFullPayload());
    registerFallbackValue(KycDocumentType.aadhaarCard);
    registerFallbackValue(Uint8List(0));
  });

  group('RemoteKycRepository security & endpoints', () {
    late _MockApiClient mockApiClient;
    late _MockSecureStorage mockSecureStorage;
    late RemoteKycRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = PreferencesService(await SharedPreferences.getInstance());
      mockApiClient = _MockApiClient();
      mockSecureStorage = _MockSecureStorage();

      repo = RemoteKycRepository(
        apiClient: mockApiClient,
        secureStorage: mockSecureStorage,
        preferences: prefs,
        config: AppConfig.fromEnvironment(),
      );
    });

    test('rejects spoofed logo bytes and oversized documents before upload',
        () async {
      final fakeBytes = Uint8List.fromList('NOT-AN-IMAGE'.codeUnits);

      await expectLater(
        () => repo.uploadLogo(bytes: fakeBytes, fileName: 'logo.png'),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.validation,
          ),
        ),
      );

      final oversized = Uint8List(6 * 1024 * 1024);
      await expectLater(
        () => repo.uploadKycDocument(
          bytes: oversized,
          fileName: 'big.pdf',
          type: KycDocumentType.panCard,
          title: 'PAN',
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.validation,
          ),
        ),
      );

      verifyNever(
        () => mockApiClient.uploadMultipart<dynamic>(
          any(),
          formData: any(named: 'formData'),
          parser: any(named: 'parser'),
        ),
      );
    });

    test('fetches private KYC document bytes using authenticated endpoint',
        () async {
      final expectedBytes = _fakePdfBytes();
      when(
        () => mockApiClient.downloadBytes(
          ApiEndpoints.kycDocumentFile('doc-99'),
          queryParameters: <String, dynamic>{'download': 'true'},
        ),
      ).thenAnswer((_) async => expectedBytes);

      final bytes = await repo.downloadDocumentBytes('doc-99', download: true);
      expect(bytes, expectedBytes);
      verify(
        () => mockApiClient.downloadBytes(
          ApiEndpoints.kycDocumentFile('doc-99'),
          queryParameters: <String, dynamic>{'download': 'true'},
        ),
      ).called(1);
    });

    test('uploads valid PDF document and replaces/fulfils requested document',
        () async {
      when(
        () => mockApiClient.uploadMultipart<KycDocumentRecord>(
          ApiEndpoints.registrationUploadDoc,
          formData: any(named: 'formData'),
          onSendProgress: any(named: 'onSendProgress'),
          parser: any(named: 'parser'),
        ),
      ).thenAnswer(
        (_) async => _sampleDoc(
          id: 'doc-1',
          type: KycDocumentType.aadhaarCard,
          fileName: 'aadhaar.pdf',
        ),
      );

      final uploaded = await repo.uploadKycDocument(
        bytes: _fakePdfBytes(),
        fileName: 'aadhaar.pdf',
        type: KycDocumentType.aadhaarCard,
        title: 'Aadhaar Card',
      );
      expect(uploaded.id, 'doc-1');

      when(
        () => mockApiClient.uploadMultipart<KycDocumentRecord>(
          ApiEndpoints.profileReplaceKycDoc,
          formData: any(named: 'formData'),
          onSendProgress: any(named: 'onSendProgress'),
          parser: any(named: 'parser'),
        ),
      ).thenAnswer(
        (_) async => _sampleDoc(
          id: 'doc-1',
          type: KycDocumentType.aadhaarCard,
          fileName: 'aadhaar_v2.pdf',
          version: 2,
          status: KycVerificationStatus.resubmitted,
        ),
      );

      final replaced = await repo.replaceOrFulfilDocument(
        bytes: _fakePngBytes(),
        fileName: 'aadhaar_v2.png',
        type: KycDocumentType.aadhaarCard,
        title: 'Aadhaar Card',
        docId: 'doc-1',
      );
      expect(replaced.version, 2);
      expect(replaced.verificationStatus, KycVerificationStatus.resubmitted);
    });
  });

  group('KycWizardController & KycStatusController', () {
    late _MockAuthRepository mockAuthRepo;
    late _MockKycRepository mockKycRepo;
    late _MockFilePickerService mockPicker;
    late _MockSecureStorage mockSecureStorage;
    late _MockSocketService mockSocket;
    late StreamController<SocketEventEnvelope> socketStreamController;

    setUp(() {
      mockAuthRepo = _MockAuthRepository();
      mockKycRepo = _MockKycRepository();
      mockPicker = _MockFilePickerService();
      mockSecureStorage = _MockSecureStorage();
      mockSocket = _MockSocketService();
      socketStreamController =
          StreamController<SocketEventEnvelope>.broadcast();

      when(() => mockSecureStorage.readAccessToken())
          .thenAnswer((_) async => 'jwt.token');
      when(
        () => mockSocket.connect(
          accessToken: any(named: 'accessToken'),
          tenantId: any(named: 'tenantId'),
        ),
      ).thenReturn(null);
      when(() => mockSocket.events)
          .thenAnswer((_) => socketStreamController.stream);
      when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
        (_) async => const KycRegistrationStatusSnapshot(
          accountStatus: VendorAccountStatus.draft,
        ),
      );
      when(() => mockKycRepo.fetchOwnKycDocuments())
          .thenAnswer((_) async => const <KycDocumentRecord>[]);
      when(() => mockAuthRepo.fetchCurrentVendor())
          .thenAnswer((_) async => _draftVendor());
    });

    tearDown(() async {
      await socketStreamController.close();
    });

    Future<ProviderContainer> createAuthenticatedContainer([
      VendorSessionSummary? vendor,
    ]) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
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

      await container
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(vendor ?? _draftVendor());
      return container;
    }

    test(
        'prefills Phase 3 registration data and enforces conditional GST/MSME rules',
        () async {
      final container = await createAuthenticatedContainer();
      final notifier = container.read(kycWizardControllerProvider.notifier);
      await notifier.initialize(initialStep: 4, syncRemote: false);

      final initial = container.read(kycWizardControllerProvider);
      expect(initial.ownerName, 'Ramesh Sharma');
      expect(initial.legalBusinessName, 'Sharma Steel Traders');
      expect(initial.warehouses.single.warehouseName, 'Chakan Primary Yard');

      // With GST registered, GSTIN + REG-06 doc are required.
      notifier.updateAadhaarNumber('234567890123');
      notifier.updatePan('ABCPF1234F');
      final regErrors = notifier.validateStep(4);
      expect(regErrors.containsKey('gstin'), isTrue);
      expect(regErrors.containsKey('GST_CERTIFICATE'), isTrue);

      // Switching GST to NOT_REGISTERED removes GSTIN/REG-06 requirement.
      notifier.updateGstStatus(VendorGstStatus.notRegistered);
      final exemptErrors = notifier.validateStep(4);
      expect(exemptErrors.containsKey('gstin'), isFalse);
      expect(exemptErrors.containsKey('GST_CERTIFICATE'), isFalse);
      expect(exemptErrors.containsKey('AADHAAR_CARD'), isTrue);
      expect(exemptErrors.containsKey('PAN_CARD'), isTrue);
      expect(exemptErrors.containsKey('BUSINESS_REGISTRATION'), isTrue);
    });

    test(
        'supports document upload failure recovery with retry and verified protection',
        () async {
      final container = await createAuthenticatedContainer();
      final notifier = container.read(kycWizardControllerProvider.notifier);
      final picked = PickedUploadFile(
        fileName: 'aadhaar.pdf',
        bytes: _fakePdfBytes(),
      );

      when(() => mockPicker.pickKycDocument()).thenAnswer((_) async => picked);
      when(
        () => mockKycRepo.uploadKycDocument(
          bytes: any(named: 'bytes'),
          fileName: any(named: 'fileName'),
          type: KycDocumentType.aadhaarCard,
          title: any(named: 'title'),
          identificationNumber: any(named: 'identificationNumber'),
          onProgress: any(named: 'onProgress'),
        ),
      ).thenThrow(
        const AppException(
          kind: AppErrorKind.network,
          message: 'Temporary upload timeout',
        ),
      );

      await notifier.pickAndUploadDocument(KycDocumentType.aadhaarCard);
      var state = container.read(kycWizardControllerProvider);
      expect(
        state.uploadStateForKey('AADHAAR_CARD').errorMessage,
        'Temporary upload timeout',
      );

      // Retry succeeds with cached PickedUploadFile and verified doc cannot be removed
      when(
        () => mockKycRepo.uploadKycDocument(
          bytes: any(named: 'bytes'),
          fileName: any(named: 'fileName'),
          type: KycDocumentType.aadhaarCard,
          title: any(named: 'title'),
          identificationNumber: any(named: 'identificationNumber'),
          onProgress: any(named: 'onProgress'),
        ),
      ).thenAnswer(
        (_) async => _sampleDoc(
          id: 'doc-aadhaar',
          type: KycDocumentType.aadhaarCard,
          status: KycVerificationStatus.verified,
        ),
      );

      await notifier.retryDocumentUpload(KycDocumentType.aadhaarCard);
      state = container.read(kycWizardControllerProvider);
      expect(state.documentForType(KycDocumentType.aadhaarCard)?.id,
          'doc-aadhaar');

      notifier.removeDocument(KycDocumentType.aadhaarCard);
      state = container.read(kycWizardControllerProvider);
      expect(state.documentForType(KycDocumentType.aadhaarCard), isNotNull);
      expect(state.errorMessage, contains('cannot be removed'));
    });

    test(
        'KycStatusController refreshes on Socket.IO Admin KYC events and handles resubmit',
        () async {
      const submittedVendor = VendorSessionSummary(
        vendorId: 'vnd-001',
        tenantId: 'buildora-b2b',
        accountStatus: VendorAccountStatus.rejected,
        rawStatus: 'REJECTED',
        rejectionReason: 'PAN scan illegible',
      );
      final container = await createAuthenticatedContainer(submittedVendor);
      final statusNotifier =
          container.read(kycStatusControllerProvider.notifier);

      when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
        (_) async => const KycRegistrationStatusSnapshot(
          accountStatus: VendorAccountStatus.rejected,
          applicationId: 'BLD-VND-2026-0001',
          rejectionReason: 'PAN scan illegible',
          kycSummary: KycSummary(
            verifiedCount: 2,
            totalApplicable: 4,
            rejectedCount: 1,
            pendingCount: 1,
          ),
        ),
      );
      when(() => mockKycRepo.fetchOwnKycDocuments()).thenAnswer(
        (_) async => <KycDocumentRecord>[
          _sampleDoc(
            id: 'doc-pan',
            type: KycDocumentType.panCard,
            title: 'PAN Card Document',
            status: KycVerificationStatus.rejected,
            rejectionReason: 'PAN scan illegible',
          ),
        ],
      );

      await statusNotifier.refreshAll(refreshAuthProfile: false);
      expect(
        container.read(kycStatusControllerProvider).documents.single.isRejected,
        isTrue,
      );

      // Emit Socket.IO event from Admin Portal review -> triggers refreshAll
      when(() => mockKycRepo.fetchRegistrationStatus()).thenAnswer(
        (_) async => const KycRegistrationStatusSnapshot(
          accountStatus: VendorAccountStatus.approved,
          applicationId: 'BLD-VND-2026-0001',
          kycSummary: KycSummary(
            verifiedCount: 4,
            totalApplicable: 4,
            isFullyVerified: true,
          ),
        ),
      );

      socketStreamController.add(
        SocketEventEnvelope(
          eventName: SocketEvents.vendorApplicationApproved,
          payload: const <String, dynamic>{},
          receivedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        container.read(kycStatusControllerProvider).snapshot?.accountStatus,
        VendorAccountStatus.approved,
      );

      // Resubmit flow
      when(() => mockKycRepo.resubmitApplication(notes: 'Uploaded clearer PAN'))
          .thenAnswer(
        (_) async => const VendorSessionSummary(
          vendorId: 'vnd-001',
          tenantId: 'buildora-b2b',
          accountStatus: VendorAccountStatus.pendingReview,
          rawStatus: 'SUBMITTED',
        ),
      );
      final ok = await statusNotifier.resubmitApplication(
        notes: 'Uploaded clearer PAN',
      );
      expect(ok, isTrue);
    });
  });
}
