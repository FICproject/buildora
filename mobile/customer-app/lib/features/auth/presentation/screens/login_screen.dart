import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_widgets.dart';

/// Passwordless OTP Customer Login screen matching Customer Website branding & flow.
class LoginScreen extends ConsumerStatefulWidget {
  final String? redirectFrom;

  const LoginScreen({
    super.key,
    this.redirectFrom,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    final initialPhone = ref.read(loginProvider).phoneInput;
    _phoneController = TextEditingController(text: initialPhone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleContinue() async {
    FocusScope.of(context).unfocus();
    final ok = await ref
        .read(loginProvider.notifier)
        .submit(redirectTo: widget.redirectFrom);
    if (ok && mounted) {
      context.push(RouteNames.otp);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginProvider);
    final notifier = ref.read(loginProvider.notifier);

    return AuthScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AuthBrandHeader(
            title: 'Welcome Back!',
            subtitle: 'Login to continue your construction shopping journey.',
          ),
          const SizedBox(height: AppSpacing.xl),

          if (widget.redirectFrom != null &&
              widget.redirectFrom!.isNotEmpty) ...[
            BuildoraFadeIn(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.brandOrange50,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(
                    color: AppColors.brandOrange500.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.brandOrange600,
                      size: 18,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Sign in with your mobile number to continue.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.brandBlue900,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Form Card
          BuildoraSlideIn(
            beginOffset: const Offset(0, 14),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AuthPhoneInputField(
                    selectedCountry: loginState.country,
                    onCountryChanged: (c) {
                      notifier.selectCountry(c);
                      if (_phoneController.text.length > c.maxLength) {
                        _phoneController.text =
                            _phoneController.text.substring(0, c.maxLength);
                        notifier.updatePhone(_phoneController.text);
                      }
                    },
                    controller: _phoneController,
                    onChanged: notifier.updatePhone,
                    errorText: loginState.phoneError,
                    enabled: !loginState.isLoading,
                    isRequired: false,
                    onSubmitted: _handleContinue,
                  ),
                  if (loginState.serverError != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    AuthErrorBanner(
                      message: loginState.serverError!,
                      shakeKey: loginState.shakeKey,
                      onRetry: loginState.isLoading ? null : _handleContinue,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  BuildoraTapFeedback(
                    child: BuildoraPrimaryButton(
                      label: 'Continue',
                      leadingIcon: Icons.smartphone_rounded,
                      isLoading: loginState.isLoading,
                      onPressed: loginState.isLoading ? null : _handleContinue,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: AppColors.actionGreen,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Instant OTP Verification • Encrypted Session',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Registration Navigation
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'New to BUILDORA 60?',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                TextButton(
                  onPressed: loginState.isLoading
                      ? null
                      : () {
                          ref
                              .read(authDraftProvider.notifier)
                              .setRedirectTo(widget.redirectFrom);
                          context.push(RouteNames.register);
                        },
                  child: const Text(
                    'Create Account',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),

          // Guest Browsing Option (supported on Customer Website)
          Center(
            child: BuildoraTextButton(
              label: 'Continue as Guest',
              onPressed: loginState.isLoading
                  ? null
                  : () => context.go(RouteNames.home),
            ),
          ),

          const SizedBox(height: AppSpacing.md),
          const Center(child: TermsAndPrivacyFooter()),
        ],
      ),
    );
  }
}
