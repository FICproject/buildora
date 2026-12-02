import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/login_controller.dart';
import '../widgets/auth_alert_banner.dart';
import '../widgets/legal_policy_sheet.dart';
import '../widgets/otp_code_input.dart';
import '../widgets/vendor_auth_layout.dart';

/// BUILDORA 60 Vendor Login screen mirroring `apps/vendor-web` `VendorLoginPage`.
///
/// Supports Password Login (`POST /vendor/auth/login`), OTP Login
/// (`POST /vendor/auth/send-otp` + `POST /vendor/auth/login-otp`),
/// `ACCOUNT_LOCKED` recovery shortcut, and links to Registration & Forgot Password.
class VendorLoginScreen extends ConsumerStatefulWidget {
  const VendorLoginScreen({super.key});

  @override
  ConsumerState<VendorLoginScreen> createState() => _VendorLoginScreenState();
}

class _VendorLoginScreenState extends ConsumerState<VendorLoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  bool _obscurePassword = true;
  bool _dismissedSessionBanner = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(apiClientProvider).warmupHealth());
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _submitPasswordLogin() async {
    FocusScope.of(context).unfocus();
    await ref.read(loginControllerProvider.notifier).submitPasswordLogin(
          identifier: _identifierController.text,
          password: _passwordController.text,
        );
  }

  Future<void> _requestLoginOtp() async {
    FocusScope.of(context).unfocus();
    final sent = await ref
        .read(loginControllerProvider.notifier)
        .sendLoginOtp(_identifierController.text);
    if (!mounted || !sent) return;
    final hint = ref.read(loginControllerProvider).devOtpHint;
    if (hint != null && hint.isNotEmpty) {
      _otpController.text = hint;
    }
  }

  Future<void> _submitOtpLogin() async {
    FocusScope.of(context).unfocus();
    await ref.read(loginControllerProvider.notifier).submitOtpLogin(
          identifier: _identifierController.text,
          otp: _otpController.text,
        );
  }

  void _openForgotPassword() {
    final ident = _identifierController.text.trim();
    if (ident.isNotEmpty) {
      context.push(
        Uri(
          path: RoutePaths.forgotPassword,
          queryParameters: <String, String>{'identifier': ident},
        ).toString(),
      );
    } else {
      context.push(RoutePaths.forgotPassword);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginControllerProvider);
    final controller = ref.read(loginControllerProvider.notifier);
    final authState = ref.watch(authSessionProvider);
    final sessionError =
        !_dismissedSessionBanner ? authState.errorMessage : null;

    return VendorAuthLayout(
      title: 'Vendor Login',
      subtitle: 'Access your BUILDORA 60 supplier portal',
      badgeIcon: Icons.storefront_rounded,
      footer: _LoginLegalFooter(
        onTermsTap: () =>
            LegalPolicySheet.show(context, type: LegalDocumentType.terms),
        onPrivacyTap: () =>
            LegalPolicySheet.show(context, type: LegalDocumentType.privacy),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _LoginMethodTabs(
            selected: state.method,
            onSelected: (LoginMethod method) {
              _otpController.clear();
              controller.setMethod(method);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          if (sessionError != null &&
              sessionError.isNotEmpty &&
              state.errorMessage == null) ...<Widget>[
            AuthAlertBanner(
              message: sessionError,
              isError: true,
              onDismiss: () => setState(() => _dismissedSessionBanner = true),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.errorMessage != null) ...<Widget>[
            AuthAlertBanner(
              message: state.errorMessage!,
              isError: true,
              actionLabel: state.isAccountLocked
                  ? 'Unlock via Forgot Password OTP'
                  : null,
              onAction: state.isAccountLocked ? _openForgotPassword : null,
              onDismiss: controller.clearErrorBanner,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.noticeMessage != null) ...<Widget>[
            AuthAlertBanner(
              message: state.noticeMessage!,
              isError: false,
              onDismiss: controller.clearErrorBanner,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppTextField(
            label: state.method == LoginMethod.password
                ? 'Email or Mobile Number'
                : 'Registered Mobile (+91) or Email',
            controller: _identifierController,
            hintText: 'vendor@company.com or 9845012345',
            keyboardType: TextInputType.emailAddress,
            textInputAction: state.method == LoginMethod.password
                ? TextInputAction.next
                : TextInputAction.done,
            autofillHints: const <String>[
              AutofillHints.username,
              AutofillHints.email,
              AutofillHints.telephoneNumber,
            ],
            errorText: state.identifierError,
            prefixIcon: Icon(
              state.method == LoginMethod.password
                  ? Icons.mail_outline_rounded
                  : Icons.phone_android_rounded,
              size: 18,
            ),
            onChanged: (_) => controller.onIdentifierChanged(),
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.method == LoginMethod.password) ...<Widget>[
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hintText: 'Enter your password',
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.password],
              errorText: state.passwordError,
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
              onChanged: (_) => controller.onPasswordChanged(),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    onTap: () => controller.setRememberMe(!state.rememberMe),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: state.rememberMe,
                              onChanged: (bool? v) =>
                                  controller.setRememberMe(v ?? true),
                              activeColor: AppColors.primary,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const Text(
                            'Remember me',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _openForgotPassword,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text(
                    'Forgot Password?',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: state.isSubmitting ? 'Signing in...' : 'Login',
              isLoading: state.isSubmitting,
              icon: Icons.arrow_forward_rounded,
              onPressed: _submitPasswordLogin,
            ),
          ] else ...<Widget>[
            AppButton(
              label: state.cooldownSeconds > 0
                  ? 'Resend OTP in ${state.cooldownSeconds}s'
                  : state.otpSent
                      ? 'Resend OTP'
                      : 'Send OTP',
              variant: state.otpSent
                  ? AppButtonVariant.outline
                  : AppButtonVariant.primary,
              isLoading: state.isSendingOtp,
              icon: Icons.sms_outlined,
              onPressed: (state.isSendingOtp || state.cooldownSeconds > 0)
                  ? null
                  : _requestLoginOtp,
            ),
            if (state.otpSent) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              OtpCodeInput(
                controller: _otpController,
                label: '6-Digit Verification Code',
                maskedRecipient: state.maskedRecipient,
                errorText: state.otpError,
                cooldownSeconds: state.cooldownSeconds,
                isSending: state.isSendingOtp,
                devOtpHint: state.devOtpHint,
                onResend: _requestLoginOtp,
                onChanged: (_) => controller.onOtpChanged(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: state.isSubmitting ? 'Verifying...' : 'Verify and Login',
                isLoading: state.isSubmitting,
                icon: Icons.verified_user_outlined,
                onPressed: _submitOtpLogin,
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: TextButton.icon(
              onPressed: () => context.push(RoutePaths.register),
              icon: const Icon(
                Icons.person_add_alt_1_rounded,
                size: 18,
                color: AppColors.gold,
              ),
              label: const Text(
                'Create Vendor Account',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginMethodTabs extends StatelessWidget {
  const _LoginMethodTabs({
    required this.selected,
    required this.onSelected,
  });

  final LoginMethod selected;
  final ValueChanged<LoginMethod> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _TabPill(
              label: 'Password',
              isSelected: selected == LoginMethod.password,
              onTap: () => onSelected(LoginMethod.password),
            ),
          ),
          Expanded(
            child: _TabPill(
              label: 'OTP Login',
              isSelected: selected == LoginMethod.otp,
              onTap: () => onSelected(LoginMethod.otp),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _LoginLegalFooter extends StatelessWidget {
  const _LoginLegalFooter({
    required this.onTermsTap,
    required this.onPrivacyTap,
  });

  final VoidCallback onTermsTap;
  final VoidCallback onPrivacyTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: <Widget>[
        const Text(
          'By signing in, you agree to our',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        InkWell(
          onTap: onTermsTap,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Text(
              'Terms of Partnership',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        const Text(
          'and',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        InkWell(
          onTap: onPrivacyTap,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Text(
              'Privacy Policy',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
