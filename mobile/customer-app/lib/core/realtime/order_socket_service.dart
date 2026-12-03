import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../logging/app_logger.dart';

enum OrderSocketConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  unauthorized,
}

class OrderRealtimeEvent {
  final String eventName;
  final Map<String, dynamic> payload;
  final DateTime receivedAt;

  const OrderRealtimeEvent({
    required this.eventName,
    required this.payload,
    required this.receivedAt,
  });

  String? get orderNumber {
    final direct = payload['orderNumber']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final nestedOrder = payload['order'];
    if (nestedOrder is Map<String, dynamic>) {
      final n = nestedOrder['orderNumber']?.toString().trim();
      if (n != null && n.isNotEmpty) return n;
    }
    return null;
  }

  String? get status => payload['status']?.toString().trim();

  String? get customerId {
    final direct = payload['customerId']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final nestedOrder = payload['order'];
    if (nestedOrder is Map<String, dynamic>) {
      final cid = nestedOrder['customerId']?.toString().trim();
      if (cid != null && cid.isNotEmpty) return cid;
    }
    return null;
  }
}

/// Abstract Socket.IO gateway client for deterministic testing & production Socket.IO wiring.
abstract class OrderSocketClient {
  Stream<OrderRealtimeEvent> get events;
  Stream<OrderSocketConnectionStatus> get connectionStatus;
  OrderSocketConnectionStatus get currentStatus;

  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  });

  void disconnect();
  void dispose();
}

/// Production Socket.IO client connecting strictly to `/realtime` namespace with `portal: 'CUSTOMER'`.
class SocketIoOrderClient implements OrderSocketClient {
  io.Socket? _socket;
  final _eventController = StreamController<OrderRealtimeEvent>.broadcast();
  final _statusController =
      StreamController<OrderSocketConnectionStatus>.broadcast();
  OrderSocketConnectionStatus _currentStatus =
      OrderSocketConnectionStatus.disconnected;
  String? _lastSignature;
  bool _disposed = false;

  static const List<String> _subscribedEvents = [
    'order.created',
    'order.status.updated',
    'order.ready_for_pickup',
    'delivery.partner.assigned',
    'payment.status.updated',
    'wallet.balance.updated',
    'membership.updated',
    'delivery.location.updated',
    'notification.created',
    'content.published',
  ];

  @override
  Stream<OrderRealtimeEvent> get events => _eventController.stream;

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus =>
      _statusController.stream;

  @override
  OrderSocketConnectionStatus get currentStatus => _currentStatus;

  void _emitStatus(OrderSocketConnectionStatus status) {
    if (_disposed) return;
    _currentStatus = status;
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {
    if (_disposed) return;
    if (accessToken.trim().isEmpty || socketOrigin.trim().isEmpty) {
      _emitStatus(OrderSocketConnectionStatus.disconnected);
      return;
    }

    disconnect();
    _emitStatus(OrderSocketConnectionStatus.connecting);

    final url = '${socketOrigin.replaceFirst(RegExp(r'/+$'), '')}/realtime';
    final socket = io.io(
      url,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(2500)
          .setReconnectionDelayMax(10000)
          .setAuth(<String, dynamic>{
            'token': accessToken,
            'tenantId': tenantId,
            'portal': 'CUSTOMER',
          })
          .build(),
    );

    socket.on('realtime:connected', (data) {
      final role = data is Map ? data['role']?.toString() : null;
      if (role == 'CUSTOMER') {
        _emitStatus(OrderSocketConnectionStatus.connected);
      } else {
        AppLogger.warn('OrderSocket', 'Socket connected without CUSTOMER role');
      }
    });

    socket.on('realtime:error', (data) {
      AppLogger.warn('OrderSocket', 'Socket auth error', data?.toString());
      _emitStatus(OrderSocketConnectionStatus.unauthorized);
      disconnect();
    });

    socket.onDisconnect((_) {
      if (_currentStatus != OrderSocketConnectionStatus.unauthorized) {
        _emitStatus(OrderSocketConnectionStatus.disconnected);
      }
    });

    socket.io.on('reconnect_attempt', (_) {
      _emitStatus(OrderSocketConnectionStatus.reconnecting);
    });

    socket.io.on('reconnect', (_) {
      _emitStatus(OrderSocketConnectionStatus.connected);
    });

    for (final evt in _subscribedEvents) {
      socket.on(evt, (raw) {
        if (_disposed || _eventController.isClosed) return;
        final payload = raw is Map<String, dynamic>
            ? Map<String, dynamic>.from(raw)
            : raw is Map
                ? raw.map((k, v) => MapEntry(k.toString(), v))
                : <String, dynamic>{};

        final sig =
            '$evt::${payload['orderNumber'] ?? payload['transactionId'] ?? payload['contentId'] ?? payload['deletedContentId'] ?? ''}::${payload['status'] ?? payload['paymentStatus'] ?? ''}::${payload['timestamp'] ?? ''}';
        if (_lastSignature == sig) return;
        _lastSignature = sig;

        _eventController.add(
          OrderRealtimeEvent(
            eventName: evt,
            payload: payload,
            receivedAt: DateTime.now(),
          ),
        );
      });
    }

    _socket = socket;
    socket.connect();
  }

  @override
  void disconnect() {
    final s = _socket;
    _socket = null;
    if (s != null) {
      for (final evt in _subscribedEvents) {
        s.off(evt);
      }
      s.off('realtime:connected');
      s.off('realtime:error');
      s.disconnect();
      s.dispose();
    }
    if (_currentStatus != OrderSocketConnectionStatus.unauthorized) {
      _emitStatus(OrderSocketConnectionStatus.disconnected);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    disconnect();
    _eventController.close();
    _statusController.close();
  }
}
