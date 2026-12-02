import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/utils/logger.dart';
import '../../../../shared/providers/core_providers.dart';

enum StartupDestination {
  initializing,
  onboarding,
  login,
  kyc,
  accountStatus,
  dashboard,
  failed,
}

class StartupState extends Equatable {
  final StartupDestination destination;
  final String? errorMessage;

  const StartupState({
    this.destination = StartupDestination.initializing,
    this.errorMessage,
  });

  bool get isFailed => destination == StartupDestination.failed;

  @override
  List<Object?> get props => [destination, errorMessage];
}

/// Configurable minimum splash display window (overridable in widget tests).
final splashMinDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1600),
);

/// Optional verification hook used cleanly by startup and unit/widget error recovery tests.
final startupVerificationHookProvider =
    Provider<Future<void> Function(Ref ref)>((ref) {
  return (r) async {
    r.read(appConfigProvider);
    r.read(localStorageProvider);
    r.read(tokenStorageProvider);
    r.read(socketServiceProvider);
    r.read(notificationServiceProvider);
  };
});

/// Coordinates non-blocking Phase 1 service checks and initial onboarding routing.
///
/// Phase 2 routing contract:
/// - First launch (`hasCompletedOnboarding == false`) -> `/onboarding`
/// - Returning user (`hasCompletedOnboarding == true`) -> `/login` (Phase 3 placeholder)
/// Does NOT perform authentication HTTP calls or start GPS/Socket connections.
class StartupController extends Notifier<StartupState> {
  bool _started = false;

  @override
  StartupState build() => const StartupState();

  Future<void> initialize({
    bool reduceMotion = false,
    bool forceRetry = false,
  }) async {
    if (_started && !forceRetry) return;
    _started = true;
    state = const StartupState(destination: StartupDestination.initializing);

    final configuredDelay = ref.read(splashMinDurationProvider);
    final delay =
        reduceMotion && configuredDelay > const Duration(milliseconds: 250)
            ? const Duration(milliseconds: 250)
            : configuredDelay;

    try {
      await Future.wait<void>([
        Future<void>.delayed(delay),
        _verifyDependencies(),
      ]);

      final localStorage = ref.read(localStorageProvider);
      if (!localStorage.hasCompletedOnboarding) {
        state = const StartupState(destination: StartupDestination.onboarding);
        return;
      }

      // Returning users restore authenticated session if stored, or route to Login.
      await ref.read(authSessionProvider.notifier).restoreSession();
      final auth = ref.read(authSessionProvider);
      if (auth.isAuthenticated) {
        state = const StartupState(destination: StartupDestination.dashboard);
      } else if (auth.requiresRestrictedScreen) {
        state =
            const StartupState(destination: StartupDestination.accountStatus);
      } else if (auth.status == AuthStatus.pendingVerification) {
        state = const StartupState(destination: StartupDestination.kyc);
      } else {
        state = const StartupState(destination: StartupDestination.login);
      }
    } catch (e, st) {
      AppLogger.error('Startup', 'Startup initialization failed', e, st);
      state = const StartupState(
        destination: StartupDestination.failed,
        errorMessage:
            'We could not complete app startup. Please check device storage and try again.',
      );
    }
  }

  Future<void> _verifyDependencies() async {
    final hook = ref.read(startupVerificationHookProvider);
    await hook(ref);
  }
}

final startupControllerProvider =
    NotifierProvider<StartupController, StartupState>(StartupController.new);
