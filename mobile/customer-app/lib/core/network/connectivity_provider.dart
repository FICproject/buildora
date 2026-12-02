import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stream of connectivity transitions from `connectivity_plus`.
final connectivityStreamProvider =
    StreamProvider<List<ConnectivityResult>>((ref) {
  return Connectivity().onConnectivityChanged;
});

/// Derived offline flag (`true` when device reports zero network interfaces).
final isOfflineProvider = Provider<bool>((ref) {
  final state = ref.watch(connectivityStreamProvider);
  return state.maybeWhen(
    data: (results) =>
        results.isEmpty ||
        (results.length == 1 && results.first == ConnectivityResult.none),
    orElse: () => false,
  );
});
