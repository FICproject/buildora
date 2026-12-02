import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity abstraction wrapping `connectivity_plus`.
class NetworkInfo {
  final Connectivity _connectivity;

  NetworkInfo({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  Future<bool> get isConnected async {
    final results = await _connectivity.checkConnectivity();
    return _hasActiveTransport(results);
  }

  Stream<bool> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged.map(_hasActiveTransport);

  static bool _hasActiveTransport(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }
}
