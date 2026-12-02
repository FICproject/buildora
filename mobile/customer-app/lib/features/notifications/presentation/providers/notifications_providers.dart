import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/notifications/customer_push_notification_provider.dart';
import '../../../../core/notifications/customer_push_notification_service.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/notifications_remote_datasource.dart';
import '../../data/models/notification_models.dart';
import '../../data/repositories/notifications_repository_impl.dart';
import '../../domain/entities/notification_entities.dart';
import '../../domain/repositories/notifications_repository.dart';

final notificationsRemoteDataSourceProvider =
    Provider<NotificationsRemoteDataSource>((ref) {
  return NotificationsRemoteDataSource(
    apiClient: ref.watch(apiClientProvider),
  );
});

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  return NotificationsRepositoryImpl(
    remote: ref.watch(notificationsRemoteDataSourceProvider),
  );
});

class NotificationsUiState {
  final List<CustomerNotificationEntity> items;
  final int unreadCount;
  final int total;
  final int currentPage;
  final bool hasMore;
  final NotificationCategoryFilter selectedCategory;
  final bool unreadOnly;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool isMutating;
  final bool hasInitialized;
  final String? errorMessage;

  const NotificationsUiState({
    this.items = const [],
    this.unreadCount = 0,
    this.total = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.selectedCategory = NotificationCategoryFilter.all,
    this.unreadOnly = false,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.isMutating = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  NotificationsUiState copyWith({
    List<CustomerNotificationEntity>? items,
    int? unreadCount,
    int? total,
    int? currentPage,
    bool? hasMore,
    NotificationCategoryFilter? selectedCategory,
    bool? unreadOnly,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? isMutating,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationsUiState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      total: total ?? this.total,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      unreadOnly: unreadOnly ?? this.unreadOnly,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isMutating: isMutating ?? this.isMutating,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class NotificationsNotifier extends Notifier<NotificationsUiState> {
  static const int _pageSize = 20;
  CancelToken? _activeToken;
  StreamSubscription<PushMessageEnvelope>? _fcmForegroundSub;

  @override
  NotificationsUiState build() {
    ref.onDispose(() {
      _activeToken?.cancel('NotificationsNotifier disposed');
      _fcmForegroundSub?.cancel();
    });

    ref.listen<bool>(
      authFoundationProvider.select((s) => s.isAuthenticated),
      (prev, next) {
        if (!next) {
          _activeToken?.cancel('Signed out');
          state = const NotificationsUiState();
          ref.read(appShellProvider.notifier).setUnreadNotifications(0);
        } else if (prev != true && next) {
          unawaited(refreshUnreadCount());
        }
      },
    );

    ref.listen(
      orderSocketProvider.select((s) => s.eventSequence),
      (_, __) {
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null || evt.eventName != 'notification.created') return;
        final rawNotif = evt.payload['notification'];
        if (rawNotif is Map) {
          final parsed = NotificationModels.parseNotification(
            rawNotif.map((k, v) => MapEntry(k.toString(), v)),
          );
          if (parsed.id.isNotEmpty) {
            _prependIncomingNotification(parsed);
          }
        }
      },
    );

    _fcmForegroundSub?.cancel();
    _fcmForegroundSub = ref
        .read(customerPushNotificationServiceProvider)
        .foregroundMessages
        .listen((_) {
      if (ref.read(authFoundationProvider).isAuthenticated) {
        unawaited(loadInitial(forceRefresh: true));
      }
    });

    return const NotificationsUiState();
  }

  void _syncBadge(int unread) {
    ref.read(appShellProvider.notifier).setUnreadNotifications(unread);
  }

  void _prependIncomingNotification(CustomerNotificationEntity incoming) {
    if (state.items.any((n) => n.id == incoming.id)) return;
    final matchesCategory =
        state.selectedCategory == NotificationCategoryFilter.all ||
            incoming.normalizedCategory == state.selectedCategory.apiValue;
    final nextItems =
        matchesCategory ? [incoming, ...state.items] : state.items;
    final nextUnread =
        incoming.read ? state.unreadCount : state.unreadCount + 1;
    state = state.copyWith(
      items: nextItems,
      unreadCount: nextUnread,
      total: state.total + 1,
    );
    _syncBadge(nextUnread);
  }

  Future<void> refreshUnreadCount() async {
    if (!ref.read(authFoundationProvider).isAuthenticated) {
      _syncBadge(0);
      return;
    }
    try {
      final count =
          await ref.read(notificationsRepositoryProvider).getUnreadCount();
      state = state.copyWith(unreadCount: count);
      _syncBadge(count);
    } catch (_) {
      // Non-blocking badge refresh
    }
  }

  Future<void> loadInitial({bool forceRefresh = false}) async {
    if (!ref.read(authFoundationProvider).isAuthenticated) {
      state = const NotificationsUiState();
      _syncBadge(0);
      return;
    }
    if (state.isLoading && !forceRefresh) return;

    _activeToken?.cancel('Loading notifications');
    final token = CancelToken();
    _activeToken = token;

    state = state.copyWith(
      isLoading: !state.hasInitialized || state.items.isEmpty,
      isRefreshing: state.hasInitialized && forceRefresh,
      clearError: true,
    );

    try {
      final res =
          await ref.read(notificationsRepositoryProvider).getNotifications(
                page: 1,
                limit: _pageSize,
                type: state.selectedCategory.apiValue,
                readStatus: state.unreadOnly ? 'UNREAD' : 'ALL',
                cancelToken: token,
              );
      if (token.isCancelled) return;

      state = state.copyWith(
        items: res.items,
        unreadCount: res.unreadCount,
        total: res.total,
        currentPage: res.page,
        hasMore: res.hasMore,
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        clearError: true,
      );
      _syncBadge(res.unreadCount);
    } catch (e) {
      if (e is RequestCancelledException) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        errorMessage: _friendlyError(e, 'Unable to load notifications.'),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    if (!ref.read(authFoundationProvider).isAuthenticated) return;

    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final res =
          await ref.read(notificationsRepositoryProvider).getNotifications(
                page: nextPage,
                limit: _pageSize,
                type: state.selectedCategory.apiValue,
                readStatus: state.unreadOnly ? 'UNREAD' : 'ALL',
              );
      final existingIds = state.items.map((e) => e.id).toSet();
      final merged = [
        ...state.items,
        ...res.items.where((e) => !existingIds.contains(e.id)),
      ];
      state = state.copyWith(
        items: merged,
        unreadCount: res.unreadCount,
        total: res.total,
        currentPage: res.page,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
      _syncBadge(res.unreadCount);
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: _friendlyError(e, 'Unable to load older notifications.'),
      );
    }
  }

  Future<void> setCategoryFilter(NotificationCategoryFilter filter) async {
    if (state.selectedCategory == filter) return;
    state = state.copyWith(selectedCategory: filter, currentPage: 1);
    await loadInitial(forceRefresh: true);
  }

  Future<void> setUnreadOnly(bool unreadOnly) async {
    if (state.unreadOnly == unreadOnly) return;
    state = state.copyWith(unreadOnly: unreadOnly, currentPage: 1);
    await loadInitial(forceRefresh: true);
  }

  Future<bool> markAsRead(String id) async {
    final targetIdx = state.items.indexWhere((n) => n.id == id);
    final wasUnread = targetIdx >= 0 && !state.items[targetIdx].read;
    if (targetIdx >= 0 && !wasUnread) return true;

    try {
      final updated =
          await ref.read(notificationsRepositoryProvider).markAsRead(id);
      final nextItems = state.items
          .map((n) => n.id == id ? (updated ?? n.copyWith(read: true)) : n)
          .where((n) => !state.unreadOnly || !n.read)
          .toList();
      final nextUnread = wasUnread
          ? (state.unreadCount - 1).clamp(0, 9999)
          : state.unreadCount;
      state = state.copyWith(items: nextItems, unreadCount: nextUnread);
      _syncBadge(nextUnread);
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage:
            _friendlyError(e, 'Unable to update notification status.'),
      );
      return false;
    }
  }

  Future<bool> markAllAsRead() async {
    if (state.isMutating) return false;
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await ref.read(notificationsRepositoryProvider).markAllAsRead();
      final nextItems = state.unreadOnly
          ? const <CustomerNotificationEntity>[]
          : state.items.map((n) => n.copyWith(read: true)).toList();
      state = state.copyWith(
        items: nextItems,
        unreadCount: 0,
        isMutating: false,
      );
      _syncBadge(0);
      return true;
    } catch (e) {
      state = state.copyWith(
        isMutating: false,
        errorMessage:
            _friendlyError(e, 'Unable to mark notifications as read.'),
      );
      return false;
    }
  }

  Future<bool> deleteNotification(String id) async {
    final idx = state.items.indexWhere((n) => n.id == id);
    if (idx < 0) return false;
    final removed = state.items[idx];
    try {
      await ref.read(notificationsRepositoryProvider).deleteNotification(id);
      final nextItems = state.items.where((n) => n.id != id).toList();
      final nextUnread = !removed.read
          ? (state.unreadCount - 1).clamp(0, 9999)
          : state.unreadCount;
      state = state.copyWith(
        items: nextItems,
        unreadCount: nextUnread,
        total: (state.total - 1).clamp(0, 999999),
      );
      _syncBadge(nextUnread);
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: _friendlyError(e, 'Unable to delete notification.'),
      );
      return false;
    }
  }

  Future<bool> clearRead() async {
    if (state.isMutating) return false;
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await ref.read(notificationsRepositoryProvider).clearReadNotifications();
      final nextItems = state.items.where((n) => !n.read).toList();
      state = state.copyWith(
        items: nextItems,
        total: nextItems.length,
        isMutating: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: _friendlyError(e, 'Unable to clear read notifications.'),
      );
      return false;
    }
  }

