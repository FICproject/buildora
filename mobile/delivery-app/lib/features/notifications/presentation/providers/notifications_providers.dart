import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/notifications_remote_datasource.dart';
import '../../data/models/notification_models.dart';
import '../../data/repositories/notifications_repository_impl.dart';
import '../../domain/entities/notification_entities.dart';
import '../../domain/repositories/notifications_repository.dart';

final notificationsRemoteDataSourceProvider =
    Provider<NotificationsRemoteDataSource>((ref) {
  return NotificationsRemoteDataSource(ref.watch(apiClientProvider));
});

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  return NotificationsRepositoryImpl(
    ref.watch(notificationsRemoteDataSourceProvider),
  );
});

final notificationsEnableSocketProvider = Provider<bool>((ref) => true);

class NotificationsState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool isSavingPreferences;
  final String readStatusFilter;
  final String typeFilter;
  final String searchQuery;
  final List<AppNotificationEntity> items;
  final int unreadCount;
  final int readCount;
  final int totalCount;
  final NotificationsPagination? pagination;
  final NotificationPreferencesEntity? preferences;
  final String? registeredPushToken;
  final bool fcmServerConfigured;
  final PushNotificationPayload? latestForegroundPush;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? actionMessage;

  const NotificationsState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.isSavingPreferences = false,
    this.readStatusFilter = 'ALL',
    this.typeFilter = 'ALL',
    this.searchQuery = '',
    this.items = const <AppNotificationEntity>[],
    this.unreadCount = 0,
    this.readCount = 0,
    this.totalCount = 0,
    this.pagination,
    this.preferences,
    this.registeredPushToken,
    this.fcmServerConfigured = false,
    this.latestForegroundPush,
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.actionMessage,
  });

  bool get hasMore => pagination?.hasMore == true;

  NotificationsState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? isSavingPreferences,
    String? readStatusFilter,
    String? typeFilter,
    String? searchQuery,
    List<AppNotificationEntity>? items,
    int? unreadCount,
    int? readCount,
    int? totalCount,
    NotificationsPagination? pagination,
    NotificationPreferencesEntity? preferences,
    String? registeredPushToken,
    bool clearPushToken = false,
    bool? fcmServerConfigured,
    PushNotificationPayload? latestForegroundPush,
    bool clearForegroundPush = false,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? actionMessage,
    bool clearActionMessage = false,
  }) {
    return NotificationsState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSavingPreferences: isSavingPreferences ?? this.isSavingPreferences,
      readStatusFilter: readStatusFilter ?? this.readStatusFilter,
      typeFilter: typeFilter ?? this.typeFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      readCount: readCount ?? this.readCount,
      totalCount: totalCount ?? this.totalCount,
      pagination: pagination ?? this.pagination,
      preferences: preferences ?? this.preferences,
      registeredPushToken: clearPushToken
          ? null
          : (registeredPushToken ?? this.registeredPushToken),
      fcmServerConfigured: fcmServerConfigured ?? this.fcmServerConfigured,
      latestForegroundPush: clearForegroundPush
          ? null
          : (latestForegroundPush ?? this.latestForegroundPush),
      socketState: socketState ?? this.socketState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isLoadingMore,
        isSavingPreferences,
        readStatusFilter,
        typeFilter,
        searchQuery,
        items,
        unreadCount,
        readCount,
        totalCount,
        pagination,
        preferences,
        registeredPushToken,
        fcmServerConfigured,
        latestForegroundPush,
        socketState,
        errorMessage,
        actionMessage,
      ];
}

