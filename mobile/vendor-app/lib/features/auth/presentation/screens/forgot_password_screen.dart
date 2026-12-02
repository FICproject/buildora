import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/forgot_password_controller.dart';
import '../widgets/auth_alert_banner.dart';
import '../widgets/otp_code_input.dart';
import '../widgets/password_strength_checklist.dart';
import '../widgets/vendor_auth_layout.dart';

/// 3-step Vendor Password Recovery screen mirroring `VendorForgotPasswordPage`.
///
/// Steps:
/// 1. Request Recovery OTP (`POST /vendor/auth/forgot-password/send-otp`)
/// 2. Verify OTP + Configure Strong Password (`POST /vendor/auth/forgot-password/reset`)
/// 3. Confirmation screen with navigation back to Login
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialIdentifier,
  });

  final String? initialIdentifier;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final TextEditingController _identifierController;
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _identifierController =
        TextEditingController(text: widget.initialIdentifier ?? '');
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    final ok = await ref
        .read(forgotPasswordControllerProvider.notifier)
        .sendRecoveryOtp(_identifierController.text);
    if (!mounted || !ok) return;
    final hint = ref.read(forgotPasswordControllerProvider).devOtpHint;
    if (hint != null && hint.isNotEmpty) {
      _otpController.text = hint;
    }
  }

  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    await ref.read(forgotPasswordControllerProvider.notifier).resetPassword(
          otp: _otpController.text,
          newPassword: _newPasswordController.text,
          confirmPassword: _confirmPasswordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(forgotPasswordControllerProvider);
    final controller = ref.read(forgotPasswordControllerProvider.notifier);

    final subtitle = switch (state.step) {
      ForgotPasswordStep.requestOtp =>
        'Enter your registered email or mobile number to receive a recovery OTP.',
      ForgotPasswordStep.verifyAndReset =>
        'Enter the 6-digit code sent to ${state.maskedRecipient} and choose a strong new password.',
      ForgotPasswordStep.success =>
        'Your vendor portal password has been updated.',
    };

    return VendorAuthLayout(
      title: 'Reset Password',
      subtitle: subtitle,
      badgeIcon: Icons.lock_reset_rounded,
      topLeading: TextButton.icon(
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(RoutePaths.login);
          }
        },
        icon: const Icon(Icons.arrow_back_rounded, size: 16),
        label: const Text('Back'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (state.errorMessage != null) ...<Widget>[
            AuthAlertBanner(
              message: state.errorMessage!,
              isError: true,
              onDismiss: controller.clearError,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (state.step == ForgotPasswordStep.requestOtp) ...<Widget>[
            AppTextField(
              label: 'Registered Email or Mobile Number',
              controller: _identifierController,
              hintText: 'vendor@company.com or 9845012345',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
              onChanged: (_) => controller.clearError(),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: state.isLoading
                  ? 'Sending Recovery Code...'
                  : 'Send Verification Code',
              isLoading: state.isLoading,
              icon: Icons.arrow_forward_rounded,
              onPressed: _sendOtp,
            ),
          ] else if (state.step ==
              ForgotPasswordStep.verifyAndReset) ...<Widget>[
            OtpCodeInput(
              controller: _otpController,
              label: '6-Digit Verification Code',
              maskedRecipient: state.maskedRecipient,
              cooldownSeconds: state.cooldownSeconds,
              isSending: state.isLoading,
              devOtpHint: state.devOtpHint,
              onResend: () => controller.sendRecoveryOtp(state.identifier),
              onChanged: (_) => controller.clearError(),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'New Password',
              controller: _newPasswordController,
              hintText: 'Create a strong password',
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
              onChanged: (_) {
                setState(() {});
                controller.clearError();
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            PasswordStrengthChecklist(password: _newPasswordController.text),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Confirm New Password',
              controller: _confirmPasswordController,
              hintText: 'Re-enter your new password',
              obscureText: _obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  );
                },
                tooltip:
                    _obscureConfirmPassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
              onChanged: (_) => controller.clearError(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'Change ID',
                    variant: AppButtonVariant.outline,
                    onPressed:
                        state.isLoading ? null : controller.goBackToRequestOtp,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: AppButton(
                    label: state.isLoading ? 'Updating...' : 'Reset Password',
                    isLoading: state.isLoading,
                    icon: Icons.verified_user_outlined,
                    onPressed: _resetPassword,
                  ),
                ),
              ],
            ),
          ] else ...<Widget>[
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.successSoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.3),
                  ),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                  size: 36,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Password Reset Complete',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              state.successMessage ??
                  'Your vendor portal password has been successfully updated. Sign in with your new credentials.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Go to Vendor Login',
              icon: Icons.login_rounded,
              onPressed: () => context.go(RoutePaths.login),
            ),
          ],
        ],
      ),
    );
  }
}
