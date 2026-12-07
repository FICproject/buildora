import 'package:equatable/equatable.dart';

/// Approval lifecycle states persisted on backend `VendorProduct` records.
enum ProductApprovalStatus {
  draft('DRAFT', 'Draft'),
  pendingApproval('PENDING_APPROVAL', 'Pending Approval'),
  approved('APPROVED', 'Approved'),
  rejected('REJECTED', 'Rejected');

  const ProductApprovalStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ProductApprovalStatus fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return ProductApprovalStatus.values.firstWhere(
      (e) => e.apiValue == normalized,
      orElse: () => ProductApprovalStatus.draft,
    );
  }
}

/// Display badge state returned by `resolveVendorProductDisplayStatus`.
enum ProductDisplayStatus {
  all('ALL', 'All Products'),
  draft('DRAFT', 'Draft'),
  pendingApproval('PENDING_APPROVAL', 'Pending Approval'),
  approved('APPROVED', 'Approved'),
  active('ACTIVE', 'Active'),
  inactive('INACTIVE', 'Inactive'),
  rejected('REJECTED', 'Rejected'),
  outOfStock('OUT_OF_STOCK', 'Out of Stock'),
  lowStock('LOW_STOCK', 'Low Stock'),
  suspended('SUSPENDED', 'Suspended');

  const ProductDisplayStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ProductDisplayStatus fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return ProductDisplayStatus.values.firstWhere(
      (e) => e.apiValue == normalized,
      orElse: () => ProductDisplayStatus.draft,
    );
  }
}

/// Supported return & exchange policies mirrored from `packages/validation`.
enum ReturnExchangePolicyType {
  returnAndExchange('RETURN_AND_EXCHANGE', 'Return & Exchange'),
  returnOnly('RETURN_ONLY', 'Return Only'),
  exchangeOnly('EXCHANGE_ONLY', 'Exchange Only'),
  noReturnNoExchange('NO_RETURN_NO_EXCHANGE', 'No Return / No Exchange');

  const ReturnExchangePolicyType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get allowsReturn =>
      this == ReturnExchangePolicyType.returnAndExchange ||
      this == ReturnExchangePolicyType.returnOnly;

  bool get allowsExchange =>
      this == ReturnExchangePolicyType.returnAndExchange ||
      this == ReturnExchangePolicyType.exchangeOnly;

  static ReturnExchangePolicyType fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return ReturnExchangePolicyType.values.firstWhere(
      (e) => e.apiValue == normalized,
      orElse: () => ReturnExchangePolicyType.returnAndExchange,
    );
  }
}

/// Query filters and sort order for Vendor Product List.
enum ProductSortOrder {
  latest('Latest Updated'),
  nameAsc('Name (A-Z)'),
  priceLowToHigh('Price (Low-High)'),
  priceHighToLow('Price (High-Low)'),
  stockLowToHigh('Stock (Low-High)');

  const ProductSortOrder(this.label);

  final String label;
}

class ProductImageItem extends Equatable {
  const ProductImageItem({
    required this.id,
    required this.url,
    this.fileName,
    this.mimeType,
    this.fileSize,
    this.width,
    this.height,
    this.storageProvider,
    this.storageKey,
    this.uploadedAt,
    this.sortOrder = 0,
  });

  final String id;
  final String url;
  final String? fileName;
  final String? mimeType;
  final int? fileSize;
  final int? width;
  final int? height;
  final String? storageProvider;
  final String? storageKey;
  final String? uploadedAt;
  final int sortOrder;

  ProductImageItem copyWith({
    String? id,
    String? url,
    String? fileName,
    String? mimeType,
    int? fileSize,
    int? width,
    int? height,
    String? storageProvider,
    String? storageKey,
    String? uploadedAt,
    int? sortOrder,
  }) {
    return ProductImageItem(
      id: id ?? this.id,
      url: url ?? this.url,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      fileSize: fileSize ?? this.fileSize,
      width: width ?? this.width,
      height: height ?? this.height,
      storageProvider: storageProvider ?? this.storageProvider,
      storageKey: storageKey ?? this.storageKey,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'url': url,
      if (fileName != null) 'fileName': fileName,
      if (mimeType != null) 'mimeType': mimeType,
      if (fileSize != null) 'fileSize': fileSize,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (storageProvider != null) 'storageProvider': storageProvider,
      if (storageKey != null) 'storageKey': storageKey,
      if (uploadedAt != null) 'uploadedAt': uploadedAt,
      'sortOrder': sortOrder,
    };
  }