  String _friendlyError(Object err, String fallback) {
    if (err is ApiException) return err.message;
    return fallback;
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsUiState>(
  NotificationsNotifier.new,
);

// ---------------------------------------------------------------------------
// Notification Preferences Provider
// ---------------------------------------------------------------------------

class NotificationPreferencesUiState {
  final NotificationPreferencesEntity preferences;
  final bool isLoading;
  final bool isSaving;
  final bool hasInitialized;
  final String? errorMessage;

  const NotificationPreferencesUiState({
    this.preferences = const NotificationPreferencesEntity(),
    this.isLoading = false,
    this.isSaving = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  NotificationPreferencesUiState copyWith({
    NotificationPreferencesEntity? preferences,
    bool? isLoading,
    bool? isSaving,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationPreferencesUiState(
      preferences: preferences ?? this.preferences,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class NotificationPreferencesNotifier
    extends Notifier<NotificationPreferencesUiState> {
  @override
  NotificationPreferencesUiState build() {
    ref.listen<bool>(
      authFoundationProvider.select((s) => s.isAuthenticated),
      (_, next) {
        if (!next) {
          state = const NotificationPreferencesUiState();
        }
      },
    );
    return const NotificationPreferencesUiState();
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (!ref.read(authFoundationProvider).isAuthenticated) return;
    if (state.isLoading && !forceRefresh) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prefs =
          await ref.read(notificationsRepositoryProvider).getPreferences();
      state = state.copyWith(
        preferences: prefs,
        isLoading: false,
        hasInitialized: true,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage: e is ApiException
            ? e.message
            : 'Unable to load notification preferences.',
      );
    }
  }

  Future<bool> updateField(String key, bool value) async {
    if (state.preferences.isMandatory(key)) {
      state = state.copyWith(
        errorMessage:
            'Essential order and payment notifications cannot be disabled.',
      );
      return false;
    }

    final previous = state.preferences;
    final optimistic = switch (key) {
      'push' => previous.copyWith(push: value),
      'email' => previous.copyWith(email: value),
      'sms' => previous.copyWith(sms: value),
      'membershipUpdates' => previous.copyWith(membershipUpdates: value),
      'promotions' => previous.copyWith(promotions: value),
      'announcements' => previous.copyWith(announcements: value),
      _ => previous,
    };

    state = state.copyWith(
      preferences: optimistic,
      isSaving: true,
      clearError: true,
    );

    try {
      final saved = await ref
          .read(notificationsRepositoryProvider)
          .updatePreferences(<String, dynamic>{key: value});
      state = state.copyWith(
        preferences: saved,
        isSaving: false,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        preferences: previous,
        isSaving: false,
        errorMessage: e is ApiException
            ? e.message
            : 'Failed to save notification preference.',
      );
      return false;
    }
  }
}

final notificationPreferencesProvider = NotifierProvider<
    NotificationPreferencesNotifier, NotificationPreferencesUiState>(
  NotificationPreferencesNotifier.new,
);
