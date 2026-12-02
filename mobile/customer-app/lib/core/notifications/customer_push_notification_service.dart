import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../../config/app_config.dart';
import '../../features/notifications/data/models/notification_models.dart';
import '../../features/notifications/domain/entities/notification_entities.dart';
import '../api/api_endpoints.dart';
import '../logging/app_logger.dart';
import '../network/dio_client.dart';

/// Top-level background FCM handler invoked by Firebase when app is backgrounded/terminated.
@pragma('vm:entry-point')
Future<void> buildoraFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  AppLogger.debug(
    'PushNotification',
    'Background FCM received: ${message.messageId ?? 'no-id'}',
  );
}

class CustomerInAppNotification {
  final String id;
  final String type;
  final String title;
  final String message;
  final String actionUrl;
  final String? orderNumber;
  final bool read;
  final String createdAt;
  final Map<String, dynamic> metadata;

  const CustomerInAppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.actionUrl,
    this.orderNumber,
    this.read = false,
    this.createdAt = '',
    this.metadata = const {},
  });

  factory CustomerInAppNotification.fromJson(Map<String, dynamic> json) {
    final meta = json['metadata'] is Map
        ? (json['metadata'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return CustomerInAppNotification(
      id: (json['id'] ?? '').toString().trim(),
      type: (json['type'] ?? 'ORDER').toString().trim(),
      title: NotificationModels.sanitizePreviewText(
        (json['title'] ?? '').toString().trim(),
      ),
      message: NotificationModels.sanitizePreviewText(
        (json['message'] ?? '').toString().trim(),
      ),
      actionUrl: (json['actionUrl'] ?? '/orders').toString().trim(),
      orderNumber: meta['orderNumber']?.toString().trim(),
      read: json['isRead'] == true || json['read'] == true,
      createdAt: (json['createdAt'] ?? '').toString().trim(),
      metadata: meta,
    );
  }
}

class PushMessageEnvelope {
  final String? messageId;
  final String? title;
  final String? body;
  final Map<String, dynamic> data;

  const PushMessageEnvelope({
    this.messageId,
    this.title,
    this.body,
    this.data = const {},
  });
}

/// Abstract FCM gateway for deterministic unit testing and real FirebaseMessaging binding.
abstract class FcmGateway {
  Future<DeviceNotificationPermission> requestPermission();
  Future<DeviceNotificationPermission> getPermissionStatus();
  Future<void> configureForegroundPresentation();
  Future<String?> getToken();
  Future<void> deleteToken();
  Stream<String> get onTokenRefresh;
  Future<PushMessageEnvelope?> getInitialMessage();
  Stream<PushMessageEnvelope> get onMessage;
  Stream<PushMessageEnvelope> get onMessageOpenedApp;
  void registerBackgroundHandler();
}

class FirebaseFcmGateway implements FcmGateway {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  DeviceNotificationPermission _mapAuthStatus(AuthorizationStatus status) {
    return switch (status) {
      AuthorizationStatus.authorized => DeviceNotificationPermission.authorized,
      AuthorizationStatus.provisional =>
        DeviceNotificationPermission.provisional,
      AuthorizationStatus.denied ||
      AuthorizationStatus.deniedPermanently =>
        DeviceNotificationPermission.denied,
      AuthorizationStatus.notDetermined =>
        DeviceNotificationPermission.notDetermined,
    };
  }

  PushMessageEnvelope _wrap(RemoteMessage msg) => PushMessageEnvelope(
        messageId: msg.messageId,
        title: msg.notification?.title,
        body: msg.notification?.body,
        data: msg.data,
      );

  @override
  Future<DeviceNotificationPermission> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    return _mapAuthStatus(settings.authorizationStatus);
  }

  @override
  Future<DeviceNotificationPermission> getPermissionStatus() async {
    final settings = await _messaging.getNotificationSettings();
    return _mapAuthStatus(settings.authorizationStatus);
  }

  @override
  Future<void> configureForegroundPresentation() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
  }

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Future<PushMessageEnvelope?> getInitialMessage() async {
    final msg = await _messaging.getInitialMessage();
    return msg != null ? _wrap(msg) : null;
  }

  @override
  Stream<PushMessageEnvelope> get onMessage =>
      FirebaseMessaging.onMessage.map(_wrap);

  @override
  Stream<PushMessageEnvelope> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp.map(_wrap);

  @override
  void registerBackgroundHandler() {
    FirebaseMessaging.onBackgroundMessage(
      buildoraFirebaseMessagingBackgroundHandler,
    );
  }
}

