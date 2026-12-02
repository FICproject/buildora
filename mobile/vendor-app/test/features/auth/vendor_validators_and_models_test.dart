import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/routing/route_guards.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/features/auth/data/models/auth_models.dart';
import 'package:vendor_app/features/auth/domain/vendor_validators.dart';

String _buildTestJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(
    utf8.encode(jsonEncode(<String, String>{'alg': 'HS256', 'typ': 'JWT'})),
  );
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.test_signature';
}

void main() {
  group('VendorValidators', () {
    test('validateIdentifier supports email and 10-digit/+91 Indian mobile',
        () {
      expect(
        VendorValidators.validateIdentifier('Vendor@Buildora.in').normalized,
        'vendor@buildora.in',
      );
      expect(
        VendorValidators.validateIdentifier('9845012345').normalized,
        '9845012345',
      );
      expect(
        VendorValidators.validateIdentifier('+91 9845012345').normalized,
        '9845012345',
      );

      expect(VendorValidators.validateIdentifier('').isValid, isFalse);
      expect(
          VendorValidators.validateIdentifier('5845012345').isValid, isFalse);
      expect(VendorValidators.validateIdentifier('12345').isValid, isFalse);
      expect(
        VendorValidators.validateIdentifier('bad..email@domain.com').isValid,
        isFalse,
      );
    });

    test('validateIndianMobile strictly validates 10 digits starting 6-9', () {
      expect(
          VendorValidators.validateIndianMobile('9845012345').isValid, isTrue);
      expect(
          VendorValidators.validateIndianMobile('6000000000').isValid, isTrue);
      expect(
        VendorValidators.validateIndianMobile('5845012345').isValid,
        isFalse,
      );
      expect(
        VendorValidators.validateIndianMobile('98450 12345').isValid,
        isFalse,
      );
      expect(
          VendorValidators.validateIndianMobile('984501234').isValid, isFalse);
    });

    test('validateEmail normalizes lowercase and rejects malformed formats',
        () {
      final ok = VendorValidators.validateEmail('  Sales@Buildora.IN ');
      expect(ok.isValid, isTrue);
      expect(ok.normalized, 'sales@buildora.in');

      expect(VendorValidators.validateEmail('user@domain').isValid, isFalse);
      expect(
          VendorValidators.validateEmail('.user@domain.com').isValid, isFalse);
      expect(VendorValidators.validateEmail('a b@domain.com').isValid, isFalse);
    });

    test('validatePassword enforces all 5 strength criteria and no spaces', () {
      expect(VendorValidators.validatePassword('Vendor@123').isValid, isTrue);
      expect(VendorValidators.validatePassword('weak').isValid, isFalse);
      expect(VendorValidators.validatePassword('vendor@123').isValid, isFalse);
      expect(VendorValidators.validatePassword('VENDOR@123').isValid, isFalse);
      expect(VendorValidators.validatePassword('Vendor@abc').isValid, isFalse);
      expect(VendorValidators.validatePassword('Vendor1234').isValid, isFalse);
      expect(VendorValidators.validatePassword('Vendor@ 123').isValid, isFalse);
    });

    test('validateConfirmPassword checks empty and equality', () {
      expect(
        VendorValidators.validateConfirmPassword('Vendor@123', 'Vendor@123')
            .isValid,
        isTrue,
      );
      expect(
        VendorValidators.validateConfirmPassword('Vendor@123', '').isValid,
        isFalse,
      );
      expect(
        VendorValidators.validateConfirmPassword('Vendor@123', 'Other@123')
            .isValid,
        isFalse,
      );
    });

    test('validatePincode validates 6-digit Indian postal codes', () {
      expect(VendorValidators.validatePincode('560058').isValid, isTrue);
      expect(VendorValidators.validatePincode('060058').isValid, isFalse);
      expect(VendorValidators.validatePincode('56005').isValid, isFalse);
    });

    test('validateName, business names, website, address, and OTP', () {
      expect(VendorValidators.validateName('Arjun Rao').isValid, isTrue);
      expect(VendorValidators.validateName('Arjun 123').isValid, isFalse);

      expect(
        VendorValidators.validateLegalBusinessName(
          'Supreme Materials Pvt. Ltd.',
        ).isValid,
        isTrue,
      );
      expect(VendorValidators.validateStoreName('A').isValid, isFalse);

      expect(
        VendorValidators.validateYearOfEstablishment('').isValid,
        isTrue,
      );
      expect(
        VendorValidators.validateYearOfEstablishment('2018').isValid,
        isTrue,
      );
      expect(
        VendorValidators.validateYearOfEstablishment('1700').isValid,
        isFalse,
      );

      expect(
        VendorValidators.validateWebsite('https://buildora.in').isValid,
        isTrue,
      );
      expect(VendorValidators.validateWebsite('buildora.in').isValid, isFalse);

      expect(
        VendorValidators.validateAddress('Plot 88, Peenya Industrial Area')
            .isValid,
        isTrue,
      );
      expect(VendorValidators.validateAddress('123').isValid, isFalse);

      expect(VendorValidators.validateOtp('123456').isValid, isTrue);
      expect(VendorValidators.validateOtp('12345').isValid, isFalse);
      expect(VendorValidators.validateOtp('12a456').isValid, isFalse);
    });

    test('maskIdentifier masks email and mobile cleanly', () {
      expect(
        VendorValidators.maskIdentifier('vendor@buildora.in'),
        've***@buildora.in',
      );
      expect(
        VendorValidators.maskIdentifier('9845012345'),
        '+91 ••••••2345',
      );
    });
  });

  group('VendorJwtInspector & VendorAccountStatus', () {
    test('accepts valid vendor JWT and rejects wrong issuer, role, or portal',
        () {
      final validVendorJwt = _buildTestJwt(<String, dynamic>{
        'sub': 'vnd-01',
        'email': 'vendor@buildora.in',
        'iss': 'buildora-60',
      });
      expect(
        VendorJwtInspector.isValidVendorTokenClaims(validVendorJwt),
        isTrue,
      );

      final customerJwt = _buildTestJwt(<String, dynamic>{
        'sub': 'cust-01',
        'iss': 'buildora-60',
        'role': 'CUSTOMER',
      });
      expect(
        VendorJwtInspector.isValidVendorTokenClaims(customerJwt),
        isFalse,
      );

      final deliveryJwt = _buildTestJwt(<String, dynamic>{
        'sub': 'dp-01',
        'iss': 'buildora-60',
        'portal': 'DELIVERY_PARTNER',
      });
      expect(
        VendorJwtInspector.isValidVendorTokenClaims(deliveryJwt),
        isFalse,
      );

      final adminJwt = _buildTestJwt(<String, dynamic>{
        'sub': 'adm-01',
        'iss': 'buildora-60',
        'role': 'SUPER_ADMIN',
      });
      expect(VendorJwtInspector.isValidVendorTokenClaims(adminJwt), isFalse);

      final foreignIssuerJwt = _buildTestJwt(<String, dynamic>{
        'sub': 'vnd-01',
        'iss': 'other-system',
      });
      expect(
        VendorJwtInspector.isValidVendorTokenClaims(foreignIssuerJwt),
        isFalse,
      );
      expect(VendorJwtInspector.isValidVendorTokenClaims('bad.token'), isFalse);
    });

    test('maps all verified backend statuses to VendorAccountStatus & routes',
        () {
      expect(
        VendorAccountStatus.fromBackend('DRAFT'),
        VendorAccountStatus.draft,
      );
      expect(
        VendorAccountStatus.fromBackend('SUBMITTED'),
        VendorAccountStatus.pendingReview,
      );
      expect(
        VendorAccountStatus.fromBackend('UNDER_REVIEW'),
        VendorAccountStatus.pendingReview,
      );
      expect(
        VendorAccountStatus.fromBackend('RESUBMISSION_REQUIRED'),
        VendorAccountStatus.needsChanges,
      );
      expect(
        VendorAccountStatus.fromBackend('APPROVED'),
        VendorAccountStatus.approved,
      );
      expect(
        VendorAccountStatus.fromBackend('ACTIVE'),
        VendorAccountStatus.approved,
      );
      expect(
        VendorAccountStatus.fromBackend('REJECTED'),
        VendorAccountStatus.rejected,
      );
      expect(
        VendorAccountStatus.fromBackend('SUSPENDED'),
        VendorAccountStatus.suspended,
      );

      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.draft),
        RoutePaths.register,
      );
      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.pendingReview),
        RoutePaths.applicationStatus,
      );
      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.needsChanges),
        RoutePaths.applicationStatus,
      );
      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.rejected),
        RoutePaths.rejectionDetails,
      );
      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.suspended),
        RoutePaths.accountRestricted,
      );
      expect(
        RouteGuards.homePathForStatus(VendorAccountStatus.approved),
        RoutePaths.dashboard,
      );
    });

    test('parses AuthSessionResult and PincodeLookupResult cleanly', () {
      final session = AuthSessionResult.fromJson(
        const <String, dynamic>{
          'success': true,
          'token': 'jwt-token',
          'refreshToken': 'rf_12345',
          'expiresIn': 604800,
          'status': 'APPROVED',
          'redirectTo': '/dashboard',
          'vendor': <String, dynamic>{
            'id': 'vnd-apex-01',
            'tenantId': 'tenant-buildora-blr',
            'status': 'APPROVED',
            'storeName': 'Supreme Materials BLR',
            'name': 'Arjun Rao',
            'email': 'vendor@buildora.in',
            'phone': '9845012345',
            'isEmailVerified': true,
            'isPhoneVerified': true,
          },
        },
        fallbackTenantId: 'tenant-buildora-blr',
      );
      expect(session.accessToken, 'jwt-token');
      expect(session.refreshToken, 'rf_12345');
      expect(session.vendor.vendorId, 'vnd-apex-01');
      expect(session.vendor.accountStatus, VendorAccountStatus.approved);
      expect(session.vendor.storeName, 'Supreme Materials BLR');

      final pin = PincodeLookupResult.fromJson(const <String, dynamic>{
        'success': true,
        'pincode': '560058',
        'country': 'India',
        'state': 'Karnataka',
        'city': 'Bengaluru',
        'district': 'Bengaluru Urban',
        'localities': <String>['Peenya', 'Jalahalli'],
      });
      expect(pin.state, 'Karnataka');
      expect(pin.district, 'Bengaluru Urban');
      expect(pin.localities, <String>['Peenya', 'Jalahalli']);
    });
  });
}
