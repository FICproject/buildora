import '../entities/earnings_entities.dart';

abstract class EarningsRepository {
  Future<EarningsSummarySnapshot> fetchSummary({
    required EarningsPeriodFilter period,
    DateTime? fromDate,
    DateTime? toDate,
  });

  Future<DeliveryEarningsFeedSnapshot> fetchDeliveryEarnings({
    String status = 'COMPLETED',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  });

  Future<DeliveryEarningRecord> fetchDeliveryEarningDetail(String id);

  Future<PartnerWalletSnapshot> fetchWallet({
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  });

  Future<SettlementsFeedSnapshot> fetchSettlements({
    String status = 'ALL',
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  });

  Future<SettlementRecordEntity> fetchSettlementDetail(String settlementId);

  Future<FinancialTransactionsSnapshot> fetchTransactions({
    String type = 'ALL',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  });

  Future<IncentivesSnapshot> fetchIncentives();
}
