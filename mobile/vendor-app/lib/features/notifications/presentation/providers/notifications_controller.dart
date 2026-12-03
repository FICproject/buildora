import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/notifications/firebase_push_service.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/notification_models.dart';
import 'notifications_providers.dart';

class NotificationsState extends Equatable {
  const NotificationsState({
    this.items = const <VendorNotificationItem>[],
    this.unreadCount = 0,
    this.readCount = 0,
    this.totalCount = 0,
    this.filteredTotal = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
    this.categoryFilter = NotificationCategoryFilter.all,
    this.readFilter = NotificationReadFilter.all,
    this.searchQuery = '',
    this.preferences = const NotificationPreferencesModel(),
    this.pushStatus = PushServiceStatus.unconfigured,
    this.fcmServerConfigured = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isPreferencesLoading = false,
    this.isPreferencesSaving = false,
    this.hasInitialized = false,
    this.busyNotificationId,
    this.errorMessage,
    this.feedbackMessage,
  });

  final List<VendorNotificationItem> items;
  final int unreadCount;
  final int readCount;
  final int totalCount;
  final int filteredTotal;
  final int page;
  final int totalPages;
  final bool hasMore;
  final NotificationCategoryFilter categoryFilter;
  final NotificationReadFilter readFilter;
  final String searchQuery;
  final NotificationPreferencesModel preferences;
  final PushServiceStatus pushStatus;
  final bool fcmServerConfigured;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isPreferencesLoading;
  final bool isPreferencesSaving;
  final bool hasInitialized;
  final String? busyNotificationId;
  final String? errorMessage;
  final String? feedbackMessage;

