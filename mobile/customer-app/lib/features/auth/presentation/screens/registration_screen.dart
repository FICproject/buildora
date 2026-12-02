import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_widgets.dart';

/// Customer registration screen capturing verified profile fields supported by
/// `/api/v1/auth/verify-otp` before proceeding to OTP verification.
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    final state = ref.read(registrationProvider);
    _nameController = TextEditingController(text: state.fullName);
    _phoneController = TextEditingController(text: state.phoneInput);
    _emailController = TextEditingController(text: state.email);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleRegisterSubmit() async {
    FocusScope.of(context).unfocus();
    final draft = ref.read(authDraftProvider);
    final ok = await ref
        .read(registrationProvider.notifier)
        .submit(redirectTo: draft.redirectTo);
    if (ok && mounted) {
      context.push(RouteNames.otp);
    }
  }

  @override
  Widget build(BuildContext context) {
    final regState = ref.watch(registrationProvider);
    final notifier = ref.read(registrationProvider.notifier);

    return AuthScreenShell(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.login);
            }
          },
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AuthBrandHeader(
            title: 'Create Your Account',
            subtitle:
                'Register with your mobile number to start ordering materials.',
          ),
          const SizedBox(height: AppSpacing.xl),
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
                  // Full Name (Required)
                  const _FieldLabelRow(label: 'Full Name', isRequired: true),
                  const SizedBox(height: 6),
                  BuildoraTextField(
                    key: const Key('register_name_input'),
                    hint: 'e.g. Arjun Verma',
                    controller: _nameController,
                    keyboardType: TextInputType.name,
                    onChanged: notifier.updateFullName,
                    prefixIcon:
                        const Icon(Icons.person_outline_rounded, size: 20),
                  ),
                  if (regState.fullNameError != null) ...[
                    const SizedBox(height: 6),
                    _InlineFieldError(message: regState.fullNameError!),
                  ],
                  const SizedBox(height: AppSpacing.lg),

                  // Mobile Number (Required)
                  AuthPhoneInputField(
                    selectedCountry: regState.country,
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
                    errorText: regState.phoneError,
                    enabled: !regState.isLoading,
                    isRequired: true,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Email Address (Optional per backend schema)
                  const _FieldLabelRow(
                      label: 'Email Address', isRequired: false),
                  const SizedBox(height: 6),
                  BuildoraTextField(
                    key: const Key('register_email_input'),
                    hint: 'contractor@company.com',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: notifier.updateEmail,
                    prefixIcon:
                        const Icon(Icons.mail_outline_rounded, size: 20),
                  ),
                  if (regState.emailError != null) ...[
                    const SizedBox(height: 6),
                    _InlineFieldError(message: regState.emailError!),
                  ],

                  if (regState.serverError != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    AuthErrorBanner(
                      message: regState.serverError!,
                      shakeKey: regState.shakeKey,
                      onRetry:
                          regState.isLoading ? null : _handleRegisterSubmit,
                    ),
                  ],

                  const SizedBox(height: AppSpacing.xl),

                  BuildoraTapFeedback(
                    child: BuildoraPrimaryButton(
                      label: 'Send Verification OTP',
                      leadingIcon: Icons.sms_outlined,
                      isLoading: regState.isLoading,
                      onPressed:
                          regState.isLoading ? null : _handleRegisterSubmit,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already registered?',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                TextButton(
                  onPressed: regState.isLoading
                      ? null
                      : () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(RouteNames.login);
                          }
                        },
                  child: const Text(
                    'Login',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Center(child: TermsAndPrivacyFooter()),
        ],
      ),
    );
  }
}

class _FieldLabelRow extends StatelessWidget {
  final String label;
  final bool isRequired;

  const _FieldLabelRow({required this.label, required this.isRequired});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppColors.textBody,
                fontWeight: FontWeight.w700,
              ),
        ),
        if (isRequired)
          const Text(
            ' *',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w800,
            ),
          )
        else
          Text(
            ' (Optional)',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
          ),
      ],
    );
  }
}

class _InlineFieldError extends StatelessWidget {
  final String message;

  const _InlineFieldError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline_rounded,
            size: 14, color: AppColors.error),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}
