import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/commerce_api_service.dart';
import '../../data/commerce_repository.dart';

final commerceApiServiceProvider = Provider<CommerceApiService>((ref) {
  return CommerceApiService(ref.watch(apiClientProvider));
});

final commerceRepositoryProvider = Provider<CommerceRepository>((ref) {
  return RemoteCommerceRepository(ref.watch(commerceApiServiceProvider));
});
