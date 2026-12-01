import '../network/dio_client.dart';

/// Shared base repository contract encouraging clean separation between UI/Providers and HTTP layer.
abstract class BaseRepository {
  final BuildoraApiClient apiClient;

  const BaseRepository(this.apiClient);
}
