import '../entities/delivery_history_entities.dart';

abstract class DeliveryHistoryRepository {
  Future<DeliveryHistoryFeedSnapshot> fetchHistory(
    DeliveryHistoryQueryParams query,
  );

  Future<DeliveryHistoryItem> fetchHistoryDetail(String historyId);
}
