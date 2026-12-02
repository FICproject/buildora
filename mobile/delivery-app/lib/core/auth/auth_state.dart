import 'package:equatable/equatable.dart';

/// Lifecycle states for Delivery Partner authentication session.
enum AuthStatus {
  unknown,
  unauthenticated,
  authenticated,
  pendingVerification,
  rejected,
  suspended,
}

/// Immutable representation of the active Delivery Partner session state.
class AuthSessionState extends Equatable {
  final AuthStatus status;
  final String? partnerId;
  final String? displayName;
  final String? phone;
  final String? role;
  final String? accountStatus;
  final String? kycStatus;
  final String? statusReason;
  final bool isBusy;

  const AuthSessionState({
    this.status = AuthStatus.unknown,
    this.partnerId,
    this.displayName,
    this.phone,
    this.role,
    this.accountStatus,
    this.kycStatus,
    this.statusReason,
    this.isBusy = false,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated;

  bool get hasActivePartnerSession =>
      status == AuthStatus.authenticated ||
      status == AuthStatus.pendingVerification ||
      status == AuthStatus.rejected ||
      status == AuthStatus.suspended;

  bool get requiresRestrictedScreen =>
      status == AuthStatus.rejected ||
      status == AuthStatus.suspended ||
      (status == AuthStatus.pendingVerification &&
          accountStatus == 'PENDING_VERIFICATION');

  AuthSessionState copyWith({
    AuthStatus? status,
    String? partnerId,
    String? displayName,
    String? phone,
    String? role,
    String? accountStatus,
    String? kycStatus,
    String? statusReason,
    bool? isBusy,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      partnerId: partnerId ?? this.partnerId,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      accountStatus: accountStatus ?? this.accountStatus,
      kycStatus: kycStatus ?? this.kycStatus,
      statusReason: statusReason ?? this.statusReason,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  @override
  List<Object?> get props => [
        status,
        partnerId,
        displayName,
        phone,
        role,
        accountStatus,
        kycStatus,
        statusReason,
        isBusy,
      ];
}
