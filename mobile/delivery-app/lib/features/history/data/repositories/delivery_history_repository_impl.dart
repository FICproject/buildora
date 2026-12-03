import '../../domain/entities/delivery_history_entities.dart';
import '../../domain/repositories/delivery_history_repository.dart';
import '../datasources/delivery_history_remote_datasource.dart';

class DeliveryHistoryRepositoryImpl implements DeliveryHistoryRepository {
  final DeliveryHistoryRemoteDataSource _remoteDataSource;

  const DeliveryHistoryRepositoryImpl(this._remoteDataSource);

  @override
  Future<DeliveryHistoryFeedSnapshot> fetchHistory(
    DeliveryHistoryQueryParams query,
  ) {
    return _remoteDataSource.fetchHistory(query);
  }

  @override
  Future<DeliveryHistoryItem> fetchHistoryDetail(String historyId) {
    return _remoteDataSource.fetchHistoryDetail(historyId);
  }
}
