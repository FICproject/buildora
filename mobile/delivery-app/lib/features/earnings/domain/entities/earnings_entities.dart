import 'package:equatable/equatable.dart';

enum EarningsPeriodFilter {
  daily,
  weekly,
  monthly;

  String get apiValue => switch (this) {
        EarningsPeriodFilter.daily => 'daily',
        EarningsPeriodFilter.weekly => 'weekly',
        EarningsPeriodFilter.monthly => 'monthly',
      };

  String get label => switch (this) {
        EarningsPeriodFilter.daily => 'Daily',
        EarningsPeriodFilter.weekly => 'Weekly',
        EarningsPeriodFilter.monthly => 'Monthly',
      };

  static EarningsPeriodFilter fromApi(String? raw) {
    return switch ((raw ?? '').trim().toLowerCase()) {
      'daily' => EarningsPeriodFilter.daily,
      'monthly' => EarningsPeriodFilter.monthly,
      _ => EarningsPeriodFilter.weekly,
    };
  }
}

class EarningsOverviewBalances extends Equatable {
  final double? todayEarnings;
  final double? weekEarnings;
  final double? monthEarnings;
  final double? periodEarnings;
  final double? totalEarnings;
  final double? pendingEarnings;
  final double? availableBalance;
  final double? totalSettled;

  const EarningsOverviewBalances({
    this.todayEarnings,
    this.weekEarnings,
    this.monthEarnings,
    this.periodEarnings,
    this.totalEarnings,
    this.pendingEarnings,
    this.availableBalance,
    this.totalSettled,
  });

  @override
  List<Object?> get props => [
        todayEarnings,
        weekEarnings,
        monthEarnings,
        periodEarnings,
        totalEarnings,
        pendingEarnings,
        availableBalance,
        totalSettled,
      ];
}

class MaskedBankAccountInfo extends Equatable {
  final bool isRegistered;
  final String? accountHolderName;
  final String? bankName;
  final String? accountNumberMasked;
  final String? ifsc;
  final String? accountType;
  final String verificationStatus;
  final String? bankProofDocumentStatus;
  final String? bankProofRejectionReason;
  final String kycStatus;
  final bool canEditInKyc;
  final String? editLockReason;

  const MaskedBankAccountInfo({
    required this.isRegistered,
    this.accountHolderName,
    this.bankName,
    this.accountNumberMasked,
    this.ifsc,
    this.accountType,
    required this.verificationStatus,
    this.bankProofDocumentStatus,
    this.bankProofRejectionReason,
    required this.kycStatus,
    required this.canEditInKyc,
    this.editLockReason,
  });

  bool get isVerified => verificationStatus.toUpperCase() == 'VERIFIED';

  @override
  List<Object?> get props => [
        isRegistered,
        accountHolderName,
        bankName,
        accountNumberMasked,
        ifsc,
        accountType,
        verificationStatus,
        bankProofDocumentStatus,
        bankProofRejectionReason,
        kycStatus,
        canEditInKyc,
        editLockReason,
      ];
}

class EarningsCapabilities extends Equatable {
  final bool earningsConfigured;
  final bool walletSupported;
  final bool settlementsSupported;
  final bool withdrawalSupported;
  final bool automaticSettlementSupported;
  final bool incentivesSupported;
  final bool breakdownConfigured;
  final bool bankRegistrationSupportedInKyc;
  final bool postKycBankEditSupported;
  final List<String> missingCapabilities;

  const EarningsCapabilities({
    required this.earningsConfigured,
    required this.walletSupported,
    required this.settlementsSupported,
    required this.withdrawalSupported,
    required this.automaticSettlementSupported,
    required this.incentivesSupported,
    required this.breakdownConfigured,
    required this.bankRegistrationSupportedInKyc,
    required this.postKycBankEditSupported,
    this.missingCapabilities = const [],
  });

  @override
  List<Object?> get props => [
        earningsConfigured,
        walletSupported,
        settlementsSupported,
        withdrawalSupported,
        automaticSettlementSupported,
        incentivesSupported,
        breakdownConfigured,
        bankRegistrationSupportedInKyc,
        postKycBankEditSupported,
        missingCapabilities,
      ];
}