  NotificationsState copyWith({
    List<VendorNotificationItem>? items,
    int? unreadCount,
    int? readCount,
    int? totalCount,
    int? filteredTotal,
    int? page,
    int? totalPages,
    bool? hasMore,
    NotificationCategoryFilter? categoryFilter,
    NotificationReadFilter? readFilter,
    String? searchQuery,
    NotificationPreferencesModel? preferences,
    PushServiceStatus? pushStatus,
    bool? fcmServerConfigured,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isPreferencesLoading,
    bool? isPreferencesSaving,
    bool? hasInitialized,
    String? busyNotificationId,
    bool clearBusyId = false,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      readCount: readCount ?? this.readCount,
      totalCount: totalCount ?? this.totalCount,
      filteredTotal: filteredTotal ?? this.filteredTotal,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasMore: hasMore ?? this.hasMore,
      categoryFilter: categoryFilter ?? this.categoryFilter,
      readFilter: readFilter ?? this.readFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      preferences: preferences ?? this.preferences,
      pushStatus: pushStatus ?? this.pushStatus,
      fcmServerConfigured: fcmServerConfigured ?? this.fcmServerConfigured,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isPreferencesLoading: isPreferencesLoading ?? this.isPreferencesLoading,
      isPreferencesSaving: isPreferencesSaving ?? this.isPreferencesSaving,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      busyNotificationId:
          clearBusyId ? null : (busyNotificationId ?? this.busyNotificationId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        items,
        unreadCount,
        readCount,
        totalCount,
        filteredTotal,
        page,
        totalPages,
        hasMore,
        categoryFilter,
        readFilter,
        searchQuery,
        preferences,
        pushStatus,
        fcmServerConfigured,
        isLoading,
        isLoadingMore,
        isPreferencesLoading,
        isPreferencesSaving,
        hasInitialized,
        busyNotificationId,
        errorMessage,
        feedbackMessage,
      ];
}

class NotificationsController extends Notifier<NotificationsState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  StreamSubscription<PushNotificationMessage>? _fgPushSub;
  StreamSubscription<PushNotificationMessage>? _openedPushSub;
  StreamSubscription<String>? _tokenRefreshSub;
  CancelToken? _feedToken;
  Timer? _searchDebounce;
  bool _listenersAttached = false;

  static const Set<String> _refreshEvents = <String>{
    SocketEvents.notificationCreated,
    SocketEvents.orderCreated,
    SocketEvents.orderStatusUpdated,
    SocketEvents.orderReadyForPickup,
    SocketEvents.deliveryPartnerAssigned,
    SocketEvents.productSubmitted,
    SocketEvents.productApproved,
    SocketEvents.productRejected,
    SocketEvents.productSuspended,
    SocketEvents.inventoryUpdated,
    SocketEvents.warehouseUpdated,
    SocketEvents.paymentStatusUpdated,
    SocketEvents.settlementStatusUpdated,
    SocketEvents.vendorDocumentReviewed,
    SocketEvents.vendorKycRequestCreated,
    SocketEvents.vendorApplicationApproved,
    SocketEvents.vendorApplicationRejected,
    SocketEvents.supportTicketUpdated,
  };

  @override
  NotificationsState build() {
    if (!_listenersAttached) {
      _listenersAttached = true;
      _attachRealtimeAndPushListeners();
      ref.onDispose(() {
        _searchDebounce?.cancel();
        if (_feedToken != null && !(_feedToken?.isCancelled ?? true)) {
          _feedToken?.cancel('disposed');
        }
        _socketSub?.cancel();
        _fgPushSub?.cancel();
        _openedPushSub?.cancel();
        _tokenRefreshSub?.cancel();
        _listenersAttached = false;
      });
    }
    return const NotificationsState();
  }

  void _attachRealtimeAndPushListeners() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        if (_refreshEvents.contains(event.eventName)) {
          unawaited(refreshFeed(silent: true));
        }
      });
    } catch (_) {
      // Safe no-op in widget tests without live SocketService stream.
    }

    try {
      final push = ref.read(pushNotificationServiceProvider);
      _fgPushSub = push.onForegroundMessage.listen((msg) {
        unawaited(refreshFeed(silent: true));
        if ((msg.title ?? '').isNotEmpty) {
          state = state.copyWith(feedbackMessage: msg.title);
        }
      });
      _openedPushSub = push.onMessageOpenedApp.listen((msg) {
        unawaited(refreshFeed(silent: true));
      });
      _tokenRefreshSub = push.onTokenRefresh.listen((newToken) {
        unawaited(registerPushTokenIfAvailable(overrideToken: newToken));
      });
    } catch (_) {
      // Safe no-op in isolated tests.
    }
  }

  Future<void> initialize() async {
    try {
      final push = ref.read(pushNotificationServiceProvider);
      state = state.copyWith(pushStatus: push.status);
    } catch (_) {}
    if (state.hasInitialized) {
      await refreshFeed(silent: true);
      return;
    }
    state = state.copyWith(hasInitialized: true);
    await refreshFeed();
    await registerPushTokenIfAvailable();
  }

  Future<void> refreshFeed({bool silent = false}) async {
    await _loadPage(page: 1, silent: silent, append: false);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    await _loadPage(page: state.page + 1, silent: true, append: true);
  }

  Future<void> _loadPage({
    required int page,
    bool silent = false,
    bool append = false,
  }) async {
    if (_feedToken != null && !(_feedToken?.isCancelled ?? true)) {
      _feedToken?.cancel('superseded');
    }
    final token = CancelToken();
    _feedToken = token;

    state = state.copyWith(
      isLoading: !append && !silent,
      isLoadingMore: append,
      clearError: true,
    );

    try {
      final feed =
          await ref.read(notificationsRepositoryProvider).fetchNotifications(
                category: state.categoryFilter,
                readFilter: state.readFilter,
                search: state.searchQuery,
                page: page,
                limit: 20,
                cancelToken: token,
              );
      final combined =
          append ? _mergeNotifications(state.items, feed.items) : feed.items;
      state = state.copyWith(
        items: combined,
        unreadCount: feed.unreadCount,
        readCount: feed.readCount,
        totalCount: feed.total,
        filteredTotal: feed.filteredTotal,
        page: feed.page,
        totalPages: feed.totalPages,
        hasMore: feed.hasMore,
        isLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> setCategoryFilter(NotificationCategoryFilter category) async {
    if (state.categoryFilter == category) return;
    state = state.copyWith(categoryFilter: category);
    await refreshFeed();
  }

  Future<void> setReadFilter(NotificationReadFilter readFilter) async {
    if (state.readFilter == readFilter) return;
    state = state.copyWith(readFilter: readFilter);
    await refreshFeed();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      unawaited(refreshFeed());
    });
  }

  Future<void> markAsRead(String id) async {
    state = state.copyWith(busyNotificationId: id, clearError: true);
    try {
      await ref.read(notificationsRepositoryProvider).markAsRead(id);
      await refreshFeed(silent: true);
      state = state.copyWith(clearBusyId: true);
    } catch (e) {
      state = state.copyWith(
        clearBusyId: true,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> markAllAsRead() async {
    state = state.copyWith(busyNotificationId: 'mark-all', clearError: true);
    try {
      final count =
          await ref.read(notificationsRepositoryProvider).markAllAsRead();
      await refreshFeed(silent: true);
      state = state.copyWith(
        clearBusyId: true,
        feedbackMessage: count > 0
            ? 'Marked $count notification(s) as read.'
            : 'All notifications are marked as read.',
      );
    } catch (e) {
      state = state.copyWith(
        clearBusyId: true,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> clearOne(String id) async {
    state = state.copyWith(busyNotificationId: id, clearError: true);
    try {
      await ref.read(notificationsRepositoryProvider).clearOne(id);
      await refreshFeed(silent: true);
      state = state.copyWith(
        clearBusyId: true,
        feedbackMessage: 'Notification archived from active list.',
      );
    } catch (e) {
      state = state.copyWith(
        clearBusyId: true,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> clearRead() async {
    state = state.copyWith(busyNotificationId: 'clear-read', clearError: true);
    try {
      final count = await ref.read(notificationsRepositoryProvider).clearRead();
      await refreshFeed(silent: true);
      state = state.copyWith(
        clearBusyId: true,
        feedbackMessage: count > 0
            ? 'Cleared $count read notification(s).'
            : 'No read notifications to clear.',
      );
    } catch (e) {
      state = state.copyWith(
        clearBusyId: true,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> clearAll() async {
    state = state.copyWith(busyNotificationId: 'clear-all', clearError: true);
    try {
      final count = await ref.read(notificationsRepositoryProvider).clearAll();
      await refreshFeed(silent: true);
      state = state.copyWith(
        clearBusyId: true,
        feedbackMessage: count > 0
            ? 'Cleared $count notification(s).'
            : 'All notifications cleared.',
      );
    } catch (e) {
      state = state.copyWith(
        clearBusyId: true,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<NotificationDeepLinkTarget> handleNotificationTap(
    VendorNotificationItem item,
  ) async {
    if (!item.isRead) {
      try {
        await ref.read(notificationsRepositoryProvider).markAsRead(item.id);
        unawaited(refreshFeed(silent: true));
      } catch (_) {
        // Non-blocking read sync before navigation.
      }
    }
    final target = await ref
        .read(notificationsRepositoryProvider)
        .verifyAndResolveDeepLinkTarget(item);
    if (!target.isAvailable && target.unavailableReason != null) {
      state = state.copyWith(feedbackMessage: target.unavailableReason);
    }
    return target;
  }

  Future<void> loadPreferences() async {
    state = state.copyWith(isPreferencesLoading: true, clearError: true);
    try {
      final push = ref.read(pushNotificationServiceProvider);
      final prefs =
          await ref.read(notificationsRepositoryProvider).fetchPreferences();
      state = state.copyWith(
        preferences: prefs,
        pushStatus: push.status,
        isPreferencesLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isPreferencesLoading: false,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> updatePreferences(NotificationPreferencesModel next) async {
    state = state.copyWith(isPreferencesSaving: true, clearError: true);
    try {
      final saved = await ref
          .read(notificationsRepositoryProvider)
          .updatePreferences(next);
      state = state.copyWith(
        preferences: saved,
        isPreferencesSaving: false,
        feedbackMessage: 'Notification preferences saved.',
      );
    } catch (e) {
      state = state.copyWith(
        isPreferencesSaving: false,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> registerPushTokenIfAvailable({String? overrideToken}) async {
    try {
      final push = ref.read(pushNotificationServiceProvider);
      final token = overrideToken ?? await push.getDeviceToken();
      if (token == null || token.trim().length < 10) return;
      final platform = Platform.isIOS ? 'IOS' : 'ANDROID';
      final fcmReady = await ref
          .read(notificationsRepositoryProvider)
          .registerDeviceToken(token: token.trim(), platform: platform);
      state = state.copyWith(
        pushStatus: push.status,
        fcmServerConfigured: fcmReady,
      );
    } catch (_) {
      // Safe non-blocking registration.
    }
  }

  void clearFeedback() => state = state.copyWith(clearFeedback: true);

  List<VendorNotificationItem> _mergeNotifications(
    List<VendorNotificationItem> existing,
    List<VendorNotificationItem> incoming,
  ) {
    final map = <String, VendorNotificationItem>{
      for (final n in existing) n.id: n,
    };
    for (final n in incoming) {
      map[n.id] = n;
    }
    return map.values.toList();
  }
}
