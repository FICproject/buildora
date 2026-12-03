import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/earnings_entities.dart';

class EarningsPayloadParser {
  EarningsPayloadParser._();

  static EarningsSummarySnapshot parseSummary(Map<String, dynamic> raw) {
    final data = _asMap(raw['data']);
    final overviewMap = _asMap(data['overview']);
    final bankMap = _asMap(data['bankAccount']);
    final capsMap = _asMap(data['capabilities']);

    return EarningsSummarySnapshot(
      configured: data['configured'] == true,
      period: EarningsPeriodFilter.fromApi(_asString(data['period'])),
      currency: _asString(data['currency']) ?? 'INR',
      fromDate: _asDateTime(data['from']),
      toDate: _asDateTime(data['to']),
      overview: EarningsOverviewBalances(
        todayEarnings: _asDouble(overviewMap['todayEarnings']),
        weekEarnings: _asDouble(overviewMap['weekEarnings']),
        monthEarnings: _asDouble(overviewMap['monthEarnings']),
        periodEarnings: _asDouble(overviewMap['periodEarnings']),
        totalEarnings: _asDouble(overviewMap['totalEarnings']),
        pendingEarnings: _asDouble(overviewMap['pendingEarnings']),
        availableBalance: _asDouble(overviewMap['availableBalance']),
        totalSettled: _asDouble(overviewMap['totalSettled']),
      ),
      deliveredCountInPeriod: _asInt(data['deliveredCountInPeriod']) ?? 0,
      totalCompletedDeliveries: _asInt(data['totalCompletedDeliveries']) ?? 0,
      lastUpdatedAt: _asDateTime(data['lastUpdatedAt']),
      unavailableReason: _asString(data['unavailableReason']),
      bankAccount: parseBankAccount(bankMap),
      capabilities: EarningsCapabilities(
        earningsConfigured: capsMap['earningsConfigured'] == true,
        walletSupported: capsMap['walletSupported'] == true,
        settlementsSupported: capsMap['settlementsSupported'] == true,
        withdrawalSupported: capsMap['withdrawalSupported'] == true,
        automaticSettlementSupported:
            capsMap['automaticSettlementSupported'] == true,
        incentivesSupported: capsMap['incentivesSupported'] == true,
        breakdownConfigured: capsMap['breakdownConfigured'] == true,
        bankRegistrationSupportedInKyc:
            capsMap['bankRegistrationSupportedInKyc'] != false,
        postKycBankEditSupported: capsMap['postKycBankEditSupported'] == true,
        missingCapabilities: (capsMap['missingCapabilities'] is List)
            ? (capsMap['missingCapabilities'] as List)
                .map((e) => e.toString())
                .toList()
            : const <String>[],
      ),
    );
  }

