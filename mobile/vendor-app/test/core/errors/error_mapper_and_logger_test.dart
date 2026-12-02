import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/errors/error_mapper.dart';
import 'package:vendor_app/core/utils/app_logger.dart';

void main() {
  group('ErrorMapper', () {
    test('maps timeout and connection errors', () {
      final timeoutErr = ErrorMapper.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/vendor/auth/me'),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      expect(timeoutErr.kind, AppErrorKind.timeout);
      expect(timeoutErr.isRetryable, isTrue);

      final networkErr = ErrorMapper.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/vendor/auth/me'),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(networkErr.kind, AppErrorKind.network);
      expect(networkErr.isRetryable, isTrue);
    });

    test('maps 429 ACCOUNT_LOCKED with retryAfterSeconds', () {
      final options = RequestOptions(path: '/vendor/auth/login');
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 429,
        data: <String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'ACCOUNT_LOCKED',
            'message': 'Locked for 15 minutes',
            'retryAfterSeconds': 900,
          },
        },
      );

      final mapped = ErrorMapper.fromDioException(
        DioException(
          requestOptions: options,
          response: response,
          type: DioExceptionType.badResponse,
        ),
      );

      expect(mapped.kind, AppErrorKind.accountLocked);
      expect(mapped.errorCode, 'ACCOUNT_LOCKED');
      expect(mapped.retryAfterSeconds, 900);
      expect(mapped.message, 'Locked for 15 minutes');
    });

    test('maps NestJS validation array messages and HTTP 401/403/500', () {
      final options = RequestOptions(path: '/vendor/products');
      final validation = ErrorMapper.fromDioException(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: options,
            statusCode: 400,
            data: <String, dynamic>{
              'statusCode': 400,
              'message': <String>['SKU is required', 'Price must be positive'],
            },
          ),
        ),
      );
      expect(validation.kind, AppErrorKind.validation);
      expect(validation.message, contains('SKU is required'));

      final unauthorized = ErrorMapper.fromDioException(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: options,
            statusCode: 401,
            data: const <String, dynamic>{'message': 'Unauthorized'},
          ),
        ),
      );
      expect(unauthorized.kind, AppErrorKind.unauthorized);
      expect(unauthorized.requiresReauth, isTrue);

      final serverError = ErrorMapper.fromDioException(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: options,
            statusCode: 503,
            data: const <String, dynamic>{'message': 'Service Unavailable'},
          ),
        ),
      );
      expect(serverError.kind, AppErrorKind.server);
      expect(serverError.isRetryable, isTrue);
    });
  });

  group('AppLogger redaction', () {
    test('redacts tokens, passwords, OTP, and KYC/bank PII keys recursively',
        () {
      final redacted = AppLogger.redactMap(<String, Object?>{
        'tenantId': 'tenant-buildora-blr',
        'Authorization': 'Bearer secret-jwt',
        'accessToken': 'jwt-123',
        'refreshToken': 'refresh-456',
        'password': 'my-password',
        'otp': '123456',
        'kyc': <String, Object?>{
          'aadhaarNumber': '123412341234',
          'panNumber': 'ABCDE1234F',
          'accountNumber': '9988776655',
          'ifsc': 'HDFC0001234',
          'businessName': 'BuildMart Supply',
        },
      });

      expect(redacted['tenantId'], 'tenant-buildora-blr');
      expect(redacted['Authorization'], '[REDACTED]');
      expect(redacted['accessToken'], '[REDACTED]');
      expect(redacted['refreshToken'], '[REDACTED]');
      expect(redacted['password'], '[REDACTED]');
      expect(redacted['otp'], '[REDACTED]');

      final nested = redacted['kyc']! as Map<String, Object?>;
      expect(nested['aadhaarNumber'], '[REDACTED]');
      expect(nested['panNumber'], '[REDACTED]');
      expect(nested['accountNumber'], '[REDACTED]');
      expect(nested['ifsc'], '[REDACTED]');
      expect(nested['businessName'], 'BuildMart Supply');
    });
  });
}
