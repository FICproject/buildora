import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/vendor_logo.dart';

/// Animated startup splash screen displaying official BUILDORA 60 Vendor branding
/// while dependencies, onboarding state, and session verification initialize.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _scaleAnimation = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    _controller.forward().whenComplete(() {
      if (mounted) {
        ref.read(startupProvider.notifier).markVisualAnimationCompleted();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final startupState = ref.read(startupProvider);
      if (!startupState.isReady && !startupState.hasError) {
        ref
            .read(startupProvider.notifier)
            .initialize(requireAnimationBeat: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final startupState = ref.watch(startupProvider);
    final config = ref.watch(appConfigProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDark
                ? <Color>[
                    AppColors.darkBackground,
                    AppColors.darkSurface,
                  ]
                : <Color>[
                    AppColors.primarySoft,
                    AppColors.background,
                    Colors.white,
                  ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                padding: AppSpacing.screenPadding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - (AppSpacing.md * 2),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          FadeTransition(
                            opacity: _fadeAnimation,
                            child: ScaleTransition(
                              scale: _scaleAnimation,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const VendorLogo(
                                    size: 60,
                                    subtitle: 'Build Smart. Supply Better.',
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    config.appName,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                    ),
                                  ),
                                  if (!config
                                      .environment.isProduction) ...<Widget>[
                                    const SizedBox(height: AppSpacing.xs),
                                    StatusBadge(
                                      label: config.environment.displayName,
                                      tone: StatusTone.brand,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          if (startupState.hasError)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                AppErrorView(
                                  title: 'Startup Interrupted',
                                  message: startupState.errorMessage ??
                                      'Unable to initialize application services.',
                                  retryLabel: 'Retry Startup',
                                  onRetry: () {
                                    ref
                                        .read(startupProvider.notifier)
                                        .initialize(
                                            requireAnimationBeat: false);
                                  },
                                ),
                                if (startupState
                                    .canContinueToLogin) ...<Widget>[
                                  const SizedBox(height: AppSpacing.xs),
                                  AppButton(
                                    label: 'Continue to Login',
                                    variant: AppButtonVariant.outline,
                                    fullWidth: false,
                                    onPressed: () {
                                      ref
                                          .read(startupProvider.notifier)
                                          .continueUnauthenticated();
                                    },
                                  ),
                                ],
                              ],
                            )
                          else
                            const AppLoadingIndicator(
                              message: 'Preparing your vendor workspace...',
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
