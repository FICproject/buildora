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

      final cache = ref.read(localCacheProvider);
      final authState = ref.read(authFoundationProvider);

      if (!cache.hasCompletedOnboarding) {
        state = const StartupState(destination: StartupDestination.onboarding);
        return;
      }

      // Per Customer Website rules, both authenticated users and returning
      // logged-out/expired-session users enter the Storefront Home (`/`) seamlessly,
      // while protected routes redirect to `/login`.
      if (authState.status == AuthStatus.authenticated) {
        state = const StartupState(destination: StartupDestination.home);
      } else {
        state = const StartupState(destination: StartupDestination.home);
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

    // Validate `/auth/session` promptly; if the backend is slow (>1.2s), let the user
    // proceed to Home immediately while validation finishes asynchronously in background.
    final gate = Completer<void>();
    final timer = Timer(const Duration(milliseconds: 1200), () {
      if (!gate.isCompleted) gate.complete();
    });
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