/// Integrates Firebase Cloud Messaging (when configured) and backend `/notifications`
/// endpoints for real-time customer order, payment, membership, and support notifications.
class CustomerPushNotificationService {
  final BuildoraApiClient _apiClient;
  final AppConfig _appConfig;
  final FcmGateway _fcmGateway;

  final Set<String> _handledNavigationIds = <String>{};
  final Set<String> _handledForegroundIds = <String>{};
  final _foregroundController =
      StreamController<PushMessageEnvelope>.broadcast();
  final _statusController =
      StreamController<PushRegistrationStatus>.broadcast();

  StreamSubscription<PushMessageEnvelope>? _fgSub;
  StreamSubscription<PushMessageEnvelope>? _tapSub;
  StreamSubscription<String>? _tokenRefreshSub;

  bool _initialized = false;
  bool _isAuthenticated = false;
  String? _activeFcmToken;
  String? _lastRegisteredToken;
  bool _fcmServerConfigured = false;
  DeviceNotificationPermission _permissionStatus =
      DeviceNotificationPermission.unconfigured;
  void Function(String routePath)? _onNavigate;

  CustomerPushNotificationService({
    required BuildoraApiClient apiClient,
    required AppConfig appConfig,
    FcmGateway? fcmGateway,
  })  : _apiClient = apiClient,
        _appConfig = appConfig,
        _fcmGateway = fcmGateway ?? FirebaseFcmGateway();

  Stream<PushMessageEnvelope> get foregroundMessages =>
      _foregroundController.stream;
  Stream<PushRegistrationStatus> get statusStream => _statusController.stream;

  PushRegistrationStatus get currentStatus => PushRegistrationStatus(
        firebaseConfigured: _appConfig.firebaseConfigured,
        permissionStatus: _appConfig.firebaseConfigured
            ? _permissionStatus
            : DeviceNotificationPermission.unconfigured,
        deviceTokenMasked: _maskToken(_activeFcmToken),
        backendRegistered: _lastRegisteredToken != null &&
            _lastRegisteredToken == _activeFcmToken,
        fcmServerConfigured: _fcmServerConfigured,
      );

  static String? _maskToken(String? token) {
    if (token == null || token.trim().isEmpty) return null;
    final clean = token.trim();
    if (clean.length <= 10) return '****';
    return '${clean.substring(0, 6)}...${clean.substring(clean.length - 4)}';
  }

  void _emitStatus() {
    if (!_statusController.isClosed) {
      _statusController.add(currentStatus);
    }
  }

  Future<void> initialize({
    required void Function(String routePath) onNavigate,
    bool isAuthenticated = false,
  }) async {
    _onNavigate = onNavigate;
    _isAuthenticated = isAuthenticated;
    if (_initialized) return;
    if (!_appConfig.firebaseConfigured) {
      _permissionStatus = DeviceNotificationPermission.unconfigured;
      _emitStatus();
      return;
    }
    _initialized = true;

    try {
      _fcmGateway.registerBackgroundHandler();
      await _fcmGateway.configureForegroundPresentation();
      _permissionStatus = await _fcmGateway.requestPermission();
      _emitStatus();

      if (_permissionStatus.isGranted) {
        await _obtainAndRegisterToken();
      }

      _tokenRefreshSub = _fcmGateway.onTokenRefresh.listen((newToken) async {
        final clean = newToken.trim();
        if (clean.isEmpty) return;
        _activeFcmToken = clean;
        _emitStatus();
        if (_isAuthenticated) {
          await _registerTokenWithBackend(clean);
        }
      });

      final initialMsg = await _fcmGateway.getInitialMessage();
      if (initialMsg != null) {
        _dispatchRoute(initialMsg.data, initialMsg.messageId);
      }

      _tapSub = _fcmGateway.onMessageOpenedApp.listen((msg) {
        _dispatchRoute(msg.data, msg.messageId);
      });

      _fgSub = _fcmGateway.onMessage.listen((msg) {
        final fgKey = _buildDedupKey(msg.data, msg.messageId);
        if (!_handledForegroundIds.add(fgKey)) return;
        if (_handledForegroundIds.length > 200) {
          _handledForegroundIds.remove(_handledForegroundIds.first);
        }
        AppLogger.debug(
          'PushNotification',
          'Foreground FCM received: ${msg.title ?? msg.messageId ?? 'event'}',
        );
        if (!_foregroundController.isClosed) {
          _foregroundController.add(msg);
        }
      });
    } catch (e) {
      AppLogger.warn(
        'PushNotification',
        'FCM init skipped gracefully',
        e.toString(),
      );
    }
  }