  static DeliveryEarningsFeedSnapshot parseDeliveryEarnings(
    Map<String, dynamic> raw,
  ) {
    final itemsRaw = raw['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseDeliveryEarningItem(Map<String, dynamic>.from(e)))
            .toList()
        : const <DeliveryEarningRecord>[];

    return DeliveryEarningsFeedSnapshot(
      configured: raw['configured'] == true,
      currency: _asString(raw['currency']) ?? 'INR',
      items: items,
      pagination: parsePagination(_asMap(raw['pagination']), items.length),
      unavailableReason: _asString(raw['unavailableReason']),
    );
  }

  static DeliveryEarningRecord parseDeliveryEarningItem(
    Map<String, dynamic> map,
  ) {
    final bdRaw = map['breakdown'];
    final breakdown = bdRaw is List
        ? bdRaw.whereType<Map>().map((e) {
            final m = Map<String, dynamic>.from(e);
            return EarningComponentItem(
              name: _asString(m['name']) ?? 'Component',
              amount: _asDouble(m['amount']) ?? 0,
              description: _asString(m['description']),
              reference: _asString(m['reference']),
              applicableDate: _asDateTime(m['applicableDate']),
              financialStatus: _asString(m['financialStatus']),
            );
          }).toList()
        : const <EarningComponentItem>[];

    final voId = _asString(map['vendorOrderId']) ?? _asString(map['id']) ?? '';
    return DeliveryEarningRecord(
      id: _asString(map['id']) ?? voId,
      vendorOrderId: voId,
      orderNumber: _asString(map['orderNumber']) ?? voId,
      shipmentId: _asString(map['shipmentId']),
      vendorName: _asString(map['vendorName']) ?? 'Verified Supplier',
      deliveryDate: _asDateTime(map['deliveryDate']),
      deliveryStatus: _asString(map['deliveryStatus']) ?? 'COMPLETED',
      isMultiVendorSplit: map['isMultiVendorSplit'] == true,
      financialStatus: _asString(map['financialStatus']) ?? 'UNCONFIGURED',
      configured: map['configured'] == true,
      baseEarning: _asDouble(map['baseEarning']),
      incentive: _asDouble(map['incentive']),
      bonus: _asDouble(map['bonus']),
      deduction: _asDouble(map['deduction']),
      netEarning: _asDouble(map['netEarning']),
      currency: _asString(map['currency']) ?? 'INR',
      breakdown: breakdown,
      unavailableReason: _asString(map['unavailableReason']),
    );
  }

  static PartnerWalletSnapshot parseWallet(Map<String, dynamic> raw) {
    final data = _asMap(raw['data']);
    final txRaw = data['transactions'];
    final transactions = txRaw is List
        ? txRaw
            .whereType<Map>()
            .map((e) => parseTransaction(Map<String, dynamic>.from(e)))
            .toList()
        : const <PartnerWalletTransaction>[];

    return PartnerWalletSnapshot(
      supported: data['supported'] == true,
      currency: _asString(data['currency']) ?? 'INR',
      currentBalance: _asDouble(data['currentBalance']),
      availableBalance: _asDouble(data['availableBalance']),
      pendingBalance: _asDouble(data['pendingBalance']),
      transactions: transactions,
      pagination:
          parsePagination(_asMap(data['pagination']), transactions.length),
      unavailableReason: _asString(data['unavailableReason']),
    );
  }

  static SettlementsFeedSnapshot parseSettlements(Map<String, dynamic> raw) {
    final itemsRaw = raw['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseSettlementItem(Map<String, dynamic>.from(e)))
            .toList()
        : const <SettlementRecordEntity>[];

    return SettlementsFeedSnapshot(
      supported: raw['supported'] == true,
      withdrawalSupported: raw['withdrawalSupported'] == true,
      automaticSettlementSupported: raw['automaticSettlementSupported'] == true,
      currency: _asString(raw['currency']) ?? 'INR',
      items: items,
      pagination: parsePagination(_asMap(raw['pagination']), items.length),
      bankAccount: parseBankAccount(_asMap(raw['bankAccount'])),
      unavailableReason: _asString(raw['unavailableReason']),
    );
  }

  static SettlementRecordEntity parseSettlementDetailResponse(
    Map<String, dynamic> raw,
  ) {
    final data = raw['data'];
    if (data is Map) {
      return parseSettlementItem(Map<String, dynamic>.from(data));
    }
    throw const InvalidResponseException(
      'Malformed settlement detail response received from backend.',
    );
  }

  static SettlementRecordEntity parseSettlementItem(Map<String, dynamic> map) {
    final id = _asString(map['id']) ?? '';
    return SettlementRecordEntity(
      id: id,
      reference: _asString(map['reference']) ?? id,
      amount: _asDouble(map['amount']) ?? 0,
      currency: _asString(map['currency']) ?? 'INR',
      status: _asString(map['status']) ?? 'PENDING',
      initiatedAt: _asDateTime(map['initiatedAt']),
      processedAt: _asDateTime(map['processedAt']),
      paymentMethod: _asString(map['paymentMethod']),
      maskedDestinationAccount: _asString(map['maskedDestinationAccount']),
      failureReason: _asString(map['failureReason']),
    );
  }

  static FinancialTransactionsSnapshot parseTransactions(
    Map<String, dynamic> raw,
  ) {
    final itemsRaw = raw['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseTransaction(Map<String, dynamic>.from(e)))
            .toList()
        : const <PartnerWalletTransaction>[];

    return FinancialTransactionsSnapshot(
      supported: raw['supported'] == true,
      currency: _asString(raw['currency']) ?? 'INR',
      items: items,
      pagination: parsePagination(_asMap(raw['pagination']), items.length),
      unavailableReason: _asString(raw['unavailableReason']),
    );
  }

  static IncentivesSnapshot parseIncentives(Map<String, dynamic> raw) {
    final data = _asMap(raw['data']);
    final activeRaw = data['activeCampaigns'];
    final compRaw = data['completedIncentives'];
    final active = activeRaw is List
        ? activeRaw
            .whereType<Map>()
            .map((e) => _parseIncentive(Map<String, dynamic>.from(e)))
            .toList()
        : const <IncentiveCampaignEntity>[];
    final completed = compRaw is List
        ? compRaw
            .whereType<Map>()
            .map((e) => _parseIncentive(Map<String, dynamic>.from(e)))
            .toList()
        : const <IncentiveCampaignEntity>[];

    return IncentivesSnapshot(
      supported: data['supported'] == true,
      currency: _asString(data['currency']) ?? 'INR',
      activeCampaigns: active,
      completedIncentives: completed,
      unavailableReason: _asString(data['unavailableReason']),
    );
  }

  static IncentiveCampaignEntity _parseIncentive(Map<String, dynamic> map) {
    return IncentiveCampaignEntity(
      id: _asString(map['id']) ?? '',
      title: _asString(map['title']) ?? 'Incentive Campaign',
      description: _asString(map['description']) ?? '',
      status: _asString(map['status']) ?? 'ACTIVE',
      rewardAmount: _asDouble(map['rewardAmount']) ?? 0,
      currency: _asString(map['currency']) ?? 'INR',
      targetCount: _asInt(map['targetCount']),
      currentCount: _asInt(map['currentCount']),
      validFrom: _asDateTime(map['validFrom']),
      validTo: _asDateTime(map['validTo']),
      paymentStatus: _asString(map['paymentStatus']),
    );
  }

  static PartnerWalletTransaction parseTransaction(Map<String, dynamic> map) {
    return PartnerWalletTransaction(
      id: _asString(map['id']) ?? '',
      type: _asString(map['type']) ?? 'CREDIT',
      amount: _asDouble(map['amount']) ?? 0,
      status: _asString(map['status']) ?? 'CONFIRMED',
      description: _asString(map['description']) ?? 'Ledger entry',
      reference: _asString(map['reference']),
      relatedOrderId: _asString(map['relatedOrderId']),
      relatedSettlementId: _asString(map['relatedSettlementId']),
      createdAt: _asDateTime(map['createdAt']),
    );
  }

  static MaskedBankAccountInfo parseBankAccount(Map<String, dynamic> map) {
    return MaskedBankAccountInfo(
      isRegistered: map['isRegistered'] == true,
      accountHolderName: _asString(map['accountHolderName']),
      bankName: _asString(map['bankName']),
      accountNumberMasked: _asString(map['accountNumberMasked']),
      ifsc: _asString(map['ifsc']),
      accountType: _asString(map['accountType']),
      verificationStatus:
          _asString(map['verificationStatus']) ?? 'NOT_SUBMITTED',
      bankProofDocumentStatus: _asString(map['bankProofDocumentStatus']),
      bankProofRejectionReason: _asString(map['bankProofRejectionReason']),
      kycStatus: _asString(map['kycStatus']) ?? 'NOT_SUBMITTED',
      canEditInKyc: map['canEditInKyc'] == true,
      editLockReason: _asString(map['editLockReason']),
    );
  }

  static EarningsPagination parsePagination(
    Map<String, dynamic> map,
    int fallbackLen,
  ) {
    return EarningsPagination(
      page: _asInt(map['page']) ?? 1,
      limit: _asInt(map['limit']) ?? 15,
      totalItems: _asInt(map['totalItems']) ?? fallbackLen,
      totalPages: _asInt(map['totalPages']) ?? (fallbackLen == 0 ? 0 : 1),
      hasNextPage: map['hasNextPage'] == true,
      hasPreviousPage: map['hasPreviousPage'] == true,
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static double? _asDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static DateTime? _asDateTime(dynamic value) {
    final raw = _asString(value);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
