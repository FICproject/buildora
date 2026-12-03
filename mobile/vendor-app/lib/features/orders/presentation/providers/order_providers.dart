import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/order_api_service.dart';
import '../../data/order_repository.dart';
import 'order_detail_controller.dart';
import 'order_list_controller.dart';

final orderApiServiceProvider = Provider<OrderApiService>((ref) {
  return OrderApiService(ref.watch(apiClientProvider));
});

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return RemoteOrderRepository(ref.watch(orderApiServiceProvider));
});

final orderListControllerProvider =
    NotifierProvider<OrderListController, OrderListState>(
  OrderListController.new,
);

final orderDetailControllerProvider = NotifierProvider.autoDispose
    .family<OrderDetailController, OrderDetailState, String>(
  OrderDetailController.new,
);
