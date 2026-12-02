import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_page_indicator.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../widgets/onboarding_illustrations.dart';

class _OnboardingPageData {
  final String title;
  final String description;

  const _OnboardingPageData({
    required this.title,
    required this.description,
  });
}

const List<_OnboardingPageData> _kOnboardingPages = <_OnboardingPageData>[
  _OnboardingPageData(
    title: 'Deliver with BUILDORA 60',
    description:
        'Join BUILDORA 60 and deliver construction materials to customers through a reliable delivery partner network.',
  ),
  _OnboardingPageData(
    title: 'Easy Vendor Pickup',
    description:
        'Accept eligible delivery requests and collect prepared construction materials from the vendor\'s assigned pickup location.',
  ),
  _OnboardingPageData(
    title: 'Deliver. Complete. Earn.',
    description:
        'Deliver orders safely to customers, update delivery progress, and view your delivery activity.',
  ),
];

/// First-time 3-step Delivery Partner Onboarding experience.
///
/// Persists completion flag cleanly in SharedPreferences (`LocalStorageService`)
/// and navigates to the Phase 3 Login destination without creating fake sessions.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isSaving = false;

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

  bool get _isFirstPage => _currentPage == 0;
  bool get _isLastPage => _currentPage == _kOnboardingPages.length - 1;

  Future<void> _animateToPage(int target) async {
    if (target < 0 || target >= _kOnboardingPages.length) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(target);
    } else {
      await _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _completeOnboarding() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(localStorageProvider).setOnboardingCompleted(true);
      if (!mounted) return;
      context.go(RoutePaths.login);
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.showError(context, ErrorMapper.toSafeUserMessage(e));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isFirstPage,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isFirstPage) {
          _animateToPage(_currentPage - 1);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldLight,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.maxFormWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  children: [
                    // Top header bar: BUILDORA 60 Partner lockup + Skip button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: BuildoraDeliveryLogo(
                            markSize: 30,
                            showPartnerBadge: true,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        if (!_isLastPage)
                          TextButton(
                            onPressed: _isSaving ? null : _completeOnboarding,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(
                                AppDimensions.minTouchTarget,
                                AppDimensions.compactButtonHeight,
                              ),
                              foregroundColor: AppColors.brandBlue900,
                            ),
                            child: const Text(
                              'Skip',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          )
                        else
                          const SizedBox(width: 48, height: 44),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Horizontal PageView
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _kOnboardingPages.length,
                        onPageChanged: (index) {
                          if (index >= 0 && index < _kOnboardingPages.length) {
                            setState(() => _currentPage = index);
                          }
                        },
                        itemBuilder: (context, index) {
                          final page = _kOnboardingPages[index];
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              return SingleChildScrollView(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      OnboardingSlideVisual(slideIndex: index),
                                      const SizedBox(height: AppSpacing.xxl),
                                      Text(
                                        page.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              color: AppColors.brandBlue900,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: AppSpacing.md),
                                      Text(
                                        page.description,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    AppPageIndicator(
                      count: _kOnboardingPages.length,
                      currentIndex: _currentPage,
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // Bottom Back / Next / Get Started navigation bar
                    Row(
                      children: [
                        if (!_isFirstPage) ...[
                          Expanded(
                            child: AppButton(
                              label: 'Back',
                              variant: AppButtonVariant.outlined,
                              onPressed: _isSaving
                                  ? null
                                  : () => _animateToPage(_currentPage - 1),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                        ],
                        Expanded(
                          flex: _isFirstPage ? 1 : 2,
                          child: AppButton(
                            label: _isLastPage ? 'Get Started' : 'Next',
                            variant: AppButtonVariant.primary,
                            isLoading: _isSaving,
                            onPressed: _isLastPage
                                ? _completeOnboarding
                                : () => _animateToPage(_currentPage + 1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
