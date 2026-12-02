import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/notifications/domain/entities/notification_entities.dart';
import '../../providers/core_providers.dart';
import '../auth/auth_foundation_notifier.dart';
import '../realtime/order_socket_provider.dart';
import 'customer_push_notification_service.dart';

final customerPushNotificationServiceProvider =
    Provider<CustomerPushNotificationService>((ref) {
  final svc = CustomerPushNotificationService(
    apiClient: ref.watch(apiClientProvider),
    appConfig: ref.watch(appConfigProvider),
  );

  ref.listen<bool>(
    authFoundationProvider.select((s) => s.isAuthenticated),
    (prev, next) {
      if (prev != next) {
        unawaited(svc.syncAuthState(isAuthenticated: next));
      }
    },
    fireImmediately: true,
  );

  ref.onDispose(svc.dispose);
  return svc;
});

final pushRegistrationStatusProvider =
    StreamProvider<PushRegistrationStatus>((ref) {
  final svc = ref.watch(customerPushNotificationServiceProvider);
  return Stream.multi((controller) {
    controller.add(svc.currentStatus);
    final sub = svc.statusStream.listen(controller.add);
    controller.onCancel = sub.cancel;
  });
});

/// Emits notifications arriving via Socket.IO `notification.created` alongside initial unread count.
final latestRealtimeNotificationProvider =
    Provider<CustomerInAppNotification?>((ref) {
  final evt = ref.watch(orderSocketProvider.select((s) => s.latestEvent));
  if (evt == null || evt.eventName != 'notification.created') return null;
  final rawNotif = evt.payload['notification'];
  if (rawNotif is Map) {
    return CustomerInAppNotification.fromJson(
      rawNotif.map((k, v) => MapEntry(k.toString(), v)),
    );
  }
  return null;
});
