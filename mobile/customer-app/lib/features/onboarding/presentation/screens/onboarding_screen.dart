import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../widgets/onboarding_illustrations.dart';

class _OnboardingStepData {
  final String heading;
  final String description;

  const _OnboardingStepData({
    required this.heading,
    required this.description,
  });
}

/// First-time 3-screen onboarding journey introducing BUILDORA 60 materials,
/// trusted vendors, and vendor-direct doorstep delivery.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const List<_OnboardingStepData> _steps = [
    _OnboardingStepData(
      heading: 'Everything You Need to Build',
      description:
          'Explore a wide range of construction materials, hardware, electrical, plumbing and home improvement products.',
    ),
    _OnboardingStepData(
      heading: 'Shop from Trusted Vendors',
      description:
          'Discover products from vendors and suppliers, compare options and find the right materials for your project.',
    ),
    _OnboardingStepData(
      heading: 'Delivered to Your Doorstep',
      description:
          'Order your materials conveniently and track your delivery from vendor pickup to your doorstep.',
    ),
  ];

  late final PageController _pageController;
  int _currentPage = 0;
  double _pageOffset = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _pageController.addListener(() {
      if (mounted && _pageController.hasClients) {
        setState(() =>
            _pageOffset = _pageController.page ?? _currentPage.toDouble());
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(page);
    } else {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 320),
        curve: BuildoraMotion.defaultCurve,
      );
    }
  }

  Future<void> _completeOnboarding() async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(appShellProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(RouteNames.home);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isLastPage = _currentPage == _steps.length - 1;
    final currentStep = _steps[_currentPage];

    return PopScope(
      canPop: _currentPage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentPage > 0) {
          _goToPage(_currentPage - 1);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBg,
        body: SafeArea(
          child: ResponsiveContainer(
            maxWidth: 640,
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.md),
                // Top Brand Bar + Skip Button (Screens 1 & 2)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const BuildoraLogo(markSize: 28),
                    if (!isLastPage)
                      Semantics(
                        button: true,
                        label: 'Skip onboarding',
                        child: BuildoraTextButton(
                          label: 'Skip',
                          onPressed: _saving ? null : _completeOnboarding,
                        ),
                      )
                    else
                      const SizedBox(height: 44),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Swipeable Visual Illustration Viewport
                Expanded(
                  flex: 6,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _steps.length,
                    onPageChanged: (idx) {
                      setState(() => _currentPage = idx);
                    },
                    itemBuilder: (context, index) {
                      final delta = index - _pageOffset;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xs,
                        ),
                        child: OnboardingIllustration(
                          index: index,
                          parallaxOffset: delta.clamp(-1.0, 1.0),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Animated Page Indicator Dots
                Semantics(
                  label: 'Step ${_currentPage + 1} of ${_steps.length}',
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_steps.length, (idx) {
                      final active = idx == _currentPage;
                      return AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: BuildoraMotion.defaultCurve,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        height: 8,
                        width: active ? 28 : 8,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.brandOrange500
                              : AppColors.borderStrong,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Copy Region (Scrollable for small phones / large font scales)
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.05, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Column(
                        key: ValueKey<int>(_currentPage),
                        children: [
                          Text(
                            currentStep.heading,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            currentStep.description,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Action Navigation Controls
                Row(
                  children: [
                    if (_currentPage > 0) ...[
                      Expanded(
                        flex: 4,
                        child: Semantics(
                          button: true,
                          label: 'Previous onboarding screen',
                          child: BuildoraOutlinedButton(
                            label: 'Back',
                            onPressed: _saving
                                ? null
                                : () => _goToPage(_currentPage - 1),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      flex: 6,
                      child: Semantics(
                        button: true,
                        label: isLastPage
                            ? 'Get Started'
                            : 'Next onboarding screen',
                        child: BuildoraPrimaryButton(
                          label: isLastPage ? 'Get Started' : 'Next',
                          isLoading: _saving,
                          onPressed: _saving
                              ? null
                              : () {
                                  if (isLastPage) {
                                    _completeOnboarding();
                                  } else {
                                    _goToPage(_currentPage + 1);
                                  }
                                },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
