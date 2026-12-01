import 'package:equatable/equatable.dart';

enum AuthStatus { unknown, unauthenticated, authenticated, sessionExpired }

/// Immutable authentication state foundation used for route guards & session restoration.
class AuthFoundationState extends Equatable {
  final AuthStatus status;
  final String? customerId;
  final String? displayName;
  final bool isBusy;

  const AuthFoundationState({
    this.status = AuthStatus.unknown,
    this.customerId,
    this.displayName,
    this.isBusy = false,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthFoundationState copyWith({
    AuthStatus? status,
    String? customerId,
    String? displayName,
    bool? isBusy,
  }) {
    return AuthFoundationState(
      status: status ?? this.status,
      customerId: customerId ?? this.customerId,
      displayName: displayName ?? this.displayName,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  @override
  List<Object?> get props => [status, customerId, displayName, isBusy];
}
