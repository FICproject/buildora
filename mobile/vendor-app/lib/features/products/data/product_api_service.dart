import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/file_upload_models.dart';
import '../domain/product_validators.dart';
import 'models/product_models.dart';

/// Direct REST API transport for BUILDORA Vendor Product & Taxonomy endpoints.
class ProductApiService {
  ProductApiService({
    required ApiClient apiClient,
    required VendorFileUploadService uploadService,
  })  : _apiClient = apiClient,
        _uploadService = uploadService;

  final ApiClient _apiClient;
  final VendorFileUploadService _uploadService;

  Future<VendorTaxonomyBundle> fetchTaxonomy() async {
    return _apiClient.get<VendorTaxonomyBundle>(
      ApiEndpoints.vendorTaxonomy,
      parser: (data) => VendorTaxonomyBundle.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<List<CategoryFieldSchemaModel>> fetchCategoryFields({
    required String childCategoryId,
    String? productTypeId,
    String? newLaunchCollectionId,
  }) async {
    return _apiClient.get<List<CategoryFieldSchemaModel>>(
      ApiEndpoints.vendorTaxonomyFields(childCategoryId),
      queryParameters: <String, dynamic>{
        if (productTypeId != null && productTypeId.isNotEmpty)
          'productTypeId': productTypeId,
        if (newLaunchCollectionId != null && newLaunchCollectionId.isNotEmpty)
          'newLaunchCollectionId': newLaunchCollectionId,
      },
      parser: (data) {
        final list = data is List ? data : const <dynamic>[];
        return list
            .whereType<Map>()
            .map(
              (item) => CategoryFieldSchemaModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();
      },
    );
  }

  Future<VendorProductListPage> fetchProducts({
    ProductDisplayStatus status = ProductDisplayStatus.all,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorProducts,
        queryParameters: <String, dynamic>{
          if (status != ProductDisplayStatus.all) 'status': status.apiValue,
          if (category != null && category.trim().isNotEmpty)
            'category': category.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final rawBody = response.data;
      if (rawBody is Map) {
        final rawList = rawBody['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map(
              (e) => VendorProductModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return VendorProductListPage(
          items: items,
          total: (rawBody['total'] as num?)?.toInt() ?? items.length,
          page: (rawBody['page'] as num?)?.toInt() ?? page,
          limit: (rawBody['limit'] as num?)?.toInt() ?? limit,
          totalPages: (rawBody['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      if (rawBody is List) {
        final items = rawBody
            .whereType<Map>()
            .map(
              (e) => VendorProductModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return VendorProductListPage(items: items, total: items.length);
      }
      return const VendorProductListPage(
          items: <VendorProductModel>[], total: 0);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorProductModel> fetchProductById(String id) async {
    return _apiClient.get<VendorProductModel>(
      ApiEndpoints.vendorProductDetail(id),
      parser: (data) => VendorProductModel.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<UploadedAssetResult> uploadProductImage({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onProgress,
  }) async {
    final validationError = ProductValidators.validateImageBytes(
      bytes: bytes,
      fileName: fileName,
    );
    if (validationError != null) {
      throw FormatException(validationError);
    }
    return _uploadService.uploadBytes(
      target: VendorUploadTarget.productImage,
      bytes: bytes,
      fileName: fileName,
      onProgress: onProgress,
    );
  }

  Future<VendorProductMutationResult> createProduct({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorProducts,
        data: payload,
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutationResult(
        response.data,
        fallbackMessage: payload['isDraft'] == true
            ? 'Product saved as draft.'
            : 'Product submitted for Company Admin approval.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorProductMutationResult> updateProduct({
    required String id,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final response = await _apiClient.rawDio.put<dynamic>(
        ApiEndpoints.vendorProductDetail(id),
        data: payload,
      );
      return _parseMutationResult(
        response.data,
        fallbackMessage: 'Product updated successfully.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<void> deleteProduct(String id) async {
    await _apiClient.delete<dynamic>(ApiEndpoints.vendorProductDetail(id));
  }

  VendorProductMutationResult _parseMutationResult(
    dynamic rawBody, {
    required String fallbackMessage,
  }) {
    if (rawBody is Map) {
      final map = Map<String, dynamic>.from(rawBody);
      final dataMap = map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : map;
      return VendorProductMutationResult(
        product: VendorProductModel.fromJson(dataMap),
        message: map['message']?.toString() ?? fallbackMessage,
        pendingApproval: map['pendingApproval'] == true,
      );
    }
    throw const FormatException(
        'Unexpected server response for product mutation.');
  }
}
