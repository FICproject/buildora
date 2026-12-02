import 'package:equatable/equatable.dart';

/// Membership payment flow states synchronized with Razorpay & backend verification.
enum MembershipPurchasePhase {
  idle,
  creatingOrder,
  gatewayOpen,
  verifying,
  success,
  pending,
  failed,
  configError,
}

/// Structured exception for Membership & Subscription API failures.
class MembershipFailure implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final bool isConfigError;
  final bool isPending;
  final bool isTimeout;

  const MembershipFailure(
    this.message, {
    this.statusCode,
    this.code,
    this.isConfigError = false,
    this.isPending = false,
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

/// Customer membership tier & configurable plan definition from backend.
class MembershipPlan extends Equatable {
  final String id;
  final String code;
  final String name;
  final String tagline;
  final int tierRank;
  final double price;
  final double renewalPrice;
  final String currency;
  final int validityDays;
  final bool isActive;
  final bool isPopular;
  final List<String> benefits;
  final List<String> announcements;
  final double cashbackPercent;
  final double freeDeliveryMinOrder;
  final bool priorityDispatch;
  final bool canPurchase;
  final bool canRenew;
  final bool canUpgrade;
  final String? recommendedAction;
  final double effectivePayableAmount;
  final double? upgradePayableAmount;
  final String? ineligibleReason;

  const MembershipPlan({
    required this.id,
    required this.code,
    required this.name,
    this.tagline = '',
    required this.tierRank,
    required this.price,
    required this.renewalPrice,
    this.currency = 'INR',
    required this.validityDays,
    this.isActive = true,
    this.isPopular = false,
    this.benefits = const [],
    this.announcements = const [],
    this.cashbackPercent = 0,
    this.freeDeliveryMinOrder = 0,
    this.priorityDispatch = false,
    this.canPurchase = true,
    this.canRenew = false,
    this.canUpgrade = false,
    this.recommendedAction,
    required this.effectivePayableAmount,
    this.upgradePayableAmount,
    this.ineligibleReason,
  });

  @override
  List<Object?> get props => [
        id,
        code,
        name,
        tierRank,
        price,
        renewalPrice,
        validityDays,
        isActive,
        isPopular,
        benefits,
        canPurchase,
        canRenew,
        canUpgrade,
        recommendedAction,
        effectivePayableAmount,
      ];
}

/// Categorized membership benefit configured by backend (`/membership/benefits`).
class MembershipBenefitItem extends Equatable {
  final String id;
  final String title;
  final String description;
  final String category;
  final List<String> appliesToTiers;
  final String? restrictionNote;
  final bool isActive;

  const MembershipBenefitItem({
    required this.id,
    required this.title,
    required this.description,
    this.category = 'PERKS',
    this.appliesToTiers = const [],
    this.restrictionNote,
    this.isActive = true,
  });

  @override
  List<Object?> get props =>
      [id, title, description, category, appliesToTiers, restrictionNote];
}

/// Customer's current membership status synced from `/membership/status` or `/customer/profile`.
class MembershipStatusSummary extends Equatable {
  final bool hasMembership;
  final String status;
  final String? planCode;
  final String? planName;
  final DateTime? startedAt;
  final DateTime? expiresAt;
  final int daysRemaining;
  final bool canRenew;
  final bool canUpgrade;
  final String? nextUpgradePlanCode;
  final List<String> activeBenefits;
  final List<String> announcements;
  final String? pendingTransactionId;

  const MembershipStatusSummary({
    this.hasMembership = false,
    this.status = 'NONE',
    this.planCode,
    this.planName,
    this.startedAt,
    this.expiresAt,
    this.daysRemaining = 0,
    this.canRenew = false,
    this.canUpgrade = false,
    this.nextUpgradePlanCode,
    this.activeBenefits = const [],
    this.announcements = const [],
    this.pendingTransactionId,
  });

  bool get isActive => hasMembership && status.toUpperCase() == 'ACTIVE';
  bool get isExpired => status.toUpperCase() == 'EXPIRED';
  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isSuspended => status.toUpperCase() == 'SUSPENDED';

  @override
  List<Object?> get props => [
        hasMembership,
        status,
        planCode,
        planName,
        startedAt,
        expiresAt,
        daysRemaining,
        canRenew,
        canUpgrade,
        nextUpgradePlanCode,
        activeBenefits,
        announcements,
        pendingTransactionId,
      ];
}

/// Membership purchase / renewal / upgrade payment ledger record.
class MembershipTransaction extends Equatable {
  final String id;
  final String referenceNumber;
  final String action;
  final String planCode;
  final String planName;
  final String? fromPlanCode;
  final double amount;
  final String currency;
  final String paymentStatus;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? paymentMethod;
  final String? paymentChannelDetails;
  final String? failureReason;
  final DateTime? startedAt;
  final DateTime? expiresAt;
  final String? verifiedBy;
  final DateTime? createdAt;

  const MembershipTransaction({
    required this.id,
    required this.referenceNumber,
    required this.action,
    required this.planCode,
    required this.planName,
    this.fromPlanCode,
    required this.amount,
    this.currency = 'INR',
    required this.paymentStatus,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.paymentMethod,
    this.paymentChannelDetails,
    this.failureReason,
    this.startedAt,
    this.expiresAt,
    this.verifiedBy,
    this.createdAt,
  });

  bool get isPaid => paymentStatus.toUpperCase() == 'PAID';
  bool get isPending =>
      paymentStatus.toUpperCase() == 'CREATED' ||
      paymentStatus.toUpperCase() == 'PENDING';
  bool get isFailed =>
      paymentStatus.toUpperCase() == 'FAILED' ||
      paymentStatus.toUpperCase() == 'CANCELLED';

  @override
  List<Object?> get props => [
        id,
        referenceNumber,
        action,
        planCode,
        planName,
        fromPlanCode,
        amount,
        paymentStatus,
        razorpayOrderId,
        razorpayPaymentId,
        paymentMethod,
        createdAt,
      ];
}

/// Gateway session returned by `/membership/purchase/create-order`.
class MembershipPurchaseOrderSession extends Equatable {
  final String transactionId;
  final String referenceNumber;
  final String razorpayOrderId;
  final double amount;
  final int amountInPaise;
  final String currency;
  final String keyId;
  final String mode;
  final String planCode;
  final String planName;
  final String action;
  final String customerName;
  final String customerEmail;
  final String customerContact;
  final bool duplicatePrevented;

  const MembershipPurchaseOrderSession({
    required this.transactionId,
    required this.referenceNumber,
    required this.razorpayOrderId,
    required this.amount,
    required this.amountInPaise,
    this.currency = 'INR',
    required this.keyId,
    this.mode = 'TEST',
    required this.planCode,
    required this.planName,
    required this.action,
    this.customerName = '',
    this.customerEmail = '',
    this.customerContact = '',
    this.duplicatePrevented = false,
  });

  @override
  List<Object?> get props => [
        transactionId,
        referenceNumber,
        razorpayOrderId,
        amount,
        amountInPaise,
        keyId,
        planCode,
        action,
      ];
}

/// Result returned by `/membership/purchase/verify` or `/reconcile`.
class MembershipVerificationOutcome extends Equatable {
  final bool verified;
  final bool alreadyActivated;
  final bool pending;
  final String status;
  final String message;
  final MembershipTransaction? transaction;
  final MembershipStatusSummary? membership;

  const MembershipVerificationOutcome({
    required this.verified,
    this.alreadyActivated = false,
    this.pending = false,
    required this.status,
    this.message = '',
    this.transaction,
    this.membership,
  });

  @override
  List<Object?> get props =>
      [verified, alreadyActivated, pending, status, message, transaction];
}

/// Paginated response for `/membership/history`.
class MembershipHistoryPage extends Equatable {
  final List<MembershipTransaction> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;

  const MembershipHistoryPage({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.hasMore,
  });

  @override
  List<Object?> get props => [items, total, page, limit, totalPages, hasMore];
}
