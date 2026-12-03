import '../../domain/entities/earnings_entities.dart';
import '../../domain/repositories/earnings_repository.dart';
import '../datasources/earnings_remote_datasource.dart';

class EarningsRepositoryImpl implements EarningsRepository {
  final EarningsRemoteDataSource _remoteDataSource;

  const EarningsRepositoryImpl(this._remoteDataSource);

  @override
  Future<EarningsSummarySnapshot> fetchSummary({
    required EarningsPeriodFilter period,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    return _remoteDataSource.fetchSummary(
      period: period,
      fromDate: fromDate,
      toDate: toDate,
    );
  }

  @override
  Future<DeliveryEarningsFeedSnapshot> fetchDeliveryEarnings({
    String status = 'COMPLETED',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) {
    return _remoteDataSource.fetchDeliveryEarnings(
      status: status,
      fromDate: fromDate,
      toDate: toDate,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<DeliveryEarningRecord> fetchDeliveryEarningDetail(String id) {
    return _remoteDataSource.fetchDeliveryEarningDetail(id);
  }

  @override
  Future<PartnerWalletSnapshot> fetchWallet({
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) {
    return _remoteDataSource.fetchWallet(
      fromDate: fromDate,
      toDate: toDate,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<SettlementsFeedSnapshot> fetchSettlements({
    String status = 'ALL',
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) {
    return _remoteDataSource.fetchSettlements(
      status: status,
      search: search,
      fromDate: fromDate,
      toDate: toDate,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<SettlementRecordEntity> fetchSettlementDetail(String settlementId) {
    return _remoteDataSource.fetchSettlementDetail(settlementId);
  }

  @override
  Future<FinancialTransactionsSnapshot> fetchTransactions({
    String type = 'ALL',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) {
    return _remoteDataSource.fetchTransactions(
      type: type,
      fromDate: fromDate,
      toDate: toDate,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<IncentivesSnapshot> fetchIncentives() {
    return _remoteDataSource.fetchIncentives();
  }
}
