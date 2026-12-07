import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_exception.dart';
import '../../data/models/product_models.dart';
import '../../domain/product_validators.dart';
import 'product_providers.dart';

class UploadingProductImageItem extends Equatable {
  const UploadingProductImageItem({
    required this.tempId,
    required this.fileName,
    this.progress = 0.0,
    this.error,
  });

  final String tempId;
  final String fileName;
  final double progress;
  final String? error;

  UploadingProductImageItem copyWith({
    double? progress,
    String? error,
    bool clearError = false,
  }) {
    return UploadingProductImageItem(
      tempId: tempId,
      fileName: fileName,
      progress: progress ?? this.progress,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => <Object?>[tempId, fileName, progress, error];
}

class ProductWizardForm extends Equatable {
  const ProductWizardForm({
    this.mainCategoryId = '',
    this.childCategoryId = '',
    this.productTypeId = '',
    this.newLaunchCollectionId = '',
    this.name = '',
    this.sku = '',
    this.brand = '',
    this.brandId = '',
    this.unit = 'Unit',
    this.packSize = '',
    this.categoryAttributes = const <String, dynamic>{},
    this.specifications = const <String, String>{},
    this.optionGroups = const <ProductAttributeOptionGroup>[],
    this.variants = const <ProductVariantItem>[],
    this.applications = const <String>[],
    this.priceText = '',
    this.mrpText = '',
    this.gstRate = 18,
    this.hsnCode = '',
    this.stockCountText = '0',
    this.lowStockThresholdText = '10',
    this.moqText = '1',
    this.rewardPointsText = '0',
    this.warehouseId = '',
    this.warehouseLocation = '',
    this.bulkPricing = const <BulkPricingTier>[],
    this.deliverySpeedAvailable = const <String>[
      '60-min Express',
      'Standard Same-Day',
    ],
    this.codAvailable = true,
    this.imageItems = const <ProductImageItem>[],
    this.primaryImageId,
    this.highlights = const <String>[],
    this.shortDescription = '',
    this.descriptionHtml = '',
    this.faqs = const <ProductFaqItem>[],
    this.returnExchangePolicy = const ProductReturnPolicy(),
  });

  final String mainCategoryId;
  final String childCategoryId;
  final String productTypeId;
  final String newLaunchCollectionId;
  final String name;
  final String sku;
  final String brand;
  final String brandId;
  final String unit;
  final String packSize;
  final Map<String, dynamic> categoryAttributes;
  final Map<String, String> specifications;
  final List<ProductAttributeOptionGroup> optionGroups;
  final List<ProductVariantItem> variants;
  final List<String> applications;
  final String priceText;
  final String mrpText;
  final int gstRate;
  final String hsnCode;
  final String stockCountText;
  final String lowStockThresholdText;
  final String moqText;
  final String rewardPointsText;
  final String warehouseId;
  final String warehouseLocation;
  final List<BulkPricingTier> bulkPricing;
  final List<String> deliverySpeedAvailable;
  final bool codAvailable;
  final List<ProductImageItem> imageItems;
  final String? primaryImageId;
  final List<String> highlights;
  final String shortDescription;
  final String descriptionHtml;
  final List<ProductFaqItem> faqs;
  final ProductReturnPolicy returnExchangePolicy;

  double? get parsedPrice => double.tryParse(priceText.trim());
  double? get parsedMrp => double.tryParse(mrpText.trim());
  int? get parsedStock => int.tryParse(stockCountText.trim());
  int? get parsedLowStock => int.tryParse(lowStockThresholdText.trim());
  int? get parsedMoq => int.tryParse(moqText.trim());
  int get parsedRewardPoints =>
      rewardPointsText.trim().isEmpty
          ? 0
          : (int.tryParse(rewardPointsText.trim()) ?? 0);

  ProductWizardForm copyWith({
    String? mainCategoryId,
    String? childCategoryId,
    String? productTypeId,
    String? newLaunchCollectionId,
    String? name,
    String? sku,
    String? brand,
    String? brandId,
    String? unit,
    String? packSize,
    Map<String, dynamic>? categoryAttributes,
    Map<String, String>? specifications,
    List<ProductAttributeOptionGroup>? optionGroups,
    List<ProductVariantItem>? variants,
    List<String>? applications,
    String? priceText,
    String? mrpText,
    int? gstRate,
    String? hsnCode,
    String? stockCountText,
    String? lowStockThresholdText,
    String? moqText,
    String? rewardPointsText,
    String? warehouseId,
    String? warehouseLocation,
    List<BulkPricingTier>? bulkPricing,
    List<String>? deliverySpeedAvailable,
    bool? codAvailable,
    List<ProductImageItem>? imageItems,
    String? primaryImageId,
    bool clearPrimaryImageId = false,
    List<String>? highlights,
    String? shortDescription,
    String? descriptionHtml,
    List<ProductFaqItem>? faqs,
    ProductReturnPolicy? returnExchangePolicy,
  }) {
    return ProductWizardForm(
      mainCategoryId: mainCategoryId ?? this.mainCategoryId,
      childCategoryId: childCategoryId ?? this.childCategoryId,
      productTypeId: productTypeId ?? this.productTypeId,
      newLaunchCollectionId:
          newLaunchCollectionId ?? this.newLaunchCollectionId,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      brand: brand ?? this.brand,
      brandId: brandId ?? this.brandId,
      unit: unit ?? this.unit,
      packSize: packSize ?? this.packSize,
      categoryAttributes: categoryAttributes ?? this.categoryAttributes,
      specifications: specifications ?? this.specifications,
      optionGroups: optionGroups ?? this.optionGroups,
      variants: variants ?? this.variants,
      applications: applications ?? this.applications,
      priceText: priceText ?? this.priceText,
      mrpText: mrpText ?? this.mrpText,
      gstRate: gstRate ?? this.gstRate,
      hsnCode: hsnCode ?? this.hsnCode,
      stockCountText: stockCountText ?? this.stockCountText,
      lowStockThresholdText:
          lowStockThresholdText ?? this.lowStockThresholdText,
      moqText: moqText ?? this.moqText,
      rewardPointsText: rewardPointsText ?? this.rewardPointsText,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseLocation: warehouseLocation ?? this.warehouseLocation,
      bulkPricing: bulkPricing ?? this.bulkPricing,
      deliverySpeedAvailable:
          deliverySpeedAvailable ?? this.deliverySpeedAvailable,
      codAvailable: codAvailable ?? this.codAvailable,
      imageItems: imageItems ?? this.imageItems,
      primaryImageId:
          clearPrimaryImageId ? null : (primaryImageId ?? this.primaryImageId),
      highlights: highlights ?? this.highlights,
      shortDescription: shortDescription ?? this.shortDescription,
      descriptionHtml: descriptionHtml ?? this.descriptionHtml,
      faqs: faqs ?? this.faqs,
      returnExchangePolicy: returnExchangePolicy ?? this.returnExchangePolicy,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        mainCategoryId,
        childCategoryId,
        productTypeId,
        newLaunchCollectionId,
        name,
        sku,
        brand,
        brandId,
        unit,
        packSize,
        categoryAttributes,
        specifications,
        optionGroups,
        variants,
        applications,
        priceText,
        mrpText,
        gstRate,
        hsnCode,
        stockCountText,
        lowStockThresholdText,
        moqText,
        rewardPointsText,
        warehouseId,
        warehouseLocation,
        bulkPricing,
        deliverySpeedAvailable,
        codAvailable,
        imageItems,
        primaryImageId,
        highlights,
        shortDescription,
        descriptionHtml,
        faqs,
        returnExchangePolicy,
      ];
}

class ProductWizardState extends Equatable {
  const ProductWizardState({
    this.productId,
    this.existingProduct,
    this.taxonomy = const VendorTaxonomyBundle(),
    this.categoryFields = const <CategoryFieldSchemaModel>[],
    this.form = const ProductWizardForm(),
    this.currentStep = 0,
    this.isInitialized = false,
    this.isLoadingInit = false,
    this.isLoadingFields = false,
    this.isSubmitting = false,
    this.uploadingImages = const <UploadingProductImageItem>[],
    this.errorMessage,
    this.submissionResult,
  });

  final String? productId;
  final VendorProductModel? existingProduct;
  final VendorTaxonomyBundle taxonomy;
  final List<CategoryFieldSchemaModel> categoryFields;
  final ProductWizardForm form;
  final int currentStep;
  final bool isInitialized;
  final bool isLoadingInit;
  final bool isLoadingFields;
  final bool isSubmitting;
  final List<UploadingProductImageItem> uploadingImages;
  final String? errorMessage;
  final VendorProductMutationResult? submissionResult;

  bool get isEditMode => productId != null && productId!.isNotEmpty;
  bool get isRejectedResubmission =>
      existingProduct?.approvalStatus == ProductApprovalStatus.rejected;
  bool get isApprovedRevisionEdit =>
      existingProduct?.approvalStatus == ProductApprovalStatus.approved;
  bool get hasActiveUploads =>
      uploadingImages.any((item) => item.error == null);

  ProductWizardState copyWith({
    VendorProductModel? existingProduct,
    VendorTaxonomyBundle? taxonomy,
    List<CategoryFieldSchemaModel>? categoryFields,
    ProductWizardForm? form,
    int? currentStep,
    bool? isInitialized,
    bool? isLoadingInit,
    bool? isLoadingFields,
    bool? isSubmitting,
    List<UploadingProductImageItem>? uploadingImages,
    String? errorMessage,
    bool clearError = false,
    VendorProductMutationResult? submissionResult,
    bool clearSubmissionResult = false,
  }) {
    return ProductWizardState(
      productId: productId,
      existingProduct: existingProduct ?? this.existingProduct,
      taxonomy: taxonomy ?? this.taxonomy,
      categoryFields: categoryFields ?? this.categoryFields,
      form: form ?? this.form,
      currentStep: currentStep ?? this.currentStep,
      isInitialized: isInitialized ?? this.isInitialized,
      isLoadingInit: isLoadingInit ?? this.isLoadingInit,
      isLoadingFields: isLoadingFields ?? this.isLoadingFields,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      uploadingImages: uploadingImages ?? this.uploadingImages,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      submissionResult: clearSubmissionResult
          ? null
          : (submissionResult ?? this.submissionResult),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        productId,
        existingProduct,
        taxonomy,
        categoryFields,
        form,
        currentStep,
        isInitialized,
        isLoadingInit,
        isLoadingFields,
        isSubmitting,
        uploadingImages,
        errorMessage,
        submissionResult,
      ];
}

class ProductWizardController extends Notifier<ProductWizardState> {
  ProductWizardController(this.productId);

  final String? productId;
  static const Uuid _uuid = Uuid();
  String? _idempotencyKey;

  @override
  ProductWizardState build() {
    return ProductWizardState(productId: productId);
  }

  Future<void> initialize() async {
    if (state.isInitialized || state.isLoadingInit) return;
    state = state.copyWith(isLoadingInit: true, clearError: true);
    try {
      final repo = ref.read(productRepositoryProvider);
      final taxonomyFuture = repo.fetchTaxonomy();
      final productFuture = productId != null && productId!.isNotEmpty
          ? repo.fetchProductById(productId!)
          : Future<VendorProductModel?>.value(null);

      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        taxonomyFuture,
        productFuture,
      ]);

      final taxonomy = results[0] as VendorTaxonomyBundle;
      final existing = results[1] as VendorProductModel?;

      var initialForm = ProductWizardForm(
        sku: ProductValidators.generateAutoSku(),
        deliverySpeedAvailable: taxonomy.config.supportedSpeeds,
        gstRate: taxonomy.config.gstSlabs.contains(18)
            ? 18
            : (taxonomy.config.gstSlabs.isNotEmpty
                ? taxonomy.config.gstSlabs.first
                : 18),
        warehouseId:
            taxonomy.warehouses.isNotEmpty ? taxonomy.warehouses.first.id : '',
        warehouseLocation: taxonomy.warehouses.isNotEmpty
            ? taxonomy.warehouses.first.displayLabel
            : '',
      );

      if (existing != null) {
        initialForm = _mapProductToForm(existing, taxonomy);
      }

      List<CategoryFieldSchemaModel> fields =
          const <CategoryFieldSchemaModel>[];
      if (initialForm.childCategoryId.isNotEmpty) {
        fields = await repo.fetchCategoryFields(
          childCategoryId: initialForm.childCategoryId,
          productTypeId: initialForm.productTypeId,
          newLaunchCollectionId: initialForm.newLaunchCollectionId,
        );
      }

      state = state.copyWith(
        taxonomy: taxonomy,
        existingProduct: existing,
        form: initialForm,
        categoryFields: fields,
        isInitialized: true,
        isLoadingInit: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoadingInit: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoadingInit: false,
        errorMessage: 'Unable to initialize product form.',
      );
    }
  }

  ProductWizardForm _mapProductToForm(
    VendorProductModel p,
    VendorTaxonomyBundle taxonomy,
  ) {
    final rev = p.pendingRevision ?? const <String, dynamic>{};
    T pick<T>(String key, T fallback) {
      if (rev.containsKey(key) && rev[key] != null) {
        return rev[key] as T;
      }
      return fallback;
    }

    final rawRevHighlights = rev['highlights'];
    final highlights = rawRevHighlights is List
        ? rawRevHighlights.map((e) => e.toString()).toList()
        : p.highlights;

    final rawRevImageItems = rev['imageItems'];
    final imageItems = rawRevImageItems is List
        ? rawRevImageItems
            .whereType<Map>()
            .toList()
            .asMap()
            .entries
            .map(
              (e) => ProductImageItem.fromJson(
                Map<String, dynamic>.from(e.value),
                index: e.key,
              ),
            )
            .toList()
        : p.imageItems;

    final rawRevFaqs = rev['faqs'];
    final faqs = rawRevFaqs is List
        ? rawRevFaqs
            .whereType<Map>()
            .toList()
            .asMap()
            .entries
            .map(
              (e) => ProductFaqItem.fromJson(
                Map<String, dynamic>.from(e.value),
                index: e.key,
              ),
            )
            .toList()
        : p.faqs;

    final policy = rev['returnExchangePolicy'] is Map
        ? ProductReturnPolicy.fromJson(
            Map<String, dynamic>.from(rev['returnExchangePolicy'] as Map),
          )
        : p.returnExchangePolicy;

    final rawCatAttrs = rev['categoryAttributes'];
    final catAttrs = rawCatAttrs is Map
        ? Map<String, dynamic>.from(rawCatAttrs)
        : Map<String, dynamic>.from(p.categoryAttributes);

    return ProductWizardForm(
      mainCategoryId: p.mainCategoryId ?? '',
      childCategoryId: p.childCategoryId ?? '',
      productTypeId: p.productTypeId ?? '',
      newLaunchCollectionId: rev['newLaunchCollectionId']?.toString() ??
          (p.newLaunchCollectionId ?? ''),
      name: pick<String>('name', p.name),
      sku: p.sku,
      brand: p.brand,
      brandId: p.brandId ?? '',
      unit: rev['unit']?.toString() ?? p.unit,
      packSize: rev['packSize']?.toString() ?? (p.packSize ?? ''),
      categoryAttributes: catAttrs,
      specifications: Map<String, String>.from(p.specifications),
      optionGroups: p.attributes,
      variants: p.variants,
      applications: p.applications,
      priceText: (rev['price'] ?? p.price).toString(),
      mrpText: (rev['mrp'] ?? p.mrp).toString(),
      gstRate: (rev['gstRate'] as num?)?.toInt() ?? p.gstRate,
      hsnCode: p.hsnCode ?? '',
      stockCountText: p.stockCount.toString(),
      lowStockThresholdText: p.lowStockThreshold.toString(),
      moqText: (rev['moq'] ?? p.moq).toString(),
      rewardPointsText:
          (rev['rewardPointsPerUnit'] ?? rev['rewardPoints'] ?? p.rewardPointsPerUnit)
              .toString(),
      warehouseId: rev['warehouseId']?.toString() ??
          (p.warehouseId ??
              (taxonomy.warehouses.isNotEmpty
                  ? taxonomy.warehouses.first.id
                  : '')),
      warehouseLocation:
          rev['warehouseLocation']?.toString() ?? (p.warehouseLocation ?? ''),
      bulkPricing: p.bulkPricing,
      deliverySpeedAvailable: p.deliverySpeedAvailable.isNotEmpty
          ? p.deliverySpeedAvailable
          : taxonomy.config.supportedSpeeds,
      codAvailable: p.codAvailable,
      imageItems: imageItems,
      primaryImageId: rev['primaryImageId']?.toString() ??
          p.primaryImageId ??
          (imageItems.isNotEmpty ? imageItems.first.id : null),
      highlights: highlights,
      shortDescription:
          rev['shortDescription']?.toString() ?? (p.shortDescription ?? ''),
      descriptionHtml: rev['descriptionHtml']?.toString() ??
          (p.descriptionHtml.isNotEmpty ? p.descriptionHtml : p.description),
      faqs: faqs,
      returnExchangePolicy: policy,
    );
  }

  void updateForm(
      ProductWizardForm Function(ProductWizardForm current) updater) {
    state = state.copyWith(
      form: updater(state.form),
      clearError: true,
    );
  }

  Future<void> selectMainCategory(String mainCategoryId) async {
    final children = state.taxonomy.childrenForMain(mainCategoryId);
    final nextChild = children.length == 1 ? children.first.id : '';
    final types = nextChild.isNotEmpty
        ? state.taxonomy.typesForChild(nextChild)
        : const <ProductTypeNode>[];
    final nextType = types.length == 1 ? types.first.id : '';

    state = state.copyWith(
      form: state.form.copyWith(
        mainCategoryId: mainCategoryId,
        childCategoryId: nextChild,
        productTypeId: nextType,
        categoryAttributes: const <String, dynamic>{},
      ),
      categoryFields: const <CategoryFieldSchemaModel>[],
      clearError: true,
    );
    if (nextChild.isNotEmpty) {
      await _reloadCategoryFields(
        childCategoryId: nextChild,
        productTypeId: nextType,
        newLaunchCollectionId: state.form.newLaunchCollectionId,
      );
    }
  }

  Future<void> selectChildCategory(String childCategoryId) async {
    final types = state.taxonomy.typesForChild(childCategoryId);
    final nextType = types.length == 1 ? types.first.id : '';
    state = state.copyWith(
      form: state.form.copyWith(
        childCategoryId: childCategoryId,
        productTypeId: nextType,
        categoryAttributes: const <String, dynamic>{},
      ),
      clearError: true,
    );
    await _reloadCategoryFields(
      childCategoryId: childCategoryId,
      productTypeId: nextType,
      newLaunchCollectionId: state.form.newLaunchCollectionId,
    );
  }

  Future<void> selectProductType(String productTypeId) async {
    state = state.copyWith(
      form: state.form.copyWith(productTypeId: productTypeId),
      clearError: true,
    );
    if (state.form.childCategoryId.isNotEmpty) {
      await _reloadCategoryFields(
        childCategoryId: state.form.childCategoryId,
        productTypeId: productTypeId,
        newLaunchCollectionId: state.form.newLaunchCollectionId,
      );
    }
  }

  Future<void> selectNewLaunchCollection(String collectionId) async {
    state = state.copyWith(
      form: state.form.copyWith(newLaunchCollectionId: collectionId),
      clearError: true,
    );
    if (state.form.childCategoryId.isNotEmpty) {
      await _reloadCategoryFields(
        childCategoryId: state.form.childCategoryId,
        productTypeId: state.form.productTypeId,
        newLaunchCollectionId: collectionId,
      );
    }
  }

  Future<void> _reloadCategoryFields({
    required String childCategoryId,
    String? productTypeId,
    String? newLaunchCollectionId,
  }) async {
    if (childCategoryId.isEmpty) return;
    state = state.copyWith(isLoadingFields: true);
    try {
      final fields =
          await ref.read(productRepositoryProvider).fetchCategoryFields(
                childCategoryId: childCategoryId,
                productTypeId: productTypeId,
                newLaunchCollectionId: newLaunchCollectionId,
              );
      state = state.copyWith(categoryFields: fields, isLoadingFields: false);
    } catch (_) {
      state = state.copyWith(isLoadingFields: false);
    }
  }

  void setCategoryAttribute(String fieldKey, dynamic value) {
    final next = Map<String, dynamic>.from(state.form.categoryAttributes);
    if (value == null || (value is String && value.isEmpty)) {
      next.remove(fieldKey);
    } else {
      next[fieldKey] = value;
    }
    updateForm((f) => f.copyWith(categoryAttributes: next));
  }

  void generateVariantsFromOptionGroups() {
    final basePrice = state.form.parsedPrice ?? 1;
    final baseMrp = state.form.parsedMrp ?? basePrice;
    final baseStock = state.form.parsedStock ?? 0;
    final generated = ProductValidators.generateVariantMatrix(
      groups: state.form.optionGroups,
      baseSku: state.form.sku,
      basePrice: basePrice,
      baseMrp: baseMrp,
      defaultStock: baseStock,
    );
    updateForm((f) => f.copyWith(variants: generated));
  }

  Future<void> uploadImages(
    List<({Uint8List bytes, String fileName})> files,
  ) async {
    if (files.isEmpty) return;
    final currentImages = List<ProductImageItem>.from(state.form.imageItems);
    final remainingSlots =
        ProductValidators.maxProductImages - currentImages.length;
    if (remainingSlots <= 0) {
      state = state.copyWith(
        errorMessage:
            'Maximum ${ProductValidators.maxProductImages} images allowed.',
      );
      return;
    }

    final batch = files.take(remainingSlots).toList();
    for (final file in batch) {
      final validationErr = ProductValidators.validateImageBytes(
        bytes: file.bytes,
        fileName: file.fileName,
      );
      if (validationErr != null) {
        state = state.copyWith(errorMessage: validationErr);
        continue;
      }

      final tempId = 'up-${_uuid.v4()}';
      state = state.copyWith(
        uploadingImages: <UploadingProductImageItem>[
          ...state.uploadingImages,
          UploadingProductImageItem(tempId: tempId, fileName: file.fileName),
        ],
        clearError: true,
      );

      try {
        final uploaded = await ref
            .read(productRepositoryProvider)
            .uploadProductImage(
              bytes: file.bytes,
              fileName: file.fileName,
              onProgress: (sent, total) {
                if (total <= 0) return;
                final pct = (sent / total).clamp(0.0, 1.0);
                state = state.copyWith(
                  uploadingImages: state.uploadingImages
                      .map(
                        (u) =>
                            u.tempId == tempId ? u.copyWith(progress: pct) : u,
                      )
                      .toList(),
                );
              },
            );

        final newItem = ProductImageItem(
          id: uploaded.publicId?.isNotEmpty == true
              ? uploaded.publicId!
              : 'pimg-${DateTime.now().millisecondsSinceEpoch}',
          url: uploaded.url,
          fileName: file.fileName,
          mimeType: uploaded.format,
          fileSize: uploaded.bytes ?? file.bytes.length,
          width: uploaded.width,
          height: uploaded.height,
          sortOrder: state.form.imageItems.length,
        );

        final updatedList = <ProductImageItem>[
          ...state.form.imageItems,
          newItem,
        ];
        final nextPrimary = state.form.primaryImageId ?? newItem.id;
        state = state.copyWith(
          form: state.form.copyWith(
            imageItems: _reindexed(updatedList),
            primaryImageId: nextPrimary,
          ),
          uploadingImages:
              state.uploadingImages.where((u) => u.tempId != tempId).toList(),
        );
      } on AppException catch (e) {
        state = state.copyWith(
          uploadingImages:
              state.uploadingImages.where((u) => u.tempId != tempId).toList(),
          errorMessage: e.message,
        );
      } catch (_) {
        state = state.copyWith(
          uploadingImages:
              state.uploadingImages.where((u) => u.tempId != tempId).toList(),
          errorMessage: 'Failed to upload ${file.fileName}.',
        );
      }
    }
  }

  void setPrimaryImage(String imageId) {
    final list = List<ProductImageItem>.from(state.form.imageItems);
    final idx = list.indexWhere((img) => img.id == imageId);
    if (idx == -1) return;
    final selected = list.removeAt(idx);
    list.insert(0, selected);
    updateForm(
      (f) => f.copyWith(
        imageItems: _reindexed(list),
        primaryImageId: imageId,
      ),
    );
  }

  void moveImage(int fromIndex, int toIndex) {
    final list = List<ProductImageItem>.from(state.form.imageItems);
    if (fromIndex < 0 ||
        fromIndex >= list.length ||
        toIndex < 0 ||
        toIndex >= list.length) {
      return;
    }
    final item = list.removeAt(fromIndex);
    list.insert(toIndex, item);
    final reindexed = _reindexed(list);
    updateForm(
      (f) => f.copyWith(
        imageItems: reindexed,
        primaryImageId: reindexed.isNotEmpty ? reindexed.first.id : null,
      ),
    );
  }

  void removeImage(String imageId) {
    final remaining =
        state.form.imageItems.where((img) => img.id != imageId).toList();
    final reindexed = _reindexed(remaining);
    final nextPrimary = state.form.primaryImageId == imageId
        ? (reindexed.isNotEmpty ? reindexed.first.id : null)
        : state.form.primaryImageId;
    updateForm(
      (f) => f.copyWith(
        imageItems: reindexed,
        primaryImageId: nextPrimary,
        clearPrimaryImageId: nextPrimary == null,
      ),
    );
  }

  List<ProductImageItem> _reindexed(List<ProductImageItem> items) {
    return items
        .asMap()
        .entries
        .map((e) => e.value.copyWith(sortOrder: e.key))
        .toList();
  }

  void goToStep(int step) {
    if (step < 0 || step > 4) return;
    if (step > state.currentStep) {
      final err = validateStep(state.currentStep, forSubmission: true);
      if (err != null) {
        state = state.copyWith(errorMessage: err);
        return;
      }
    }
    state = state.copyWith(currentStep: step, clearError: true);
  }

  String? validateStep(int step, {required bool forSubmission}) {
    final f = state.form;
    switch (step) {
      case 0:
        final nameErr = ProductValidators.validateProductName(f.name);
        if (nameErr != null) return nameErr;
        final skuErr = ProductValidators.validateSku(f.sku);
        if (skuErr != null) return skuErr;
        if (forSubmission) {
          final brandErr = ProductValidators.validateBrand(f.brand);
          if (brandErr != null) return brandErr;
          if (f.mainCategoryId.isEmpty || f.childCategoryId.isEmpty) {
            return 'Select a Main Category and Child Category.';
          }
          final availableTypes =
              state.taxonomy.typesForChild(f.childCategoryId);
          if (availableTypes.isNotEmpty && f.productTypeId.isEmpty) {
            return 'Select a Product Type for the selected category.';
          }
        }
        return null;
      case 1:
        final dynErr = ProductValidators.validateDynamicCategoryAttributes(
          schemas: state.categoryFields,
          values: f.categoryAttributes,
          isDraft: !forSubmission,
        );
        if (dynErr != null) return dynErr;
        for (var i = 0; i < f.variants.length; i++) {
          final v = f.variants[i];
          final vErr = ProductValidators.validatePriceAndMrp(
            price: v.price,
            mrp: v.mrp,
          );
          if (vErr != null) return 'Variant "${v.label}": $vErr';
          if (v.stockCount < 0) {
            return 'Variant "${v.label}": Stock cannot be negative.';
          }
        }
        return null;
      case 2:
        final priceErr = ProductValidators.validatePriceAndMrp(
          price: f.parsedPrice,
          mrp: f.parsedMrp,
        );
        if (priceErr != null && (forSubmission || f.priceText.isNotEmpty)) {
          return priceErr;
        }
        final hsnErr = ProductValidators.validateHsnCode(f.hsnCode);
        if (hsnErr != null) return hsnErr;
        final stockErr = ProductValidators.validateStockAndMoq(
          stockCount: f.parsedStock,
          moq: f.parsedMoq,
        );
        if (stockErr != null) return stockErr;
        final rewardErr =
            ProductValidators.validateRewardPointsPerUnit(f.rewardPointsText);
        if (rewardErr != null) return rewardErr;
        return ProductValidators.validateBulkPricing(
          tiers: f.bulkPricing,
          basePrice: f.parsedPrice ?? 0,
        );
      case 3:
        final imgErr = ProductValidators.validateImagesForSubmit(
          images: f.imageItems,
          isDraft: !forSubmission,
        );
        if (imgErr != null) return imgErr;
        final hlErr = ProductValidators.validateHighlights(
          highlights: f.highlights,
          isDraft: !forSubmission,
        );
        if (hlErr != null) return hlErr;
        final descErr = ProductValidators.validateDescription(
          descriptionHtml: f.descriptionHtml,
          isDraft: !forSubmission,
        );
        if (descErr != null) return descErr;
        final faqErr = ProductValidators.validateFaqs(f.faqs);
        if (faqErr != null) return faqErr;
        return ProductValidators.validateReturnPolicy(f.returnExchangePolicy);
      default:
        return null;
    }
  }

  String? validateAllForSubmission() {
    for (var step = 0; step <= 3; step++) {
      final err = validateStep(step, forSubmission: true);
      if (err != null) return err;
    }
    return null;
  }

  Future<bool> saveDraft() => _submit(isDraft: true);

  Future<bool> submitForApproval() => _submit(isDraft: false);

  Future<bool> _submit({required bool isDraft}) async {
    if (state.isSubmitting) return false;
    if (state.hasActiveUploads) {
      state = state.copyWith(
        errorMessage: 'Wait for active image uploads to finish first.',
      );
      return false;
    }

    if (isDraft) {
      final step0Err = validateStep(0, forSubmission: false);
      if (step0Err != null) {
        state = state.copyWith(errorMessage: step0Err, currentStep: 0);
        return false;
      }
    } else {
      for (var step = 0; step <= 3; step++) {
        final err = validateStep(step, forSubmission: true);
        if (err != null) {
          state = state.copyWith(errorMessage: err, currentStep: step);
          return false;
        }
      }
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearSubmissionResult: true,
    );

    final f = state.form;
    final sanitizedHtml = ProductValidators.sanitizeDescriptionHtml(
      f.descriptionHtml,
    );
    final plainDesc = ProductValidators.stripHtmlToText(sanitizedHtml);
    final orderedImages = _reindexed(f.imageItems);
    final payload = <String, dynamic>{
      'name': f.name.trim(),
      'sku': f.sku.trim(),
      'brand': f.brand.trim(),
      if (f.brandId.trim().isNotEmpty) 'brandId': f.brandId.trim(),
      if (f.mainCategoryId.isNotEmpty) 'mainCategoryId': f.mainCategoryId,
      if (f.childCategoryId.isNotEmpty) 'childCategoryId': f.childCategoryId,
      if (f.productTypeId.isNotEmpty) 'productTypeId': f.productTypeId,
      'newLaunchCollectionId':
          f.newLaunchCollectionId.isNotEmpty ? f.newLaunchCollectionId : null,
      'isNewLaunch': f.newLaunchCollectionId.isNotEmpty,
      'price': f.parsedPrice ?? 0,
      'mrp': f.parsedMrp ?? (f.parsedPrice ?? 0),
      'gstRate': f.gstRate,
      if (f.hsnCode.trim().isNotEmpty) 'hsnCode': f.hsnCode.trim(),
      'unit': f.unit.trim().isEmpty ? 'Unit' : f.unit.trim(),
      if (f.packSize.trim().isNotEmpty) 'packSize': f.packSize.trim(),
      'stockCount': f.parsedStock ?? 0,
      'lowStockThreshold': f.parsedLowStock ?? 10,
      'moq': f.parsedMoq ?? 1,
      'rewardPointsPerUnit': f.parsedRewardPoints,
      'rewardPoints': f.parsedRewardPoints,
      if (f.warehouseId.isNotEmpty) 'warehouseId': f.warehouseId,
      if (f.warehouseLocation.isNotEmpty)
        'warehouseLocation': f.warehouseLocation,
      'deliverySpeedAvailable': f.deliverySpeedAvailable,
      'codAvailable': f.codAvailable,
      'categoryAttributes': f.categoryAttributes,
      'specifications': f.specifications,
      'attributes': f.optionGroups.map((g) => g.toJson()).toList(),
      'variants': f.variants.map((v) => v.toJson()).toList(),
      'bulkPricing': f.bulkPricing.map((b) => b.toJson()).toList(),
      'applications': f.applications,
      'imageItems': orderedImages.map((img) => img.toJson()).toList(),
      'images': orderedImages.map((img) => img.url).toList(),
      if (orderedImages.isNotEmpty)
        'primaryImageId': f.primaryImageId ?? orderedImages.first.id,
      'highlights':
          f.highlights.map((h) => h.trim()).where((h) => h.isNotEmpty).toList(),
      if (f.shortDescription.trim().isNotEmpty)
        'shortDescription': f.shortDescription.trim(),
      'description': plainDesc,
      'descriptionHtml': sanitizedHtml,
      'faqs': f.faqs.map((faq) => faq.toJson()).toList(),
      'returnExchangePolicy': f.returnExchangePolicy.toJson(),
      'isDraft': isDraft,
      'submitForApproval': !isDraft,
      'enforceCategoryFields': !isDraft,
    };

    try {
      final repo = ref.read(productRepositoryProvider);
      final VendorProductMutationResult result;
      if (state.isEditMode) {
        result = await repo.updateProduct(id: productId!, payload: payload);
      } else {
        _idempotencyKey ??= 'mob-prod-${_uuid.v4()}';
        result = await repo.createProduct(
          payload: payload,
          idempotencyKey: _idempotencyKey!,
        );
        _idempotencyKey = null;
      }

      state = state.copyWith(
        isSubmitting: false,
        submissionResult: result,
        existingProduct: result.product,
      );
      ref.read(productListControllerProvider.notifier).refresh();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to save product right now. Please try again.',
      );
      return false;
    }
  }
}
