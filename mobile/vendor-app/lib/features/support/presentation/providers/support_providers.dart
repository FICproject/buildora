import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/support_api_service.dart';
import '../../data/support_repository.dart';

final supportApiServiceProvider = Provider<SupportApiService>((ref) {
  return SupportApiService(ref.watch(apiClientProvider));
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return RemoteSupportRepository(ref.watch(supportApiServiceProvider));
});
