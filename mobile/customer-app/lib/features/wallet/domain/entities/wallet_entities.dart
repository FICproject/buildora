enum WalletTransactionType {
  credit,
  debit;

  static WalletTransactionType fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    return upper == 'DEBIT'
        ? WalletTransactionType.debit
        : WalletTransactionType.credit;
  }
}

enum WalletTransactionCategory {
  topup,
  checkout,
  refund,
  reward,
  cashback,
  referral,
  promo,
  reversal,
  adjustment,
  other;

  static WalletTransactionCategory fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    return switch (upper) {
      'TOPUP' || 'TOP_UP' => WalletTransactionCategory.topup,
      'CHECKOUT' || 'ORDER' || 'PURCHASE' => WalletTransactionCategory.checkout,
      'REFUND' => WalletTransactionCategory.refund,
      'REWARD' || 'REWARDS' => WalletTransactionCategory.reward,
      'CASHBACK' => WalletTransactionCategory.cashback,
      'REFERRAL' => WalletTransactionCategory.referral,
      'PROMO' || 'PROMOTIONAL' => WalletTransactionCategory.promo,
      'REVERSAL' => WalletTransactionCategory.reversal,
      'ADJUSTMENT' ||
      'ADMIN_ADJUSTMENT' =>
        WalletTransactionCategory.adjustment,
      _ => WalletTransactionCategory.other,
    };
  }

  String get displayLabel => switch (this) {
        WalletTransactionCategory.topup => 'Wallet Top-Up',
        WalletTransactionCategory.checkout => 'Order Payment',
        WalletTransactionCategory.refund => 'Refund Credit',
        WalletTransactionCategory.reward => 'Product Purchase Reward',
        WalletTransactionCategory.cashback => 'Cashback Credit',
        WalletTransactionCategory.referral => 'Referral Credit',
        WalletTransactionCategory.promo => 'Promotional Credit',
        WalletTransactionCategory.reversal => 'Wallet Reversal',
        WalletTransactionCategory.adjustment => 'Wallet Adjustment',
        WalletTransactionCategory.other => 'Wallet Activity',
      };
}

enum WalletTransactionStatus {
  created,
  pending,
  completed,
  failed,
  cancelled;

  static WalletTransactionStatus fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    return switch (upper) {
      'COMPLETED' || 'SUCCESS' => WalletTransactionStatus.completed,
      'PENDING' => WalletTransactionStatus.pending,
      'FAILED' => WalletTransactionStatus.failed,
      'CANCELLED' => WalletTransactionStatus.cancelled,
      _ => WalletTransactionStatus.created,
    };
  }

  bool get isVerifiedCompleted => this == WalletTransactionStatus.completed;
  bool get isPendingConfirmation =>
      this == WalletTransactionStatus.pending ||
      this == WalletTransactionStatus.created;

  String get displayLabel => switch (this) {
        WalletTransactionStatus.created => 'INITIATED',
        WalletTransactionStatus.pending => 'PENDING',
        WalletTransactionStatus.completed => 'COMPLETED',
        WalletTransactionStatus.failed => 'FAILED',
        WalletTransactionStatus.cancelled => 'CANCELLED',
      };
}

enum WalletTopupPhase {
  idle,
  creatingOrder,
  gatewayOpen,
  verifying,
  pending,
  success,
  failed,
  cancelled,
  configError,
}

class WalletSummaryEntity {
  final double currentBalance;
  final double availableBalance;
  final double pendingBalance;
  final int pendingRewardPoints;
  final int blockedRewardPoints;
  final int totalCreditedRewardPoints;
  final String currency;
  final double minTopupAmount;
  final double maxTopupAmount;
  final bool razorpayConfigured;
  final String razorpayMode;
  final String lastUpdated;

  const WalletSummaryEntity({
    required this.currentBalance,
    required this.availableBalance,
    this.pendingBalance = 0,
    this.pendingRewardPoints = 0,
    this.blockedRewardPoints = 0,
    this.totalCreditedRewardPoints = 0,
    this.currency = 'INR',
    this.minTopupAmount = 100,
    this.maxTopupAmount = 100000,
    this.razorpayConfigured = false,
    this.razorpayMode = 'TEST',
    this.lastUpdated = '',
  });
}

class WalletTransactionEntity {
  final String id;
  final String referenceNumber;
  final WalletTransactionType type;
  final double amount;
  final String currency;
  final WalletTransactionCategory category;
  final WalletTransactionStatus status;
  final String description;
  final String? orderId;
  final int rewardPoints;
  final String? paymentMethod;
  final String? paymentChannelDetails;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? walletCreditRef;
  final String? failureReason;
  final String createdAt;
  final String? updatedAt;
  final double balanceAfter;

  const WalletTransactionEntity({
    required this.id,
    required this.referenceNumber,
    required this.type,
    required this.amount,
    this.currency = 'INR',
    required this.category,
    required this.status,
    this.description = '',
    this.orderId,
    this.rewardPoints = 0,
    this.paymentMethod,
    this.paymentChannelDetails,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.walletCreditRef,
    this.failureReason,
    required this.createdAt,
    this.updatedAt,
    required this.balanceAfter,
  });

  bool get isCredit => type == WalletTransactionType.credit;
}

class WalletTransactionsPage {
  final List<WalletTransactionEntity> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;
  final double currentBalance;

  const WalletTransactionsPage({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.hasMore,
    required this.currentBalance,
  });
}

class WalletTopupSessionEntity {
  final String transactionId;
  final String referenceNumber;
  final String razorpayOrderId;
  final double amount;
  final int amountInPaise;
  final String currency;
  final String keyId;
  final String mode;
  final String customerName;
  final String customerEmail;
  final String customerContact;
  final bool duplicatePrevented;

  const WalletTopupSessionEntity({
    required this.transactionId,
    required this.referenceNumber,
    required this.razorpayOrderId,
    required this.amount,
    required this.amountInPaise,
    this.currency = 'INR',
    required this.keyId,
    this.mode = 'TEST',
    this.customerName = '',
    this.customerEmail = '',
    this.customerContact = '',
    this.duplicatePrevented = false,
  });
}

class WalletTopupVerifyOutcome {
  final bool verified;
  final bool alreadyCredited;
  final bool pending;
  final bool duplicatePrevented;
  final String? transactionId;
  final String? walletCreditRef;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? paymentMethod;
  final String? paymentChannelDetails;
  final double newBalance;
  final WalletTransactionEntity? transaction;
  final String message;

  const WalletTopupVerifyOutcome({
    required this.verified,
    this.alreadyCredited = false,
    this.pending = false,
    this.duplicatePrevented = false,
    this.transactionId,
    this.walletCreditRef,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.paymentMethod,
    this.paymentChannelDetails,
    required this.newBalance,
    this.transaction,
    this.message = '',
  });
}

class WalletEligibilityEntity {
  final bool eligible;
  final double availableBalance;
  final double eligibleAmount;
  final double grandTotal;
  final double remainingPayable;
  final bool fullWalletCovered;
  final String currency;
  final List<String> terms;

  const WalletEligibilityEntity({
    required this.eligible,
    required this.availableBalance,
    required this.eligibleAmount,
    required this.grandTotal,
    required this.remainingPayable,
    this.fullWalletCovered = false,
    this.currency = 'INR',
    this.terms = const [],
  });
}
