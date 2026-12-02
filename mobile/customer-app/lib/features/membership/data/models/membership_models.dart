import '../../domain/entities/membership_entities.dart';

class MembershipPlanModel extends MembershipPlan {
  const MembershipPlanModel({
    required super.id,
    required super.code,
    required super.name,
    super.tagline,
    required super.tierRank,
    required super.price,
    required super.renewalPrice,
    super.currency,
    required super.validityDays,
    super.isActive,
    super.isPopular,
    super.benefits,
    super.announcements,
    super.cashbackPercent,
    super.freeDeliveryMinOrder,
    super.priorityDispatch,
    super.canPurchase,
    super.canRenew,
    super.canUpgrade,
    super.recommendedAction,
    required super.effectivePayableAmount,
    super.upgradePayableAmount,
    super.ineligibleReason,
  });

  factory MembershipPlanModel.fromJson(Map<String, dynamic> json) {
    final price = (json['price'] as num?)?.toDouble() ?? 0;
    final renewalPrice = (json['renewalPrice'] as num?)?.toDouble() ?? price;
    return MembershipPlanModel(
      id: (json['id'] ?? json['code'] ?? '').toString(),
      code: (json['code'] ?? '').toString().toUpperCase(),
      name: (json['name'] ?? '').toString(),
      tagline: (json['tagline'] ?? '').toString(),
      tierRank: (json['tierRank'] as num?)?.toInt() ?? 1,
      price: price,
      renewalPrice: renewalPrice,
      currency: (json['currency'] ?? 'INR').toString(),
      validityDays: (json['validityDays'] as num?)?.toInt() ?? 90,
      isActive: json['isActive'] as bool? ?? true,
      isPopular: json['isPopular'] as bool? ??
          (json['badgeText'] ?? '')
              .toString()
              .toUpperCase()
              .contains('POPULAR'),
      benefits: _benefitTitleList(json['benefits']),
      announcements: _stringList(json['announcements']),
      cashbackPercent: (json['cashbackPercent'] as num?)?.toDouble() ?? 0,
      freeDeliveryMinOrder:
          (json['freeDeliveryMinOrder'] as num?)?.toDouble() ?? 0,
      priorityDispatch: json['priorityDispatch'] as bool? ?? false,
      canPurchase: json['canPurchase'] as bool? ?? true,
      canRenew: json['canRenew'] as bool? ?? false,
      canUpgrade: json['canUpgrade'] as bool? ?? false,
      recommendedAction: json['recommendedAction']?.toString(),
      effectivePayableAmount:
          (json['effectivePayableAmount'] as num?)?.toDouble() ?? price,
      upgradePayableAmount: (json['upgradePayableAmount'] as num?)?.toDouble(),
      ineligibleReason: json['ineligibleReason']?.toString(),
    );
  }
}

class MembershipBenefitItemModel extends MembershipBenefitItem {
  const MembershipBenefitItemModel({
    required super.id,
    required super.title,
    required super.description,
    super.category,
    super.appliesToTiers,
    super.restrictionNote,
    super.isActive,
  });

