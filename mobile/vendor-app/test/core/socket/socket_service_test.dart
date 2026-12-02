import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/notifications/firebase_push_service.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';

void main() {
  group('SocketService', () {
    test(
        'deduplicates identical events within TTL window and filters via onEvent',
        () async {
      final service = SocketService(
        config: AppConfig.fromEnvironment(isAndroidOverride: true),
        logger: AppLogger(enabled: false),
        dedupTtl: const Duration(seconds: 5),
      );

      final receivedOrders = <SocketEventEnvelope>[];
      final sub =
          service.onEvent(SocketEvents.orderCreated).listen(receivedOrders.add);

      service.ingestRawEvent(SocketEvents.orderCreated, <String, dynamic>{
        'eventId': 'evt-101',
        'orderId': 'ORD-101',
      });
      // Duplicate eventId within TTL should be ignored
      service.ingestRawEvent(SocketEvents.orderCreated, <String, dynamic>{
        'eventId': 'evt-101',
        'orderId': 'ORD-101',
      });
      // Unrelated event should not trigger orderCreated listener
      service.ingestRawEvent(SocketEvents.inventoryUpdated, <String, dynamic>{
        'eventId': 'evt-102',
        'productId': 'PROD-9',
      });

      await Future<void>.delayed(Duration.zero);

      expect(receivedOrders.length, 1);
      expect(receivedOrders.first.payload['orderId'], 'ORD-101');

      await sub.cancel();
      service.dispose();
    });
  });

  group('UnconfiguredFirebasePushService', () {
    test('initializes safely without native Firebase configuration', () async {
      final push = UnconfiguredFirebasePushService(AppLogger(enabled: false));
      expect(push.isConfigured, isFalse);
      final status = await push.initializeSafely();
      expect(status, PushServiceStatus.unconfigured);
      expect(await push.getDeviceToken(), isNull);
    });
  });
}
