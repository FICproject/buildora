import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/inventory_api_service.dart';
import '../../data/inventory_repository.dart';
import 'inventory_controller.dart';
import 'inventory_detail_controller.dart';
import 'stock_movement_controller.dart';

final inventoryApiServiceProvider = Provider<InventoryApiService>((ref) {
  return InventoryApiService(ref.watch(apiClientProvider));
});

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return RemoteInventoryRepository(ref.watch(inventoryApiServiceProvider));
});

final inventoryControllerProvider =
    NotifierProvider<InventoryController, InventoryState>(
  InventoryController.new,
);

final inventoryDetailControllerProvider = NotifierProvider.autoDispose
    .family<InventoryDetailController, InventoryDetailState, String>(
  InventoryDetailController.new,
);

final stockMovementControllerProvider = NotifierProvider.autoDispose
    .family<StockMovementController, StockMovementState, String?>(
  StockMovementController.new,
);