class EarningsSummarySnapshot extends Equatable {
  final bool configured;
  final EarningsPeriodFilter period;
  final String currency;
  final DateTime? fromDate;
  final DateTime? toDate;
  final EarningsOverviewBalances overview;
  final int deliveredCountInPeriod;
  final int totalCompletedDeliveries;
  final DateTime? lastUpdatedAt;
  final String? unavailableReason;
  final MaskedBankAccountInfo bankAccount;
  final EarningsCapabilities capabilities;

  const EarningsSummarySnapshot({
    required this.configured,
    required this.period,
    required this.currency,
    this.fromDate,
    this.toDate,
    required this.overview,
    required this.deliveredCountInPeriod,
    required this.totalCompletedDeliveries,
    this.lastUpdatedAt,
    this.unavailableReason,
    required this.bankAccount,
    required this.capabilities,
  });

  @override
  List<Object?> get props => [
        configured,
        period,
        currency,
        fromDate,
        toDate,
        overview,
        deliveredCountInPeriod,
        totalCompletedDeliveries,
        lastUpdatedAt,
        unavailableReason,
        bankAccount,
        capabilities,
      ];
}

class EarningComponentItem extends Equatable {
  final String name;
  final double amount;
  final String? description;
  final String? reference;
  final DateTime? applicableDate;
  final String? financialStatus;

  const EarningComponentItem({
    required this.name,
    required this.amount,
    this.description,
    this.reference,
    this.applicableDate,
    this.financialStatus,
  });

  @override
  List<Object?> get props => [
        name,
        amount,
        description,
        reference,
        applicableDate,
        financialStatus,
      ];
}

class DeliveryEarningRecord extends Equatable {
  final String id;
  final String vendorOrderId;
  final String orderNumber;
  final String? shipmentId;
  final String vendorName;
  final DateTime? deliveryDate;
  final String deliveryStatus;
  final bool isMultiVendorSplit;
  final String financialStatus;
  final bool configured;
  final double? baseEarning;
  final double? incentive;
  final double? bonus;
  final double? deduction;
  final double? netEarning;
  final String currency;
  final List<EarningComponentItem> breakdown;
  final String? unavailableReason;

  const DeliveryEarningRecord({
    required this.id,
    required this.vendorOrderId,
    required this.orderNumber,
    this.shipmentId,
    required this.vendorName,
    this.deliveryDate,
    required this.deliveryStatus,
    required this.isMultiVendorSplit,
    required this.financialStatus,
    required this.configured,
    this.baseEarning,
    this.incentive,
    this.bonus,
    this.deduction,
    this.netEarning,
    required this.currency,
    this.breakdown = const [],
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        id,
        vendorOrderId,
        orderNumber,
        shipmentId,
        vendorName,
        deliveryDate,
        deliveryStatus,
        isMultiVendorSplit,
        financialStatus,
        configured,
        baseEarning,
        incentive,
        bonus,
        deduction,
        netEarning,
        currency,
        breakdown,
        unavailableReason,
      ];
}

class EarningsPagination extends Equatable {
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;

  const EarningsPagination({
    required this.page,
    required this.limit,
    required this.totalItems,
    required this.totalPages,
    required this.hasNextPage,
    required this.hasPreviousPage,
  });

  @override
  List<Object?> get props =>
      [page, limit, totalItems, totalPages, hasNextPage, hasPreviousPage];
}

class DeliveryEarningsFeedSnapshot extends Equatable {
  final bool configured;
  final String currency;
  final List<DeliveryEarningRecord> items;
  final EarningsPagination pagination;
  final String? unavailableReason;

  const DeliveryEarningsFeedSnapshot({
    required this.configured,
    required this.currency,
    required this.items,
    required this.pagination,
    this.unavailableReason,
  });

  @override
  List<Object?> get props =>
      [configured, currency, items, pagination, unavailableReason];
}

class PartnerWalletTransaction extends Equatable {
  final String id;
  final String type;
  final double amount;
  final String status;
  final String description;
  final String? reference;
  final String? relatedOrderId;
  final String? relatedSettlementId;
  final DateTime? createdAt;

  const PartnerWalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.status,
    required this.description,
    this.reference,
    this.relatedOrderId,
    this.relatedSettlementId,
    this.createdAt,
  });

  @override
  List<Object?> get props => [
        id,
        type,
        amount,
        status,
        description,
        reference,
        relatedOrderId,
        relatedSettlementId,
        createdAt,
      ];
}

