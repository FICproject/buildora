import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/core/constants/storage_keys.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  group('SecureStorageService', () {
    late _MockFlutterSecureStorage mockStorage;
    late SecureStorageService service;

    setUp(() {
      mockStorage = _MockFlutterSecureStorage();
      service = SecureStorageService(mockStorage);
    });

    test('stores and reads access/refresh tokens and vendorId', () async {
      when(
        () => mockStorage.write(
            key: any(named: 'key'), value: any(named: 'value')),
      ).thenAnswer((_) async {});
      when(
        () => mockStorage.read(key: SecureStorageKeys.accessToken),
      ).thenAnswer((_) async => 'acc-123');
      when(
        () => mockStorage.read(key: SecureStorageKeys.refreshToken),
      ).thenAnswer((_) async => 'ref-456');

      await service.saveTokens(
        accessToken: 'acc-123',
        refreshToken: 'ref-456',
        vendorId: 'vendor-9',
      );

      verify(
        () => mockStorage.write(
            key: SecureStorageKeys.accessToken, value: 'acc-123'),
      ).called(1);
      verify(
        () => mockStorage.write(
            key: SecureStorageKeys.refreshToken, value: 'ref-456'),
      ).called(1);
      verify(
        () => mockStorage.write(
            key: SecureStorageKeys.vendorId, value: 'vendor-9'),
      ).called(1);

      expect(await service.readAccessToken(), 'acc-123');
      expect(await service.readRefreshToken(), 'ref-456');
    });

    test('clearSession deletes all auth keys', () async {
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      await service.clearSession();

      verify(() => mockStorage.delete(key: SecureStorageKeys.accessToken))
          .called(1);
      verify(() => mockStorage.delete(key: SecureStorageKeys.refreshToken))
          .called(1);
      verify(() => mockStorage.delete(key: SecureStorageKeys.vendorId))
          .called(1);
    });
  });

  group('PreferencesService', () {
    test('stores only non-sensitive tenant/UI settings', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final service = PreferencesService(prefs);

      expect(service.getCompactView(), isFalse);
      expect(service.getOnboardingCompleted(), isFalse);
      await service.setOnboardingCompleted(true);
      await service.setTenantId('tenant-buildora-blr');
      await service.setCompactView(true);
      await service.setThemeModeName('dark');
      await service.setLastRealtimeSyncEpochMs(1710000000);

      expect(service.getOnboardingCompleted(), isTrue);
      await service.resetOnboarding();
      expect(service.getOnboardingCompleted(), isFalse);
      expect(service.getTenantId(), 'tenant-buildora-blr');
      expect(service.getCompactView(), isTrue);
      expect(service.getThemeModeName(), 'dark');
      expect(service.getLastRealtimeSyncEpochMs(), 1710000000);
    });
  });
}
