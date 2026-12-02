import 'package:equatable/equatable.dart';

enum AnalyticsGranularity {
  daily('daily', 'Daily (7D)', 'Daily'),
  weekly('weekly', 'Weekly (8W)', 'Weekly'),
  monthly('monthly', 'Monthly (6M)', 'Monthly'),
  yearly('yearly', 'Yearly (4Y)', 'Yearly');

  const AnalyticsGranularity(this.apiValue, this.label, this.shortLabel);
  final String apiValue;
  final String label;
  final String shortLabel;

  static AnalyticsGranularity fromApi(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    for (final g in values) {
      if (g.apiValue == clean) return g;
    }
    return AnalyticsGranularity.daily;
  }
}

class DashboardFilters extends Equatable {
  const DashboardFilters({
    this.metricsPeriod = 'all',
    this.ordersGranularity = AnalyticsGranularity.daily,
    this.salesGranularity = AnalyticsGranularity.daily,
    this.ordersStartDate = '',
    this.ordersEndDate = '',
    this.salesStartDate = '',
    this.salesEndDate = '',
  });

  final String metricsPeriod;
  final AnalyticsGranularity ordersGranularity;
  final AnalyticsGranularity salesGranularity;
  final String ordersStartDate;
  final String ordersEndDate;
  final String salesStartDate;
  final String salesEndDate;

  bool get hasCustomOrdersRange =>
      ordersStartDate.isNotEmpty && ordersEndDate.isNotEmpty;

  bool get hasCustomSalesRange =>
      salesStartDate.isNotEmpty && salesEndDate.isNotEmpty;

  DashboardFilters copyWith({
    String? metricsPeriod,
    AnalyticsGranularity? ordersGranularity,
    AnalyticsGranularity? salesGranularity,
    String? ordersStartDate,
    String? ordersEndDate,
    String? salesStartDate,
    String? salesEndDate,
  }) {
    return DashboardFilters(
      metricsPeriod: metricsPeriod ?? this.metricsPeriod,
      ordersGranularity: ordersGranularity ?? this.ordersGranularity,
      salesGranularity: salesGranularity ?? this.salesGranularity,
      ordersStartDate: ordersStartDate ?? this.ordersStartDate,
      ordersEndDate: ordersEndDate ?? this.ordersEndDate,
      salesStartDate: salesStartDate ?? this.salesStartDate,
      salesEndDate: salesEndDate ?? this.salesEndDate,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        metricsPeriod,
        ordersGranularity,
        salesGranularity,
        ordersStartDate,
        ordersEndDate,
        salesStartDate,
        salesEndDate,
      ];
}

class DashboardKpis extends Equatable {
  const DashboardKpis({
    this.totalProducts = 0,
    this.activeProducts = 0,
    this.inactiveProducts = 0,
    this.pendingApprovalProducts = 0,
    this.rejectedProducts = 0,
    this.totalBrands = 0,
    this.activeBrands = 0,
    this.inactiveBrands = 0,
    this.lowStockCount = 0,
    this.outOfStockCount = 0,
    this.totalOrders = 0,
    this.newOrders = 0,
    this.processingOrders = 0,
    this.dispatchedOrders = 0,
    this.deliveredOrders = 0,
    this.cancelledOrders = 0,
    this.totalSales = 0,
    this.grossRevenue = 0,
    this.netEarnings = 0,
    this.pendingSettlement = 0,
    this.completedPayouts = 0,
    this.returnRequests = 0,
    this.customerRating = 0,
    this.reviewCount = 0,
    this.ordersGrowthPct,
    this.salesGrowthPct,
    this.productsGrowthPct,
  });

  final int totalProducts;
  final int activeProducts;
  final int inactiveProducts;
  final int pendingApprovalProducts;
  final int rejectedProducts;
  final int totalBrands;
  final int activeBrands;
  final int inactiveBrands;
  final int lowStockCount;
  final int outOfStockCount;
  final int totalOrders;
  final int newOrders;
  final int processingOrders;
  final int dispatchedOrders;
  final int deliveredOrders;
  final int cancelledOrders;
  final double totalSales;
  final double grossRevenue;
  final double netEarnings;
  final double pendingSettlement;
  final double completedPayouts;
  final int returnRequests;
  final double customerRating;
  final int reviewCount;
  final double? ordersGrowthPct;
  final double? salesGrowthPct;
  final double? productsGrowthPct;

