import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../controllers/startup_controller.dart';

/// BUILDORA 60 Delivery Partner animated Splash Screen.
///
/// Features a crisp daylight background, smooth fade/scale entrance, subtle loading indicator,
/// reduced-motion support, and recoverable startup failure state.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _introController;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _footerFade;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.75, curve: Curves.easeOutBack),
      ),
    );
    _footerFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.45, 1.0, curve: Curves.easeIn),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (reduceMotion) {
        _introController.value = 1.0;
      } else {
        _introController.forward();
      }
      ref
          .read(startupControllerProvider.notifier)
          .initialize(reduceMotion: reduceMotion);
    });
  }

  @override
  void dispose() {
    _introController.dispose();
    super.dispose();
  }

  void _navigateForDestination(StartupDestination destination) {
    if (_navigated || !mounted) return;
    switch (destination) {
      case StartupDestination.onboarding:
        _navigated = true;
        context.go(RoutePaths.onboarding);
      case StartupDestination.dashboard:
        _navigated = true;
        context.go(RoutePaths.dashboard);
      case StartupDestination.kyc:
        _navigated = true;
        context.go(RoutePaths.kyc);
      case StartupDestination.accountStatus:
        _navigated = true;
        context.go(RoutePaths.accountStatus);
      case StartupDestination.login:
        _navigated = true;
        context.go(RoutePaths.login);
      case StartupDestination.initializing:
      case StartupDestination.failed:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final startupState = ref.watch(startupControllerProvider);
    final appVersion = ref.watch(appVersionProvider);

    ref.listen<StartupState>(startupControllerProvider, (_, next) {
      _navigateForDestination(next.destination);
    });

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.brandBlue50,
              AppColors.scaffoldLight,
              AppColors.surfaceWhite,
            ],
          ),
        ),
        child: SafeArea(
          child: startupState.isFailed
              ? AppErrorView(
                  title: 'Startup Interrupted',
                  message: startupState.errorMessage ??
                      'Unable to start BUILDORA 60 Delivery Partner.',
                  retryLabel: 'Retry Startup',
                  onRetry: () {
                    _navigated = false;
                    ref
                        .read(startupControllerProvider.notifier)
                        .initialize(forceRetry: true);
                  },
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                    vertical: AppSpacing.xl,
                  ),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const BuildoraDeliveryLogo(
                                markSize: 56,
                                showPartnerBadge: true,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                AppConstants.appDisplayName,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: AppColors.brandBlue900,
                                      fontWeight: FontWeight.w700,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                AppConstants.brandTagline,
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                      FadeTransition(
                        opacity: _footerFade,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.6,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.brandOrange500,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Preparing workspace...',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'v$appVersion',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
