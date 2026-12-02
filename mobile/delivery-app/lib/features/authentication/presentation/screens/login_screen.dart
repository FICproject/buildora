import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

/// Dedicated BUILDORA 60 Delivery Partner Mobile OTP Login screen.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(
      text: ref.read(loginControllerProvider).phoneInput,
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(loginControllerProvider.notifier).submit();
    if (ok && mounted) {
      context.push(RoutePaths.otpVerification);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(loginControllerProvider);
    final controller = ref.read(loginControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    return AuthScaffold(
      title: 'Delivery Partner Login',
      subtitle:
          'Sign in with your registered 10-digit mobile number to receive deliveries and track earnings.',
      footer: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.brandBlue50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: AppColors.brandBlue900.withValues(alpha: 0.14)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: AppColors.brandBlue900,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Exclusive access for BUILDORA 60 registered Delivery Partners.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (formState.errorMessage != null) ...[
            AuthErrorBanner(message: formState.errorMessage!),
            const SizedBox(height: AppSpacing.md),
          ],
          AppTextField(
            key: const Key('login_phone_field'),
            label: 'Mobile Number',
            hint: 'Enter 10-digit mobile number',
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            prefixIcon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              margin: const EdgeInsets.only(right: 8),
              decoration: const BoxDecoration(
                border: Border(
                  right: BorderSide(color: AppColors.borderLight),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '+91',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ],
              ),
            ),
            onChanged: controller.updatePhone,
            onSubmitted: (_) => _submitLogin(),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('login_request_otp_btn'),
            label: 'Send OTP',
            variant: AppButtonVariant.primary,
            isLoading: formState.isSubmitting,
            leadingIcon: Icons.sms_outlined,
            onPressed: formState.isSubmitting ? null : _submitLogin,
          ),
          const SizedBox(height: AppSpacing.lg),
          const Row(
            children: [
              Expanded(child: Divider(color: AppColors.borderLight)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  'OR',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Expanded(child: Divider(color: AppColors.borderLight)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const Key('login_go_register_btn'),
            label: 'New Partner? Register Account',
            variant: AppButtonVariant.outlined,
            leadingIcon: Icons.person_add_alt_1_outlined,
            onPressed: formState.isSubmitting
                ? null
                : () => context.push(RoutePaths.register),
          ),
        ],
      ),
    );
  }
}
