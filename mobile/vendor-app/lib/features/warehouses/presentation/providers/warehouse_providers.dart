import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/warehouse_api_service.dart';
import '../../data/warehouse_repository.dart';
import 'warehouse_detail_controller.dart';
import 'warehouse_form_controller.dart';
import 'warehouse_list_controller.dart';

final warehouseApiServiceProvider = Provider<WarehouseApiService>((ref) {
  return WarehouseApiService(ref.watch(apiClientProvider));
});

final warehouseRepositoryProvider = Provider<WarehouseRepository>((ref) {
  return RemoteWarehouseRepository(ref.watch(warehouseApiServiceProvider));
});

final warehouseListControllerProvider =
    NotifierProvider<WarehouseListController, WarehouseListState>(
  WarehouseListController.new,
);

final warehouseDetailControllerProvider = NotifierProvider.autoDispose
    .family<WarehouseDetailController, WarehouseDetailState, String>(
  WarehouseDetailController.new,
);

final warehouseFormControllerProvider = NotifierProvider.autoDispose
    .family<WarehouseFormController, WarehouseFormState, String?>(
  WarehouseFormController.new,
);
