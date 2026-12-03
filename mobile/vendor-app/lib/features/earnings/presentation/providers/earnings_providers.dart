import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/earnings_api_service.dart';
import '../../data/earnings_repository.dart';
import '../../data/models/earnings_models.dart';
import 'earnings_controller.dart';

final earningsApiServiceProvider = Provider<EarningsApiService>((Ref ref) {
  return EarningsApiService(ref.watch(apiClientProvider));
});

final earningsRepositoryProvider = Provider<EarningsRepository>((Ref ref) {
  return RemoteEarningsRepository(ref.watch(earningsApiServiceProvider));
});

final earningsControllerProvider =
    NotifierProvider<EarningsController, EarningsState>(
  EarningsController.new,
);

final settlementDetailControllerProvider = NotifierProvider.family<
    SettlementDetailController, AsyncValue<VendorSettlementModel>, String>(
  SettlementDetailController.new,
);
