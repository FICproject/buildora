import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import 'models/earnings_models.dart';

/// Direct REST API transport for BUILDORA Vendor Payments, Ledger & Settlements.
class EarningsApiService {
  EarningsApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<FinancialSummaryModel> fetchFinancialSummary({
    FinancialPeriodFilter period = FinancialPeriodFilter.all,
    String? dateFrom,
    String? dateTo,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorSettlementsSummary,
        queryParameters: <String, dynamic>{
          if (period != FinancialPeriodFilter.all) 'period': period.apiValue,
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
        },
      );
      final raw = response.data;
      if (raw is Map) {
        return FinancialSummaryModel.fromJson(Map<String, dynamic>.from(raw));
      }
      return const FinancialSummaryModel();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorSettlements,
        queryParameters: <String, dynamic>{
          if (status != SettlementStatusFilter.all) 'status': status.apiValue,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final list = (raw['data'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (e) => VendorSettlementModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
        return SettlementListPage(
          items: list,
          total: (raw['total'] as num?)?.toInt() ?? list.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const SettlementListPage(
        items: <VendorSettlementModel>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorSettlementModel> fetchSettlementById(String id) async {
    return _apiClient.get<VendorSettlementModel>(
      ApiEndpoints.vendorSettlementDetail(id),
      parser: (data) => VendorSettlementModel.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<PayoutRequestResult> requestPayout({
    double? amount,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorSettlementRequestPayout,
        data: <String, dynamic>{
          if (amount != null && amount > 0) 'amount': amount.round(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      final raw = response.data;
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        final dataMap = map['data'] is Map
            ? Map<String, dynamic>.from(map['data'] as Map)
            : map;
        return PayoutRequestResult(
          settlement: VendorSettlementModel.fromJson(dataMap),
          message: map['message']?.toString() ??
              'Payout request submitted successfully.',
          idempotentReplay: map['idempotentReplay'] == true,
        );
      }
      throw const FormatException('Unexpected server response for payout.');
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<MaskedBankAccount> updateBankDetails({
    required String accountHolderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
    required String accountType,
  }) async {
    try {
      final response = await _apiClient.rawDio.put<dynamic>(
        ApiEndpoints.vendorProfileBank,
        data: <String, dynamic>{
          'accountHolderName': accountHolderName.trim(),
          'bankName': bankName.trim(),
          'accountNumber': accountNumber.trim(),
          'ifsc': ifsc.trim().toUpperCase(),
          'accountType':
              accountType.toUpperCase() == 'SAVINGS' ? 'SAVINGS' : 'CURRENT',
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        final bankMap = map['data'] is Map
            ? Map<String, dynamic>.from(map['data'] as Map)
            : const <String, dynamic>{};
        return MaskedBankAccount.fromJson(bankMap);
      }
      throw const FormatException('Unexpected response from bank update.');
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }
}
