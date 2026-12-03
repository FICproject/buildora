import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/reports_api_service.dart';
import '../../data/reports_repository.dart';
import 'reports_controller.dart';

final reportsApiServiceProvider = Provider<ReportsApiService>((Ref ref) {
  return ReportsApiService(ref.watch(apiClientProvider));
});

final reportsRepositoryProvider = Provider<ReportsRepository>((Ref ref) {
  return RemoteReportsRepository(ref.watch(reportsApiServiceProvider));
});

final reportsControllerProvider =
    NotifierProvider<ReportsController, ReportsState>(
  ReportsController.new,
);