class PartnerWalletSnapshot extends Equatable {
  final bool supported;
  final String currency;
  final double? currentBalance;
  final double? availableBalance;
  final double? pendingBalance;
  final List<PartnerWalletTransaction> transactions;
  final EarningsPagination pagination;
  final String? unavailableReason;

  const PartnerWalletSnapshot({
    required this.supported,
    required this.currency,
    this.currentBalance,
    this.availableBalance,
    this.pendingBalance,
    this.transactions = const [],
    required this.pagination,
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        supported,
        currency,
        currentBalance,
        availableBalance,
        pendingBalance,
        transactions,
        pagination,
        unavailableReason,
      ];
}

class SettlementRecordEntity extends Equatable {
  final String id;
  final String reference;
  final double amount;
  final String currency;
  final String status;
  final DateTime? initiatedAt;
  final DateTime? processedAt;
  final String? paymentMethod;
  final String? maskedDestinationAccount;
  final String? failureReason;

  const SettlementRecordEntity({
    required this.id,
    required this.reference,
    required this.amount,
    required this.currency,
    required this.status,
    this.initiatedAt,
    this.processedAt,
    this.paymentMethod,
    this.maskedDestinationAccount,
    this.failureReason,
  });

  @override
  List<Object?> get props => [
        id,
        reference,
        amount,
        currency,
        status,
        initiatedAt,
        processedAt,
        paymentMethod,
        maskedDestinationAccount,
        failureReason,
      ];
}

class SettlementsFeedSnapshot extends Equatable {
  final bool supported;
  final bool withdrawalSupported;
  final bool automaticSettlementSupported;
  final String currency;
  final List<SettlementRecordEntity> items;
  final EarningsPagination pagination;
  final MaskedBankAccountInfo bankAccount;
  final String? unavailableReason;

  const SettlementsFeedSnapshot({
    required this.supported,
    required this.withdrawalSupported,
    required this.automaticSettlementSupported,
    required this.currency,
    required this.items,
    required this.pagination,
    required this.bankAccount,
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        supported,
        withdrawalSupported,
        automaticSettlementSupported,
        currency,
        items,
        pagination,
        bankAccount,
        unavailableReason,
      ];
}

class FinancialTransactionsSnapshot extends Equatable {
  final bool supported;
  final String currency;
  final List<PartnerWalletTransaction> items;
  final EarningsPagination pagination;
  final String? unavailableReason;

  const FinancialTransactionsSnapshot({
    required this.supported,
    required this.currency,
    required this.items,
    required this.pagination,
    this.unavailableReason,
  });

  @override
  List<Object?> get props =>
      [supported, currency, items, pagination, unavailableReason];
}

class IncentiveCampaignEntity extends Equatable {
  final String id;
  final String title;
  final String description;
  final String status;
  final double rewardAmount;
  final String currency;
  final int? targetCount;
  final int? currentCount;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String? paymentStatus;

  const IncentiveCampaignEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.rewardAmount,
    required this.currency,
    this.targetCount,
    this.currentCount,
    this.validFrom,
    this.validTo,
    this.paymentStatus,
  });

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        status,
        rewardAmount,
        currency,
        targetCount,
        currentCount,
        validFrom,
        validTo,
        paymentStatus,
      ];
}

class IncentivesSnapshot extends Equatable {
  final bool supported;
  final String currency;
  final List<IncentiveCampaignEntity> activeCampaigns;
  final List<IncentiveCampaignEntity> completedIncentives;
  final String? unavailableReason;

  const IncentivesSnapshot({
    required this.supported,
    required this.currency,
    this.activeCampaigns = const [],
    this.completedIncentives = const [],
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        supported,
        currency,
        activeCampaigns,
        completedIncentives,
        unavailableReason
      ];
}

String formatInr(double? amount,
    {String currency = 'INR', String fallback = '--'}) {
  if (amount == null) return fallback;
  final prefix = currency.toUpperCase() == 'INR' ? '₹' : '$currency ';
  final neg = amount < 0 ? '-' : '';
  return '$neg$prefix${amount.abs().toStringAsFixed(2)}';
}
