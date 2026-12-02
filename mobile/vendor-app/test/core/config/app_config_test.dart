import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/constants/app_constants.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/storage/file_upload_models.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  group('AppEnvironment', () {
    test('parses aliases case-insensitively and defaults to development', () {
      expect(AppEnvironment.fromString('dev'), AppEnvironment.development);
      expect(
          AppEnvironment.fromString('DEVELOPMENT'), AppEnvironment.development);
      expect(AppEnvironment.fromString('stage'), AppEnvironment.staging);
      expect(AppEnvironment.fromString('staging'), AppEnvironment.staging);
      expect(AppEnvironment.fromString('prod'), AppEnvironment.production);
      expect(
          AppEnvironment.fromString('production'), AppEnvironment.production);
      expect(AppEnvironment.fromString('unknown'), AppEnvironment.development);
    });
  });

  group('AppConfig', () {
    test('derives socket origin correctly from versioned API base URL', () {
      expect(
        AppConfig.deriveOriginFromApiBaseUrl('http://10.0.2.2:3000/api/v1'),
        'http://10.0.2.2:3000',
      );
      expect(
        AppConfig.deriveOriginFromApiBaseUrl(
            'https://buildora-vl8k.onrender.com/api/v1/'),
        'https://buildora-vl8k.onrender.com',
      );
    });

    test(
        'configures development Android emulator defaults and vendor-web timeouts',
        () {
      final config = AppConfig.fromEnvironment(isAndroidOverride: true);
      expect(config.appName, 'BUILDORA 60 Vendor');
      expect(config.defaultTenantId, 'tenant-buildora-blr');
      expect(config.requestTimeout, const Duration(milliseconds: 65000));
      expect(config.uploadTimeout, const Duration(milliseconds: 75000));
      expect(config.apiBaseUrl, 'http://10.0.2.2:3000/api/v1');
      expect(config.socketOriginUrl, 'http://10.0.2.2:3000');
    });
  });

  group('VendorFileUploadService validation', () {
    late VendorFileUploadService uploadService;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(
        config: AppConfig.fromEnvironment(isAndroidOverride: true),
        secureStorage: _MockSecureStorage(),
        preferences: PreferencesService(prefs),
        logger: AppLogger(enabled: false),
        onSessionExpired: () async {},
      );
      uploadService = VendorFileUploadService(client);
    });

    test('accepts valid JPG logo under 5 MB', () {
      expect(
        () => uploadService.validateFileDescriptor(
          target: VendorUploadTarget.registrationLogo,
          fileName: 'store_logo.png',
          sizeBytes: 1024 * 500,
        ),
        returnsNormally,
      );
    });

    test('allows PDF for KYC document but rejects PDF for product image', () {
      expect(
        () => uploadService.validateFileDescriptor(
          target: VendorUploadTarget.registrationKycDocument,
          fileName: 'gst_certificate.pdf',
          sizeBytes: 2048,
        ),
        returnsNormally,
      );

      expect(
        () => uploadService.validateFileDescriptor(
          target: VendorUploadTarget.productImage,
          fileName: 'spec_sheet.pdf',
          sizeBytes: 2048,
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.validation,
          ),
        ),
      );
    });

    test('rejects files exceeding 5 MB cap', () {
      expect(
        () => uploadService.validateFileDescriptor(
          target: VendorUploadTarget.productImage,
          fileName: 'large.jpg',
          sizeBytes: AppConstants.maxUploadFileSizeBytes + 1,
        ),
        throwsA(isA<AppException>()),
      );
    });
  });
}
