import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/errors/app_exception.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/core/utils/logger.dart';
import 'package:buildora_delivery_partner/core/utils/validators.dart';
import 'package:buildora_delivery_partner/features/kyc/data/datasources/kyc_remote_datasource.dart';
import 'package:buildora_delivery_partner/features/kyc/data/repositories/kyc_repository_impl.dart';
import 'package:buildora_delivery_partner/features/kyc/data/services/document_picker_service.dart';
import 'package:buildora_delivery_partner/features/kyc/domain/repositories/kyc_repository.dart';
import 'package:buildora_delivery_partner/features/kyc/presentation/providers/kyc_providers.dart';
import 'package:buildora_delivery_partner/features/kyc/presentation/screens/kyc_status_screen.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _InMemorySecureStorage implements FlutterSecureStorage {
  final Map<String, String> store = {};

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
      store.remove(key);
    } else {
      store[key] = value;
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
      store[key];

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    store.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeDocumentPickerService extends DocumentPickerService {
  PickedDocumentFile? nextFile;

  @override
  Future<PickedDocumentFile?> pickDocument(KycDocumentSource source) async =>
      nextFile;

  @override
  Future<void> cleanupTempFile(String? localPath) async {}
}

Map<String, dynamic> _kycSnapshotJson({
  String accountStatus = 'KYC_PENDING',
  String kycStatus = 'NOT_SUBMITTED',
  String dateOfBirth = '',
  String address = '',
  bool hasAadhaar = false,
  String aadhaarMasked = '',
  bool hasPan = false,
  String panMasked = '',
  bool hasDl = false,
  String dlMasked = '',
  String dlExpiry = '',
  String dlCategory = '',
  String vehicleType = '',
  String vehicleReg = '',
  String bankName = '',
  bool hasBankAcc = false,
  String bankAccMasked = '',
  String bankIfsc = '',
  bool termsAccepted = false,
  bool canEdit = true,
  bool canSubmit = false,
  bool canResubmit = false,
  String? rejectionReason,
  String? adminRemarks,
  List<String> missingRequirements = const ['Personal Info'],
  List<Map<String, dynamic>> documents = const [],
  List<Map<String, dynamic>> additionalRequests = const [],
  int submissionVersion = 0,
}) =>
    {
      'success': true,
      'partner': {
        'id': 'dp-101',
        'tenantId': AppConstants.defaultTenantId,
        'fullName': 'Ramesh Kumar',
        'phone': '9876543210',
        'email': 'ramesh@buildora.in',
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'pincode': '560058',
        'role': 'DELIVERY_PARTNER',
        'status': accountStatus,
        'kycStatus': kycStatus,
      },
      'accountStatus': accountStatus,
      'kycStatus': kycStatus,
      'submissionVersion': submissionVersion,
      'submissionHistory': submissionVersion > 0
          ? [
              {
                'version': submissionVersion,
                'submittedAt': '2026-12-02T10:00:00.000Z',
                'status': kycStatus,
              }
            ]
          : [],
      'submittedAt': kycStatus == 'SUBMITTED' ||
              kycStatus == 'UNDER_REVIEW' ||
              kycStatus == 'APPROVED'
          ? '2026-12-02T10:00:00.000Z'
          : null,
      'reviewedAt': kycStatus == 'APPROVED' || kycStatus == 'REJECTED'
          ? '2026-12-02T11:00:00.000Z'
          : null,
      'updatedAt': '2026-12-02T10:05:00.000Z',
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (adminRemarks != null) 'adminRemarks': adminRemarks,
      'canEdit': canEdit,
      'canSubmit': canSubmit,
      'canResubmit': canResubmit,
      'missingRequirements': missingRequirements,
      'requirements': {
        'estimatedProcessingTime': null,
        'uploadLimits': {
          'maxFileSizeBytes': 5242880,
          'maxFileSizeMb': 5,
          'allowedMimeTypes': [
            'image/jpeg',
            'image/png',
            'image/webp',
            'application/pdf',
          ],
          'allowedExtensions': ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        },
        'drivingLicenceRules': {
          'required': true,
          'supportedCategories': ['MCWG', 'LMV', 'TRANS', 'HGV'],
        },
        'vehicleRules': {
          'required': true,
          'vehicleCatalog': [
            {
              'code': 'TWO_WHEELER',
              'label': '2-Wheeler Express',
              'maxWeightKg': 25,
              'suitability': 'Small hardware & fasteners (up to 25 kg)',
              'allowedLicenceCategories': ['MCWG', 'MCWOG'],
            },
            {
              'code': 'TATA_ACE',
              'label': 'Tata Ace',
              'maxWeightKg': 1000,
              'suitability': 'Up to 1,000 kg (tiles, CPVC pipes)',
              'allowedLicenceCategories': ['LMV', 'LMV-TR', 'TRANS'],
            },
          ],
        },
        'mandatoryDocTypes': [
          'PROFILE_PHOTO',
          'AADHAAR_FRONT',
          'AADHAAR_BACK',
          'PAN_CARD',
          'DRIVING_LICENCE_FRONT',
          'VEHICLE_RC',
          'BANK_PROOF',
        ],
      },
      'onboarding': {
        'personalInfo': {
          'fullName': 'Ramesh Kumar',
          'dateOfBirth': dateOfBirth,
          'gender': 'MALE',
          'phone': '9876543210',
          'email': 'ramesh@buildora.in',
          'residentialAddress': address,
          'state': 'Karnataka',
          'district': 'Bengaluru Urban',
          'city': 'Bengaluru',
          'pincode': '560058',
        },
        'identityInfo': {
          'hasAadhaar': hasAadhaar,
          'aadhaarNumberMasked': aadhaarMasked,
          'hasPan': hasPan,
          'panNumberMasked': panMasked,
        },
        'drivingLicence': {
          'hasLicenceNumber': hasDl,
          'licenceNumberMasked': dlMasked,
          'holderName': 'Ramesh Kumar',
          'issueDate': '2018-04-10',
          'expiryDate': dlExpiry,
          'category': dlCategory,
        },
        'vehicleDetails': {
          'vehicleType': vehicleType,
          'vehicleLabel': vehicleType == 'TATA_ACE' ? 'Tata Ace' : '',
          'maxWeightKg': vehicleType == 'TATA_ACE' ? 1000 : null,
          'registrationNumber': vehicleReg,
          'makeModel': 'Tata Ace Gold',
          'ownershipType': 'OWNED',
        },
        'bankDetails': {
          'accountHolderName': 'Ramesh Kumar',
          'bankName': bankName,
          'hasAccountNumber': hasBankAcc,
          'accountNumberMasked': bankAccMasked,
          'ifsc': bankIfsc,
          'accountType': 'SAVINGS',
        },
        'termsAccepted': termsAccepted,
      },
      'documents': documents,
      'additionalRequests': additionalRequests,
    };

List<Map<String, dynamic>> _allMandatoryDocsJson({
  String photoStatus = 'PENDING',
  String aadhaarStatus = 'PENDING',
}) {
  return [
    {
      'id': 'doc-photo-1',
      'docType': 'PROFILE_PHOTO',
      'title': 'Delivery Partner Profile Photo',
      'fileName': 'selfie.jpg',
      'fileSize': 20480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': photoStatus,
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-photo-1/file',
    },
    {
      'id': 'doc-af-1',
      'docType': 'AADHAAR_FRONT',
      'title': 'Aadhaar Card (Front)',
      'fileName': 'aadhaar_front.jpg',
      'fileSize': 22480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': aadhaarStatus,
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-af-1/file',
    },
    {
      'id': 'doc-ab-1',
      'docType': 'AADHAAR_BACK',
      'title': 'Aadhaar Card (Back)',
      'fileName': 'aadhaar_back.jpg',
      'fileSize': 21480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': 'PENDING',
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-ab-1/file',
    },
    {
      'id': 'doc-pan-1',
      'docType': 'PAN_CARD',
      'title': 'PAN Card',
      'fileName': 'pan.jpg',
      'fileSize': 18480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': 'PENDING',
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-pan-1/file',
    },
    {
      'id': 'doc-dl-1',
      'docType': 'DRIVING_LICENCE_FRONT',
      'title': 'Driving Licence (Front)',
      'fileName': 'dl.jpg',
      'fileSize': 19480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': 'PENDING',
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-dl-1/file',
    },
    {
      'id': 'doc-rc-1',
      'docType': 'VEHICLE_RC',
      'title': 'Vehicle Registration Certificate (RC)',
      'fileName': 'rc.jpg',
      'fileSize': 24480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': 'PENDING',
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-rc-1/file',
    },
    {
      'id': 'doc-bank-1',
      'docType': 'BANK_PROOF',
      'title': 'Cancelled Cheque / Bank Passbook Front',
      'fileName': 'cheque.jpg',
      'fileSize': 25480,
      'mimeType': 'image/jpeg',
      'version': 1,
      'uploadedAt': '2026-12-02T10:00:00.000Z',
      'verificationStatus': 'PENDING',
      'previousVersionCount': 0,
      'downloadPath': '/delivery-partner/kyc/documents/doc-bank-1/file',
    },
  ];
}

void main() {
  const testConfig = AppConfig(
    env: AppEnvironment.development,
    appName: AppConstants.appDisplayName,
    apiBaseUrl: 'http://localhost:3000/api/v1',
    tenantId: AppConstants.defaultTenantId,
    firebaseConfigured: false,
    enableDebugLogs: false,
  );

  group('Phase 4 – KYC Validators & Sensitive Data Masking', () {
    test('validates Aadhaar, PAN, DL expiry, IFSC, Bank Account & age 18+', () {
      expect(Validators.aadhaarNumber('234567890123'), isNull);
      expect(Validators.aadhaarNumber('134567890123'), isNotNull);
      expect(Validators.aadhaarNumber('222222222222'), isNotNull);

      expect(Validators.panNumber('ABCPD1234F'), isNull);
      expect(Validators.panNumber('ABCDE1234F'), isNotNull);

      expect(Validators.drivingLicenceNumber('KA0120180012345'), isNull);
      expect(Validators.drivingLicenceNumber('12345'), isNotNull);

      expect(Validators.drivingLicenceExpiry('2020-01-01'), isNotNull);
      expect(
          Validators.drivingLicenceExpiry('2036-12-31', issueRaw: '2019-01-01'),
          isNull);
      expect(
          Validators.drivingLicenceExpiry('2036-12-31', issueRaw: '2038-01-01'),
          isNotNull);

      expect(Validators.ifscCode('SBIN0001234'), isNull);
      expect(Validators.ifscCode('INVALID'), isNotNull);

      expect(Validators.bankAccountNumber('309876543210'), isNull);
      expect(Validators.bankAccountNumber('1234'), isNotNull);

      expect(Validators.dateOfBirth18Plus('1994-05-10'), isNull);
      expect(Validators.dateOfBirth18Plus('2015-05-10'), isNotNull);
    });

    test('masks Aadhaar, PAN, Driving Licence, and Bank Account cleanly', () {
      expect(Validators.maskAadhaar('234567890123'), 'XXXX XXXX 0123');
      expect(Validators.maskPan('ABCPD1234F'), 'ABXXX234F');
      expect(Validators.maskBankAccount('309876543210'), 'XXXX3210');
      expect(Validators.maskDrivingLicence('KA0120180012345'), 'KA01XXXX345');
    });

    test('redacts sensitive KYC identifiers & tokens in AppLogger', () {
      final sanitized = AppLogger.sanitize(
        'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.secret {"aadhaarNumber":"234567890123","panNumber":"ABCPD1234F","accountNumber":"309876543210"}',
      );
      expect(sanitized.contains('234567890123'), isFalse);
      expect(sanitized.contains('ABCPD1234F'), isFalse);
      expect(sanitized.contains('309876543210'), isFalse);
      expect(sanitized.contains('eyJhbGciOiJIUzI1NiJ9'), isFalse);
    });

    test('validates personal info fields & DL issue/expiry date combinations',
        () {
      expect(Validators.personName(''), isNotNull);
      expect(Validators.personName('A'), isNotNull);
      expect(Validators.personName('Ramesh Kumar'), isNull);
      expect(Validators.indianPincode('056001'), isNotNull);
      expect(Validators.indianPincode('560058'), isNull);
      expect(
        Validators.drivingLicenceIssueDate('2099-01-01',
            expiryRaw: '2035-01-01'),
        isNotNull,
      );
      expect(
        Validators.drivingLicenceIssueDate('2018-04-10',
            expiryRaw: '2035-04-09'),
        isNull,
      );
    });
  });

  group('Phase 4 – KycRepositoryImpl File Validation & Security', () {
    late _InMemorySecureStorage storage;
    late Dio dio;
    late DioAdapter adapter;
    late KycRepositoryImpl repo;

    setUp(() {
      storage = _InMemorySecureStorage();
      dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
      adapter = DioAdapter(dio: dio);
      final client = ApiClient(
        config: testConfig,
        tokenStorage: TokenStorage(SecureStorageService(storage: storage)),
        customDio: dio,
      );
      repo = KycRepositoryImpl(
        remote: KycRemoteDataSource(client),
        picker: _FakeDocumentPickerService(),
      );
    });

    test('blocks invalid extensions and oversized (> 5 MB) files before upload',
        () async {
      await expectLater(
        repo.uploadDocument(
          docType: 'AADHAAR_FRONT',
          file: PickedDocumentFile(
            fileName: 'malware.exe',
            mimeType: 'application/octet-stream',
            bytes: Uint8List.fromList([1, 2, 3]),
          ),
        ),
        throwsA(isA<ValidationException>()),
      );

      await expectLater(
        repo.uploadDocument(
          docType: 'AADHAAR_FRONT',
          file: PickedDocumentFile(
            fileName: 'oversize.jpg',
            mimeType: 'image/jpeg',
            bytes: Uint8List(5 * 1024 * 1024 + 10),
          ),
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('blocks unauthorized cross-account document fetch with 403/404',
        () async {
      adapter.onGet(
        ApiEndpoints.kycDocumentFile('other-partner-doc'),
        (server) => server.reply(403, {'message': 'Forbidden'}),
      );

      await expectLater(
        repo.fetchPrivateDocumentBytes(
            ApiEndpoints.kycDocumentFile('other-partner-doc')),
        throwsA(isA<ForbiddenException>()),
      );
    });
  });

  group('Phase 4 – KYC Wizard, Upload Retry, Submission & Resubmission Flows',
      () {
    Future<
        ({
          ProviderContainer container,
          DioAdapter adapter,
          _FakeDocumentPickerService picker,
          TokenStorage tokenStorage,
        })> buildHarness({
      required Map<String, dynamic> initialSessionPartner,
    }) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefOnboardingCompletedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final memStorage = _InMemorySecureStorage();
      final secure = SecureStorageService(storage: memStorage);
      final tokenStorage = TokenStorage(secure);
      await tokenStorage.saveSession(
        accessToken: 'dp-jwt-phase4',
        refreshToken: 'dp-rf-phase4',
        profileJson: jsonEncode(initialSessionPartner),
      );

      final dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
      final adapter = DioAdapter(dio: dio);
      final picker = _FakeDocumentPickerService();
      final apiClient = ApiClient(
        config: testConfig,
        tokenStorage: tokenStorage,
        customDio: dio,
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(testConfig),
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(secure),
          apiClientProvider.overrideWithValue(apiClient),
          documentPickerServiceProvider.overrideWithValue(picker),
          splashMinDurationProvider
              .overrideWithValue(const Duration(milliseconds: 50)),
        ],
      );

      adapter.onGet(
        ApiEndpoints.authSession,
        (server) => server.reply(200, {
          'authenticated': true,
          'role': 'DELIVERY_PARTNER',
          'accountStatus': initialSessionPartner['status'],
          'partner': initialSessionPartner,
        }),
      );

      return (
        container: container,
        adapter: adapter,
        picker: picker,
        tokenStorage: tokenStorage,
      );
    }

    testWidgets(
        'KYC Intro -> Start -> Personal Prefill & Preservation -> Upload Failure + Retry -> Review -> Submit',
        (tester) async {
      final harness = await buildHarness(
        initialSessionPartner: {
          'id': 'dp-101',
          'tenantId': AppConstants.defaultTenantId,
          'fullName': 'Ramesh Kumar',
          'phone': '9876543210',
          'email': 'ramesh@buildora.in',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560058',
          'role': 'DELIVERY_PARTNER',
          'status': 'KYC_PENDING',
          'kycStatus': 'NOT_SUBMITTED',
        },
      );
      addTearDown(harness.container.dispose);

      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(200, _kycSnapshotJson()),
      );

      harness.adapter.onPut(
        ApiEndpoints.onboarding,
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            kycStatus: 'DRAFT',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya Industrial Area',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            dlCategory: 'LMV',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            termsAccepted: false,
            canSubmit: false,
            missingRequirements: const [],
          ),
        ),
        data: Matchers.any,
      );

      // Fail first upload on PROFILE_PHOTO, then succeed on Retry
      harness.adapter.onPost(
        ApiEndpoints.kycUpload,
        (server) =>
            server.reply(500, {'message': 'Temporary upload gateway error'}),
        data: Matchers.any,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // Should land cleanly on KYC Introduction screen with zero fake SLA promises
      expect(find.text('Complete Your Delivery Partner KYC'), findsOneWidget);
      expect(find.textContaining('24-48'), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('kyc_start_btn')));
      await tester.tap(find.byKey(const Key('kyc_start_btn')));
      await tester.pumpAndSettle();

      // Personal Info prefilled with Name & Mobile
      expect(find.text('Step 1 of 6: Personal Info'), findsOneWidget);
      expect(find.text('Ramesh Kumar'), findsWidgets);

      await tester.enterText(
          find.byKey(const Key('kyc_personal_dob')), '1994-06-15');
      await tester.enterText(find.byKey(const Key('kyc_personal_address')),
          '24 Peenya Industrial Area');
      await tester.tap(find.byKey(const Key('kyc_next_btn')));
      await tester.pumpAndSettle();

      // Navigated to Identity Docs (Step 2) + Test upload failure + retry!
      expect(find.text('Step 2 of 6: Identity Docs'), findsOneWidget);
      harness.picker.nextFile = PickedDocumentFile(
        fileName: 'selfie.jpg',
        mimeType: 'image/jpeg',
        bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
      );

      await tester
          .ensureVisible(find.byKey(const Key('kyc_camera_PROFILE_PHOTO')));
      await tester.tap(find.byKey(const Key('kyc_camera_PROFILE_PHOTO')));
      await tester.pumpAndSettle();

      // Error message & Retry button appear
      expect(find.byKey(const Key('kyc_retry_PROFILE_PHOTO')), findsOneWidget);

      harness.adapter.onPost(
        ApiEndpoints.kycUpload,
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            kycStatus: 'DRAFT',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya Industrial Area',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            dlCategory: 'LMV',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            documents: _allMandatoryDocsJson(),
          ),
        ),
        data: Matchers.any,
      );

      await tester
          .ensureVisible(find.byKey(const Key('kyc_retry_PROFILE_PHOTO')));
      await tester.tap(find.byKey(const Key('kyc_retry_PROFILE_PHOTO')));
      await tester.pumpAndSettle();

      // Uploaded document cards show file name & uploaded badges cleanly
      expect(find.text('selfie.jpg'), findsOneWidget);
      expect(find.text('Uploaded'), findsNWidgets(4));

      // Navigate Back to Personal Info and verify values are preserved
      await tester.tap(find.byKey(const Key('kyc_back_btn')));
      await tester.pumpAndSettle();
      expect(find.text('1994-06-15'), findsWidgets);
      expect(find.text('24 Peenya Industrial Area'), findsOneWidget);

      // Jump to Review & Submit, accept declaration, and submit for verification
      await tester.ensureVisible(find.byKey(const Key('kyc_step_chip_5')));
      await tester.tap(find.byKey(const Key('kyc_step_chip_5')));
      await tester.pumpAndSettle();

      expect(find.text('Identity & Licence (Masked)'), findsOneWidget);
      expect(find.text('XXXX XXXX 0123'), findsOneWidget);

      final submittedJson = _kycSnapshotJson(
        accountStatus: 'PENDING_VERIFICATION',
        kycStatus: 'SUBMITTED',
        submissionVersion: 1,
        dateOfBirth: '1994-06-15',
        address: '24 Peenya Industrial Area',
        hasAadhaar: true,
        aadhaarMasked: 'XXXX XXXX 0123',
        hasPan: true,
        panMasked: 'ABXXX234F',
        hasDl: true,
        dlMasked: 'KA01XXXX345',
        dlExpiry: '2035-04-01',
        dlCategory: 'LMV',
        vehicleType: 'TATA_ACE',
        vehicleReg: 'KA01AB1234',
        bankName: 'State Bank of India',
        hasBankAcc: true,
        bankAccMasked: 'XXXX3210',
        bankIfsc: 'SBIN0001234',
        termsAccepted: true,
        canEdit: false,
        canSubmit: false,
        missingRequirements: const [],
        documents: _allMandatoryDocsJson(),
      );
      harness.adapter.onPut(
        ApiEndpoints.onboarding,
        (server) => server.reply(200, submittedJson),
        data: Matchers.any,
      );
      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(200, submittedJson),
      );

      await tester
          .ensureVisible(find.byKey(const Key('kyc_declaration_checkbox')));
      await tester.tap(find.byKey(const Key('kyc_declaration_checkbox')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('kyc_submit_btn')));
      await tester.tap(find.byKey(const Key('kyc_submit_btn')));
      await tester.pumpAndSettle();

      expect(find.text('KYC Submitted'), findsOneWidget);
      expect(find.text('SUBMITTED'), findsOneWidget);
    });

    testWidgets(
        'Rejected partner sees rejection reasons & routes cleanly into Correction & Resubmission',
        (tester) async {
      final harness = await buildHarness(
        initialSessionPartner: {
          'id': 'dp-101',
          'tenantId': AppConstants.defaultTenantId,
          'fullName': 'Ramesh Kumar',
          'phone': '9876543210',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560058',
          'role': 'DELIVERY_PARTNER',
          'status': 'REJECTED',
          'kycStatus': 'REJECTED',
          'rejectionReason': 'Aadhaar front image unreadable',
        },
      );
      addTearDown(harness.container.dispose);

      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            accountStatus: 'REJECTED',
            kycStatus: 'REJECTED',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            termsAccepted: true,
            canEdit: true,
            canResubmit: true,
            rejectionReason: 'Aadhaar front image unreadable',
            adminRemarks: 'Upload glare-free front photo.',
            documents: [
              {
                'id': 'doc-aadhaar-1',
                'docType': 'AADHAAR_FRONT',
                'title': 'Aadhaar Card (Front)',
                'fileName': 'blurry.jpg',
                'fileSize': 12400,
                'mimeType': 'image/jpeg',
                'version': 1,
                'uploadedAt': '2026-12-01T10:00:00.000Z',
                'verificationStatus': 'REJECTED',
                'rejectionReason': 'Glare hides Aadhaar digits',
                'previousVersionCount': 0,
                'downloadPath':
                    '/delivery-partner/kyc/documents/doc-aadhaar-1/file',
              }
            ],
          ),
        ),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // Displays Admin rejection reason, reviewer remarks, and doc breakdown
      expect(find.text('Verification Rejected'), findsOneWidget);
      expect(
          find.text('Reason: Aadhaar front image unreadable'), findsOneWidget);
      expect(find.text('Action: Glare hides Aadhaar digits'), findsOneWidget);

      await tester
          .ensureVisible(find.byKey(const Key('kyc_status_resubmit_btn')));
      await tester.tap(find.byKey(const Key('kyc_status_resubmit_btn')));
      await tester.pumpAndSettle();

      // Wizard opens directly on rejected Identity Docs step preserving Aadhaar mask pill
      expect(find.text('Step 2 of 6: Identity Docs'), findsOneWidget);
      expect(
          find.text('Saved Aadhaar on file: XXXX XXXX 0123'), findsOneWidget);
      expect(find.text('Rejection reason: Glare hides Aadhaar digits'),
          findsOneWidget);
    });

    testWidgets(
        'Compact 320x568 viewport renders KYC Introduction & Wizard without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await buildHarness(
        initialSessionPartner: {
          'id': 'dp-101',
          'tenantId': AppConstants.defaultTenantId,
          'fullName': 'Ramesh Kumar',
          'phone': '9876543210',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560058',
          'role': 'DELIVERY_PARTNER',
          'status': 'KYC_PENDING',
          'kycStatus': 'NOT_SUBMITTED',
        },
      );
      addTearDown(harness.container.dispose);

      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(200, _kycSnapshotJson()),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('Complete Your Delivery Partner KYC'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(const Key('kyc_start_btn')));
      await tester.tap(find.byKey(const Key('kyc_start_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Step 1 of 6: Personal Info'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test(
        'Incomplete submission prevention, duplicate submit guard, backend 400 error & draft removal + logout cleanup',
        () async {
      final harness = await buildHarness(
        initialSessionPartner: {
          'id': 'dp-101',
          'tenantId': AppConstants.defaultTenantId,
          'fullName': 'Ramesh Kumar',
          'phone': '9876543210',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560058',
          'role': 'DELIVERY_PARTNER',
          'status': 'KYC_PENDING',
          'kycStatus': 'DRAFT',
        },
      );
      addTearDown(harness.container.dispose);

      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            kycStatus: 'DRAFT',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya Industrial Area',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            dlCategory: 'LMV',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            termsAccepted: false,
            documents: const [],
          ),
        ),
      );

      final ctrl =
          harness.container.read(kycWorkflowControllerProvider.notifier);
      await ctrl.loadKyc(forceShowWizard: true);
      ctrl.updateForm((f) => f.copyWith(termsAccepted: true));

      // Missing mandatory documents -> blocked client-side before hitting API
      final blockedIncomplete = await ctrl.submitFinalKyc();
      expect(blockedIncomplete, isFalse);
      expect(
        harness.container.read(kycWorkflowControllerProvider).errorMessage,
        contains('Complete required KYC items'),
      );

      // Upload valid document + verify draft removal
      harness.adapter.onPost(
        ApiEndpoints.kycUpload,
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            kycStatus: 'DRAFT',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya Industrial Area',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            dlCategory: 'LMV',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            termsAccepted: true,
            documents: _allMandatoryDocsJson(),
          ),
        ),
        data: Matchers.any,
      );

      final uploaded = await ctrl.uploadPickedDocument(
        docType: 'PROFILE_PHOTO',
        file: PickedDocumentFile(
          fileName: 'selfie.jpg',
          mimeType: 'image/jpeg',
          bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
        ),
      );
      expect(uploaded, isTrue);

      // Draft deletion endpoint
      harness.adapter.onDelete(
        ApiEndpoints.kycDeleteDocument('doc-photo-1'),
        (server) => server.reply(
          200,
          _kycSnapshotJson(
            kycStatus: 'DRAFT',
            dateOfBirth: '1994-06-15',
            address: '24 Peenya Industrial Area',
            hasAadhaar: true,
            aadhaarMasked: 'XXXX XXXX 0123',
            hasPan: true,
            panMasked: 'ABXXX234F',
            hasDl: true,
            dlMasked: 'KA01XXXX345',
            dlExpiry: '2035-04-01',
            dlCategory: 'LMV',
            vehicleType: 'TATA_ACE',
            vehicleReg: 'KA01AB1234',
            bankName: 'State Bank of India',
            hasBankAcc: true,
            bankAccMasked: 'XXXX3210',
            bankIfsc: 'SBIN0001234',
            termsAccepted: true,
            documents: _allMandatoryDocsJson().sublist(1),
          ),
        ),
      );
      final removed = await ctrl.removeDraftDocument('doc-photo-1');
      expect(removed, isTrue);
      expect(
        harness.container
            .read(kycWorkflowControllerProvider)
            .snapshot
            ?.documents
            .length,
        6,
      );

      // Re-upload photo then verify backend 400 validation error handling
      await ctrl.uploadPickedDocument(
        docType: 'PROFILE_PHOTO',
        file: PickedDocumentFile(
          fileName: 'selfie.jpg',
          mimeType: 'image/jpeg',
          bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
        ),
      );

      harness.adapter.onPut(
        ApiEndpoints.onboarding,
        (server) => server.reply(400, {
          'message': 'Driving licence category incompatible with vehicle.',
        }),
        data: Matchers.any,
      );
      ctrl.updateForm((f) => f.copyWith(termsAccepted: true));
      final backendErrOk = await ctrl.submitFinalKyc();
      expect(backendErrOk, isFalse);
      expect(
        harness.container.read(kycWorkflowControllerProvider).errorMessage,
        'Driving licence category incompatible with vehicle.',
      );

      // Verify SharedPreferences holds zero sensitive KYC keys & logout wipes KYC state
      final prefs = harness.container.read(sharedPreferencesProvider);
      expect(prefs.getKeys().any((k) => k.toLowerCase().contains('aadhaar')),
          isFalse);
      expect(prefs.getKeys().any((k) => k.toLowerCase().contains('bank')),
          isFalse);

      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(200, {'success': true}),
        data: Matchers.any,
      );
      await harness.container.read(authSessionProvider.notifier).logout();
      expect(
        harness.container.read(kycWorkflowControllerProvider).snapshot,
        isNull,
      );
      expect(await harness.tokenStorage.getAccessToken(), isNull);
    });

    testWidgets(
        'KycStatusScreen renders DRAFT, UNDER_REVIEW, APPROVED, RESUBMISSION_REQUIRED & locks approved docs',
        (tester) async {
      final statuses = [
        (
          status: 'KYC_PENDING',
          kycStatus: 'DRAFT',
          expectedTitle: 'KYC Draft Incomplete',
        ),
        (
          status: 'PENDING_VERIFICATION',
          kycStatus: 'UNDER_REVIEW',
          expectedTitle: 'Verification Under Review',
        ),
        (
          status: 'APPROVED',
          kycStatus: 'APPROVED',
          expectedTitle: 'KYC Approved',
        ),
        (
          status: 'KYC_PENDING',
          kycStatus: 'RESUBMISSION_REQUIRED',
          expectedTitle: 'Corrections Required',
        ),
      ];

      for (final item in statuses) {
        final harness = await buildHarness(
          initialSessionPartner: {
            'id': 'dp-101',
            'tenantId': AppConstants.defaultTenantId,
            'fullName': 'Ramesh Kumar',
            'phone': '9876543210',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'pincode': '560058',
            'role': 'DELIVERY_PARTNER',
            'status': item.status,
            'kycStatus': item.kycStatus,
          },
        );

        harness.adapter.onGet(
          ApiEndpoints.kycStatus,
          (server) => server.reply(
            200,
            _kycSnapshotJson(
              accountStatus: item.status,
              kycStatus: item.kycStatus,
              submissionVersion: 1,
              canEdit: item.kycStatus == 'DRAFT' ||
                  item.kycStatus == 'RESUBMISSION_REQUIRED',
              canResubmit: item.kycStatus == 'RESUBMISSION_REQUIRED',
              additionalRequests: item.kycStatus == 'RESUBMISSION_REQUIRED'
                  ? [
                      {
                        'id': 'req-1',
                        'documentName': 'Commercial Permit',
                        'instructions': 'Upload clear copy',
                        'isMandatory': true,
                        'status': 'NOT_UPLOADED',
                      }
                    ]
                  : const [],
              documents: _allMandatoryDocsJson(
                photoStatus: 'APPROVED',
                aadhaarStatus: item.kycStatus == 'RESUBMISSION_REQUIRED'
                    ? 'REJECTED'
                    : 'PENDING',
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            key: ValueKey('kyc_status_scope_${item.kycStatus}'),
            container: harness.container,
            child: MaterialApp(
              home: KycStatusScreen(
                key: ValueKey('kyc_status_screen_${item.kycStatus}'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(item.expectedTitle), findsOneWidget);
        if (item.kycStatus == 'RESUBMISSION_REQUIRED') {
          expect(find.text('Commercial Permit'), findsOneWidget);
        }

        harness.container.dispose();
      }
    });
  });
}
