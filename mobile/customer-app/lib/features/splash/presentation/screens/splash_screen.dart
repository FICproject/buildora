import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../../theme/app_theme.dart';
import '../controllers/startup_controller.dart';

/// Premium animated BUILDORA 60 Splash Screen with orchestrated entrance and
/// automatic startup routing.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _ambientController;

  late final Animation<double> _bgFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _loaderFade;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );

    _bgFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.16, 0.58, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.16, 0.48, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.42, 0.78, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.42, 0.78, curve: Curves.easeOutCubic),
      ),
    );
    _loaderFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.68, 1.0, curve: Curves.easeIn),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (reduceMotion) {
        _introController.value = 1.0;
      } else {
        _introController.forward();
        _ambientController.repeat(reverse: true);
      }
      ref
          .read(startupControllerProvider.notifier)
          .initialize(reduceMotion: reduceMotion);
    });
  }

  @override
  void dispose() {
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  void _handleNavigation(StartupDestination destination) {
    if (_navigated || !mounted) return;
    switch (destination) {
      case StartupDestination.onboarding:
        _navigated = true;
        context.go(RouteNames.onboarding);
      case StartupDestination.home:
        _navigated = true;
        context.go(RouteNames.home);
      case StartupDestination.login:
        _navigated = true;
        context.go(RouteNames.login);
      case StartupDestination.initializing:
      case StartupDestination.failed:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<StartupState>(startupControllerProvider, (_, next) {
      if (next.destination == StartupDestination.failed) {
        _ambientController.stop();
      }
      _handleNavigation(next.destination);
    });

    final startupState = ref.watch(startupControllerProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.darkSystemUiOverlayStyle,
      child: Scaffold(
      backgroundColor: AppColors.brandBlue950,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Animation 1: Background gradient reveal with gentle ambient shift
          FadeTransition(
            opacity: reduceMotion ? const AlwaysStoppedAnimation(1.0) : _bgFade,
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (_, __) {
                final t = reduceMotion ? 0.0 : _ambientController.value;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.lerp(
                        Alignment.topLeft,
                        Alignment.topCenter,
                        t,
                      )!,
                      end: Alignment.lerp(
                        Alignment.bottomRight,
                        Alignment.bottomLeft,
                        t,
                      )!,
                      colors: const [
                        AppColors.brandBlue950,
                        AppColors.brandBlue900,
                        AppColors.brandBlue800,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Subtle architectural grid pattern inspired by construction blueprints
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ArchitecturalGridPainter(),
              ),
            ),
          ),

          // Soft orange/blue ambient accent glow behind emblem
          Center(
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.brandOrange500.withValues(alpha: 0.16),
                    AppColors.brandBlue500.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Foreground Brand + Loading or Friendly Failure Retry State
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
              child: startupState.isFailed
                  ? _SplashFailureView(
                      message: startupState.errorMessage ??
                          'Initialization failed. Please retry.',
                      onRetry: () {
                        if (!reduceMotion && !_ambientController.isAnimating) {
                          _ambientController.repeat(reverse: true);
                        }
                        ref.read(startupControllerProvider.notifier).initialize(
                              reduceMotion: reduceMotion,
                              forceRetry: true,
                            );
                      },
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Spacer(flex: 3),
                        // Animation 2: Emblem Logo Entrance
                        FadeTransition(
                          opacity: _logoFade,
                          child: ScaleTransition(
                            scale: _logoScale,
                            child: Semantics(
                              label: 'BUILDORA 60 Logo',
                              child: Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  color: AppColors.brandBlue600,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.28),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    const Text(
                                      'B',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 48,
                                        fontWeight: FontWeight.w900,
                                        height: 1,
                                      ),
                                    ),
                                    Positioned(
                                      top: 14,
                                      right: 14,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: const BoxDecoration(
                                          color: AppColors.brandOrange500,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        // Animation 3: Brand Text & Approved Website Tagline Reveal
                        FadeTransition(
                          opacity: _textFade,
                          child: SlideTransition(
                            position: _textSlide,
                            child: Column(
                              children: [
                                RichText(
                                  text: const TextSpan(
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.6,
                                      color: Colors.white,
                                    ),
                                    children: [
                                      TextSpan(text: 'BUILDORA '),
                                      TextSpan(
                                        text: '60',
                                        style: TextStyle(
                                          color: AppColors.brandOrange500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Build Smart. Deliver Fast.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const Spacer(flex: 2),

                        // Animation 4: Subtle Branded Loader (No fake percentage)
                        FadeTransition(
                          opacity: _loaderFade,
                          child: Semantics(
                            label: 'Loading application',
                            child: Column(
                              children: [
                                const BuildoraAnimatedLoader(
                                  color: AppColors.brandOrange500,
                                  size: 28,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Construction Materials & Supplies',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: Colors.white
                                            .withValues(alpha: 0.68),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxxl),
                      ],
                    ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _SplashFailureView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SplashFailureView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_tethering_error_rounded,
              size: 48,
              color: AppColors.brandOrange600,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Startup Interrupted',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.xl),
            BuildoraPrimaryButton(
              label: 'Retry',
              leadingIcon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchitecturalGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1;

    const step = 38.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Subtle diagonal isometric beam lines near bottom right
    final accentPaint = Paint()
      ..color = AppColors.brandOrange500.withValues(alpha: 0.07)
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(size.width * 0.55, size.height),
      Offset(size.width, size.height * 0.65),
      accentPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.68, size.height),
      Offset(size.width, size.height * 0.76),
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
