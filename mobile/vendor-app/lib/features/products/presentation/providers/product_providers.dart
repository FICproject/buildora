import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/models/product_models.dart';
import '../../data/product_api_service.dart';
import '../../data/product_repository.dart';
import 'product_detail_controller.dart';
import 'product_list_controller.dart';
import 'product_wizard_controller.dart';

final productApiServiceProvider = Provider<ProductApiService>((ref) {
  return ProductApiService(
    apiClient: ref.watch(apiClientProvider),
    uploadService: ref.watch(fileUploadServiceProvider),
  );
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return RemoteProductRepository(ref.watch(productApiServiceProvider));
});

final vendorTaxonomyProvider =
    FutureProvider.autoDispose<VendorTaxonomyBundle>((ref) async {
  return ref.watch(productRepositoryProvider).fetchTaxonomy();
});

final productListControllerProvider =
    NotifierProvider<ProductListController, ProductListState>(
  ProductListController.new,
);

final productDetailControllerProvider = NotifierProvider.autoDispose
    .family<ProductDetailController, ProductDetailState, String>(
  ProductDetailController.new,
);

final productWizardControllerProvider = NotifierProvider.autoDispose
    .family<ProductWizardController, ProductWizardState, String?>(
  ProductWizardController.new,
);
