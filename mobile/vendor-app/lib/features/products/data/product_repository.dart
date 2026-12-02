import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/file_upload_models.dart';
import 'models/product_models.dart';
import 'product_api_service.dart';

/// Contract abstracting product catalog, taxonomy, image uploads, and approval submissions.
abstract class ProductRepository {
  Future<VendorTaxonomyBundle> fetchTaxonomy();

  Future<List<CategoryFieldSchemaModel>> fetchCategoryFields({
    required String childCategoryId,
    String? productTypeId,
    String? newLaunchCollectionId,
  });

  Future<VendorProductListPage> fetchProducts({
    ProductDisplayStatus status = ProductDisplayStatus.all,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
  });

  Future<VendorProductModel> fetchProductById(String id);

  Future<UploadedAssetResult> uploadProductImage({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onProgress,
  });

  Future<VendorProductMutationResult> createProduct({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  });

  Future<VendorProductMutationResult> updateProduct({
    required String id,
    required Map<String, dynamic> payload,
  });

  Future<VendorProductMutationResult> toggleProductActive({
    required String id,
    required bool isActive,
  });

  Future<void> deleteProduct(String id);
}

class RemoteProductRepository implements ProductRepository {
  RemoteProductRepository(this._apiService);

  final ProductApiService _apiService;

  @override
  Future<VendorTaxonomyBundle> fetchTaxonomy() => _apiService.fetchTaxonomy();

  @override
  Future<List<CategoryFieldSchemaModel>> fetchCategoryFields({
    required String childCategoryId,
    String? productTypeId,
    String? newLaunchCollectionId,
  }) {
    return _apiService.fetchCategoryFields(
      childCategoryId: childCategoryId,
      productTypeId: productTypeId,
      newLaunchCollectionId: newLaunchCollectionId,
    );
  }

  @override
  Future<VendorProductListPage> fetchProducts({
    ProductDisplayStatus status = ProductDisplayStatus.all,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
  }) {
    return _apiService.fetchProducts(
      status: status,
      category: category,
      search: search,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<VendorProductModel> fetchProductById(String id) =>
      _apiService.fetchProductById(id);

  @override
  Future<UploadedAssetResult> uploadProductImage({
    required Uint8List bytes,
    required String fileName,
    ProgressCallback? onProgress,
  }) async {
    try {
      return await _apiService.uploadProductImage(
        bytes: bytes,
        fileName: fileName,
        onProgress: onProgress,
      );
    } on FormatException catch (e) {
      throw AppException(kind: AppErrorKind.validation, message: e.message);
    }
  }

  @override
  Future<VendorProductMutationResult> createProduct({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) {
    final sanitized = _stripForbiddenApprovalKeys(payload);
    return _apiService.createProduct(
      payload: sanitized,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<VendorProductMutationResult> updateProduct({
    required String id,
    required Map<String, dynamic> payload,
  }) {
    final sanitized = _stripForbiddenApprovalKeys(payload);
    return _apiService.updateProduct(id: id, payload: sanitized);
  }

  @override
  Future<VendorProductMutationResult> toggleProductActive({
    required String id,
    required bool isActive,
  }) {
    return _apiService.updateProduct(
      id: id,
      payload: <String, dynamic>{'isActive': isActive},
    );
  }

  @override
  Future<void> deleteProduct(String id) => _apiService.deleteProduct(id);

  /// Defense-in-depth guard ensuring the mobile client can never submit Admin-only approval fields.
  Map<String, dynamic> _stripForbiddenApprovalKeys(
    Map<String, dynamic> payload,
  ) {
    final copy = Map<String, dynamic>.from(payload);
    copy.remove('approvedBy');
    copy.remove('approvedAt');
    copy.remove('rejectedBy');
    copy.remove('rejectedAt');
    copy.remove('isSuspended');
    copy.remove('pendingRevision');
    copy.remove('revisionStatus');
    final rawApproval = copy['approvalStatus']?.toString().toUpperCase();
    if (rawApproval == 'APPROVED' || rawApproval == 'REJECTED') {
      copy.remove('approvalStatus');
    }
    return copy;
  }
}
