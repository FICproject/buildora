import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_providers.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_page_indicator.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/vendor_logo.dart';
import '../domain/onboarding_slide.dart';

/// Three-screen BUILDORA 60 Vendor onboarding walkthrough shown once to new installs.
class VendorIntroOnboardingScreen extends ConsumerStatefulWidget {
  const VendorIntroOnboardingScreen({
    super.key,
    this.slidesOverride,
  });

  final List<OnboardingSlide>? slidesOverride;

  @override
  ConsumerState<VendorIntroOnboardingScreen> createState() =>
      _VendorIntroOnboardingScreenState();
}

class _VendorIntroOnboardingScreenState
    extends ConsumerState<VendorIntroOnboardingScreen> {
  late final PageController _pageController;
  int _currentPage = 0;

  List<OnboardingSlide> get _slides =>
      widget.slidesOverride ?? VendorOnboardingSlides.items;
  bool get _isFirstPage => _currentPage == 0;
  bool get _isLastPage => _currentPage == _slides.length - 1;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goToPage(int targetPage) async {
    if (targetPage < 0 || targetPage >= _slides.length) {
      return;
    }
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        targetPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _currentPage = targetPage);
    }
  }

  Future<void> _completeAndProceed() async {
    final ok = await ref.read(onboardingProvider.notifier).completeOnboarding();
    if (!mounted) return;

    if (ok) {
      context.go(RoutePaths.login);
    } else {
      final err = ref.read(onboardingProvider).errorMessage ??
          'Unable to complete onboarding. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboardingState = ref.watch(onboardingProvider);
    final isCompactHeight = AppSpacing.isCompactHeight(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              children: <Widget>[
                // Top Brand Header & Skip Action
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: VendorLogo(
                            size: 34,
                            compact: true,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onboardingState.isSaving
                            ? null
                            : _completeAndProceed,
                        style: TextButton.styleFrom(
                          minimumSize:
                              const Size(64, AppSpacing.touchTargetMin),
                          foregroundColor: AppColors.primary,
                        ),
                        child: const Text(
                          'Skip',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),

                // Horizontal Swiping PageView
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (int index) {
                      setState(() => _currentPage = index);
                    },
                    itemBuilder: (BuildContext context, int index) {
                      return _OnboardingSlideView(
                        slide: _slides[index],
                        compact: isCompactHeight,
                      );
                    },
                  ),
                ),

                // Bottom Progress Indicator & Navigation Controls
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AppPageIndicator(
                        count: _slides.length,
                        currentIndex: _currentPage,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: <Widget>[
                          if (!_isFirstPage) ...<Widget>[
                            Expanded(
                              flex: 2,
                              child: AppButton(
                                label: 'Back',
                                variant: AppButtonVariant.outline,
                                icon: Icons.arrow_back_rounded,
                                onPressed: onboardingState.isSaving
                                    ? null
                                    : () => _goToPage(_currentPage - 1),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Expanded(
                            flex: 3,
                            child: _isLastPage
                                ? AppButton(
                                    label: 'Get Started',
                                    variant: AppButtonVariant.primary,
                                    isLoading: onboardingState.isSaving,
                                    icon: Icons.check_circle_outline_rounded,
                                    onPressed: _completeAndProceed,
                                  )
                                : AppButton(
                                    label: 'Next',
                                    variant: AppButtonVariant.primary,
                                    icon: Icons.arrow_forward_rounded,
                                    onPressed: () =>
                                        _goToPage(_currentPage + 1),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({
    required this.slide,
    required this.compact,
  });

  final OnboardingSlide slide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final imageHeight = compact
            ? (constraints.maxHeight * 0.42).clamp(150.0, 220.0)
            : (constraints.maxHeight * 0.48).clamp(180.0, 300.0);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                height: imageHeight,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.card,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.asset(
                      slide.assetPath,
                      fit: BoxFit.cover,
                      errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                      ) {
                        return _FallbackIllustration(slide: slide);
                      },
                    ),
                    Positioned(
                      left: AppSpacing.sm,
                      top: AppSpacing.sm,
                      child: StatusBadge(
                        label: slide.badgeLabel,
                        tone: StatusTone.brand,
                        icon: slide.fallbackIcon,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
              AppCard(
                elevated: true,
                padding:
                    EdgeInsets.all(compact ? AppSpacing.md : AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      slide.title,
                      style: (compact
                              ? AppTextStyles.titleLarge
                              : AppTextStyles.headlineMedium)
                          .copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      slide.description,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FallbackIllustration extends StatelessWidget {
  const _FallbackIllustration({required this.slide});

  final OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppColors.primarySoft,
            AppColors.goldSoft,
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          ),
          child: Icon(
            slide.fallbackIcon,
            size: 44,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}
