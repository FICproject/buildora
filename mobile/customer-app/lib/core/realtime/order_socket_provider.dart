import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/core_providers.dart';
import '../auth/auth_foundation_notifier.dart';
import '../auth/auth_state.dart';
import 'order_socket_service.dart';

final orderSocketClientProvider = Provider<OrderSocketClient>((ref) {
  final client = SocketIoOrderClient();
  ref.onDispose(client.dispose);
  return client;
});

class OrderSocketUiState {
  final OrderSocketConnectionStatus status;
  final OrderRealtimeEvent? latestEvent;
  final int eventSequence;

  const OrderSocketUiState({
    this.status = OrderSocketConnectionStatus.disconnected,
    this.latestEvent,
    this.eventSequence = 0,
  });

  bool get isConnected => status == OrderSocketConnectionStatus.connected;

  OrderSocketUiState copyWith({
    OrderSocketConnectionStatus? status,
    OrderRealtimeEvent? latestEvent,
    bool clearEvent = false,
    int? eventSequence,
  }) {
    return OrderSocketUiState(
      status: status ?? this.status,
      latestEvent: clearEvent ? null : (latestEvent ?? this.latestEvent),
      eventSequence: eventSequence ?? this.eventSequence,
    );
  }
}

/// Lifecycle-aware Socket.IO session notifier connecting ONLY when authenticated
/// and filtering out unauthorized or mismatched-customer events.
class OrderSocketNotifier extends Notifier<OrderSocketUiState>
    with WidgetsBindingObserver {
  StreamSubscription<OrderRealtimeEvent>? _eventSub;
  StreamSubscription<OrderSocketConnectionStatus>? _statusSub;
  bool _observerAttached = false;
  bool _connecting = false;

  @override
  OrderSocketUiState build() {
    if (!_observerAttached) {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    }

    final client = ref.watch(orderSocketClientProvider);
    _statusSub?.cancel();
    _statusSub = client.connectionStatus.listen((status) {
      state = state.copyWith(status: status);
    });

    _eventSub?.cancel();
    _eventSub = client.events.listen(_handleIncomingEvent);

    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        disconnect();
        state = const OrderSocketUiState();
      }
    });

    ref.onDispose(() {
      _eventSub?.cancel();
      _statusSub?.cancel();
      if (_observerAttached) {
        WidgetsBinding.instance.removeObserver(this);
        _observerAttached = false;
      }
    });

    return OrderSocketUiState(status: client.currentStatus);
  }

  void _handleIncomingEvent(OrderRealtimeEvent event) {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) return;

    // Strict client-side customer ownership check on every socket payload
    final eventCust = event.customerId;
    if (eventCust != null &&
        eventCust.isNotEmpty &&
        auth.customerId != null &&
        eventCust != auth.customerId) {
      return;
    }

    state = state.copyWith(
      latestEvent: event,
      eventSequence: state.eventSequence + 1,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      disconnect();
    } else if (state == AppLifecycleState.resumed) {
      ensureConnected();
    }
  }

  Future<void> ensureConnected() async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated || _connecting) return;

    final client = ref.read(orderSocketClientProvider);
    if (client.currentStatus == OrderSocketConnectionStatus.connected ||
        client.currentStatus == OrderSocketConnectionStatus.connecting) {
      return;
    }

    _connecting = true;
    try {
      String? token;
      try {
        token = await ref.read(secureStorageProvider).getAccessToken();
      } catch (_) {
        token = null;
      }
      if (token == null || token.trim().isEmpty) return;
      final config = ref.read(appConfigProvider);
      await client.connect(
        socketOrigin: config.socketOrigin,
        accessToken: token,
        tenantId: config.tenantId,
      );
    } finally {
      _connecting = false;
    }
  }

  void disconnect() {
    ref.read(orderSocketClientProvider).disconnect();
  }
}

final orderSocketProvider =
    NotifierProvider<OrderSocketNotifier, OrderSocketUiState>(
  OrderSocketNotifier.new,
);
