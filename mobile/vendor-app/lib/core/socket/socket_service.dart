import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import '../constants/app_constants.dart';
import '../utils/app_logger.dart';
import 'socket_events.dart';

/// Factory signature for building Socket.IO clients (injectable for unit testing).
typedef SocketBuilder = io.Socket Function(
  String namespaceUrl,
  Map<String, dynamic> options,
);

/// Manages the persistent Socket.IO connection to `<origin>/realtime`.
///
/// Mirrors `apps/vendor-web/src/services/realtime.ts`:
/// - `auth: { token, tenantId, portal: 'VENDOR' }`
/// - `transports: ['websocket', 'polling']`
/// - TTL-based event deduplication to guard against reconnect replay duplicates
class SocketService {
  SocketService({
    required AppConfig config,
    required AppLogger logger,
    SocketBuilder? socketBuilder,
    Duration? dedupTtl,
  })  : _config = config,
        _logger = logger,
        _socketBuilder = socketBuilder ?? _defaultBuilder,
        _dedupTtl = dedupTtl ?? AppConstants.socketDedupTtl;

  final AppConfig _config;
  final AppLogger _logger;
  final SocketBuilder _socketBuilder;
  final Duration _dedupTtl;

  final StreamController<SocketConnectionStatus> _statusController =
      StreamController<SocketConnectionStatus>.broadcast();
  final StreamController<SocketEventEnvelope> _eventController =
      StreamController<SocketEventEnvelope>.broadcast();

  final Map<String, DateTime> _seenEvents = <String, DateTime>{};

  io.Socket? _socket;
  SocketConnectionStatus _currentStatus = SocketConnectionStatus.disconnected;
  bool _isDisposed = false;

  Stream<SocketConnectionStatus> get statusStream => _statusController.stream;
  Stream<SocketEventEnvelope> get events => _eventController.stream;
  SocketConnectionStatus get currentStatus => _currentStatus;

  /// Filters [events] down to a specific verified [SocketEvents] name.
  Stream<SocketEventEnvelope> onEvent(String eventName) =>
      events.where((envelope) => envelope.eventName == eventName);

  static io.Socket _defaultBuilder(
    String namespaceUrl,
    Map<String, dynamic> options,
  ) {
    return io.io(namespaceUrl, options);
  }

  /// Opens or replaces the authenticated `/realtime` socket connection.
  void connect({
    required String accessToken,
    required String tenantId,
  }) {
    if (_isDisposed || !_config.enableSocketRealtime) {
      return;
    }

    disconnect();

    final namespaceUrl =
        '${_config.socketOriginUrl}${AppConstants.realtimeNamespace}';
    _updateStatus(SocketConnectionStatus.connecting);

    final options = io.OptionBuilder()
        .setTransports(<String>['websocket', 'polling'])
        .enableAutoConnect()
        .enableReconnection()
        .setReconnectionAttempts(double.infinity)
        .setReconnectionDelay(1000)
        .setReconnectionDelayMax(10000)
        .setAuth(<String, dynamic>{
          'token': accessToken,
          'tenantId': tenantId,
          'portal': AppConstants.portalHeaderValue,
        })
        .build();

    final socket = _socketBuilder(namespaceUrl, options);
    _socket = socket;

    socket.onConnect((_) {
      _logger.info(
          'SocketService', 'Connected to ${AppConstants.realtimeNamespace}');
      _updateStatus(SocketConnectionStatus.connected);
    });

    socket.on(SocketEvents.realtimeConnected, (dynamic data) {
      _logger.debug('SocketService', 'Gateway handshake acknowledged');
      _updateStatus(SocketConnectionStatus.connected);
    });

    socket.onDisconnect((dynamic reason) {
      _logger.info('SocketService', 'Disconnected: $reason');
      _updateStatus(SocketConnectionStatus.disconnected);
    });

    socket.onReconnectAttempt((_) {
      _updateStatus(SocketConnectionStatus.reconnecting);
    });

    socket.onConnectError((dynamic err) {
      _logger.warn('SocketService', 'Socket connection error: $err');
      _updateStatus(SocketConnectionStatus.error);
    });

    socket.on(SocketEvents.realtimeError, (dynamic err) {
      _logger.warn('SocketService', 'Realtime gateway error received');
      _updateStatus(SocketConnectionStatus.error);
    });

    for (final eventName in SocketEvents.allDomainEvents) {
      socket.on(eventName, (dynamic rawPayload) {
        ingestRawEvent(eventName, rawPayload);
      });
    }

    socket.connect();
  }

  /// Normalizes and deduplicates an incoming domain event before broadcasting.
  void ingestRawEvent(String eventName, dynamic rawPayload) {
    if (_isDisposed) return;

    final payload = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : <String, dynamic>{'data': rawPayload};

    final now = DateTime.now();
    _pruneExpiredSeenEvents(now);

    final dedupKey = _buildDedupKey(eventName, payload);
    if (dedupKey != null) {
      final previousSeen = _seenEvents[dedupKey];
      if (previousSeen != null && now.difference(previousSeen) < _dedupTtl) {
        return;
      }
      _seenEvents[dedupKey] = now;
    }

    _eventController.add(
      SocketEventEnvelope(
        eventName: eventName,
        payload: payload,
        receivedAt: now,
        eventId: payload['eventId']?.toString(),
      ),
    );
  }

  String? _buildDedupKey(String eventName, Map<String, dynamic> payload) {
    final eventId = payload['eventId']?.toString();
    if (eventId != null && eventId.isNotEmpty) {
      return '$eventName:$eventId';
    }
    final notifMap = payload['notification'];
    final nestedNotifId = notifMap is Map ? notifMap['id']?.toString() : null;
    final entityId = payload['orderId']?.toString() ??
        payload['productId']?.toString() ??
        payload['warehouseId']?.toString() ??
        payload['settlementId']?.toString() ??
        payload['ticketId']?.toString() ??
        payload['notificationId']?.toString() ??
        nestedNotifId;
    if (entityId != null && entityId.isNotEmpty) {
      return '$eventName:$entityId';
    }
    return null;
  }

  void _pruneExpiredSeenEvents(DateTime now) {
    _seenEvents.removeWhere(
      (_, timestamp) => now.difference(timestamp) >= _dedupTtl,
    );
  }

  void disconnect() {
    final socket = _socket;
    if (socket != null) {
      socket.clearListeners();
      socket.disconnect();
      socket.dispose();
      _socket = null;
    }
    _seenEvents.clear();
    _updateStatus(SocketConnectionStatus.disconnected);
  }

  void _updateStatus(SocketConnectionStatus next) {
    _currentStatus = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  void dispose() {
    _isDisposed = true;
    disconnect();
    _statusController.close();
    _eventController.close();
  }
}