  factory DashboardKpis.fromSources({
    Map<String, dynamic>? overviewKpis,
    Map<String, dynamic>? metrics,
  }) {
    final ov = overviewKpis ?? const <String, dynamic>{};
    final m = metrics ?? const <String, dynamic>{};

    int readInt(List<dynamic> candidates) {
      for (final c in candidates) {
        if (c is num) return c.toInt();
        final parsed = int.tryParse(c?.toString() ?? '');
        if (parsed != null) return parsed;
      }
      return 0;
    }

    double readDouble(List<dynamic> candidates) {
      for (final c in candidates) {
        if (c is num) return c.toDouble();
        final parsed = double.tryParse(c?.toString() ?? '');
        if (parsed != null) return parsed;
      }
      return 0;
    }

    double? readNullableDouble(dynamic raw) {
      if (raw == null) return null;
      if (raw is num) return raw.toDouble();
      return double.tryParse(raw.toString());
    }

    return DashboardKpis(
      totalProducts:
          readInt(<dynamic>[m['totalProducts'], ov['totalProducts']]),
      activeProducts: readInt(<dynamic>[
        m['activeProducts'],
        ov['activeProducts'],
      ]),
      inactiveProducts: readInt(<dynamic>[ov['inactiveProducts']]),
      pendingApprovalProducts: readInt(<dynamic>[m['pendingApprovalProducts']]),
      rejectedProducts: readInt(<dynamic>[m['rejectedProducts']]),
      totalBrands: readInt(<dynamic>[ov['totalBrands'], m['totalBrands']]),
      activeBrands: readInt(<dynamic>[ov['activeBrands']]),
      inactiveBrands: readInt(<dynamic>[ov['inactiveBrands']]),
      lowStockCount:
          readInt(<dynamic>[m['lowStockCount'], ov['lowStockCount']]),
      outOfStockCount: readInt(<dynamic>[m['outOfStockCount']]),
      totalOrders: readInt(<dynamic>[ov['totalOrders'], m['totalOrders']]),
      newOrders: readInt(<dynamic>[m['newOrders']]),
      processingOrders: readInt(<dynamic>[m['processingOrders']]),
      dispatchedOrders: readInt(<dynamic>[
        m['dispatchedOrders'],
        m['shippedOrders'],
      ]),
      deliveredOrders: readInt(<dynamic>[m['deliveredOrders']]),
      cancelledOrders: readInt(<dynamic>[m['cancelledOrders']]),
      totalSales: readDouble(<dynamic>[ov['totalSales'], m['grossRevenue']]),
      grossRevenue: readDouble(<dynamic>[m['grossRevenue'], ov['totalSales']]),
      netEarnings: readDouble(<dynamic>[m['netEarnings']]),
      pendingSettlement: readDouble(<dynamic>[
        m['pendingSettlement'],
        ov['pendingSettlement'],
      ]),
      completedPayouts: readDouble(<dynamic>[m['completedPayouts']]),
      returnRequests: readInt(<dynamic>[m['returnRequests']]),
      customerRating: readDouble(<dynamic>[m['customerRating']]),
      reviewCount: readInt(<dynamic>[m['reviewCount']]),
      ordersGrowthPct: readNullableDouble(ov['ordersGrowthPct']),
      salesGrowthPct: readNullableDouble(ov['salesGrowthPct']),
      productsGrowthPct: readNullableDouble(ov['productsGrowthPct']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalProducts,
        activeProducts,
        inactiveProducts,
        pendingApprovalProducts,
        rejectedProducts,
        totalBrands,
        lowStockCount,
        totalOrders,
        newOrders,
        processingOrders,
        dispatchedOrders,
        deliveredOrders,
        cancelledOrders,
        totalSales,
        grossRevenue,
        pendingSettlement,
        ordersGrowthPct,
        salesGrowthPct,
        productsGrowthPct,
      ];
}

class OrderSeriesBucket extends Equatable {
  const OrderSeriesBucket({
    required this.key,
    required this.label,
    required this.startIso,
    required this.endIso,
    required this.orderCount,
    required this.prevOrderCount,
    this.growthPct,
  });

  final String key;
  final String label;
  final String startIso;
  final String endIso;
  final int orderCount;
  final int prevOrderCount;
  final double? growthPct;

  factory OrderSeriesBucket.fromJson(Map<String, dynamic> json) {
    return OrderSeriesBucket(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      startIso: json['startIso']?.toString() ?? '',
      endIso: json['endIso']?.toString() ?? '',
      orderCount: (json['orderCount'] as num?)?.toInt() ?? 0,
      prevOrderCount: (json['prevOrderCount'] as num?)?.toInt() ?? 0,
      growthPct: (json['growthPct'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        key,
        label,
        startIso,
        endIso,
        orderCount,
        prevOrderCount,
        growthPct,
      ];
}

class SalesSeriesBucket extends Equatable {
  const SalesSeriesBucket({
    required this.key,
    required this.label,
    required this.startIso,
    required this.endIso,
    required this.revenue,
    required this.prevRevenue,
    required this.orderCount,
    this.growthPct,
  });

  final String key;
  final String label;
  final String startIso;
  final String endIso;
  final double revenue;
  final double prevRevenue;
  final int orderCount;
  final double? growthPct;

  factory SalesSeriesBucket.fromJson(Map<String, dynamic> json) {
    return SalesSeriesBucket(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      startIso: json['startIso']?.toString() ?? '',
      endIso: json['endIso']?.toString() ?? '',
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
      prevRevenue: (json['prevRevenue'] as num?)?.toDouble() ?? 0,
      orderCount: (json['orderCount'] as num?)?.toInt() ?? 0,
      growthPct: (json['growthPct'] as num?)?.toDouble(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        key,
        label,
        startIso,
        endIso,
        revenue,
        prevRevenue,
        orderCount,
        growthPct,
      ];
}

class OrdersOverviewData extends Equatable {
  const OrdersOverviewData({
    this.filter = AnalyticsGranularity.daily,
    this.totalOrders = 0,
    this.previousPeriodOrders = 0,
    this.growthPct,
    this.series = const <OrderSeriesBucket>[],
  });

  final AnalyticsGranularity filter;
  final int totalOrders;
  final int previousPeriodOrders;
  final double? growthPct;
  final List<OrderSeriesBucket> series;

  factory OrdersOverviewData.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['series'];
    return OrdersOverviewData(
      filter: AnalyticsGranularity.fromApi(json['filter']?.toString()),
      totalOrders: (json['totalOrders'] as num?)?.toInt() ?? 0,
      previousPeriodOrders:
          (json['previousPeriodOrders'] as num?)?.toInt() ?? 0,
      growthPct: (json['growthPct'] as num?)?.toDouble(),
      series: rawSeries is List
          ? rawSeries
              .whereType<Map>()
              .map(
                (m) => OrderSeriesBucket.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false)
          : const <OrderSeriesBucket>[],
    );
  }

  @override
  List<Object?> get props => <Object?>[
        filter,
        totalOrders,
        previousPeriodOrders,
        growthPct,
        series,
      ];
}

class SalesOverviewData extends Equatable {
  const SalesOverviewData({
    this.filter = AnalyticsGranularity.daily,
    this.totalRevenue = 0,
    this.previousPeriodRevenue = 0,
    this.growthPct,
    this.series = const <SalesSeriesBucket>[],
  });

  final AnalyticsGranularity filter;
  final double totalRevenue;
  final double previousPeriodRevenue;
  final double? growthPct;
  final List<SalesSeriesBucket> series;

  factory SalesOverviewData.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['series'];
    return SalesOverviewData(
      filter: AnalyticsGranularity.fromApi(json['filter']?.toString()),
      totalRevenue: (json['totalRevenue'] as num?)?.toDouble() ?? 0,
      previousPeriodRevenue:
          (json['previousPeriodRevenue'] as num?)?.toDouble() ?? 0,
      growthPct: (json['growthPct'] as num?)?.toDouble(),
      series: rawSeries is List
          ? rawSeries
              .whereType<Map>()
              .map(
                (m) => SalesSeriesBucket.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false)
          : const <SalesSeriesBucket>[],
    );
  }

  @override
  List<Object?> get props => <Object?>[
        filter,
        totalRevenue,
        previousPeriodRevenue,
        growthPct,
        series,
      ];
}

class EntitySplitSummary extends Equatable {
  const EntitySplitSummary({
    this.total = 0,
    this.active = 0,
    this.inactive = 0,
    this.activePct = 0,
    this.inactivePct = 0,
  });

  final int total;
  final int active;
  final int inactive;
  final double activePct;
  final double inactivePct;

  factory EntitySplitSummary.fromJson(Map<String, dynamic> json) {
    return EntitySplitSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      active: (json['active'] as num?)?.toInt() ?? 0,
      inactive: (json['inactive'] as num?)?.toInt() ?? 0,
      activePct: (json['activePct'] as num?)?.toDouble() ?? 0,
      inactivePct: (json['inactivePct'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        total,
        active,
        inactive,
        activePct,
        inactivePct,
      ];
}

class TopBrandSalesRow extends Equatable {
  const TopBrandSalesRow({
    required this.brandName,
    required this.brandSlug,
    this.logo,
    this.totalSales = 0,
    this.contributionPct = 0,
    this.orderCount = 0,
    this.unitsSold = 0,
  });

  final String brandName;
  final String brandSlug;
  final String? logo;
  final double totalSales;
  final double contributionPct;
  final int orderCount;
  final int unitsSold;

  factory TopBrandSalesRow.fromJson(Map<String, dynamic> json) {
    return TopBrandSalesRow(
      brandName: json['brandName']?.toString() ?? 'Unbranded',
      brandSlug: json['brandSlug']?.toString() ?? '',
      logo: json['logo']?.toString(),
      totalSales: (json['totalSales'] as num?)?.toDouble() ?? 0,
      contributionPct: (json['contributionPct'] as num?)?.toDouble() ?? 0,
      orderCount: (json['orderCount'] as num?)?.toInt() ?? 0,
      unitsSold: (json['unitsSold'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        brandName,
        brandSlug,
        logo,
        totalSales,
        contributionPct,
        orderCount,
        unitsSold,
      ];
}

class AnalyticsOverviewData extends Equatable {
  const AnalyticsOverviewData({
    this.kpisJson = const <String, dynamic>{},
    this.ordersOverview = const OrdersOverviewData(),
    this.salesOverview = const SalesOverviewData(),
    this.productsSplit = const EntitySplitSummary(),
    this.brandsSplit = const EntitySplitSummary(),
    this.topBrandsBySales = const <TopBrandSalesRow>[],
  });

  final Map<String, dynamic> kpisJson;
  final OrdersOverviewData ordersOverview;
  final SalesOverviewData salesOverview;
  final EntitySplitSummary productsSplit;
  final EntitySplitSummary brandsSplit;
  final List<TopBrandSalesRow> topBrandsBySales;

  factory AnalyticsOverviewData.fromJson(Map<String, dynamic> json) {
    final pb = json['productBrandOverview'] is Map
        ? Map<String, dynamic>.from(json['productBrandOverview'] as Map)
        : const <String, dynamic>{};

    final rawBrands = json['topBrandsBySales'];

    return AnalyticsOverviewData(
      kpisJson: json['kpis'] is Map
          ? Map<String, dynamic>.from(json['kpis'] as Map)
          : const <String, dynamic>{},
      ordersOverview: json['ordersOverview'] is Map
          ? OrdersOverviewData.fromJson(
              Map<String, dynamic>.from(json['ordersOverview'] as Map),
            )
          : const OrdersOverviewData(),
      salesOverview: json['salesOverview'] is Map
          ? SalesOverviewData.fromJson(
              Map<String, dynamic>.from(json['salesOverview'] as Map),
            )
          : const SalesOverviewData(),
      productsSplit: pb['products'] is Map
          ? EntitySplitSummary.fromJson(
              Map<String, dynamic>.from(pb['products'] as Map),
            )
          : const EntitySplitSummary(),
      brandsSplit: pb['brands'] is Map
          ? EntitySplitSummary.fromJson(
              Map<String, dynamic>.from(pb['brands'] as Map),
            )
          : const EntitySplitSummary(),
      topBrandsBySales: rawBrands is List
          ? rawBrands
              .whereType<Map>()
              .map(
                (m) => TopBrandSalesRow.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false)
          : const <TopBrandSalesRow>[],
    );
  }

  @override
  List<Object?> get props => <Object?>[
        ordersOverview,
        salesOverview,
        productsSplit,
        brandsSplit,
        topBrandsBySales,
      ];
}

class BucketTarget extends Equatable {
  const BucketTarget({
    required this.label,
    required this.startIso,
    required this.endIso,
    required this.metric,
  });

  final String label;
  final String startIso;
  final String endIso;
  final String metric; // 'orders' | 'sales'

  @override
  List<Object?> get props => <Object?>[label, startIso, endIso, metric];
}

class RecentOrderSummary extends Equatable {
  const RecentOrderSummary({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.itemsSummary,
    required this.totalAmount,
    required this.paymentStatus,
    required this.status,
    this.statusBucket,
    this.createdAt,
  });

  final String id;
  final String orderNumber;
  final String customerName;
  final String itemsSummary;
  final double totalAmount;
  final String paymentStatus;
  final String status;
  final String? statusBucket;
  final DateTime? createdAt;

  factory RecentOrderSummary.fromJson(Map<String, dynamic> json) {
    final items =
        json['items'] is List ? (json['items'] as List) : const <dynamic>[];
    final itemParts = <String>[];
    for (final raw in items.take(2)) {
      if (raw is Map) {
        final name = raw['name']?.toString() ?? 'Item';
        final qty = (raw['quantity'] as num?)?.toInt() ?? 1;
        itemParts.add('$name ×$qty');
      }
    }
    if (items.length > 2) {
      itemParts.add('+${items.length - 2} more');
    }

    return RecentOrderSummary(
      id: json['id']?.toString() ?? json['orderNumber']?.toString() ?? '',
      orderNumber:
          json['orderNumber']?.toString() ?? json['id']?.toString() ?? '',
      customerName: json['customerName']?.toString() ?? 'Customer',
      itemsSummary: itemParts.isEmpty ? 'Order items' : itemParts.join(', '),
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ??
          (json['subtotal'] as num?)?.toDouble() ??
          0,
      paymentStatus:
          (json['paymentStatus']?.toString() ?? 'PENDING').toUpperCase(),
      status: (json['status']?.toString() ?? 'NEW').toUpperCase(),
      statusBucket: json['statusBucket']?.toString().toUpperCase(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        orderNumber,
        customerName,
        itemsSummary,
        totalAmount,
        paymentStatus,
        status,
        statusBucket,
        createdAt,
      ];
}

class AnalyticsBucketDetailsPage extends Equatable {
  const AnalyticsBucketDetailsPage({
    this.total = 0,
    this.page = 1,
    this.limit = 8,
    this.totalPages = 1,
    this.totalRevenue = 0,
    this.items = const <RecentOrderSummary>[],
  });

  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final double totalRevenue;
  final List<RecentOrderSummary> items;

  factory AnalyticsBucketDetailsPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return AnalyticsBucketDetailsPage(
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 8,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      totalRevenue: (json['totalRevenue'] as num?)?.toDouble() ?? 0,
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map(
                (m) =>
                    RecentOrderSummary.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false)
          : const <RecentOrderSummary>[],
    );
  }

  @override
  List<Object?> get props => <Object?>[
        total,
        page,
        limit,
        totalPages,
        totalRevenue,
        items,
      ];
}

class RecentProductActivityItem extends Equatable {
  const RecentProductActivityItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.brand,
    required this.approvalStatus,
    required this.displayStatus,
    this.isActive = true,
    this.stockCount = 0,
    this.lowStockThreshold = 10,
    this.rejectionReason,
    this.sellingPrice = 0,
    this.submittedAt,
  });

  final String id;
  final String name;
  final String sku;
  final String brand;
  final String approvalStatus;
  final String displayStatus;
  final bool isActive;
  final int stockCount;
  final int lowStockThreshold;
  final String? rejectionReason;
  final double sellingPrice;
  final DateTime? submittedAt;

  bool get isLowStock => stockCount <= lowStockThreshold;

  factory RecentProductActivityItem.fromJson(Map<String, dynamic> json) {
    final approval =
        (json['approvalStatus']?.toString() ?? 'DRAFT').toUpperCase();
    return RecentProductActivityItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unnamed Product',
      sku: json['sku']?.toString() ?? '',
      brand: json['brand']?.toString() ?? 'Unbranded',
      approvalStatus: approval,
      displayStatus: (json['status']?.toString() ?? approval).toUpperCase(),
      isActive: json['isActive'] != false,
      stockCount: (json['stockCount'] as num?)?.toInt() ??
          (json['stock'] as num?)?.toInt() ??
          0,
      lowStockThreshold: (json['lowStockThreshold'] as num?)?.toInt() ?? 10,
      rejectionReason: json['rejectionReason']?.toString(),
      sellingPrice: (json['sellingPrice'] as num?)?.toDouble() ??
          (json['price'] as num?)?.toDouble() ??
          0,
      submittedAt: DateTime.tryParse(
        json['submittedAt']?.toString() ?? json['updatedAt']?.toString() ?? '',
      ),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        sku,
        brand,
        approvalStatus,
        displayStatus,
        isActive,
        stockCount,
        rejectionReason,
      ];
}

class RecentSettlementItem extends Equatable {
  const RecentSettlementItem({
    required this.id,
    required this.settlementNumber,
    required this.netAmount,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String settlementNumber;
  final double netAmount;
  final String status;
  final DateTime? createdAt;

  factory RecentSettlementItem.fromJson(Map<String, dynamic> json) {
    return RecentSettlementItem(
      id: json['id']?.toString() ?? '',
      settlementNumber:
          json['settlementNumber']?.toString() ?? json['id']?.toString() ?? '',
      netAmount: (json['netPayable'] as num?)?.toDouble() ??
          (json['netAmount'] as num?)?.toDouble() ??
          0,
      status: (json['status']?.toString() ?? 'PENDING').toUpperCase(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        settlementNumber,
        netAmount,
        status,
        createdAt,
      ];
}

class VendorDashboardBundle extends Equatable {
  const VendorDashboardBundle({
    required this.kpis,
    required this.analytics,
    required this.recentOrders,
    required this.recentProducts,
    this.recentSettlements = const <RecentSettlementItem>[],
    this.unreadNotificationsCount = 0,
    required this.fetchedAt,
  });

  final DashboardKpis kpis;
  final AnalyticsOverviewData analytics;
  final List<RecentOrderSummary> recentOrders;
  final List<RecentProductActivityItem> recentProducts;
  final List<RecentSettlementItem> recentSettlements;
  final int unreadNotificationsCount;
  final DateTime fetchedAt;

  bool get isEmptyStore =>
      kpis.totalProducts == 0 &&
      kpis.totalOrders == 0 &&
      recentOrders.isEmpty &&
      recentProducts.isEmpty;

  @override
  List<Object?> get props => <Object?>[
        kpis,
        analytics,
        recentOrders,
        recentProducts,
        recentSettlements,
        unreadNotificationsCount,
        fetchedAt,
      ];
}
