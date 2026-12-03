import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../data/notifications_api_service.dart';
import '../../data/notifications_repository.dart';
import 'notifications_controller.dart';

final notificationsApiServiceProvider = Provider<NotificationsApiService>(
  (Ref ref) => NotificationsApiService(ref.watch(apiClientProvider)),
);

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (Ref ref) =>
      RemoteNotificationsRepository(ref.watch(notificationsApiServiceProvider)),
);

final notificationsControllerProvider =
    NotifierProvider<NotificationsController, NotificationsState>(
  NotificationsController.new,
);

/// Live unread count synchronized with Notification Centre & Socket.IO `/realtime`.
final unreadNotificationBadgeProvider = Provider<int>(
  (Ref ref) => ref.watch(
    notificationsControllerProvider.select((s) => s.unreadCount),
  ),
);
