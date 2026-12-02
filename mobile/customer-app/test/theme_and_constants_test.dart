import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/constants/app_constants.dart';
import 'package:customer_app/core/logging/app_logger.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/theme/app_colors.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Environment & AppConfig', () {
    test('supports development, staging, and production environments', () {
      final dev = AppConfig.fromEnvironment(envOverride: 'development');
      final stage = AppConfig.fromEnvironment(
        envOverride: 'staging',
        apiUrlOverride: 'https://staging-api.buildora.in/api/v1',
      );
      final prod = AppConfig.fromEnvironment(envOverride: 'production');

      expect(dev.env, AppEnvironment.development);
      expect(stage.env, AppEnvironment.staging);
      expect(stage.apiBaseUrl, 'https://staging-api.buildora.in/api/v1');
      expect(prod.env, AppEnvironment.production);
      expect(prod.apiBaseUrl, 'https://buildora-vl8k.onrender.com/api/v1');
      expect(prod.enableDebugLogs, isFalse);
      expect(prod.tenantId, 'tenant-buildora-blr');
    });

    test('redacts sensitive tokens, OTPs, and secrets from logs', () {
      final sanitized = AppLogger.sanitizeForLog({
        'phone': '9988776655',
        'otp': '1234',
        'accessToken': 'jwt-secret',
        'refreshToken': 'ref-secret',
        'nested': {'razorpaySignature': 'sig-xyz', 'amount': 500},
      }) as Map<String, dynamic>;

      expect(sanitized['phone'], '***REDACTED***');
      expect(sanitized['otp'], '***REDACTED***');
      expect(sanitized['accessToken'], '***REDACTED***');
      expect(sanitized['refreshToken'], '***REDACTED***');
      expect(
          (sanitized['nested'] as Map)['razorpaySignature'], '***REDACTED***');
      expect((sanitized['nested'] as Map)['amount'], 500);
    });
  });

  group('AppConstants & Validators', () {
    test('formats INR currencies cleanly', () {
      expect(AppConstants.formatInr(1250), '₹1,250');
      expect(AppConstants.formatInr(438500), '₹4,38,500');
      expect(AppConstants.formatInr(199.5), '₹199.50');
    });

    test('validates Indian mobile, pincode, and GSTIN accurately', () {
      expect(
          AppConstants.normalizeIndianMobile('+91 99887 76655'), '9988776655');
      expect(AppConstants.normalizeIndianMobile('1234567890'), isNull);

      expect(AppConstants.isValidPincode('560072'), isTrue);
      expect(AppConstants.isValidPincode('060072'), isFalse);

      expect(AppConstants.isValidGstin('29AABCU9603R1ZM'), isTrue);
      expect(AppConstants.isValidGstin('INVALIDGST'), isFalse);
    });
  });

  group('AppTheme Tokens', () {
    test('configures Material 3 light theme with BUILDORA palette', () {
      final theme = AppTheme.lightTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, AppColors.brandBlue900);
      expect(theme.colorScheme.secondary, AppColors.brandOrange500);
      expect(theme.colorScheme.tertiary, AppColors.actionGreen);
      expect(theme.scaffoldBackgroundColor, AppColors.scaffoldBg);
    });
  });

  group('LocalCacheService', () {
    test(
        'persists location, search history (max 5 deduplicated), and guest cart',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      expect(cache.selectedPincode, AppConstants.defaultPincode);
      await cache.saveLocation(pincode: '560066', city: 'Bengaluru');
      expect(cache.selectedPincode, '560066');

      for (final term in [
        'cement',
        'tmt',
        'bricks',
        'sand',
        'paint',
        'tiles',
        'Cement'
      ]) {
        await cache.addSearchTerm(term);
      }
      final history = cache.getSearchHistory();
      expect(history.length, 5);
      expect(history.first, 'Cement');
      expect(history.contains('tmt'), isFalse);

      await cache.saveGuestCartItems([
        {'productId': 'p-1', 'quantity': 2},
      ]);
      expect(cache.getGuestCartItems().first['productId'], 'p-1');
    });
  });
}
