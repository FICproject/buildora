import 'package:equatable/equatable.dart';

import '../../../earnings/data/models/earnings_models.dart';

enum ReportPeriodPreset {
  today('today', 'Today', true),
  yesterday('yesterday', 'Yesterday', true),
  last7d('7d', 'Last 7 Days', true),
  last30d('30d', 'Last 30 Days', true),
  thisMonth('this_month', 'This Month', true),
  prevMonth('prev_month', 'Previous Month', true),
  custom('custom', 'Custom Range', true),
  all('all', 'All Time', false);

  const ReportPeriodPreset(this.apiValue, this.label, this.isBounded);
  final String apiValue;
  final String label;
  final bool isBounded;

  static ReportPeriodPreset fromApi(String? raw) {
    final norm = (raw ?? '').trim().toLowerCase();
    for (final p in values) {
      if (p.apiValue == norm) return p;
    }
    if (norm == 'month' || norm == 'monthly') {
      return ReportPeriodPreset.thisMonth;
    }
    if (norm == 'week') return ReportPeriodPreset.last7d;
    return ReportPeriodPreset.all;
  }
}

enum ReportSalesGranularity {
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly'),
  monthly('monthly', 'Monthly');

  const ReportSalesGranularity(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum ReportDomainTab {
  overview('OVERVIEW', 'Overview'),
  sales('SALES', 'Sales'),
  orders('ORDERS', 'Orders'),
  revenue('REVENUE', 'Revenue'),
  products('PRODUCTS', 'Products'),
  inventory('INVENTORY', 'Stock & Hubs'),
  cancellations('CANCELLATIONS', 'Returns & Refunds');

  const ReportDomainTab(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static ReportDomainTab fromQuery(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    if (norm == 'BRANDS') return ReportDomainTab.sales;
    if (norm == 'SETTLEMENTS' || norm == 'FINANCIAL' || norm == 'EARNINGS') {
      return ReportDomainTab.revenue;
    }
    if (norm == 'WAREHOUSES') return ReportDomainTab.inventory;
    if (norm == 'REFUNDS') return ReportDomainTab.cancellations;
    for (final t in values) {
      if (t.apiValue == norm) return t;
    }
    return ReportDomainTab.overview;
  }
}

class OverviewComparisonModel extends Equatable {
  const OverviewComparisonModel({
    this.supported = false,
    this.previousPeriodOrders,
    this.previousPeriodSales,
    this.ordersGrowthPct,
    this.salesGrowthPct,
  });

  final bool supported;
  final int? previousPeriodOrders;
  final double? previousPeriodSales;
  final double? ordersGrowthPct;
  final double? salesGrowthPct;

  factory OverviewComparisonModel.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const OverviewComparisonModel();
    return OverviewComparisonModel(
      supported: json['supported'] == true,
      previousPeriodOrders: _toInt(json['previousPeriodOrders']),
      previousPeriodSales: _toDouble(json['previousPeriodSales']),
      ordersGrowthPct: _toDouble(json['ordersGrowthPct']),
      salesGrowthPct: _toDouble(json['salesGrowthPct']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        supported,
        previousPeriodOrders,
        previousPeriodSales,
        ordersGrowthPct,
        salesGrowthPct,
      ];
}

class CustomerOrderTrendsModel extends Equatable {
  const CustomerOrderTrendsModel({
    this.supported = false,
    this.uniqueCustomers = 0,
    this.repeatCustomers = 0,
    this.repeatOrderRatePercent = 0,
  });

  final bool supported;
  final int uniqueCustomers;
  final int repeatCustomers;
  final double repeatOrderRatePercent;

  factory CustomerOrderTrendsModel.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const CustomerOrderTrendsModel();
    return CustomerOrderTrendsModel(
      supported: json['supported'] == true,
      uniqueCustomers: _toInt(json['uniqueCustomers']) ?? 0,
      repeatCustomers: _toInt(json['repeatCustomers']) ?? 0,
      repeatOrderRatePercent: _toDouble(json['repeatOrderRatePercent']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        supported,
        uniqueCustomers,
        repeatCustomers,
        repeatOrderRatePercent,
      ];
}

class ReportExportCapability extends Equatable {
  const ReportExportCapability({
    this.csvSupported = true,
    this.pdfSupported = false,
    this.excelSupported = false,
    this.backendExportEndpointSupported = false,
    this.message =
        'CSV export uses authenticated vendor sales data. Backend PDF/Excel analytics export APIs are not configured.',
  });

  final bool csvSupported;
  final bool pdfSupported;
  final bool excelSupported;
  final bool backendExportEndpointSupported;
  final String message;

  factory ReportExportCapability.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const ReportExportCapability();
    return ReportExportCapability(
      csvSupported: json['csvSupported'] != false,
      pdfSupported: json['pdfSupported'] == true,
      excelSupported: json['excelSupported'] == true,
      backendExportEndpointSupported:
          json['backendExportEndpointSupported'] == true,
      message:
          json['message']?.toString() ?? const ReportExportCapability().message,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        csvSupported,
        pdfSupported,
        excelSupported,
        backendExportEndpointSupported,
        message,
      ];
}

class ProductPerformanceRow extends Equatable {
  const ProductPerformanceRow({
    required this.productId,
    required this.name,
    this.sku = '',
    this.image = '',
    this.category = 'Uncategorized',
    this.approvalStatus = 'APPROVED',
    this.isActive = true,
    this.status = 'ACTIVE',
    this.unitsSold = 0,
    this.orderCount = 0,
    this.salesAmount = 0,
  });

  final String productId;
  final String name;
  final String sku;
  final String image;
  final String category;
  final String approvalStatus;
  final bool isActive;
  final String status;
  final int unitsSold;
  final int orderCount;
  final double salesAmount;

  factory ProductPerformanceRow.fromJson(Map<String, dynamic> json) {
    return ProductPerformanceRow(
      productId: json['productId']?.toString() ?? json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Catalog Product',
      sku: json['sku']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Uncategorized',
      approvalStatus:
          (json['approvalStatus']?.toString() ?? 'APPROVED').toUpperCase(),
      isActive: json['isActive'] != false,
      status: (json['status']?.toString() ?? 'ACTIVE').toUpperCase(),
      unitsSold: _toInt(json['unitsSold']) ?? 0,
      orderCount: _toInt(json['orderCount']) ?? 0,
      salesAmount: _toDouble(json['salesAmount']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        productId,
        name,
        sku,
        category,
        approvalStatus,
        isActive,
        status,
        unitsSold,
        orderCount,
        salesAmount,
      ];
}

class LowStockHighlightRow extends Equatable {
  const LowStockHighlightRow({
    required this.productId,
    required this.name,
    this.sku = '',
    this.stockCount = 0,
    this.reservedStock = 0,
    this.availableStock = 0,
    this.lowStockThreshold = 10,
    this.status = 'LOW_STOCK',
  });

  final String productId;
  final String name;
  final String sku;
  final int stockCount;
  final int reservedStock;
  final int availableStock;
  final int lowStockThreshold;
  final String status;

  factory LowStockHighlightRow.fromJson(Map<String, dynamic> json) {
    return LowStockHighlightRow(
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      stockCount: _toInt(json['stockCount']) ?? 0,
      reservedStock: _toInt(json['reservedStock']) ?? 0,
      availableStock: _toInt(json['availableStock']) ?? 0,
      lowStockThreshold: _toInt(json['lowStockThreshold']) ?? 10,
      status: (json['status']?.toString() ?? 'LOW_STOCK').toUpperCase(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        productId,
        name,
        sku,
        availableStock,
        status,
      ];
}

class AnalyticsOverviewReport extends Equatable {
  const AnalyticsOverviewReport({
    this.period = 'all',
    this.periodLabel = 'All Time',
    this.dateFrom,
    this.dateTo,
    this.lastUpdated = '',
    this.totalSales = 0,
    this.grossOrderValue = 0,
    this.eligibleVendorEarnings = 0,
    this.holdingPendingDeliveryEarnings = 0,
    this.pendingSettlement = 0,
    this.completedSettlements = 0,
    this.platformCommission = 0,
    this.taxDeducted = 0,
    this.refundDeductions = 0,
    this.availableBalance = 0,
    this.totalOrders = 0,
    this.completedOrders = 0,
    this.pendingOrders = 0,
    this.cancelledOrders = 0,
    this.rejectedOrders = 0,
    this.newOrders = 0,
    this.acceptedOrders = 0,
    this.preparingOrders = 0,
    this.readyForPickupOrders = 0,
    this.pickedUpOrders = 0,
    this.outForDeliveryOrders = 0,
    this.activeProducts = 0,
    this.approvedProducts = 0,
    this.pendingApprovalProducts = 0,
    this.rejectedProducts = 0,
    this.lowStockProductsCount = 0,
    this.outOfStockProductsCount = 0,
    this.comparison = const OverviewComparisonModel(),
    this.bestPerformingProducts = const <ProductPerformanceRow>[],
    this.lowStockProducts = const <LowStockHighlightRow>[],
    this.customerTrends = const CustomerOrderTrendsModel(),
    this.exportCapability = const ReportExportCapability(),
  });

  final String period;
  final String periodLabel;
  final String? dateFrom;
  final String? dateTo;
  final String lastUpdated;
  final double totalSales;
  final double grossOrderValue;
  final double eligibleVendorEarnings;
  final double holdingPendingDeliveryEarnings;
  final double pendingSettlement;
  final double completedSettlements;
  final double platformCommission;
  final double taxDeducted;
  final double refundDeductions;
  final double availableBalance;
  final int totalOrders;
  final int completedOrders;
  final int pendingOrders;
  final int cancelledOrders;
  final int rejectedOrders;
  final int newOrders;
  final int acceptedOrders;
  final int preparingOrders;
  final int readyForPickupOrders;
  final int pickedUpOrders;
  final int outForDeliveryOrders;
  final int activeProducts;
  final int approvedProducts;
  final int pendingApprovalProducts;
  final int rejectedProducts;
  final int lowStockProductsCount;
  final int outOfStockProductsCount;
  final OverviewComparisonModel comparison;
  final List<ProductPerformanceRow> bestPerformingProducts;
  final List<LowStockHighlightRow> lowStockProducts;
  final CustomerOrderTrendsModel customerTrends;
  final ReportExportCapability exportCapability;

  factory AnalyticsOverviewReport.fromJson(Map<String, dynamic> json) {
    final map = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    return AnalyticsOverviewReport(
      period: map['period']?.toString() ?? 'all',
      periodLabel: map['periodLabel']?.toString() ?? 'All Time',
      dateFrom: map['dateFrom']?.toString(),
      dateTo: map['dateTo']?.toString(),
      lastUpdated: map['lastUpdated']?.toString() ?? '',
      totalSales: _toDouble(map['totalSales']) ?? 0,
      grossOrderValue:
          _toDouble(map['grossOrderValue'] ?? map['grossRevenue']) ?? 0,
      eligibleVendorEarnings: _toDouble(map['eligibleVendorEarnings']) ?? 0,
      holdingPendingDeliveryEarnings:
          _toDouble(map['holdingPendingDeliveryEarnings']) ?? 0,
      pendingSettlement: _toDouble(map['pendingSettlement']) ?? 0,
      completedSettlements: _toDouble(map['completedSettlements']) ?? 0,
      platformCommission: _toDouble(map['platformCommission']) ?? 0,
      taxDeducted: _toDouble(map['taxDeducted']) ?? 0,
      refundDeductions: _toDouble(map['refundDeductions']) ?? 0,
      availableBalance: _toDouble(map['availableBalance']) ?? 0,
      totalOrders: _toInt(map['totalOrders']) ?? 0,
      completedOrders: _toInt(map['completedOrders']) ?? 0,
      pendingOrders: _toInt(map['pendingOrders']) ?? 0,
      cancelledOrders: _toInt(map['cancelledOrders']) ?? 0,
      rejectedOrders: _toInt(map['rejectedOrders']) ?? 0,
      newOrders: _toInt(map['newOrders']) ?? 0,
      acceptedOrders: _toInt(map['acceptedOrders']) ?? 0,
      preparingOrders: _toInt(map['preparingOrders']) ?? 0,
      readyForPickupOrders: _toInt(map['readyForPickupOrders']) ?? 0,
      pickedUpOrders: _toInt(map['pickedUpOrders']) ?? 0,
      outForDeliveryOrders: _toInt(map['outForDeliveryOrders']) ?? 0,
      activeProducts: _toInt(map['activeProducts']) ?? 0,
      approvedProducts: _toInt(map['approvedProducts']) ?? 0,
      pendingApprovalProducts: _toInt(map['pendingApprovalProducts']) ?? 0,
      rejectedProducts: _toInt(map['rejectedProducts']) ?? 0,
      lowStockProductsCount: _toInt(map['lowStockProductsCount']) ?? 0,
      outOfStockProductsCount: _toInt(map['outOfStockProductsCount']) ?? 0,
      comparison: OverviewComparisonModel.fromJson(
        map['comparison'] is Map
            ? Map<String, dynamic>.from(map['comparison'] as Map)
            : null,
      ),
      bestPerformingProducts:
          (map['bestPerformingProducts'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => ProductPerformanceRow.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      lowStockProducts:
          (map['lowStockProducts'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => LowStockHighlightRow.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      customerTrends: CustomerOrderTrendsModel.fromJson(
        map['customerTrends'] is Map
            ? Map<String, dynamic>.from(map['customerTrends'] as Map)
            : null,
      ),
      exportCapability: ReportExportCapability.fromJson(
        map['exportCapability'] is Map
            ? Map<String, dynamic>.from(map['exportCapability'] as Map)
            : null,
      ),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        period,
        lastUpdated,
        totalSales,
        grossOrderValue,
        eligibleVendorEarnings,
        pendingSettlement,
        completedSettlements,
        totalOrders,
        completedOrders,
        cancelledOrders,
        comparison,
      ];
}

class SalesBucketPoint extends Equatable {
  const SalesBucketPoint({
    required this.date,
    required this.label,
    required this.sales,
    this.grossOrderValue = 0,
    required this.orders,
  });

  final String date;
  final String label;
  final double sales;
  final double grossOrderValue;
  final int orders;

  factory SalesBucketPoint.fromJson(Map<String, dynamic> json) {
    final dateStr = json['date']?.toString() ?? '';
    return SalesBucketPoint(
      date: dateStr,
      label: json['label']?.toString() ?? dateStr,
      sales: _toDouble(json['sales']) ?? 0,
      grossOrderValue: _toDouble(json['grossOrderValue']) ?? 0,
      orders: _toInt(json['orders']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[date, label, sales, grossOrderValue, orders];
}

class CategorySalesBreakdown extends Equatable {
  const CategorySalesBreakdown({
    required this.name,
    required this.revenue,
    this.orderCount = 0,
    this.unitsSold = 0,
    this.percentage = 0,
  });

  final String name;
  final double revenue;
  final int orderCount;
  final int unitsSold;
  final double percentage;

  factory CategorySalesBreakdown.fromJson(Map<String, dynamic> json) {
    return CategorySalesBreakdown(
      name: json['name']?.toString() ?? 'Uncategorized',
      revenue: _toDouble(json['revenue']) ?? 0,
      orderCount: _toInt(json['orderCount']) ?? 0,
      unitsSold: _toInt(json['unitsSold']) ?? 0,
      percentage: _toDouble(json['percentage']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[name, revenue, orderCount, percentage];
}

class WarehouseSalesBreakdown extends Equatable {
  const WarehouseSalesBreakdown({
    required this.warehouseId,
    required this.warehouseName,
    required this.salesAmount,
    required this.orderCount,
  });

  final String warehouseId;
  final String warehouseName;
  final double salesAmount;
  final int orderCount;

  factory WarehouseSalesBreakdown.fromJson(Map<String, dynamic> json) {
    return WarehouseSalesBreakdown(
      warehouseId: json['warehouseId']?.toString() ?? '',
      warehouseName: json['warehouseName']?.toString() ?? 'Primary Dispatch',
      salesAmount: _toDouble(json['salesAmount']) ?? 0,
      orderCount: _toInt(json['orderCount']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[warehouseId, warehouseName, salesAmount, orderCount];
}

class SalesOrderRecord extends Equatable {
  const SalesOrderRecord({
    required this.orderId,
    required this.orderNumber,
    this.createdAt = '',
    this.status = '',
    this.statusBucket = '',
    this.paymentMethod = 'COD',
    this.paymentStatus = 'PENDING',
    this.warehouseId = '',
    this.warehouseName = '',
    this.subtotal = 0,
    this.gstAmount = 0,
    this.totalAmount = 0,
    this.isMultiVendorOrder = false,
    this.itemCount = 0,
  });

  final String orderId;
  final String orderNumber;
  final String createdAt;
  final String status;
  final String statusBucket;
  final String paymentMethod;
  final String paymentStatus;
  final String warehouseId;
  final String warehouseName;
  final double subtotal;
  final double gstAmount;
  final double totalAmount;
  final bool isMultiVendorOrder;
  final int itemCount;

  factory SalesOrderRecord.fromJson(Map<String, dynamic> json) {
    return SalesOrderRecord(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      statusBucket: json['statusBucket']?.toString() ?? '',
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      warehouseId: json['warehouseId']?.toString() ?? '',
      warehouseName: json['warehouseName']?.toString() ?? 'Primary Dispatch',
      subtotal: _toDouble(json['subtotal']) ?? 0,
      gstAmount: _toDouble(json['gstAmount']) ?? 0,
      totalAmount: _toDouble(json['totalAmount']) ?? 0,
      isMultiVendorOrder: json['isMultiVendorOrder'] == true,
      itemCount: _toInt(json['itemCount']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        orderId,
        orderNumber,
        subtotal,
        totalAmount,
        isMultiVendorOrder
      ];
}

class SalesReportData extends Equatable {
  const SalesReportData({
    this.period = 'all',
    this.periodLabel = 'All Time',
    this.granularity = 'daily',
    this.lastUpdated = '',
    this.totalSales = 0,
    this.grossOrderValue = 0,
    this.totalOrders = 0,
    this.averageOrderValue = 0,
    this.topCategories = const <CategorySalesBreakdown>[],
    this.dailySummary = const <SalesBucketPoint>[],
    this.salesByProduct = const <ProductPerformanceRow>[],
    this.salesByWarehouse = const <WarehouseSalesBreakdown>[],
    this.records = const <SalesOrderRecord>[],
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
  });

  final String period;
  final String periodLabel;
  final String granularity;
  final String lastUpdated;
  final double totalSales;
  final double grossOrderValue;
  final int totalOrders;
  final double averageOrderValue;
  final List<CategorySalesBreakdown> topCategories;
  final List<SalesBucketPoint> dailySummary;
  final List<ProductPerformanceRow> salesByProduct;
  final List<WarehouseSalesBreakdown> salesByWarehouse;
  final List<SalesOrderRecord> records;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  factory SalesReportData.fromJson(Map<String, dynamic> json) {
    return SalesReportData(
      period: json['period']?.toString() ?? 'all',
      periodLabel: json['periodLabel']?.toString() ?? 'All Time',
      granularity: json['granularity']?.toString() ?? 'daily',
      lastUpdated: json['lastUpdated']?.toString() ?? '',
      totalSales: _toDouble(json['totalSales'] ?? json['totalRevenue']) ?? 0,
      grossOrderValue: _toDouble(json['grossOrderValue']) ?? 0,
      totalOrders: _toInt(json['totalOrders']) ?? 0,
      averageOrderValue: _toDouble(json['averageOrderValue']) ?? 0,
      topCategories:
          (json['topCategories'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => CategorySalesBreakdown.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      dailySummary:
          (json['dailySummary'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => SalesBucketPoint.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList(),
      salesByProduct:
          (json['salesByProduct'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => ProductPerformanceRow.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      salesByWarehouse:
          (json['salesByWarehouse'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => WarehouseSalesBreakdown.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      records: (json['records'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map((e) => SalesOrderRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      page: _toInt(json['page']) ?? 1,
      limit: _toInt(json['limit']) ?? 20,
      total: _toInt(json['total']) ?? 0,
      totalPages: _toInt(json['totalPages']) ?? 1,
    );
  }

  String toCsvString() {
    final buf = StringBuffer();
    buf.writeln(
        'Bucket,Date,Orders,Taxable Sales (INR),Gross Order Value (INR)');
    for (final pt in dailySummary) {
      final safeLabel = pt.label.replaceAll(',', ' ');
      buf.writeln(
        '$safeLabel,${pt.date},${pt.orders},${pt.sales.round()},${pt.grossOrderValue.round()}',
      );
    }
    if (records.isNotEmpty) {
      buf.writeln();
      buf.writeln(
        'Order Number,Date,Status,Warehouse,MultiVendor Split,Taxable Sales (INR),GST (INR),Order Total (INR)',
      );
      for (final r in records) {
        final safeWh = r.warehouseName.replaceAll(',', ' ');
        final day = r.createdAt.length >= 10
            ? r.createdAt.substring(0, 10)
            : r.createdAt;
        buf.writeln(
          '${r.orderNumber},$day,${r.status},$safeWh,${r.isMultiVendorOrder ? "YES" : "NO"},${r.subtotal.round()},${r.gstAmount.round()},${r.totalAmount.round()}',
        );
      }
    }
    return buf.toString();
  }

  @override
  List<Object?> get props => <Object?>[
        period,
        granularity,
        totalSales,
        grossOrderValue,
        totalOrders,
        dailySummary,
        records,
        page,
        totalPages,
      ];
}

class ProductPerformanceSummary extends Equatable {
  const ProductPerformanceSummary({
    this.totalProducts = 0,
    this.activeProducts = 0,
    this.approvedProducts = 0,
    this.pendingApprovalProducts = 0,
    this.rejectedProducts = 0,
    this.draftProducts = 0,
  });

  final int totalProducts;
  final int activeProducts;
  final int approvedProducts;
  final int pendingApprovalProducts;
  final int rejectedProducts;
  final int draftProducts;

  factory ProductPerformanceSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ProductPerformanceSummary();
    return ProductPerformanceSummary(
      totalProducts: _toInt(json['totalProducts']) ?? 0,
      activeProducts: _toInt(json['activeProducts']) ?? 0,
      approvedProducts: _toInt(json['approvedProducts']) ?? 0,
      pendingApprovalProducts: _toInt(json['pendingApprovalProducts']) ?? 0,
      rejectedProducts: _toInt(json['rejectedProducts']) ?? 0,
      draftProducts: _toInt(json['draftProducts']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalProducts,
        activeProducts,
        approvedProducts,
        pendingApprovalProducts,
        rejectedProducts,
      ];
}

class ProductPerformanceReport extends Equatable {
  const ProductPerformanceReport({
    this.summary = const ProductPerformanceSummary(),
    this.categories = const <String>[],
    this.items = const <ProductPerformanceRow>[],
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final ProductPerformanceSummary summary;
  final List<String> categories;
  final List<ProductPerformanceRow> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  factory ProductPerformanceReport.fromJson(Map<String, dynamic> json) {
    final list = (json['data'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map(
            (e) => ProductPerformanceRow.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return ProductPerformanceReport(
      summary: ProductPerformanceSummary.fromJson(
        json['summary'] is Map
            ? Map<String, dynamic>.from(json['summary'] as Map)
            : null,
      ),
      categories: (json['categories'] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => e.toString())
          .toList(),
      items: list,
      total: _toInt(json['total']) ?? list.length,
      page: _toInt(json['page']) ?? 1,
      limit: _toInt(json['limit']) ?? 20,
      totalPages: _toInt(json['totalPages']) ?? 1,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[summary, categories, items, total, page, totalPages];
}

class WarehouseReportSummary extends Equatable {
  const WarehouseReportSummary({
    this.totalWarehouses = 0,
    this.activeWarehouses = 0,
    this.totalStockQuantity = 0,
    this.totalAvailableQuantity = 0,
    this.lowStockProducts = 0,
    this.outOfStockProducts = 0,
  });

  final int totalWarehouses;
  final int activeWarehouses;
  final int totalStockQuantity;
  final int totalAvailableQuantity;
  final int lowStockProducts;
  final int outOfStockProducts;

  factory WarehouseReportSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const WarehouseReportSummary();
    return WarehouseReportSummary(
      totalWarehouses: _toInt(json['totalWarehouses']) ?? 0,
      activeWarehouses: _toInt(json['activeWarehouses']) ?? 0,
      totalStockQuantity: _toInt(json['totalStockQuantity']) ?? 0,
      totalAvailableQuantity: _toInt(json['totalAvailableQuantity']) ?? 0,
      lowStockProducts: _toInt(json['lowStockProducts']) ?? 0,
      outOfStockProducts: _toInt(json['outOfStockProducts']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalWarehouses,
        activeWarehouses,
        totalStockQuantity,
        totalAvailableQuantity,
      ];
}

class WarehouseReportRow extends Equatable {
  const WarehouseReportRow({
    required this.warehouseId,
    required this.warehouseName,
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.address = '',
    this.status = 'ACTIVE',
    this.verificationStatus = 'APPROVED',
    this.pickupAvailable = true,
    this.isPrimary = false,
    this.totalProducts = 0,
    this.totalStockQuantity = 0,
    this.reservedQuantity = 0,
    this.availableQuantity = 0,
    this.lowStockProducts = 0,
    this.outOfStockProducts = 0,
    this.orderCount = 0,
    this.salesAmount = 0,
  });

  final String warehouseId;
  final String warehouseName;
  final String city;
  final String state;
  final String pincode;
  final String address;
  final String status;
  final String verificationStatus;
  final bool pickupAvailable;
  final bool isPrimary;
  final int totalProducts;
  final int totalStockQuantity;
  final int reservedQuantity;
  final int availableQuantity;
  final int lowStockProducts;
  final int outOfStockProducts;
  final int orderCount;
  final double salesAmount;

  factory WarehouseReportRow.fromJson(Map<String, dynamic> json) {
    return WarehouseReportRow(
      warehouseId:
          json['warehouseId']?.toString() ?? json['id']?.toString() ?? '',
      warehouseName: json['warehouseName']?.toString() ?? 'Dispatch Hub',
      city: json['city']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      pincode: json['pincode']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      status: (json['status']?.toString() ?? 'ACTIVE').toUpperCase(),
      verificationStatus:
          (json['verificationStatus']?.toString() ?? 'APPROVED').toUpperCase(),
      pickupAvailable: json['pickupAvailable'] != false,
      isPrimary: json['isPrimary'] == true,
      totalProducts: _toInt(json['totalProducts']) ?? 0,
      totalStockQuantity: _toInt(json['totalStockQuantity']) ?? 0,
      reservedQuantity: _toInt(json['reservedQuantity']) ?? 0,
      availableQuantity: _toInt(json['availableQuantity']) ?? 0,
      lowStockProducts: _toInt(json['lowStockProducts']) ?? 0,
      outOfStockProducts: _toInt(json['outOfStockProducts']) ?? 0,
      orderCount: _toInt(json['orderCount']) ?? 0,
      salesAmount: _toDouble(json['salesAmount']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        warehouseId,
        warehouseName,
        status,
        totalProducts,
        totalStockQuantity,
        availableQuantity,
        orderCount,
        salesAmount,
      ];
}

class WarehouseReportData extends Equatable {
  const WarehouseReportData({
    this.summary = const WarehouseReportSummary(),
    this.items = const <WarehouseReportRow>[],
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final WarehouseReportSummary summary;
  final List<WarehouseReportRow> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  factory WarehouseReportData.fromJson(Map<String, dynamic> json) {
    final list = (json['data'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) => WarehouseReportRow.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return WarehouseReportData(
      summary: WarehouseReportSummary.fromJson(
        json['summary'] is Map
            ? Map<String, dynamic>.from(json['summary'] as Map)
            : null,
      ),
      items: list,
      total: _toInt(json['total']) ?? list.length,
      page: _toInt(json['page']) ?? 1,
      limit: _toInt(json['limit']) ?? 20,
      totalPages: _toInt(json['totalPages']) ?? 1,
    );
  }

  @override
  List<Object?> get props => <Object?>[summary, items, total, page, totalPages];
}

class CancellationRefundSummary extends Equatable {
  const CancellationRefundSummary({
    this.cancelledOrders = 0,
    this.rejectedOrders = 0,
    this.returnRequests = 0,
    this.refundInitiated = 0,
    this.refundProcessing = 0,
    this.refundCompleted = 0,
    this.refundFailed = 0,
    this.totalRefundAmount = 0,
    this.cancelledOrderValue = 0,
  });

  final int cancelledOrders;
  final int rejectedOrders;
  final int returnRequests;
  final int refundInitiated;
  final int refundProcessing;
  final int refundCompleted;
  final int refundFailed;
  final double totalRefundAmount;
  final double cancelledOrderValue;

  factory CancellationRefundSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CancellationRefundSummary();
    return CancellationRefundSummary(
      cancelledOrders: _toInt(json['cancelledOrders']) ?? 0,
      rejectedOrders: _toInt(json['rejectedOrders']) ?? 0,
      returnRequests: _toInt(json['returnRequests']) ?? 0,
      refundInitiated: _toInt(json['refundInitiated']) ?? 0,
      refundProcessing: _toInt(json['refundProcessing']) ?? 0,
      refundCompleted: _toInt(json['refundCompleted']) ?? 0,
      refundFailed: _toInt(json['refundFailed']) ?? 0,
      totalRefundAmount: _toDouble(json['totalRefundAmount']) ?? 0,
      cancelledOrderValue: _toDouble(json['cancelledOrderValue']) ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        cancelledOrders,
        rejectedOrders,
        returnRequests,
        refundInitiated,
        refundProcessing,
        refundCompleted,
        refundFailed,
        totalRefundAmount,
      ];
}

class CancellationRefundRow extends Equatable {
  const CancellationRefundRow({
    required this.id,
    required this.recordType,
    required this.orderId,
    required this.orderNumber,
    this.orderStatus = '',
    this.paymentMethod = 'COD',
    this.paymentStatus = 'PENDING',
    this.refundStatus = 'NOT_APPLICABLE',
    this.refundAmount = 0,
    this.orderAmount = 0,
    this.reason = '',
    this.timestamp = '',
  });

  final String id;
  final String recordType;
  final String orderId;
  final String orderNumber;
  final String orderStatus;
  final String paymentMethod;
  final String paymentStatus;
  final String refundStatus;
  final double refundAmount;
  final double orderAmount;
  final String reason;
  final String timestamp;

  factory CancellationRefundRow.fromJson(Map<String, dynamic> json) {
    return CancellationRefundRow(
      id: json['id']?.toString() ?? '',
      recordType:
          (json['recordType']?.toString() ?? 'CANCELLATION').toUpperCase(),
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      orderStatus: (json['orderStatus']?.toString() ?? '').toUpperCase(),
      paymentMethod: (json['paymentMethod']?.toString() ?? 'COD').toUpperCase(),
      paymentStatus:
          (json['paymentStatus']?.toString() ?? 'PENDING').toUpperCase(),
      refundStatus:
          (json['refundStatus']?.toString() ?? 'NOT_APPLICABLE').toUpperCase(),
      refundAmount: _toDouble(json['refundAmount']) ?? 0,
      orderAmount: _toDouble(json['orderAmount']) ?? 0,
      reason: json['reason']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        recordType,
        orderNumber,
        refundStatus,
        refundAmount,
        orderAmount,
      ];
}

class CancellationRefundReport extends Equatable {
  const CancellationRefundReport({
    this.summary = const CancellationRefundSummary(),
    this.items = const <CancellationRefundRow>[],
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final CancellationRefundSummary summary;
  final List<CancellationRefundRow> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  factory CancellationRefundReport.fromJson(Map<String, dynamic> json) {
    final list = (json['data'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map(
          (e) => CancellationRefundRow.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
    return CancellationRefundReport(
      summary: CancellationRefundSummary.fromJson(
        json['summary'] is Map
            ? Map<String, dynamic>.from(json['summary'] as Map)
            : null,
      ),
      items: list,
      total: _toInt(json['total']) ?? list.length,
      page: _toInt(json['page']) ?? 1,
      limit: _toInt(json['limit']) ?? 20,
      totalPages: _toInt(json['totalPages']) ?? 1,
    );
  }

  @override
  List<Object?> get props => <Object?>[summary, items, total, page, totalPages];
}

FinancialSummaryModel parseFinancialSummaryForReports(
        Map<String, dynamic> raw) =>
    FinancialSummaryModel.fromJson(raw);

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