  factory ProductImageItem.fromJson(Map<String, dynamic> json,
      {int index = 0}) {
    return ProductImageItem(
      id: json['id']?.toString() ?? 'pimg-${index + 1}',
      url: json['url']?.toString() ?? '',
      fileName: json['fileName']?.toString(),
      mimeType: json['mimeType']?.toString(),
      fileSize: _toInt(json['fileSize']),
      width: _toInt(json['width']),
      height: _toInt(json['height']),
      storageProvider: json['storageProvider']?.toString(),
      storageKey: json['storageKey']?.toString(),
      uploadedAt: json['uploadedAt']?.toString(),
      sortOrder: _toInt(json['sortOrder']) ?? index,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        url,
        fileName,
        mimeType,
        fileSize,
        width,
        height,
        sortOrder,
      ];
}

class ProductFaqItem extends Equatable {
  const ProductFaqItem({
    required this.id,
    required this.question,
    required this.answer,
  });

  final String id;
  final String question;
  final String answer;

  ProductFaqItem copyWith({
    String? id,
    String? question,
    String? answer,
  }) {
    return ProductFaqItem(
      id: id ?? this.id,
      question: question ?? this.question,
      answer: answer ?? this.answer,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'question': question,
        'answer': answer,
      };

  factory ProductFaqItem.fromJson(Map<String, dynamic> json, {int index = 0}) {
    return ProductFaqItem(
      id: json['id']?.toString() ?? 'faq-${index + 1}',
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[id, question, answer];
}

class ProductReturnPolicy extends Equatable {
  const ProductReturnPolicy({
    this.policyType = ReturnExchangePolicyType.returnAndExchange,
    this.returnWindowDays = 7,
    this.exchangeWindowDays = 7,
    this.conditions = const <String>[],
    this.customNotes,
    this.pickupAvailable = true,
    this.damagedWrongItemOverride = true,
  });

  final ReturnExchangePolicyType policyType;
  final int returnWindowDays;
  final int exchangeWindowDays;
  final List<String> conditions;
  final String? customNotes;
  final bool pickupAvailable;
  final bool damagedWrongItemOverride;

  ProductReturnPolicy copyWith({
    ReturnExchangePolicyType? policyType,
    int? returnWindowDays,
    int? exchangeWindowDays,
    List<String>? conditions,
    String? customNotes,
    bool? pickupAvailable,
    bool? damagedWrongItemOverride,
  }) {
    return ProductReturnPolicy(
      policyType: policyType ?? this.policyType,
      returnWindowDays: returnWindowDays ?? this.returnWindowDays,
      exchangeWindowDays: exchangeWindowDays ?? this.exchangeWindowDays,
      conditions: conditions ?? this.conditions,
      customNotes: customNotes ?? this.customNotes,
      pickupAvailable: pickupAvailable ?? this.pickupAvailable,
      damagedWrongItemOverride:
          damagedWrongItemOverride ?? this.damagedWrongItemOverride,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'policyType': policyType.apiValue,
        if (policyType.allowsReturn) 'returnWindowDays': returnWindowDays,
        if (policyType.allowsExchange) 'exchangeWindowDays': exchangeWindowDays,
        'conditions': conditions,
        if (customNotes != null && customNotes!.trim().isNotEmpty)
          'customNotes': customNotes!.trim(),
        'pickupAvailable': pickupAvailable,
        'damagedWrongItemOverride': true,
      };

  factory ProductReturnPolicy.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) {
      return const ProductReturnPolicy();
    }
    return ProductReturnPolicy(
      policyType:
          ReturnExchangePolicyType.fromApi(json['policyType']?.toString()),
      returnWindowDays: _toInt(json['returnWindowDays']) ?? 7,
      exchangeWindowDays: _toInt(json['exchangeWindowDays']) ?? 7,
      conditions: _toStringList(json['conditions']),
      customNotes: json['customNotes']?.toString(),
      pickupAvailable: json['pickupAvailable'] != false,
      damagedWrongItemOverride: json['damagedWrongItemOverride'] != false,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        policyType,
        returnWindowDays,
        exchangeWindowDays,
        conditions,
        customNotes,
        pickupAvailable,
        damagedWrongItemOverride,
      ];
}

class ProductAttributeOptionGroup extends Equatable {
  const ProductAttributeOptionGroup({
    required this.name,
    required this.values,
  });

  final String name;
  final List<String> values;

  ProductAttributeOptionGroup copyWith({
    String? name,
    List<String>? values,
  }) {
    return ProductAttributeOptionGroup(
      name: name ?? this.name,
      values: values ?? this.values,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'values': values,
      };

  factory ProductAttributeOptionGroup.fromJson(Map<String, dynamic> json) {
    return ProductAttributeOptionGroup(
      name: json['name']?.toString() ?? '',
      values: _toStringList(json['values']),
    );
  }

  @override
  List<Object?> get props => <Object?>[name, values];
}

class ProductVariantItem extends Equatable {
  const ProductVariantItem({
    required this.id,
    required this.label,
    required this.sku,
    required this.price,
    required this.mrp,
    required this.stockCount,
    this.attributes = const <String, String>{},
    this.weightGrams,
  });

  final String id;
  final String label;
  final String sku;
  final double price;
  final double mrp;
  final int stockCount;
  final Map<String, String> attributes;
  final int? weightGrams;

  ProductVariantItem copyWith({
    String? id,
    String? label,
    String? sku,
    double? price,
    double? mrp,
    int? stockCount,
    Map<String, String>? attributes,
    int? weightGrams,
  }) {
    return ProductVariantItem(
      id: id ?? this.id,
      label: label ?? this.label,
      sku: sku ?? this.sku,
      price: price ?? this.price,
      mrp: mrp ?? this.mrp,
      stockCount: stockCount ?? this.stockCount,
      attributes: attributes ?? this.attributes,
      weightGrams: weightGrams ?? this.weightGrams,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'sku': sku,
        'price': price,
        'mrp': mrp,
        'stockCount': stockCount,
        if (attributes.isNotEmpty) 'attributes': attributes,
        if (weightGrams != null) 'weightGrams': weightGrams,
      };

  factory ProductVariantItem.fromJson(Map<String, dynamic> json,
      {int index = 0}) {
    final rawAttrs = json['attributes'];
    final mappedAttrs = <String, String>{};
    if (rawAttrs is Map) {
      rawAttrs.forEach((key, value) {
        if (key != null && value != null) {
          mappedAttrs[key.toString()] = value.toString();
        }
      });
    }
    return ProductVariantItem(
      id: json['id']?.toString() ?? 'var-${index + 1}',
      label: json['label']?.toString() ??
          json['name']?.toString() ??
          (mappedAttrs.values.isNotEmpty
              ? mappedAttrs.values.join(' / ')
              : 'Variant ${index + 1}'),
      sku: json['sku']?.toString() ?? '',
      price: _toDouble(json['price']) ?? 0,
      mrp: _toDouble(json['mrp']) ?? (_toDouble(json['price']) ?? 0),
      stockCount: _toInt(json['stockCount']) ?? (_toInt(json['stock']) ?? 0),
      attributes: mappedAttrs,
      weightGrams: _toInt(json['weightGrams']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        label,
        sku,
        price,
        mrp,
        stockCount,
        attributes,
        weightGrams,
      ];
}

class BulkPricingTier extends Equatable {
  const BulkPricingTier({
    required this.minQty,
    required this.price,
  });

  final int minQty;
  final double price;

  BulkPricingTier copyWith({int? minQty, double? price}) {
    return BulkPricingTier(
      minQty: minQty ?? this.minQty,
      price: price ?? this.price,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'minQty': minQty,
        'price': price,
        'pricePerUnit': price,
      };

  factory BulkPricingTier.fromJson(Map<String, dynamic> json) {
    return BulkPricingTier(
      minQty: _toInt(json['minQty']) ?? 1,
      price: _toDouble(json['price']) ?? (_toDouble(json['pricePerUnit']) ?? 0),
    );
  }

  @override
  List<Object?> get props => <Object?>[minQty, price];
}

class ProductRejectionHistoryEntry extends Equatable {
  const ProductRejectionHistoryEntry({
    required this.reason,
    required this.rejectedAt,
    this.rejectedBy,
    this.version,
  });

  final String reason;
  final String rejectedAt;
  final String? rejectedBy;
  final int? version;

  factory ProductRejectionHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ProductRejectionHistoryEntry(
      reason: json['reason']?.toString() ?? '',
      rejectedAt: json['rejectedAt']?.toString() ?? '',
      rejectedBy: json['rejectedBy']?.toString(),
      version: _toInt(json['version']),
    );
  }

  @override
  List<Object?> get props => <Object?>[reason, rejectedAt, rejectedBy, version];
}

class ProductVersionHistoryEntry extends Equatable {
  const ProductVersionHistoryEntry({
    required this.version,
    required this.action,
    required this.timestamp,
    this.actor,
  });

  final int version;
  final String action;
  final String timestamp;
  final String? actor;

  factory ProductVersionHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ProductVersionHistoryEntry(
      version: _toInt(json['version']) ?? 1,
      action: json['action']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      actor: json['actor']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[version, action, timestamp, actor];
}

class MainCategoryNode extends Equatable {
  const MainCategoryNode({
    required this.id,
    required this.name,
    required this.slug,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String slug;
  final bool isActive;

  factory MainCategoryNode.fromJson(Map<String, dynamic> json) {
    return MainCategoryNode(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      isActive: json['isActive'] != false,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, slug, isActive];
}

class ChildCategoryNode extends Equatable {
  const ChildCategoryNode({
    required this.id,
    required this.mainCategoryId,
    required this.name,
    required this.slug,
    this.isActive = true,
  });

  final String id;
  final String mainCategoryId;
  final String name;
  final String slug;
  final bool isActive;

  factory ChildCategoryNode.fromJson(Map<String, dynamic> json) {
    return ChildCategoryNode(
      id: json['id']?.toString() ?? '',
      mainCategoryId: json['mainCategoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      isActive: json['isActive'] != false,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, mainCategoryId, name, slug, isActive];
}

class ProductTypeNode extends Equatable {
  const ProductTypeNode({
    required this.id,
    required this.childCategoryId,
    required this.name,
    required this.slug,
    this.isActive = true,
  });

  final String id;
  final String childCategoryId;
  final String name;
  final String slug;
  final bool isActive;

  factory ProductTypeNode.fromJson(Map<String, dynamic> json) {
    return ProductTypeNode(
      id: json['id']?.toString() ?? '',
      childCategoryId: json['childCategoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      isActive: json['isActive'] != false,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, childCategoryId, name, slug, isActive];
}

class NewLaunchCollectionNode extends Equatable {
  const NewLaunchCollectionNode({
    required this.id,
    required this.title,
    required this.slug,
    this.isActive = true,
  });

  final String id;
  final String title;
  final String slug;
  final bool isActive;

  factory NewLaunchCollectionNode.fromJson(Map<String, dynamic> json) {
    return NewLaunchCollectionNode(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      isActive: json['isActive'] != false,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, title, slug, isActive];
}

class CatalogBrandNode extends Equatable {
  const CatalogBrandNode({
    required this.id,
    required this.name,
    this.slug,
  });

  final String id;
  final String name;
  final String? slug;

  factory CatalogBrandNode.fromJson(Map<String, dynamic> json) {
    return CatalogBrandNode(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, slug];
}

class CatalogWarehouseNode extends Equatable {
  const CatalogWarehouseNode({
    required this.id,
    required this.name,
    this.city,
    this.address,
  });

  final String id;
  final String name;
  final String? city;
  final String? address;

  String get displayLabel {
    if (city != null && city!.trim().isNotEmpty) {
      return '$name ($city)';
    }
    return name;
  }

  factory CatalogWarehouseNode.fromJson(Map<String, dynamic> json) {
    return CatalogWarehouseNode(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? json['warehouseName']?.toString() ?? '',
      city: json['city']?.toString(),
      address: json['address']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, city, address];
}

class CategoryFieldSchemaModel extends Equatable {
  const CategoryFieldSchemaModel({
    required this.fieldKey,
    required this.label,
    required this.fieldType,
    this.isRequired = false,
    this.options = const <String>[],
    this.unit,
    this.placeholder,
    this.min,
    this.max,
  });

  final String fieldKey;
  final String label;
  final String
      fieldType; // text, textarea, number, dropdown, select, multiselect, checkbox, boolean
  final bool isRequired;
  final List<String> options;
  final String? unit;
  final String? placeholder;
  final double? min;
  final double? max;

  factory CategoryFieldSchemaModel.fromJson(Map<String, dynamic> json) {
    return CategoryFieldSchemaModel(
      fieldKey: json['fieldKey']?.toString() ?? json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? json['name']?.toString() ?? '',
      fieldType:
          (json['fieldType']?.toString() ?? json['type']?.toString() ?? 'text')
              .toLowerCase(),
      isRequired: json['isRequired'] == true || json['required'] == true,
      options: _toStringList(json['options']),
      unit: json['unit']?.toString(),
      placeholder: json['placeholder']?.toString(),
      min: _toDouble(json['min']),
      max: _toDouble(json['max']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        fieldKey,
        label,
        fieldType,
        isRequired,
        options,
        unit,
        placeholder,
        min,
        max,
      ];
}

class VendorTaxonomyConfig extends Equatable {
  const VendorTaxonomyConfig({
    this.gstSlabs = const <int>[0, 5, 12, 18, 28],
    this.supportedSpeeds = const <String>[
      '60-min Express',
      'Standard Same-Day',
    ],
    this.commissionRate = 6.0,
    this.freeShippingThreshold = 1000.0,
  });

  final List<int> gstSlabs;
  final List<String> supportedSpeeds;
  final double commissionRate;
  final double freeShippingThreshold;

  factory VendorTaxonomyConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const VendorTaxonomyConfig();
    final rawSlabs = json['gstSlabs'];
    final slabs = rawSlabs is List
        ? rawSlabs.map((e) => _toInt(e)).whereType<int>().toList()
        : const <int>[0, 5, 12, 18, 28];
    final speeds = _toStringList(json['supportedSpeeds']);
    return VendorTaxonomyConfig(
      gstSlabs: slabs.isNotEmpty ? slabs : const <int>[0, 5, 12, 18, 28],
      supportedSpeeds: speeds.isNotEmpty
          ? speeds
          : const <String>['60-min Express', 'Standard Same-Day'],
      commissionRate: _toDouble(json['commissionRate']) ?? 6.0,
      freeShippingThreshold: _toDouble(json['freeShippingThreshold']) ?? 1000.0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        gstSlabs,
        supportedSpeeds,
        commissionRate,
        freeShippingThreshold
      ];
}

class VendorTaxonomyBundle extends Equatable {
  const VendorTaxonomyBundle({
    this.mainCategories = const <MainCategoryNode>[],
    this.childCategories = const <ChildCategoryNode>[],
    this.productTypes = const <ProductTypeNode>[],
    this.newLaunchCollections = const <NewLaunchCollectionNode>[],
    this.brands = const <CatalogBrandNode>[],
    this.warehouses = const <CatalogWarehouseNode>[],
    this.config = const VendorTaxonomyConfig(),
  });

  final List<MainCategoryNode> mainCategories;
  final List<ChildCategoryNode> childCategories;
  final List<ProductTypeNode> productTypes;
  final List<NewLaunchCollectionNode> newLaunchCollections;
  final List<CatalogBrandNode> brands;
  final List<CatalogWarehouseNode> warehouses;
  final VendorTaxonomyConfig config;

  List<ChildCategoryNode> childrenForMain(String? mainCategoryId) {
    if (mainCategoryId == null || mainCategoryId.isEmpty) {
      return childCategories;
    }
    return childCategories
        .where((c) => c.mainCategoryId == mainCategoryId)
        .toList();
  }

  List<ProductTypeNode> typesForChild(String? childCategoryId) {
    if (childCategoryId == null || childCategoryId.isEmpty) {
      return const <ProductTypeNode>[];
    }
    return productTypes
        .where((t) => t.childCategoryId == childCategoryId)
        .toList();
  }

  factory VendorTaxonomyBundle.fromJson(Map<String, dynamic> json) {
    final mains =
        (json['mainCategories'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map((e) => MainCategoryNode.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    final children = (json['childCategories'] as List<dynamic>? ??
            const <dynamic>[])
        .whereType<Map>()
        .map((e) => ChildCategoryNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final types = (json['productTypes'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) => ProductTypeNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final collections = (json['newLaunchCollections'] as List<dynamic>? ??
            const <dynamic>[])
        .whereType<Map>()
        .map(
          (e) => NewLaunchCollectionNode.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
    final brands = (json['brands'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) => CatalogBrandNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final warehouses = (json['warehouses'] as List<dynamic>? ??
            const <dynamic>[])
        .whereType<Map>()
        .map((e) => CatalogWarehouseNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final cfgJson = json['config'] is Map
        ? Map<String, dynamic>.from(json['config'] as Map)
        : null;
    return VendorTaxonomyBundle(
      mainCategories: mains,
      childCategories: children,
      productTypes: types,
      newLaunchCollections: collections,
      brands: brands,
      warehouses: warehouses,
      config: VendorTaxonomyConfig.fromJson(cfgJson),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        mainCategories,
        childCategories,
        productTypes,
        newLaunchCollections,
        brands,
        warehouses,
        config,
      ];
}

class VendorProductModel extends Equatable {
  const VendorProductModel({
    required this.id,
    required this.vendorId,
    required this.name,
    required this.sku,
    required this.brand,
    this.brandId,
    this.mainCategoryId,
    this.mainCategoryName,
    this.mainCategorySlug,
    this.childCategoryId,
    this.childCategoryName,
    this.childCategorySlug,
    this.productTypeId,
    this.productTypeName,
    this.productTypeSlug,
    this.newLaunchCollectionId,
    this.newLaunchCollectionTitle,
    this.isNewLaunch = false,
    required this.price,
    required this.mrp,
    this.gstRate = 18,
    this.hsnCode,
    this.unit = 'Unit',
    this.packSize,
    this.stockCount = 0,
    this.lowStockThreshold = 10,
    this.moq = 1,
    this.rewardPointsPerUnit = 0,
    this.warehouseId,
    this.warehouseLocation,
    this.deliverySpeedAvailable = const <String>[],
    this.codAvailable = true,
    this.imageItems = const <ProductImageItem>[],
    this.images = const <String>[],
    this.primaryImageId,
    this.highlights = const <String>[],
    this.shortDescription,
    this.description = '',
    this.descriptionHtml = '',
    this.faqs = const <ProductFaqItem>[],
    this.returnExchangePolicy = const ProductReturnPolicy(),
    this.categoryAttributes = const <String, dynamic>{},
    this.specifications = const <String, String>{},
    this.attributes = const <ProductAttributeOptionGroup>[],
    this.variants = const <ProductVariantItem>[],
    this.bulkPricing = const <BulkPricingTier>[],
    this.applications = const <String>[],
    this.approvalStatus = ProductApprovalStatus.draft,
    this.displayStatus = ProductDisplayStatus.draft,
    this.isActive = false,
    this.isSuspended = false,
    this.rejectionReason,
    this.suspensionReason,
    this.rejectionHistory = const <ProductRejectionHistoryEntry>[],
    this.versionHistory = const <ProductVersionHistoryEntry>[],
    this.revisionStatus,
    this.hasPendingChanges = false,
    this.pendingRevision,
    this.categoryHierarchyActive = true,
    this.version = 1,
    this.createdAt,
    this.updatedAt,
    this.submittedAt,
  });

  final String id;
  final String vendorId;
  final String name;
  final String sku;
  final String brand;
  final String? brandId;
  final String? mainCategoryId;
  final String? mainCategoryName;
  final String? mainCategorySlug;
  final String? childCategoryId;
  final String? childCategoryName;
  final String? childCategorySlug;
  final String? productTypeId;
  final String? productTypeName;
  final String? productTypeSlug;
  final String? newLaunchCollectionId;
  final String? newLaunchCollectionTitle;
  final bool isNewLaunch;
  final double price;
  final double mrp;
  final int gstRate;
  final String? hsnCode;
  final String unit;
  final String? packSize;
  final int stockCount;
  final int lowStockThreshold;
  final int moq;
  final int rewardPointsPerUnit;
  final String? warehouseId;
  final String? warehouseLocation;
  final List<String> deliverySpeedAvailable;
  final bool codAvailable;
  final List<ProductImageItem> imageItems;
  final List<String> images;
  final String? primaryImageId;
  final List<String> highlights;
  final String? shortDescription;
  final String description;
  final String descriptionHtml;
  final List<ProductFaqItem> faqs;
  final ProductReturnPolicy returnExchangePolicy;
  final Map<String, dynamic> categoryAttributes;
  final Map<String, String> specifications;
  final List<ProductAttributeOptionGroup> attributes;
  final List<ProductVariantItem> variants;
  final List<BulkPricingTier> bulkPricing;
  final List<String> applications;
  final ProductApprovalStatus approvalStatus;
  final ProductDisplayStatus displayStatus;
  final bool isActive;
  final bool isSuspended;
  final String? rejectionReason;
  final String? suspensionReason;
  final List<ProductRejectionHistoryEntry> rejectionHistory;
  final List<ProductVersionHistoryEntry> versionHistory;
  final String? revisionStatus;
  final bool hasPendingChanges;
  final Map<String, dynamic>? pendingRevision;
  final bool categoryHierarchyActive;
  final int version;
  final String? createdAt;
  final String? updatedAt;
  final String? submittedAt;

  String? get primaryThumbnailUrl {
    if (primaryImageId != null) {
      for (final img in imageItems) {
        if (img.id == primaryImageId && img.url.isNotEmpty) {
          return img.url;
        }
      }
    }
    if (imageItems.isNotEmpty && imageItems.first.url.isNotEmpty) {
      return imageItems.first.url;
    }
    if (images.isNotEmpty && images.first.isNotEmpty) {
      return images.first;
    }
    return null;
  }

  String get categoryPathLabel {
    final parts = <String>[
      if (mainCategoryName != null && mainCategoryName!.trim().isNotEmpty)
        mainCategoryName!.trim(),
      if (childCategoryName != null && childCategoryName!.trim().isNotEmpty)
        childCategoryName!.trim(),
      if (productTypeName != null && productTypeName!.trim().isNotEmpty)
        productTypeName!.trim(),
    ];
    return parts.isEmpty ? 'Uncategorized' : parts.join(' > ');
  }

  int get discountPercent {
    if (mrp <= price || mrp <= 0) return 0;
    return (((mrp - price) / mrp) * 100).round();
  }

  bool get canToggleActive =>
      approvalStatus == ProductApprovalStatus.approved && !isSuspended;

  bool get isRevisionPending =>
      hasPendingChanges ||
      (revisionStatus ?? '').toUpperCase() == 'PENDING_APPROVAL';

  factory VendorProductModel.fromJson(Map<String, dynamic> json) {
    final rawImageItems = json['imageItems'] as List<dynamic>? ?? const [];
    final rawImages = _toStringList(json['images']);
    final parsedImageItems = rawImageItems.isNotEmpty
        ? rawImageItems
            .whereType<Map>()
            .toList()
            .asMap()
            .entries
            .map(
              (entry) => ProductImageItem.fromJson(
                Map<String, dynamic>.from(entry.value),
                index: entry.key,
              ),
            )
            .toList()
        : rawImages
            .asMap()
            .entries
            .map(
              (entry) => ProductImageItem(
                id: 'pimg-${entry.key + 1}',
                url: entry.value,
                sortOrder: entry.key,
              ),
            )
            .toList();

    final rawSpecs = json['specifications'];
    final specMap = <String, String>{};
    if (rawSpecs is Map) {
      rawSpecs.forEach((key, value) {
        if (key != null && value != null) {
          specMap[key.toString()] = value.toString();
        }
      });
    }

    final rawCatAttrs = json['categoryAttributes'];
    final catAttrMap = rawCatAttrs is Map
        ? Map<String, dynamic>.from(rawCatAttrs)
        : <String, dynamic>{};

    final approval = ProductApprovalStatus.fromApi(
      json['approvalStatus']?.toString(),
    );
    final isSusp = json['isSuspended'] == true;
    final isAct = json['isActive'] == true;
    final stock = _toInt(json['stockCount']) ?? (_toInt(json['stock']) ?? 0);

    final rawDisplay = json['status']?.toString();
    final derivedDisplay = rawDisplay != null && rawDisplay.trim().isNotEmpty
        ? ProductDisplayStatus.fromApi(rawDisplay)
        : _deriveDisplayStatus(
            approval: approval,
            isActive: isAct,
            isSuspended: isSusp,
            stockCount: stock,
          );

    return VendorProductModel(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendorId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      brand: json['brand']?.toString() ?? '',
      brandId: json['brandId']?.toString(),
      mainCategoryId: json['mainCategoryId']?.toString(),
      mainCategoryName: json['mainCategoryName']?.toString(),
      mainCategorySlug: json['mainCategorySlug']?.toString(),
      childCategoryId:
          json['childCategoryId']?.toString() ?? json['categoryId']?.toString(),
      childCategoryName:
          json['childCategoryName']?.toString() ?? json['category']?.toString(),
      childCategorySlug: json['childCategorySlug']?.toString() ??
          json['categorySlug']?.toString(),
      productTypeId: json['productTypeId']?.toString() ??
          json['subcategoryId']?.toString(),
      productTypeName: json['productTypeName']?.toString() ??
          json['subcategory']?.toString(),
      productTypeSlug: json['productTypeSlug']?.toString() ??
          json['subcategorySlug']?.toString(),
      newLaunchCollectionId: json['newLaunchCollectionId']?.toString(),
      newLaunchCollectionTitle: json['newLaunchCollectionTitle']?.toString(),
      isNewLaunch: json['isNewLaunch'] == true,
      price: _toDouble(json['price']) ?? 0,
      mrp: _toDouble(json['mrp']) ?? (_toDouble(json['price']) ?? 0),
      gstRate: _toInt(json['gstRate']) ?? 18,
      hsnCode: json['hsnCode']?.toString(),
      unit: json['unit']?.toString() ?? 'Unit',
      packSize: json['packSize']?.toString(),
      stockCount: stock,
      lowStockThreshold: _toInt(json['lowStockThreshold']) ?? 10,
      moq: _toInt(json['moq']) ?? 1,
      rewardPointsPerUnit:
          _toInt(json['rewardPointsPerUnit']) ?? _toInt(json['rewardPoints']) ?? 0,
      warehouseId: json['warehouseId']?.toString(),
      warehouseLocation: json['warehouseLocation']?.toString(),
      deliverySpeedAvailable: _toStringList(json['deliverySpeedAvailable']),
      codAvailable: json['codAvailable'] != false,
      imageItems: parsedImageItems,
      images: rawImages.isNotEmpty
          ? rawImages
          : parsedImageItems.map((e) => e.url).toList(),
      primaryImageId: json['primaryImageId']?.toString(),
      highlights: _toStringList(json['highlights']),
      shortDescription: json['shortDescription']?.toString(),
      description: json['description']?.toString() ?? '',
      descriptionHtml: json['descriptionHtml']?.toString() ??
          json['description']?.toString() ??
          '',
      faqs: (json['faqs'] as List<dynamic>? ?? const [])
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
          .toList(),
      returnExchangePolicy: ProductReturnPolicy.fromJson(
        json['returnExchangePolicy'] is Map
            ? Map<String, dynamic>.from(json['returnExchangePolicy'] as Map)
            : (json['returnPolicy'] is Map
                ? Map<String, dynamic>.from(json['returnPolicy'] as Map)
                : null),
      ),
      categoryAttributes: catAttrMap,
      specifications: specMap,
      attributes: (json['attributes'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => ProductAttributeOptionGroup.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      variants: (json['variants'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .toList()
          .asMap()
          .entries
          .map(
            (e) => ProductVariantItem.fromJson(
              Map<String, dynamic>.from(e.value),
              index: e.key,
            ),
          )
          .toList(),
      bulkPricing: (json['bulkPricing'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => BulkPricingTier.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      applications: _toStringList(json['applications']),
      approvalStatus: approval,
      displayStatus: derivedDisplay,
      isActive: isAct,
      isSuspended: isSusp,
      rejectionReason: json['rejectionReason']?.toString(),
      suspensionReason: json['suspensionReason']?.toString(),
      rejectionHistory: (json['rejectionHistory'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => ProductRejectionHistoryEntry.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      versionHistory: (json['versionHistory'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => ProductVersionHistoryEntry.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      revisionStatus: json['revisionStatus']?.toString(),
      hasPendingChanges: json['hasPendingChanges'] == true,
      pendingRevision: json['pendingRevision'] is Map
          ? Map<String, dynamic>.from(json['pendingRevision'] as Map)
          : null,
      categoryHierarchyActive: json['categoryHierarchyActive'] != false,
      version: _toInt(json['version']) ?? 1,
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      submittedAt: json['submittedAt']?.toString(),
    );
  }

  static ProductDisplayStatus _deriveDisplayStatus({
    required ProductApprovalStatus approval,
    required bool isActive,
    required bool isSuspended,
    required int stockCount,
  }) {
    if (isSuspended) return ProductDisplayStatus.suspended;
    return switch (approval) {
      ProductApprovalStatus.draft => ProductDisplayStatus.draft,
      ProductApprovalStatus.pendingApproval =>
        ProductDisplayStatus.pendingApproval,
      ProductApprovalStatus.rejected => ProductDisplayStatus.rejected,
      ProductApprovalStatus.approved => !isActive
          ? ProductDisplayStatus.inactive
          : (stockCount <= 0
              ? ProductDisplayStatus.outOfStock
              : ProductDisplayStatus.active),
    };
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        vendorId,
        name,
        sku,
        brand,
        price,
        mrp,
        stockCount,
        approvalStatus,
        displayStatus,
        isActive,
        isSuspended,
        revisionStatus,
        hasPendingChanges,
        version,
        updatedAt,
      ];
}

class VendorProductListPage extends Equatable {
  const VendorProductListPage({
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final List<VendorProductModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props => <Object?>[items, total, page, limit, totalPages];
}

class VendorProductMutationResult extends Equatable {
  const VendorProductMutationResult({
    required this.product,
    required this.message,
    this.pendingApproval = false,
  });

  final VendorProductModel product;
  final String message;
  final bool pendingApproval;

  @override
  List<Object?> get props => <Object?>[product, message, pendingApproval];
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}

List<String> _toStringList(dynamic raw) {
  if (raw is! List) return const <String>[];
  return raw
      .map((e) => e?.toString().trim() ?? '')
      .where((s) => s.isNotEmpty)
      .toList();
}