  Future<DeviceNotificationPermission> requestPermissionAndSync() async {
    if (!_appConfig.firebaseConfigured) {
      _permissionStatus = DeviceNotificationPermission.unconfigured;
      _emitStatus();
      return _permissionStatus;
    }
    try {
      _permissionStatus = await _fcmGateway.requestPermission();
      _emitStatus();
      if (_permissionStatus.isGranted) {
        await _obtainAndRegisterToken();
      }
    } catch (e) {
      AppLogger.warn(
          'PushNotification', 'Permission request failed', e.toString());
    }
    return _permissionStatus;
  }

  Future<void> syncAuthState({required bool isAuthenticated}) async {
    _isAuthenticated = isAuthenticated;
    if (!_appConfig.firebaseConfigured) return;

    if (isAuthenticated) {
      if (_permissionStatus.isGranted) {
        if (_activeFcmToken == null || _activeFcmToken!.isEmpty) {
          await _obtainAndRegisterToken();
        } else if (_lastRegisteredToken != _activeFcmToken) {
          await _registerTokenWithBackend(_activeFcmToken!);
        }
      }
    }
  }

  Future<void> deregisterOnLogout() async {
    final tokenToRemove = _activeFcmToken ?? _lastRegisteredToken;
    _isAuthenticated = false;
    _lastRegisteredToken = null;
    if (_appConfig.firebaseConfigured) {
      try {
        await _apiClient.delete<dynamic>(
          ApiEndpoints.notificationsDeviceToken,
          data: tokenToRemove != null && tokenToRemove.isNotEmpty
              ? <String, dynamic>{'token': tokenToRemove}
              : null,
        );
      } catch (e) {
        AppLogger.warn(
          'PushNotification',
          'Device token deregistration failed gracefully',
          e.toString(),
        );
      }
      try {
        await _fcmGateway.deleteToken();
        _activeFcmToken = null;
      } catch (_) {
        // Non-blocking cleanup
      }
    }
    _emitStatus();
  }

  Future<void> _obtainAndRegisterToken() async {
    try {
      final token = await _fcmGateway.getToken();
      if (token != null && token.trim().isNotEmpty) {
        _activeFcmToken = token.trim();
        _emitStatus();
        if (_isAuthenticated) {
          await _registerTokenWithBackend(_activeFcmToken!);
        }
      }
    } catch (e) {
      AppLogger.warn(
          'PushNotification', 'Unable to fetch FCM token', e.toString());
    }
  }

