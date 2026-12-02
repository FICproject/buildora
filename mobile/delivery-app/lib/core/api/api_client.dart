import 'package:dio/dio.dart';
import '../../app/config/app_config.dart';
import '../auth/token_storage.dart';
import '../errors/error_mapper.dart';
import 'api_interceptors.dart';
import 'api_response.dart';

/// Single centralized Dio HTTP client for BUILDORA 60 Delivery Partner App.
class ApiClient {
  final Dio dio;
  final AppConfig config;

  ApiClient._({
    required this.dio,
    required this.config,
  });

  factory ApiClient({
    required AppConfig config,
    required TokenStorage tokenStorage,
    TokenRefreshCallback? refreshHandler,
    void Function()? onSessionExpired,
    Dio? customDio,
  }) {
    final dio = customDio ??
        Dio(
          BaseOptions(
            baseUrl: config.apiBaseUrl,
            connectTimeout: config.connectTimeout,
            receiveTimeout: config.receiveTimeout,
            sendTimeout: config.sendTimeout,
            headers: <String, dynamic>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'x-tenant-id': config.tenantId,
            },
          ),
        );

    dio.interceptors.add(
      DeliveryAuthInterceptor(
        mainDio: dio,
        config: config,
        tokenStorage: tokenStorage,
        refreshHandler: refreshHandler,
        onSessionExpired: onSessionExpired,
      ),
    );

    return ApiClient._(dio: dio, config: config);
  }

  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? decoder,
  }) async {
    try {
      final response = await dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse<T>.fromJson(response.data, decoder);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? decoder,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse<T>.fromJson(response.data, decoder);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? decoder,
  }) async {
    try {
      final response = await dio.put<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse<T>.fromJson(response.data, decoder);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? decoder,
  }) async {
    try {
      final response = await dio.patch<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse<T>.fromJson(response.data, decoder);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? decoder,
  }) async {
    try {
      final response = await dio.delete<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse<T>.fromJson(response.data, decoder);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }
}
