import '../../domain/entities/wallet_entities.dart';

double _toDouble(dynamic raw, {double fallback = 0}) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

int _toInt(dynamic raw, {int fallback = 0}) {
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

class WalletModels {
  WalletModels._();

  static WalletSummaryEntity parseSummary(Map<String, dynamic> json) {
    final available =
        _toDouble(json['availableBalance'] ?? json['currentBalance']);
    return WalletSummaryEntity(
      currentBalance: _toDouble(json['currentBalance'], fallback: available),
      availableBalance: available,
      pendingBalance: _toDouble(json['pendingBalance']),
      pendingRewardPoints: _toInt(json['pendingRewardPoints']),
      blockedRewardPoints: _toInt(json['blockedRewardPoints']),
      totalCreditedRewardPoints: _toInt(json['totalCreditedRewardPoints']),
      currency: (json['currency'] ?? 'INR').toString().trim(),
      minTopupAmount: _toDouble(json['minTopupAmount'], fallback: 100),
      maxTopupAmount: _toDouble(json['maxTopupAmount'], fallback: 100000),
      razorpayConfigured: json['razorpayConfigured'] as bool? ?? false,
      razorpayMode: (json['razorpayMode'] ?? 'TEST').toString().trim(),
      lastUpdated: (json['lastUpdated'] ?? '').toString().trim(),
    );
  }

  static WalletTransactionEntity parseTransaction(Map<String, dynamic> json) {
    return WalletTransactionEntity(
      id: (json['id'] ?? '').toString().trim(),
      referenceNumber: (json['referenceNumber'] ?? '').toString().trim(),
      type: WalletTransactionType.fromBackend(json['type']),
      amount: _toDouble(json['amount']),
      currency: (json['currency'] ?? 'INR').toString().trim(),
      category: WalletTransactionCategory.fromBackend(json['category']),
      status: WalletTransactionStatus.fromBackend(json['status']),
      description: (json['description'] ?? '').toString().trim(),
      orderId: json['orderId']?.toString().trim(),
      rewardPoints: _toInt(json['rewardPoints']),
      paymentMethod: json['paymentMethod']?.toString().trim(),
      paymentChannelDetails: json['paymentChannelDetails']?.toString().trim(),
      razorpayOrderId: json['razorpayOrderId']?.toString().trim(),
      razorpayPaymentId: json['razorpayPaymentId']?.toString().trim(),
      walletCreditRef: json['walletCreditRef']?.toString().trim(),
      failureReason: json['failureReason']?.toString().trim(),
      createdAt: (json['createdAt'] ?? '').toString().trim(),
      updatedAt: json['updatedAt']?.toString().trim(),
      balanceAfter: _toDouble(json['balanceAfter']),
    );
  }

  static WalletTransactionsPage parseTransactionsPage(
    Map<String, dynamic> envelope,
  ) {
    final rawList = envelope['data'];
    final items = <WalletTransactionEntity>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is Map<String, dynamic>) {
          items.add(parseTransaction(entry));
        }
      }
    }
    final meta = envelope['meta'] is Map<String, dynamic>
        ? envelope['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final total = _toInt(meta['total'], fallback: items.length);
    final limit = _toInt(meta['limit'], fallback: items.length);
    return WalletTransactionsPage(
      items: items,
      total: total,
      page: _toInt(meta['page'], fallback: 1),
      limit: limit,
      totalPages: _toInt(meta['totalPages'], fallback: 1),
      hasMore: meta['hasMore'] as bool? ?? false,
      currentBalance: _toDouble(meta['currentBalance']),
    );
  }

  static WalletTopupSessionEntity parseTopupOrder(
    Map<String, dynamic> envelopeOrData,
  ) {
    final dup = envelopeOrData['duplicatePrevented'] == true;
    final data = envelopeOrData['data'] is Map<String, dynamic>
        ? envelopeOrData['data'] as Map<String, dynamic>
        : envelopeOrData;
    final cust = data['customer'] is Map<String, dynamic>
        ? data['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return WalletTopupSessionEntity(
      transactionId: (data['transactionId'] ?? '').toString().trim(),
      referenceNumber: (data['referenceNumber'] ?? '').toString().trim(),
      razorpayOrderId: (data['razorpayOrderId'] ?? '').toString().trim(),
      amount: _toDouble(data['amount']),
      amountInPaise: _toInt(data['amountInPaise']),
      currency: (data['currency'] ?? 'INR').toString().trim(),
      keyId: (data['keyId'] ?? '').toString().trim(),
      mode: (data['mode'] ?? 'TEST').toString().trim(),
      customerName: (cust['name'] ?? '').toString().trim(),
      customerEmail: (cust['email'] ?? '').toString().trim(),
      customerContact: (cust['contact'] ?? '').toString().trim(),
      duplicatePrevented: dup,
    );
  }

  static WalletTopupVerifyOutcome parseVerifyOrReconcile(
    Map<String, dynamic> envelopeOrData,
  ) {
    final dup = envelopeOrData['duplicatePrevented'] == true;
    final data = envelopeOrData['data'] is Map<String, dynamic>
        ? envelopeOrData['data'] as Map<String, dynamic>
        : envelopeOrData;
    final txRaw = data['transaction'] is Map<String, dynamic>
        ? data['transaction'] as Map<String, dynamic>
        : null;
    final tx = txRaw != null ? parseTransaction(txRaw) : null;

    final verified = data['verified'] == true ||
        data['reconciled'] == true ||
        data['alreadyCredited'] == true;
    final statusStr = (data['status'] ?? tx?.status.displayLabel ?? '')
        .toString()
        .trim()
        .toUpperCase();
    final isPending =
        !verified && (statusStr == 'PENDING' || statusStr == 'CREATED');

    return WalletTopupVerifyOutcome(
      verified: verified,
      alreadyCredited: data['alreadyCredited'] == true,
      pending: isPending,
      duplicatePrevented: dup,
      transactionId: (data['transactionId'] ?? tx?.id)?.toString().trim(),
      walletCreditRef:
          (data['walletCreditRef'] ?? tx?.walletCreditRef)?.toString().trim(),
      razorpayOrderId:
          (data['razorpayOrderId'] ?? tx?.razorpayOrderId)?.toString().trim(),
      razorpayPaymentId: (data['razorpayPaymentId'] ?? tx?.razorpayPaymentId)
          ?.toString()
          .trim(),
      paymentMethod:
          (data['paymentMethod'] ?? tx?.paymentMethod)?.toString().trim(),
      paymentChannelDetails:
          (data['paymentChannelDetails'] ?? tx?.paymentChannelDetails)
              ?.toString()
              .trim(),
      newBalance: _toDouble(data['newBalance']),
      transaction: tx,
      message: (envelopeOrData['message'] ?? data['message'] ?? '')
          .toString()
          .trim(),
    );
  }

  static WalletEligibilityEntity parseEligibility(Map<String, dynamic> json) {
    final rawTerms = json['terms'];
    final terms = rawTerms is List
        ? rawTerms
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    return WalletEligibilityEntity(
      eligible: json['eligible'] as bool? ?? false,
      availableBalance: _toDouble(json['availableBalance']),
      eligibleAmount: _toDouble(json['eligibleAmount']),
      grandTotal: _toDouble(json['grandTotal']),
      remainingPayable: _toDouble(json['remainingPayable']),
      fullWalletCovered: json['fullWalletCovered'] as bool? ?? false,
      currency: (json['currency'] ?? 'INR').toString().trim(),
      terms: terms,
    );
  }
}
