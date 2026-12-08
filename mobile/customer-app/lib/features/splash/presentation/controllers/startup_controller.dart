import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/animations/basic_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../providers/core_providers.dart';

enum StartupDestination { initializing, onboarding, home, login, failed }

class StartupState {
  final StartupDestination destination;
  final String? errorMessage;

  const StartupState({
    this.destination = StartupDestination.initializing,
    this.errorMessage,
  });

  bool get isFailed => destination == StartupDestination.failed;
}

/// Overridable minimum splash duration (2.2s in app; customizable in widget tests).
final splashMinimumDurationProvider = Provider<Duration>(
  (ref) => BuildoraMotion.splashDuration,
);

/// Optional startup verification hook (e.g., to test initialization failures cleanly).
final startupBootstrapCheckProvider =
    Provider<Future<void> Function(Ref ref)>((ref) {
  return (r) async {
    // Verify core providers are readable without blocking startup on network errors.
    r.read(appConfigProvider);
    r.read(localCacheProvider);
  };
});

class StartupController extends Notifier<StartupState> {
  bool _started = false;

  @override
  StartupState build() => const StartupState();

  Future<void> initialize(
      {bool reduceMotion = false, bool forceRetry = false}) async {
    if (_started && !forceRetry) return;
    _started = true;
    state = const StartupState(destination: StartupDestination.initializing);

    final minDelay = reduceMotion
        ? const Duration(milliseconds: 350)
        : ref.read(splashMinimumDurationProvider);

    try {
      await Future.wait([
        Future<void>.delayed(minDelay),
        _restoreAndCheck(),
      ]);

      final authState = ref.read(authFoundationProvider);

      switch (authState.status) {
        case AuthStatus.authenticated:
        case AuthStatus.guest:
          state = const StartupState(destination: StartupDestination.home);
        case AuthStatus.unauthenticatedFirstLaunch:
        case AuthStatus.sessionExpired:
        case AuthStatus.initializing:
          state = const StartupState(destination: StartupDestination.login);
      }
    } catch (e) {
      AppLogger.error('Startup', 'App initialization failed', e.toString());
      state = const StartupState(
        destination: StartupDestination.failed,
        errorMessage:
            'We could not initialize BUILDORA 60 services. Please check your device storage or connection and try again.',
      );
    }
  }

  Future<void> _restoreAndCheck() async {
    final checkHook = ref.read(startupBootstrapCheckProvider);
    await checkHook(ref);
    final authNotifier = ref.read(authFoundationProvider.notifier);
    final hasCachedToken = await authNotifier.hydrateLocalSession();
    if (!hasCachedToken) return;

    final authState = ref.read(authFoundationProvider);
    final isLocallyExpired = authState.sessionExpiresAt != null &&
        DateTime.now().isAfter(authState.sessionExpiresAt!
            .subtract(const Duration(seconds: 15)));

    // Validate `/auth/session` (and `/auth/refresh` if needed).
    // If token is already locally expired, wait up to 3s for refresh before routing;
    // otherwise gate at 1.2s so slow networks never freeze the splash screen.
    final gate = Completer<void>();
    final timer = Timer(
      isLocallyExpired
          ? const Duration(milliseconds: 3000)
          : const Duration(milliseconds: 1200),
      () {
        if (!gate.isCompleted) gate.complete();
      },
    );
    final validation = authNotifier.restoreSession().whenComplete(() {
      timer.cancel();
      if (!gate.isCompleted) gate.complete();
    });
    unawaited(validation);
    await gate.future;
  }
}

final startupControllerProvider =
    NotifierProvider<StartupController, StartupState>(StartupController.new);
