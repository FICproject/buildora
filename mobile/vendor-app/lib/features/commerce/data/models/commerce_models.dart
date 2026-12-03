import 'package:equatable/equatable.dart';

Map<String, dynamic> _mapOf(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _listOfMaps(Object? raw) {
  if (raw is! List) return const <Map<String, dynamic>>[];
  return raw
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList(growable: false);
}

class VendorInvoiceLineItem {
  const VendorInvoiceLineItem({
    required this.sNo,
    required this.description,
    this.sku = '',
    this.hsnCode = '',
    this.quantity = 0,
    this.unit = 'Units',
    this.taxableValue = 0,
    this.cgstRate = 0,
    this.sgstRate = 0,
    this.igstRate = 0,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
    this.igstAmount = 0,
    this.gstAmount = 0,
    this.total = 0,
  });

  final int sNo;
  final String description;
  final String sku;
  final String hsnCode;
  final num quantity;
  final String unit;
  final double taxableValue;
  final double cgstRate;
  final double sgstRate;
  final double igstRate;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double gstAmount;
  final double total;

  factory VendorInvoiceLineItem.fromJson(Map<String, dynamic> json, int index) {
    return VendorInvoiceLineItem(
      sNo: (json['sNo'] as num?)?.toInt() ?? (index + 1),
      description: json['description']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      hsnCode: json['hsnCode']?.toString() ?? '',
      quantity: (json['quantity'] as num?) ?? 0,
      unit: json['unit']?.toString() ?? 'Units',
      taxableValue: (json['taxableValue'] as num?)?.toDouble() ?? 0,
      cgstRate: (json['cgstRate'] as num?)?.toDouble() ?? 0,
      sgstRate: (json['sgstRate'] as num?)?.toDouble() ?? 0,
      igstRate: (json['igstRate'] as num?)?.toDouble() ?? 0,
      cgstAmount: (json['cgstAmount'] as num?)?.toDouble() ?? 0,
      sgstAmount: (json['sgstAmount'] as num?)?.toDouble() ?? 0,
      igstAmount: (json['igstAmount'] as num?)?.toDouble() ?? 0,
      gstAmount: (json['gstAmount'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
    );
  }
}

class VendorInvoiceModel extends Equatable {
  const VendorInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.orderNumber,
    required this.customerName,
    this.financialYear = '2627',
    this.invoiceDate = '',
    this.status = 'ISSUED',
    this.isInterState = false,
    this.taxableAmount = 0,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
    this.igstAmount = 0,
    this.totalAmount = 0,
    this.amountInWords = '',
    this.supplierName = '',
    this.supplierAddress = '',
    this.supplierGstin = '',
    this.supplierStateCode = '',
    this.buyerName = '',
    this.buyerGstin = '',
    this.buyerAddress = '',
    this.placeOfSupply = '',
    this.items = const <VendorInvoiceLineItem>[],
    this.creditNotes = const <Map<String, dynamic>>[],
  });

  final String id;
  final String invoiceNumber;
  final String orderNumber;
  final String customerName;
  final String financialYear;
  final String invoiceDate;
  final String status;
  final bool isInterState;
  final double taxableAmount;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double totalAmount;
  final String amountInWords;
  final String supplierName;
  final String supplierAddress;
  final String supplierGstin;
  final String supplierStateCode;
  final String buyerName;
  final String buyerGstin;
  final String buyerAddress;
  final String placeOfSupply;
  final List<VendorInvoiceLineItem> items;
  final List<Map<String, dynamic>> creditNotes;

  double get totalTax => cgstAmount + sgstAmount + igstAmount;

  factory VendorInvoiceModel.fromJson(Map<String, dynamic> json) {
    final sup = _mapOf(json['supplierDetails']);
    final buy = _mapOf(json['buyerDetails']);
    final itemsList = _listOfMaps(json['items']);
    return VendorInvoiceModel(
      id: json['id']?.toString() ?? '',
      invoiceNumber: json['invoiceNumber']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      customerName: json['customerName']?.toString() ??
          buy['businessName']?.toString() ??
          buy['name']?.toString() ??
          'Buyer',
      financialYear: json['financialYear']?.toString() ?? '2627',
      invoiceDate: json['invoiceDate']?.toString() ??
          json['createdAt']?.toString() ??
          '',
      status: (json['status']?.toString() ?? 'ISSUED').toUpperCase(),
      isInterState: json['isInterState'] == true,
      taxableAmount: (json['taxableAmount'] as num?)?.toDouble() ?? 0,
      cgstAmount: (json['cgstAmount'] as num?)?.toDouble() ?? 0,
      sgstAmount: (json['sgstAmount'] as num?)?.toDouble() ?? 0,
      igstAmount: (json['igstAmount'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      amountInWords: json['amountInWords']?.toString() ?? '',
      supplierName: sup['legalBusinessName']?.toString() ?? '',
      supplierAddress: sup['address']?.toString() ?? '',
      supplierGstin: sup['gstin']?.toString() ?? '',
      supplierStateCode: sup['stateCode']?.toString() ?? '',
      buyerName: buy['businessName']?.toString() ??
          buy['name']?.toString() ??
          json['customerName']?.toString() ??
          '',
      buyerGstin:
          json['customerGstin']?.toString() ?? buy['gstin']?.toString() ?? '',
      buyerAddress: buy['shippingAddress']?.toString() ?? '',
      placeOfSupply: buy['placeOfSupply']?.toString() ?? '',
      items: itemsList
          .asMap()
          .entries
          .map((e) => VendorInvoiceLineItem.fromJson(e.value, e.key))
          .toList(growable: false),
      creditNotes: _listOfMaps(json['creditNotes']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        invoiceNumber,
        orderNumber,
        status,
        totalAmount,
      ];
}

class VendorReturnItemSummary {
  const VendorReturnItemSummary({
    required this.name,
    this.sku = '',
    this.quantity = 1,
    this.returnReason = '',
    this.productCondition = '',
  });

  final String name;
  final String sku;
  final num quantity;
  final String returnReason;
  final String productCondition;

  factory VendorReturnItemSummary.fromJson(Map<String, dynamic> json) {
    return VendorReturnItemSummary(
      name: json['name']?.toString() ?? 'Item',
      sku: json['sku']?.toString() ?? '',
      quantity: (json['quantity'] as num?) ?? 1,
      returnReason: json['returnReason']?.toString() ?? '',
      productCondition: json['productCondition']?.toString() ?? '',
    );
  }
}

class VendorReturnModel extends Equatable {
  const VendorReturnModel({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.status,
    required this.totalRefundAmount,
    required this.requestedAt,
    this.restockDecision = false,
    this.rejectionReason,
    this.items = const <VendorReturnItemSummary>[],
  });

  final String id;
  final String orderNumber;
  final String customerName;
  final String status;
  final double totalRefundAmount;
  final String requestedAt;
  final bool restockDecision;
  final String? rejectionReason;
  final List<VendorReturnItemSummary> items;

  bool get canInspect =>
      status == 'REQUESTED' || status == 'INSPECTION_PENDING';

  factory VendorReturnModel.fromJson(Map<String, dynamic> json) {
    final rawItems = _listOfMaps(json['items']);
    return VendorReturnModel(
      id: json['id']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      customerName: json['customerName']?.toString() ?? 'Customer',
      status: (json['status']?.toString() ?? 'REQUESTED').toUpperCase(),
      totalRefundAmount: (json['totalRefundAmount'] as num?)?.toDouble() ?? 0,
      requestedAt: json['requestedAt']?.toString() ?? '',
      restockDecision: json['restockDecision'] == true,
      rejectionReason: json['rejectionReason']?.toString(),
      items: rawItems
          .map(VendorReturnItemSummary.fromJson)
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        orderNumber,
        status,
        totalRefundAmount,
        restockDecision,
      ];
}

class BulkTierDraft {
  const BulkTierDraft({
    required this.minQuantity,
    required this.discountPercentage,
    required this.unitPrice,
  });

  final int minQuantity;
  final double discountPercentage;
  final double unitPrice;

  factory BulkTierDraft.fromJson(Map<String, dynamic> json) {
    return BulkTierDraft(
      minQuantity: (json['minQuantity'] as num?)?.toInt() ?? 10,
      discountPercentage: (json['discountPercentage'] as num?)?.toDouble() ?? 5,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'minQuantity': minQuantity,
        'discountPercentage': discountPercentage,
        'unitPrice': unitPrice,
      };
}

class VendorPromotionModel extends Equatable {
  const VendorPromotionModel({
    required this.id,
    required this.title,
    this.description = '',
    this.discountType = 'PERCENTAGE',
    this.discountValue = 0,
    this.startDate = '',
    this.endDate = '',
    this.status = 'ACTIVE',
    this.bannerText = '',
    this.usageCount = 0,
    this.salesGenerated = 0,
  });

  final String id;
  final String title;
  final String description;
  final String discountType;
  final double discountValue;
  final String startDate;
  final String endDate;
  final String status;
  final String bannerText;
  final int usageCount;
  final double salesGenerated;

  factory VendorPromotionModel.fromJson(Map<String, dynamic> json) {
    return VendorPromotionModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      discountType:
          (json['discountType']?.toString() ?? 'PERCENTAGE').toUpperCase(),
      discountValue: (json['discountValue'] as num?)?.toDouble() ?? 0,
      startDate: json['startDate']?.toString() ?? '',
      endDate: json['endDate']?.toString() ?? '',
      status: (json['status']?.toString() ?? 'ACTIVE').toUpperCase(),
      bannerText: json['bannerText']?.toString() ?? '',
      usageCount: (json['usageCount'] as num?)?.toInt() ?? 0,
      salesGenerated: (json['salesGenerated'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, title, status, discountValue];
}

class CommerceProductSummary {
  const CommerceProductSummary({
    required this.id,
    required this.name,
    required this.sku,
    required this.price,
    this.mrp = 0,
    this.stockCount = 0,
    this.isNewLaunch = false,
    this.imageUrl,
    this.bulkPricing = const <BulkTierDraft>[],
  });

  final String id;
  final String name;
  final String sku;
  final double price;
  final double mrp;
  final int stockCount;
  final bool isNewLaunch;
  final String? imageUrl;
  final List<BulkTierDraft> bulkPricing;

  factory CommerceProductSummary.fromJson(Map<String, dynamic> json) {
    final images = json['images'];
    String? img;
    if (images is List && images.isNotEmpty) {
      img = images.first?.toString();
    }
    return CommerceProductSummary(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      mrp: (json['mrp'] as num?)?.toDouble() ?? 0,
      stockCount:
          (json['stockCount'] as num? ?? json['stock'] as num?)?.toInt() ?? 0,
      isNewLaunch: json['isNewLaunch'] == true,
      imageUrl: img,
      bulkPricing: _listOfMaps(json['bulkPricing'])
          .map(BulkTierDraft.fromJson)
          .toList(growable: false),
    );
  }
}

class VendorCustomerSummary {
  const VendorCustomerSummary({
    required this.id,
    required this.name,
    this.company = '',
    this.customerType = 'CONTRACTOR',
    this.phone = '',
    this.email = '',
    this.city = '',
    this.pincode = '',
    this.gstin,
    this.totalOrders = 0,
    this.totalSpend = 0,
    this.lastOrderNumber,
  });

  final String id;
  final String name;
  final String company;
  final String customerType;
  final String phone;
  final String email;
  final String city;
  final String pincode;
  final String? gstin;
  final int totalOrders;
  final double totalSpend;
  final String? lastOrderNumber;

  factory VendorCustomerSummary.fromJson(Map<String, dynamic> json) {
    final addr = _mapOf(json['address']);
    return VendorCustomerSummary(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Customer',
      company: json['company']?.toString() ?? '',
      customerType: (json['customerType']?.toString() ??
              json['type']?.toString() ??
              'BUYER')
          .toUpperCase(),
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      city: json['city']?.toString() ?? addr['city']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? addr['pincode']?.toString() ?? '',
      gstin: json['gstin']?.toString(),
      totalOrders: (json['totalOrders'] as num?)?.toInt() ?? 0,
      totalSpend: (json['totalSpend'] as num?)?.toDouble() ?? 0,
      lastOrderNumber: json['lastOrderNumber']?.toString(),
    );
  }
}

class VendorProductReviewModel {
  const VendorProductReviewModel({
    required this.id,
    required this.customerName,
    required this.productName,
    required this.sku,
    required this.rating,
    required this.comment,
    this.title = '',
    this.verifiedPurchase = false,
    this.replyMessage,
    this.repliedBy,
  });

  final String id;
  final String customerName;
  final String productName;
  final String sku;
  final int rating;
  final String title;
  final String comment;
  final bool verifiedPurchase;
  final String? replyMessage;
  final String? repliedBy;

  factory VendorProductReviewModel.fromJson(Map<String, dynamic> json) {
    final rep = _mapOf(json['vendorReply']);
    return VendorProductReviewModel(
      id: json['id']?.toString() ?? '',
      customerName: json['customerName']?.toString() ?? 'Customer',
      productName: json['productName']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      title: json['title']?.toString() ?? '',
      comment: json['comment']?.toString() ?? '',
      verifiedPurchase: json['verifiedPurchase'] == true,
      replyMessage: rep['message']?.toString(),
      repliedBy: rep['repliedBy']?.toString(),
    );
  }
}
