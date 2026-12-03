import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../utils/logger.dart';
import 'socket_config.dart';

enum SocketConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

typedef SocketEventHandler = void Function(dynamic data);

/// Reusable Socket.IO client foundation aligned with NestJS `RealtimeGateway` (`/realtime`).
///
/// Prepared during startup WITHOUT connecting automatically until an authenticated
/// operational module explicitly requests real-time updates.
class SocketService {
  final SocketConfig config;
  io.Socket? _socket;
  String? _lastAuthToken;

  final StreamController<SocketConnectionState> _stateController =
      StreamController<SocketConnectionState>.broadcast();
  SocketConnectionState _currentState = SocketConnectionState.disconnected;
  final Map<String, List<SocketEventHandler>> _registeredListeners = {};

  SocketService(this.config);

  SocketConnectionState get currentState => _currentState;
  Stream<SocketConnectionState> get stateStream => _stateController.stream;

  void _emitState(SocketConnectionState next) {
    _currentState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void connect({required String authToken}) {
    if (authToken.trim().isEmpty) {
      AppLogger.warn(
          'SocketService', 'Skipped socket connect: empty auth token');
      return;
    }

    _lastAuthToken = authToken;
    disconnect();
    _emitState(SocketConnectionState.connecting);

    final options = io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .disableAutoConnect()
        .enableReconnection()
        .setReconnectionAttempts(5)
        .setReconnectionDelay(2000)
        .setAuth(<String, dynamic>{
          'token': authToken,
          'tenantId': config.tenantId,
          'portal': 'DELIVERY_PARTNER',
        })
        .setExtraHeaders(<String, String>{
          'x-tenant-id': config.tenantId,
        })
        .build();

    final socket = io.io(config.namespaceUrl, options);
    _socket = socket;

    socket.onConnect((_) {
      AppLogger.info('SocketService', 'Connected to /realtime');
      _emitState(SocketConnectionState.connected);
    });

    socket.onDisconnect((reason) {
      AppLogger.info('SocketService', 'Disconnected: $reason');
      _emitState(SocketConnectionState.disconnected);
    });

    socket.onReconnectAttempt((attempt) {
      AppLogger.debug('SocketService', 'Reconnect attempt #$attempt');
      _emitState(SocketConnectionState.reconnecting);
    });

    socket.onConnectError((err) {
      AppLogger.warn('SocketService', 'Connection error', err);
      _emitState(SocketConnectionState.error);
    });

    socket.onError((err) {
      AppLogger.warn('SocketService', 'Socket error', err);
      _emitState(SocketConnectionState.error);
    });

    // Re-attach previously registered event listeners cleanly
    for (final entry in _registeredListeners.entries) {
      for (final handler in entry.value) {
        socket.on(entry.key, handler);
      }
    }

    socket.connect();
  }

  void reconnect() {
    final token = _lastAuthToken;
    if (token == null || token.isEmpty) return;
    connect(authToken: token);
  }

  void on(String event, SocketEventHandler handler) {
    final handlers = _registeredListeners.putIfAbsent(event, () => []);
    if (!handlers.contains(handler)) {
      handlers.add(handler);
      _socket?.on(event, handler);
    }
  }

  void off(String event, [SocketEventHandler? handler]) {
    if (handler == null) {
      _registeredListeners.remove(event);
      _socket?.off(event);
      return;
    }
    _registeredListeners[event]?.remove(handler);
    _socket?.off(event, handler);
  }

  void emitPing() {
    _socket?.emit(SocketConfig.eventPing, <String, dynamic>{
      'ts': DateTime.now().toIso8601String(),
    });
  }

  void updateAuthToken(String authToken) {
    final trimmed = authToken.trim();
    if (trimmed.isEmpty) return;
    _lastAuthToken = trimmed;
    if (_socket != null) {
      connect(authToken: trimmed);
    }
  }

  void clearSession() {
    _lastAuthToken = null;
    disconnect();
  }

  void disconnect() {
    final socket = _socket;
    if (socket != null) {
      socket.clearListeners();
      socket.disconnect();
      socket.dispose();
      _socket = null;
    }
    _emitState(SocketConnectionState.disconnected);
  }

  void dispose() {
    disconnect();
    _registeredListeners.clear();
    _stateController.close();
  }
}
