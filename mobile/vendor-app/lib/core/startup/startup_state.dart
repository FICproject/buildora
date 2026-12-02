import 'package:equatable/equatable.dart';

/// Lifecycle states for application startup during Splash initialization.
enum StartupStatus {
  idle,
  initializing,
  ready,
  error,
}

/// Immutable startup snapshot driving Splash screen progress, error UI, and GoRouter gating.
class StartupState extends Equatable {
  const StartupState({
    required this.status,
    this.errorMessage,
    this.canContinueToLogin = false,
  });

  const StartupState.idle()
      : status = StartupStatus.idle,
        errorMessage = null,
        canContinueToLogin = false;

  const StartupState.initializing()
      : status = StartupStatus.initializing,
        errorMessage = null,
        canContinueToLogin = false;

  const StartupState.ready()
      : status = StartupStatus.ready,
        errorMessage = null,
        canContinueToLogin = false;

  const StartupState.error({
    required this.errorMessage,
    this.canContinueToLogin = true,
  }) : status = StartupStatus.error;

  final StartupStatus status;
  final String? errorMessage;
  final bool canContinueToLogin;

  bool get isReady => status == StartupStatus.ready;
  bool get hasError => status == StartupStatus.error;

  @override
  List<Object?> get props => <Object?>[
        status,
        errorMessage,
        canContinueToLogin,
      ];
}