class NotificationsController extends Notifier<NotificationsState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<PushNotificationPayload>? _foregroundPushSub;
  StreamSubscription<PushNotificationPayload>? _openedPushSub;
  SocketService? _attachedSocket;
  bool _socketAttached = false;
  bool _pushAttached = false;
  bool _wasDisconnected = false;
  Timer? _searchDebounce;
  int _generation = 0;

  static const _subscribedEvents = <String>[
    SocketConfig.eventNotificationCreated,
    'delivery.request.created',
    SocketConfig.eventDeliveryRequestCancelled,
    SocketConfig.eventDeliveryRequestExpired,
    SocketConfig.eventDeliveryAssignmentUpdated,
    SocketConfig.eventOrderStatusUpdated,
    SocketConfig.eventSupportTicketUpdated,
    'delivery_partner.kyc.updated',
  ];

  @override
  NotificationsState build() {
    Future<void> preLogoutCleanup() => deregisterActivePushToken();
    final hooks = ref.read(beforeLogoutHooksProvider);
    hooks.add(preLogoutCleanup);

    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switched = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switched) {
        final oldToken = state.registeredPushToken;
        _searchDebounce?.cancel();
        _detachSocketListeners();
        _detachPushListeners();
        state = const NotificationsState();
        if (oldToken != null && oldToken.isNotEmpty) {
          unawaited(
            ref
                .read(notificationsRepositoryProvider)
                .deregisterDeviceToken(token: oldToken)
                .catchError((_) {}),
          );
        }
      }
    });

    ref.onDispose(() {
      hooks.remove(preLogoutCleanup);
      _searchDebounce?.cancel();
      _detachSocketListeners();
      _detachPushListeners();
    });

    return const NotificationsState();
  }

  /// Deregisters the active FCM device token cleanly while auth JWT is still valid.
  Future<void> deregisterActivePushToken() async {
    final oldToken = state.registeredPushToken;
    if (oldToken == null || oldToken.isEmpty) return;
    state = state.copyWith(clearPushToken: true);
    try {
      await ref
          .read(notificationsRepositoryProvider)
          .deregisterDeviceToken(token: oldToken);
    } catch (_) {}
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    await _loadPage1(showSpinner: state.items.isEmpty && state.totalCount == 0);
    if (!ref.mounted) return;
    await _ensureSocketConnected();
    if (!ref.mounted) return;
    await _syncPushSetup();
  }

  Future<void> refresh({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;
    await _loadPage1(
      showSpinner: false,
      markRefreshing: !silent,
      clearError: !silent,
    );
  }

  Future<void> setReadStatusFilter(String status) async {
    if (state.readStatusFilter == status) return;
    state = state.copyWith(readStatusFilter: status, clearError: true);
    await _loadPage1(showSpinner: true);
  }

  Future<void> setTypeFilter(String type) async {
    if (state.typeFilter == type) return;
    state = state.copyWith(typeFilter: type, clearError: true);
    await _loadPage1(showSpinner: true);
  }

  void setSearchQuery(String query) {
    _searchDebounce?.cancel();
    state = state.copyWith(searchQuery: query, clearError: true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!ref.mounted) return;
      unawaited(_loadPage1(showSpinner: true));
    });
  }

  Future<void> applySearchImmediately(String query) async {
    _searchDebounce?.cancel();
    state = state.copyWith(searchQuery: query, clearError: true);
    await _loadPage1(showSpinner: true);
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    final nextPage = (state.pagination?.page ?? 1) + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final snap =
          await ref.read(notificationsRepositoryProvider).fetchNotifications(
                readStatus: state.readStatusFilter,
                type: state.typeFilter,
                search: state.searchQuery,
                page: nextPage,
              );
      if (!ref.mounted) return;
      final seen = state.items.map((e) => e.id).toSet();
      final merged = [
        ...state.items,
        ...snap.items.where((it) => !seen.contains(it.id)),
      ];
      state = state.copyWith(
        isLoadingMore: false,
        items: merged,
        unreadCount: snap.unreadCount,
        readCount: snap.readCount,
        totalCount: snap.total,
        pagination: snap.meta,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      final updated = await ref
          .read(notificationsRepositoryProvider)
          .markRead(notificationId);
      if (!ref.mounted) return;
      var decremented = false;
      final nextItems = state.items.map((n) {
        if (n.id == notificationId) {
          if (!n.read) decremented = true;
          return updated;
        }
        return n;
      }).toList();
      state = state.copyWith(
        items: nextItems,
        unreadCount: decremented && state.unreadCount > 0
            ? state.unreadCount - 1
            : state.unreadCount,
        readCount: decremented ? state.readCount + 1 : state.readCount,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
      if (!ref.mounted) return;
      await refresh(silent: true);
      if (!ref.mounted) return;
      state = state.copyWith(
        actionMessage: 'All notifications marked as read.',
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
    }
  }

  Future<void> clearRead() async {
    try {
      final cleared =
          await ref.read(notificationsRepositoryProvider).clearRead();
      if (!ref.mounted) return;
      await refresh(silent: true);
      if (!ref.mounted) return;
      state = state.copyWith(
        actionMessage:
            cleared > 0 ? 'Cleared $cleared read notifications.' : null,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
    }
  }

  Future<void> clearSingle(String notificationId) async {
    try {
      await ref.read(notificationsRepositoryProvider).clearOne(notificationId);
      if (!ref.mounted) return;
      await refresh(silent: true);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
    }
  }

  Future<void> loadPreferences() async {
    try {
      final pref =
          await ref.read(notificationsRepositoryProvider).fetchPreferences();
      if (!ref.mounted) return;
      state = state.copyWith(preferences: pref);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
    }
  }

  Future<void> updatePreferences(Map<String, dynamic> patch) async {
    state = state.copyWith(
      isSavingPreferences: true,
      clearError: true,
      clearActionMessage: true,
    );
    try {
      final updated = await ref
          .read(notificationsRepositoryProvider)
          .updatePreferences(patch);
      if (!ref.mounted) return;
      state = state.copyWith(
        isSavingPreferences: false,
        preferences: updated,
        actionMessage: 'Notification preferences saved.',
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSavingPreferences: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  void dismissForegroundPushBanner() {
    state = state.copyWith(clearForegroundPush: true);
  }

  void clearActionMessage() {
    state = state.copyWith(clearActionMessage: true);
  }

  /// Validates and resolves safe destination paths strictly within Delivery Partner routes.
  static String? resolveValidatedRoute({
    String? type,
    String? actionUrl,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) {
    final t = (type ?? '').trim().toUpperCase();
    final url = (actionUrl ?? '').trim();
    final ticketId = metadata['ticketId']?.toString().trim();
    final vendorOrderId = metadata['vendorOrderId']?.toString().trim();
    final requestId = metadata['requestId']?.toString().trim();

    if (t == 'SUPPORT' || url.startsWith('/support')) {
      if (ticketId != null && ticketId.isNotEmpty) {
        return RoutePaths.supportTicketDetailFor(ticketId);
      }
      return RoutePaths.support;
    }

    if (t == 'SETTLEMENT' ||
        t == 'PAYMENT' ||
        url.startsWith('/settlements') ||
        url.startsWith('/earnings')) {
      if (url.contains('/settlements')) return RoutePaths.settlementHistory;
      return RoutePaths.earnings;
    }

    if (t == 'VENDOR_ONBOARDING' || url.startsWith('/kyc')) {
      return RoutePaths.kycStatus;
    }

    if (url.startsWith('/pickup') &&
        vendorOrderId != null &&
        vendorOrderId.isNotEmpty) {
      return '${RoutePaths.pickup}?id=${Uri.encodeQueryComponent(vendorOrderId)}';
    }

    if ((url.startsWith('/active-delivery') || url.startsWith('/delivery')) &&
        vendorOrderId != null &&
        vendorOrderId.isNotEmpty) {
      return RoutePaths.historyDetailFor(vendorOrderId);
    }

    if (url.startsWith('/delivery-requests')) {
      if (requestId != null && requestId.isNotEmpty) {
        return '${RoutePaths.deliveryRequests}/${Uri.encodeComponent(requestId)}';
      }
      return RoutePaths.deliveryRequests;
    }

    if (t == 'ORDER') {
      return RoutePaths.deliveryRequests;
    }

    return null;
  }

  Future<void> _loadPage1({
    required bool showSpinner,
    bool markRefreshing = false,
    bool clearError = true,
  }) async {
    final gen = ++_generation;
    state = state.copyWith(
      isLoading: showSpinner,
      isRefreshing: markRefreshing,
      clearError: clearError,
    );
    try {
      final snap =
          await ref.read(notificationsRepositoryProvider).fetchNotifications(
                readStatus: state.readStatusFilter,
                type: state.typeFilter,
                search: state.searchQuery,
                page: 1,
              );
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        items: snap.items,
        unreadCount: snap.unreadCount,
        readCount: snap.readCount,
        totalCount: snap.total,
        pagination: snap.meta,
        clearError: true,
      );
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _syncPushSetup() async {
    final notifSvc = ref.read(notificationServiceProvider);
    if (!notifSvc.isConfigured) return;

    _attachPushListeners(notifSvc);

    await notifSvc.requestPermission();
    if (!ref.mounted) return;

    final tok = await notifSvc.registerAndFetchToken();
    if (!ref.mounted || tok == null || tok.trim().isEmpty) return;

    await _registerTokenWithBackend(tok.trim());
  }

  Future<void> _registerTokenWithBackend(String tok) async {
    if (tok == state.registeredPushToken) return;
    final platform = kIsWeb
        ? 'WEB'
        : switch (defaultTargetPlatform) {
            TargetPlatform.iOS || TargetPlatform.macOS => 'IOS',
            _ => 'ANDROID',
          };
    try {
      final serverConfigured =
          await ref.read(notificationsRepositoryProvider).registerDeviceToken(
                token: tok,
                platform: platform,
                appVersion: ref.read(appVersionProvider),
              );
      if (!ref.mounted) return;
      state = state.copyWith(
        registeredPushToken: tok,
        fcmServerConfigured: serverConfigured,
      );
    } catch (_) {
      // Push token sync errors do not block core operational access.
    }
  }

  void _attachPushListeners(NotificationService notifSvc) {
    if (_pushAttached) return;
    _pushAttached = true;

    _tokenRefreshSub = notifSvc.onDeviceRegistered.listen((tok) {
      if (!ref.mounted || tok.trim().isEmpty) return;
      unawaited(_registerTokenWithBackend(tok.trim()));
    });

    _foregroundPushSub = notifSvc.onForegroundMessage.listen((payload) {
      if (!ref.mounted) return;
      state = state.copyWith(latestForegroundPush: payload);
      unawaited(refresh(silent: true));
    });

    _openedPushSub = notifSvc.onNotificationOpenedApp.listen((payload) {
      if (!ref.mounted) return;
      state = state.copyWith(latestForegroundPush: payload);
      unawaited(refresh(silent: true));
    });
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(notificationsEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocketListeners(socket);

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocketListeners(SocketService socket) {
    if (_socketAttached) return;
    _socketAttached = true;
    _attachedSocket = socket;

    _socketStateSub = socket.stateStream.listen((nextState) {
      if (!ref.mounted) return;
      final prevDisconnected = _wasDisconnected;
      _wasDisconnected = nextState == SocketConnectionState.disconnected ||
          nextState == SocketConnectionState.error ||
          nextState == SocketConnectionState.reconnecting;
      state = state.copyWith(socketState: nextState);
      if (prevDisconnected && nextState == SocketConnectionState.connected) {
        // Reconcile missed notifications safely upon socket reconnect.
        unawaited(refresh(silent: true));
      }
    });

    for (final evt in _subscribedEvents) {
      socket.on(evt, _onRealtimeEvent);
    }
  }

  void _onRealtimeEvent(dynamic data) {
    if (!ref.mounted) return;
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final notifRaw = map['notification'];
      if (notifRaw is Map) {
        final parsed = NotificationPayloadParser.parseItem(
          Map<String, dynamic>.from(notifRaw),
        );
        if (parsed.id.isNotEmpty) {
          final exists = state.items.any((e) => e.id == parsed.id);
          if (!exists) {
            state = state.copyWith(
              items: [parsed, ...state.items],
              unreadCount:
                  parsed.read ? state.unreadCount : state.unreadCount + 1,
              totalCount: state.totalCount + 1,
            );
          }
          return;
        }
      }
    }

    unawaited(refresh(silent: true));
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketAttached && _attachedSocket != null) {
      for (final evt in _subscribedEvents) {
        _attachedSocket!.off(evt, _onRealtimeEvent);
      }
    }
    _attachedSocket = null;
    _socketAttached = false;
  }

  void _detachPushListeners() {
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    _foregroundPushSub?.cancel();
    _foregroundPushSub = null;
    _openedPushSub?.cancel();
    _openedPushSub = null;
    _pushAttached = false;
  }
}

final notificationsControllerProvider =
    NotifierProvider<NotificationsController, NotificationsState>(
  NotificationsController.new,
);