  Future<void> _registerTokenWithBackend(String token) async {
    if (token.trim().isEmpty || !_isAuthenticated) return;
    try {
      final platform = kIsWeb
          ? 'WEB'
          : switch (defaultTargetPlatform) {
              TargetPlatform.iOS => 'IOS',
              TargetPlatform.android => 'ANDROID',
              _ => 'OTHER',
            };
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.notificationsDeviceToken,
        data: <String, dynamic>{
          'token': token,
          'platform': platform,
        },
      );
      _lastRegisteredToken = token;
      if (raw is Map) {
        _fcmServerConfigured = raw['fcmServerConfigured'] == true;
      }
      _emitStatus();
    } catch (e) {
      AppLogger.warn(
        'PushNotification',
        'Backend FCM token registration failed',
        e.toString(),
      );
    }
  }

  static String _buildDedupKey(Map<String, dynamic> data, String? msgId) {
    final backendId =
        (data['notificationId'] ?? data['id'] ?? msgId ?? '').toString().trim();
    if (backendId.isNotEmpty) return backendId;
    return '${data['orderNumber'] ?? ''}::${data['ticketId'] ?? ''}::${data['type'] ?? ''}::${data['actionUrl'] ?? ''}';
  }

  void _dispatchRoute(Map<String, dynamic> data, String? msgId) {
    if (!_isAuthenticated) return;
    final dedupKey = _buildDedupKey(data, msgId);
    if (!_handledNavigationIds.add(dedupKey)) return;
    if (_handledNavigationIds.length > 200) {
      _handledNavigationIds.remove(_handledNavigationIds.first);
    }

    final resolved = resolveRouteFromPayload(data);
    if (resolved != null) {
      _onNavigate?.call(resolved);
    }
  }

  /// Validates and maps backend notification payload / actionUrl to a safe Customer App route.
  /// Rejects invalid IDs, traversal attempts, and unrecognized external URLs.
  static String? resolveRouteFromPayload(Map<String, dynamic> data) {
    bool isSafeSegment(String? value) {
      if (value == null) return false;
      final v = value.trim();
      if (v.isEmpty || v.length > 100) return false;
      if (v.contains('..') || v.contains(' ') || v.contains('://')) {
        return false;
      }
      return RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(v);
    }

    final rawActionUrl = data['actionUrl']?.toString().trim();
    final orderNumber = data['orderNumber']?.toString().trim();
    final ticketId =
        (data['ticketId'] ?? data['ticketNumber'])?.toString().trim();
    final typeUpper = (data['type'] ?? '').toString().trim().toUpperCase();

    if (rawActionUrl != null &&
        rawActionUrl.startsWith('/') &&
        !rawActionUrl.contains('..') &&
        !rawActionUrl.contains('://')) {
      final uri = Uri.tryParse(rawActionUrl);
      if (uri != null) {
        final p = uri.path;
        if (p == '/account/wallet' || p == '/wallet') return '/wallet';
        if (p.startsWith('/wallet/transactions/') &&
            isSafeSegment(p.split('/').last)) {
          return p;
        }
        if (p == '/membership' || p.startsWith('/membership/')) {
          return p;
        }
        if (p == '/deals' || p.startsWith('/deals/')) return p;
        if (p == '/new-launches' || p.startsWith('/new-launches/')) return p;
        if (p == '/profile' || p == '/account/profile') return '/profile';
        if (p == '/notifications' || p == '/account/notifications') {
          return '/notifications';
        }
        if (p == '/support' || p == '/account/support') {
          if (isSafeSegment(ticketId)) {
            return '/support/tickets/${Uri.encodeComponent(ticketId!)}';
          }
          return '/support';
        }
        if (p.startsWith('/support/tickets/')) {
          final seg = p.split('/').last;
          if (isSafeSegment(seg)) return '/support/tickets/$seg';
        }
        if (p == '/orders') return '/orders';
        if (p.startsWith('/orders/')) {
          final segs = uri.pathSegments;
          if (segs.length >= 2 && isSafeSegment(segs[1])) {
            if (segs.length == 3 && segs[2] == 'track') {
              return '/orders/${segs[1]}/track';
            }
            if (segs.length == 2) {
              return '/orders/${segs[1]}';
            }
          }
        }
      }
    }

    if (isSafeSegment(ticketId) || typeUpper == 'SUPPORT') {
      if (isSafeSegment(ticketId)) {
        return '/support/tickets/${Uri.encodeComponent(ticketId!)}';
      }
      return '/support/tickets';
    }

    if (isSafeSegment(orderNumber)) {
      if (typeUpper.contains('TRACK') || typeUpper.contains('DELIVERY')) {
        return '/orders/$orderNumber/track';
      }
      return '/orders/$orderNumber';
    }

    if (typeUpper == 'MEMBERSHIP') return '/membership';
    if (typeUpper == 'DEAL' || typeUpper == 'OFFER') return '/deals';
    if (typeUpper == 'PAYMENT') return '/wallet';
    if (typeUpper == 'ACCOUNT') return '/profile';

    return null;
  }

  Future<List<CustomerInAppNotification>> fetchNotifications({
    bool unreadOnly = false,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.notifications,
      queryParameters: unreadOnly ? {'unreadOnly': 'true'} : null,
    );
    final rawList = raw is List
        ? raw
        : (raw is Map<String, dynamic> && raw['items'] is List)
            ? raw['items'] as List
            : (raw is Map<String, dynamic> && raw['notifications'] is List)
                ? raw['notifications'] as List
                : const <dynamic>[];
    return rawList
        .whereType<Map>()
        .map((e) => CustomerInAppNotification.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .toList(growable: false);
  }

  Future<void> markAsRead(String id) async {
    await _apiClient.patch<dynamic>(ApiEndpoints.notificationRead(id));
  }

  Future<void> markAllRead() async {
    await _apiClient.post<dynamic>(ApiEndpoints.notificationsMarkAllRead);
  }

  void dispose() {
    _fgSub?.cancel();
    _tapSub?.cancel();
    _tokenRefreshSub?.cancel();
    _fgSub = null;
    _tapSub = null;
    _tokenRefreshSub = null;
    _foregroundController.close();
    _statusController.close();
  }
}
