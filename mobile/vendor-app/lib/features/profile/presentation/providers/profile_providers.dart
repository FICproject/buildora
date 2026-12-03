import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/profile_api_service.dart';
import '../../data/profile_repository.dart';

final profileApiServiceProvider = Provider<ProfileApiService>((ref) {
  return ProfileApiService(ref.watch(apiClientProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return RemoteProfileRepository(
    apiService: ref.watch(profileApiServiceProvider),
    preferences: ref.watch(preferencesServiceProvider),
    config: ref.watch(appConfigProvider),
  );
});
