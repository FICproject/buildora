import 'package:equatable/equatable.dart';

enum AuthStatus {
  initializing,
  unauthenticatedFirstLaunch,
  authenticated,
  guest,
  sessionExpired,
}

/// Immutable authentication state foundation used for route guards & session restoration.
class AuthFoundationState extends Equatable {
  final AuthStatus status;
  final String? customerId;
  final String? displayName;
  final DateTime? sessionExpiresAt;
  final bool isBusy;

  const AuthFoundationState({
    this.status = AuthStatus.initializing,
    this.customerId,
    this.displayName,
    this.sessionExpiresAt,
    this.isBusy = false,
  });

  bool get isInitializing => status == AuthStatus.initializing;
  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;
  bool get isUnauthenticatedFirstLaunch =>
      status == AuthStatus.unauthenticatedFirstLaunch;
  bool get isSessionExpired => status == AuthStatus.sessionExpired;

  AuthFoundationState copyWith({
    AuthStatus? status,
    String? customerId,
    String? displayName,
    DateTime? sessionExpiresAt,
    bool? isBusy,
  }) {
    return AuthFoundationState(
      status: status ?? this.status,
      customerId: customerId ?? this.customerId,
      displayName: displayName ?? this.displayName,
      sessionExpiresAt: sessionExpiresAt ?? this.sessionExpiresAt,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  @override
  List<Object?> get props =>
      [status, customerId, displayName, sessionExpiresAt, isBusy];
}
