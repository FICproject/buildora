import 'models/earnings_models.dart';
import 'earnings_api_service.dart';

/// Repository contract abstracting vendor payments, earnings ledger,
/// settlements, payouts, and masked bank registration.
abstract class EarningsRepository {
  Future<FinancialSummaryModel> fetchFinancialSummary({
    FinancialPeriodFilter period = FinancialPeriodFilter.all,
    String? dateFrom,
    String? dateTo,
  });

  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  });

  Future<VendorSettlementModel> fetchSettlementById(String id);

  Future<PayoutRequestResult> requestPayout({
    double? amount,
    required String idempotencyKey,
  });

  Future<MaskedBankAccount> updateBankDetails({
    required String accountHolderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
    required String accountType,
  });
}

class RemoteEarningsRepository implements EarningsRepository {
  RemoteEarningsRepository(this._apiService);

  final EarningsApiService _apiService;

  @override
  Future<FinancialSummaryModel> fetchFinancialSummary({
    FinancialPeriodFilter period = FinancialPeriodFilter.all,
    String? dateFrom,
    String? dateTo,
  }) {
    return _apiService.fetchFinancialSummary(
      period: period,
      dateFrom: dateFrom,
      dateTo: dateTo,
    );
  }

  @override
  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  }) {
    return _apiService.fetchSettlements(
      status: status,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<VendorSettlementModel> fetchSettlementById(String id) =>
      _apiService.fetchSettlementById(id);

  @override
  Future<PayoutRequestResult> requestPayout({
    double? amount,
    required String idempotencyKey,
  }) {
    return _apiService.requestPayout(
      amount: amount,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<MaskedBankAccount> updateBankDetails({
    required String accountHolderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
    required String accountType,
  }) {
    return _apiService.updateBankDetails(
      accountHolderName: accountHolderName,
      bankName: bankName,
      accountNumber: accountNumber,
      ifsc: ifsc,
      accountType: accountType,
    );
  }
}
