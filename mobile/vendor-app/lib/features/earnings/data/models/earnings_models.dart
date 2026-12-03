import 'package:equatable/equatable.dart';

enum FinancialPeriodFilter {
  all('all', 'All Time'),
  today('today', 'Today'),
  week('7d', 'Last 7 Days'),
  month('month', 'This Month'),
  custom('custom', 'Custom Range');

  const FinancialPeriodFilter(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum SettlementStatusFilter {
  all('ALL', 'All Statuses'),
  pending('PENDING', 'Pending'),
  processing('PROCESSING', 'Processing'),
  paid('PAID', 'Completed'),
  failed('FAILED', 'Failed'),
  reversed('REVERSED', 'Reversed');

  const SettlementStatusFilter(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static SettlementStatusFilter fromApi(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    return SettlementStatusFilter.values.firstWhere(
      (s) => s.apiValue == norm,
      orElse: () => SettlementStatusFilter.pending,
    );
  }
}

class MaskedBankAccount extends Equatable {
  const MaskedBankAccount({
    this.accountHolderName = '',
    this.bankName = '',
    this.accountNumberMasked = '',
    this.ifsc = '',
    this.accountType = 'CURRENT',
    this.branch = '',
    this.isVerified = false,
    this.verificationStatus = 'PENDING',
    this.rejectionReason,
    this.reviewedAt,
    this.reviewedBy,
  });

  final String accountHolderName;
  final String bankName;
  final String accountNumberMasked;
  final String ifsc;
  final String accountType;
  final String branch;
  final bool isVerified;
  final String verificationStatus;
  final String? rejectionReason;
  final String? reviewedAt;
  final String? reviewedBy;

  bool get isRejected => verificationStatus.toUpperCase() == 'REJECTED';
  bool get hasAccount => accountNumberMasked.isNotEmpty && ifsc.isNotEmpty;

  factory MaskedBankAccount.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const MaskedBankAccount();
    final rawMasked = json['accountNumberMasked']?.toString() ?? '';
    final rawAcc = json['accountNumber']?.toString() ?? '';
    final safeMasked = rawMasked.isNotEmpty
        ? rawMasked
        : (rawAcc.length >= 4
            ? '•••• ${rawAcc.substring(rawAcc.length - 4)}'
            : '');
    return MaskedBankAccount(
      accountHolderName: json['accountHolderName']?.toString() ??
          json['beneficiaryName']?.toString() ??
          '',
      bankName: json['bankName']?.toString() ?? '',
      accountNumberMasked: safeMasked,
      ifsc: (json['ifsc'] ?? json['ifscCode'])?.toString().toUpperCase() ?? '',
      accountType: (json['accountType']?.toString().toUpperCase() == 'SAVINGS')
          ? 'SAVINGS'
          : 'CURRENT',
      branch: json['branch']?.toString() ?? '',
      isVerified: json['isVerified'] == true,
      verificationStatus: (json['verificationStatus']?.toString() ??
              (json['isVerified'] == true ? 'VERIFIED' : 'PENDING'))
          .toUpperCase(),
      rejectionReason: json['rejectionReason']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      reviewedBy: json['reviewedBy']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        accountHolderName,
        bankName,
        accountNumberMasked,
        ifsc,
        accountType,
        isVerified,
        verificationStatus,
        rejectionReason,
      ];
}

class WalletCapabilityInfo extends Equatable {
  const WalletCapabilityInfo({
    this.vendorWalletSupported = false,
    this.message =
        'Dedicated Vendor Wallet ledger service is not enabled on backend; balances are tracked from authoritative order and settlement records.',
  });

  final bool vendorWalletSupported;
  final String message;

  factory WalletCapabilityInfo.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const WalletCapabilityInfo();
    return WalletCapabilityInfo(
      vendorWalletSupported: json['vendorWalletSupported'] == true,
      message:
          json['message']?.toString() ?? const WalletCapabilityInfo().message,
    );
  }

  @override
  List<Object?> get props => <Object?>[vendorWalletSupported, message];
}

class OrderFinancialItemLine extends Equatable {
  const OrderFinancialItemLine({
    required this.productId,
    required this.name,
    this.sku = '',
    this.quantity = 1,
    this.unit = 'Unit',
    this.unitPrice = 0,
    this.totalAmount = 0,
  });

  final String productId;
  final String name;
  final String sku;
  final int quantity;
  final String unit;
  final double unitPrice;
  final double totalAmount;

  factory OrderFinancialItemLine.fromJson(Map<String, dynamic> json) {
    return OrderFinancialItemLine(
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Item',
      sku: json['sku']?.toString() ?? '',
      quantity: _toInt(json['quantity']) ?? 1,
      unit: json['unit']?.toString() ?? 'Unit',
      unitPrice: _toDouble(json['unitPrice']) ?? 0,
      totalAmount: _toDouble(json['totalAmount']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[productId, name, sku, quantity, unitPrice, totalAmount];
}

class OrderFinancialBreakdown extends Equatable {
  const OrderFinancialBreakdown({
    required this.orderId,
    required this.orderNumber,
    this.parentOrderId = '',
    this.isMultiVendorOrder = false,
    this.parentOrderTotal = 0,
    this.orderDate = '',
    this.subtotal = 0,
    this.gstAmount = 0,
    this.shippingCharges = 0,
    this.discountAmount = 0,
    this.grossTotal = 0,
    this.commissionAmount = 0,
    this.tdsAmount = 0,
    this.refundAmount = 0,
    this.netEligibleAmount = 0,
    this.paymentMethod = 'COD',
    this.paymentStatus = 'PENDING',
    this.refundStatus,
    this.fulfilmentStatus = 'NEW',
    this.settlementStatus = 'HELD_PENDING_DELIVERY',
    this.items = const <OrderFinancialItemLine>[],
  });

  final String orderId;
  final String orderNumber;
  final String parentOrderId;
  final bool isMultiVendorOrder;
  final double parentOrderTotal;
  final String orderDate;
  final double subtotal;
  final double gstAmount;
  final double shippingCharges;
  final double discountAmount;
  final double grossTotal;
  final double commissionAmount;
  final double tdsAmount;
  final double refundAmount;
  final double netEligibleAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String? refundStatus;
  final String fulfilmentStatus;
  final String settlementStatus;
  final List<OrderFinancialItemLine> items;

  factory OrderFinancialBreakdown.fromJson(Map<String, dynamic> json) {
    return OrderFinancialBreakdown(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      parentOrderId: json['parentOrderId']?.toString() ?? '',
      isMultiVendorOrder: json['isMultiVendorOrder'] == true,
      parentOrderTotal: _toDouble(json['parentOrderTotal']) ?? 0,
      orderDate: json['orderDate']?.toString() ?? '',
      subtotal: _toDouble(json['subtotal']) ?? 0,
      gstAmount: _toDouble(json['gstAmount']) ?? 0,
      shippingCharges: _toDouble(json['shippingCharges']) ?? 0,
      discountAmount: _toDouble(json['discountAmount']) ?? 0,
      grossTotal: _toDouble(json['grossTotal']) ?? 0,
      commissionAmount: _toDouble(json['commissionAmount']) ?? 0,
      tdsAmount: _toDouble(json['tdsAmount']) ?? 0,
      refundAmount: _toDouble(json['refundAmount']) ?? 0,
      netEligibleAmount: _toDouble(json['netEligibleAmount']) ?? 0,
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      refundStatus: json['refundStatus']?.toString(),
      fulfilmentStatus: json['fulfilmentStatus']?.toString() ?? 'NEW',
      settlementStatus:
          json['settlementStatus']?.toString() ?? 'HELD_PENDING_DELIVERY',
      items: (json['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (e) =>
                OrderFinancialItemLine.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        orderId,
        orderNumber,
        subtotal,
        commissionAmount,
        tdsAmount,
        refundAmount,
        netEligibleAmount,
        paymentStatus,
        settlementStatus,
      ];
}

class RefundAdjustmentRecord extends Equatable {
  const RefundAdjustmentRecord({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.type,
    required this.amount,
    required this.reason,
    required this.status,
    required this.timestamp,
  });

  final String id;
  final String orderId;
  final String orderNumber;
  final String type;
  final double amount;
  final String reason;
  final String status;
  final String timestamp;

  factory RefundAdjustmentRecord.fromJson(Map<String, dynamic> json) {
    return RefundAdjustmentRecord(
      id: json['id']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      type: json['type']?.toString() ?? 'ADJUSTMENT',
      amount: _toDouble(json['amount']) ?? 0,
      reason:
          json['reason']?.toString() ?? 'Order refund/cancellation adjustment',
      status: json['status']?.toString() ?? 'ADJUSTED',
      timestamp: json['timestamp']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, orderId, orderNumber, type, amount, status, timestamp];
}

class VendorSettlementModel extends Equatable {
  const VendorSettlementModel({
    required this.id,
    required this.settlementNumber,
    this.vendorId = '',
    this.orderNumber,
    this.period = '',
    this.periodStart,
    this.periodEnd,
    this.orderCount = 0,
    this.grossRevenue = 0,
    this.platformCommission = 0,
    this.taxDeductions = 0,
    this.refundDeductions = 0,
    this.netPayable = 0,
    this.status = SettlementStatusFilter.pending,
    this.rawStatus = 'PENDING',
    this.paymentReference,
    this.utr,
    this.paymentMode,
    this.failureReason,
    this.paidAt,
    this.settledBy,
    this.remarks,
    this.createdAt = '',
    this.maskedDestinationBank,
  });

  final String id;
  final String settlementNumber;
  final String vendorId;
  final String? orderNumber;
  final String period;
  final String? periodStart;
  final String? periodEnd;
  final int orderCount;
  final double grossRevenue;
  final double platformCommission;
  final double taxDeductions;
  final double refundDeductions;
  final double netPayable;
  final SettlementStatusFilter status;
  final String rawStatus;
  final String? paymentReference;
  final String? utr;
  final String? paymentMode;
  final String? failureReason;
  final String? paidAt;
  final String? settledBy;
  final String? remarks;
  final String createdAt;
  final MaskedBankAccount? maskedDestinationBank;

  String get displayPeriod {
    if (period.trim().isNotEmpty) return period;
    if ((periodStart ?? '').isNotEmpty && (periodEnd ?? '').isNotEmpty) {
      return '$periodStart - $periodEnd';
    }
    return 'Settlement Cycle';
  }

  double get totalDeductions =>
      platformCommission + taxDeductions + refundDeductions;

  factory VendorSettlementModel.fromJson(Map<String, dynamic> json) {
    final rawSt = json['status']?.toString() ?? 'PENDING';
    return VendorSettlementModel(
      id: json['id']?.toString() ?? '',
      settlementNumber:
          json['settlementNumber']?.toString() ?? json['id']?.toString() ?? '',
      vendorId: json['vendorId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString(),
      period: json['period']?.toString() ?? '',
      periodStart: json['periodStart']?.toString(),
      periodEnd: json['periodEnd']?.toString(),
      orderCount: _toInt(json['orderCount'] ?? json['ordersCount']) ?? 0,
      grossRevenue: _toDouble(json['grossRevenue'] ?? json['grossAmount']) ?? 0,
      platformCommission: _toDouble(
            json['platformCommission'] ??
                json['commissionAmount'] ??
                json['commission'],
          ) ??
          0,
      taxDeductions: _toDouble(json['taxDeductions'] ?? json['tdsAmount']) ?? 0,
      refundDeductions: _toDouble(json['refundDeductions']) ?? 0,
      netPayable: _toDouble(json['netPayable'] ?? json['netAmount']) ?? 0,
      status: SettlementStatusFilter.fromApi(rawSt),
      rawStatus: rawSt.toUpperCase(),
      paymentReference:
          json['paymentReference']?.toString() ?? json['utrNumber']?.toString(),
      utr: json['utr']?.toString() ??
          json['utrNumber']?.toString() ??
          json['paymentReference']?.toString(),
      paymentMode: json['paymentMode']?.toString(),
      failureReason: json['failureReason']?.toString(),
      paidAt: json['paidAt']?.toString(),
      settledBy: json['settledBy']?.toString(),
      remarks: json['remarks']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
      maskedDestinationBank: json['maskedDestinationBank'] is Map
          ? MaskedBankAccount.fromJson(
              Map<String, dynamic>.from(json['maskedDestinationBank'] as Map),
            )
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        settlementNumber,
        orderCount,
        grossRevenue,
        platformCommission,
        taxDeductions,
        netPayable,
        status,
        utr,
        failureReason,
        paidAt,
        createdAt,
      ];
}

class FinancialSummaryModel extends Equatable {
  const FinancialSummaryModel({
    this.totalSales = 0,
    this.todaySales = 0,
    this.thisMonthSales = 0,
    this.grossOrderValue = 0,
    this.totalEligibleEarnings = 0,
    this.holdingPendingDeliveryEarnings = 0,
    this.availableBalance = 0,
    this.pendingPayout = 0,
    this.completedPayout = 0,
    this.platformCommission = 0,
    this.taxDeducted = 0,
    this.refundDeductions = 0,
    this.totalDeductions = 0,
    this.netEarnings = 0,
    this.failedPayoutCount = 0,
    this.failedPayoutAmount = 0,
    this.reversedPayoutAmount = 0,
    this.commissionRatePercent = 6,
    this.tdsRatePercent = 1,
    this.payoutSchedule = 'Automated Weekly Cycle / On-Demand NEFT/RTGS',
    this.lastUpdated = '',
    this.walletCapability = const WalletCapabilityInfo(),
    this.bankAccount = const MaskedBankAccount(),
    this.orderBreakdowns = const <OrderFinancialBreakdown>[],
    this.refundAdjustments = const <RefundAdjustmentRecord>[],
  });

  final double totalSales;
  final double todaySales;
  final double thisMonthSales;
  final double grossOrderValue;
  final double totalEligibleEarnings;
  final double holdingPendingDeliveryEarnings;
  final double availableBalance;
  final double pendingPayout;
  final double completedPayout;
  final double platformCommission;
  final double taxDeducted;
  final double refundDeductions;
  final double totalDeductions;
  final double netEarnings;
  final int failedPayoutCount;
  final double failedPayoutAmount;
  final double reversedPayoutAmount;
  final double commissionRatePercent;
  final double tdsRatePercent;
  final String payoutSchedule;
  final String lastUpdated;
  final WalletCapabilityInfo walletCapability;
  final MaskedBankAccount bankAccount;
  final List<OrderFinancialBreakdown> orderBreakdowns;
  final List<RefundAdjustmentRecord> refundAdjustments;

  factory FinancialSummaryModel.fromJson(Map<String, dynamic> json) {
    return FinancialSummaryModel(
      totalSales: _toDouble(json['totalSales'] ?? json['grossSales']) ?? 0,
      todaySales: _toDouble(json['todaySales']) ?? 0,
      thisMonthSales: _toDouble(json['thisMonthSales']) ?? 0,
      grossOrderValue: _toDouble(json['grossOrderValue']) ?? 0,
      totalEligibleEarnings: _toDouble(json['totalEligibleEarnings']) ?? 0,
      holdingPendingDeliveryEarnings:
          _toDouble(json['holdingPendingDeliveryEarnings']) ?? 0,
      availableBalance: _toDouble(json['availableBalance']) ?? 0,
      pendingPayout: _toDouble(json['pendingPayout']) ?? 0,
      completedPayout: _toDouble(json['completedPayout']) ?? 0,
      platformCommission: _toDouble(json['platformCommission']) ?? 0,
      taxDeducted: _toDouble(json['taxDeducted']) ?? 0,
      refundDeductions: _toDouble(json['refundDeductions']) ?? 0,
      totalDeductions: _toDouble(json['totalDeductions']) ?? 0,
      netEarnings: _toDouble(json['netEarnings']) ?? 0,
      failedPayoutCount: _toInt(json['failedPayoutCount']) ?? 0,
      failedPayoutAmount: _toDouble(json['failedPayoutAmount']) ?? 0,
      reversedPayoutAmount: _toDouble(json['reversedPayoutAmount']) ?? 0,
      commissionRatePercent: _toDouble(json['commissionRatePercent']) ?? 6,
      tdsRatePercent: _toDouble(json['tdsRatePercent']) ?? 1,
      payoutSchedule: json['payoutSchedule']?.toString() ??
          'Automated Weekly Cycle / On-Demand NEFT/RTGS',
      lastUpdated: json['lastUpdated']?.toString() ?? '',
      walletCapability: WalletCapabilityInfo.fromJson(
        json['walletCapability'] is Map
            ? Map<String, dynamic>.from(json['walletCapability'] as Map)
            : null,
      ),
      bankAccount: MaskedBankAccount.fromJson(
        json['bankAccount'] is Map
            ? Map<String, dynamic>.from(json['bankAccount'] as Map)
            : null,
      ),
      orderBreakdowns:
          (json['orderBreakdowns'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => OrderFinancialBreakdown.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      refundAdjustments:
          (json['refundAdjustments'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (e) => RefundAdjustmentRecord.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        totalSales,
        todaySales,
        thisMonthSales,
        grossOrderValue,
        totalEligibleEarnings,
        availableBalance,
        pendingPayout,
        completedPayout,
        platformCommission,
        taxDeducted,
        refundDeductions,
        bankAccount,
        orderBreakdowns,
        refundAdjustments,
      ];
}

class SettlementListPage extends Equatable {
  const SettlementListPage({
    required this.items,
    required this.total,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  final List<VendorSettlementModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  @override
  List<Object?> get props => <Object?>[items, total, page, limit, totalPages];
}

class PayoutRequestResult extends Equatable {
  const PayoutRequestResult({
    required this.settlement,
    required this.message,
    this.idempotentReplay = false,
  });

  final VendorSettlementModel settlement;
  final String message;
  final bool idempotentReplay;

  @override
  List<Object?> get props => <Object?>[settlement, message, idempotentReplay];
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