  factory MembershipBenefitItemModel.fromJson(Map<String, dynamic> json) {
    return MembershipBenefitItemModel(
      id: (json['id'] ?? json['title'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'PERKS').toString(),
      appliesToTiers: _stringList(json['appliesToTiers']),
      restrictionNote: json['restrictionNote']?.toString(),
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class MembershipStatusSummaryModel extends MembershipStatusSummary {
  const MembershipStatusSummaryModel({
    super.hasMembership,
    super.status,
    super.planCode,
    super.planName,
    super.startedAt,
    super.expiresAt,
    super.daysRemaining,
    super.canRenew,
    super.canUpgrade,
    super.nextUpgradePlanCode,
    super.activeBenefits,
    super.announcements,
    super.pendingTransactionId,
  });

  factory MembershipStatusSummaryModel.fromJson(Map<String, dynamic> json) {
    return MembershipStatusSummaryModel(
      hasMembership: json['hasMembership'] as bool? ?? false,
      status: (json['status'] ?? 'NONE').toString().toUpperCase(),
      planCode: (json['planCode'] ?? json['tier'])?.toString(),
      planName: json['planName']?.toString(),
      startedAt: json['startedAt'] != null
          ? DateTime.tryParse(json['startedAt'].toString())
          : null,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
      daysRemaining: (json['daysRemaining'] as num?)?.toInt() ?? 0,
      canRenew: json['canRenew'] as bool? ?? false,
      canUpgrade: json['canUpgrade'] as bool? ?? false,
      nextUpgradePlanCode: json['nextUpgradePlanCode']?.toString(),
      activeBenefits: _benefitTitleList(json['activeBenefits']),
      announcements: _stringList(json['announcements']),
      pendingTransactionId: json['pendingTransactionId']?.toString(),
    );
  }
}

class MembershipTransactionModel extends MembershipTransaction {
  const MembershipTransactionModel({
    required super.id,
    required super.referenceNumber,
    required super.action,
    required super.planCode,
    required super.planName,
    super.fromPlanCode,
    required super.amount,
    super.currency,
    required super.paymentStatus,
    super.razorpayOrderId,
    super.razorpayPaymentId,
    super.paymentMethod,
    super.paymentChannelDetails,
    super.failureReason,
    super.startedAt,
    super.expiresAt,
    super.verifiedBy,
    super.createdAt,
  });

  factory MembershipTransactionModel.fromJson(Map<String, dynamic> json) {
    return MembershipTransactionModel(
      id: (json['id'] ?? '').toString(),
      referenceNumber: (json['referenceNumber'] ?? json['id'] ?? '').toString(),
      action: (json['action'] ?? 'PURCHASE').toString().toUpperCase(),
      planCode: (json['planCode'] ?? '').toString().toUpperCase(),
      planName: (json['planName'] ?? '').toString(),
      fromPlanCode: json['fromPlanCode']?.toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      currency: (json['currency'] ?? 'INR').toString(),
      paymentStatus:
          (json['paymentStatus'] ?? 'CREATED').toString().toUpperCase(),
      razorpayOrderId: json['razorpayOrderId']?.toString(),
      razorpayPaymentId: json['razorpayPaymentId']?.toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      paymentChannelDetails: json['paymentChannelDetails']?.toString(),
      failureReason: json['failureReason']?.toString(),
      startedAt: (json['validityStartAt'] ?? json['startedAt']) != null
          ? DateTime.tryParse(
              (json['validityStartAt'] ?? json['startedAt']).toString())
          : null,
      expiresAt: (json['validityEndAt'] ?? json['expiresAt']) != null
          ? DateTime.tryParse(
              (json['validityEndAt'] ?? json['expiresAt']).toString())
          : null,
      verifiedBy: json['verifiedBy']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class MembershipPurchaseOrderSessionModel
    extends MembershipPurchaseOrderSession {
  const MembershipPurchaseOrderSessionModel({
    required super.transactionId,
    required super.referenceNumber,
    required super.razorpayOrderId,
    required super.amount,
    required super.amountInPaise,
    super.currency,
    required super.keyId,
    super.mode,
    required super.planCode,
    required super.planName,
    required super.action,
    super.customerName,
    super.customerEmail,
    super.customerContact,
    super.duplicatePrevented,
  });

  factory MembershipPurchaseOrderSessionModel.fromJson(
      Map<String, dynamic> json) {
    final cust = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : const <String, dynamic>{};
    final amount = (json['amount'] as num?)?.toDouble() ?? 0;
    return MembershipPurchaseOrderSessionModel(
      transactionId: (json['transactionId'] ?? '').toString(),
      referenceNumber: (json['referenceNumber'] ?? '').toString(),
      razorpayOrderId: (json['razorpayOrderId'] ?? '').toString(),
      amount: amount,
      amountInPaise:
          (json['amountInPaise'] as num?)?.toInt() ?? (amount * 100).round(),
      currency: (json['currency'] ?? 'INR').toString(),
      keyId: (json['keyId'] ?? '').toString(),
      mode: (json['mode'] ?? 'TEST').toString(),
      planCode: (json['planCode'] ?? '').toString().toUpperCase(),
      planName: (json['planName'] ?? '').toString(),
      action: (json['action'] ?? 'PURCHASE').toString().toUpperCase(),
      customerName: (cust['name'] ?? '').toString(),
      customerEmail: (cust['email'] ?? '').toString(),
      customerContact: (cust['contact'] ?? '').toString(),
      duplicatePrevented: json['duplicatePrevented'] as bool? ?? false,
    );
  }
}

class MembershipVerificationOutcomeModel extends MembershipVerificationOutcome {
  const MembershipVerificationOutcomeModel({
    required super.verified,
    super.alreadyActivated,
    super.pending,
    required super.status,
    super.message,
    super.transaction,
    super.membership,
  });

  factory MembershipVerificationOutcomeModel.fromJson(
      Map<String, dynamic> json) {
    final txJson = json['transaction'];
    final memJson = json['membership'];
    return MembershipVerificationOutcomeModel(
      verified: json['verified'] as bool? ?? false,
      alreadyActivated: json['alreadyActivated'] as bool? ?? false,
      pending: json['pending'] as bool? ?? false,
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      message: (json['message'] ?? '').toString(),
      transaction: txJson is Map
          ? MembershipTransactionModel.fromJson(
              Map<String, dynamic>.from(txJson))
          : null,
      membership: memJson is Map
          ? MembershipStatusSummaryModel.fromJson(
              Map<String, dynamic>.from(memJson))
          : null,
    );
  }
}

List<String> _benefitTitleList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((e) {
        if (e is Map) {
          return (e['title'] ?? e['name'] ?? '').toString().trim();
        }
        return e.toString().trim();
      })
      .where((e) => e.isNotEmpty)
      .toList();
}

List<String> _stringList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((e) => e.toString().trim())
      .where((e) => e.isNotEmpty)
      .toList();
}
