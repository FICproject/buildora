import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

/// 6-digit OTP Verification screen supporting both Login and Registration completion.
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final draft = ref.read(authFlowDraftProvider);
      if (draft.phoneDigits.isEmpty) {
        context.go(RoutePaths.login);
        return;
      }
      ref
          .read(otpVerificationControllerProvider.notifier)
          .startCooldown(draft.resendSecondsRemaining);
      _pinFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    _pinFocusNode.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();
    await ref
        .read(otpVerificationControllerProvider.notifier)
        .verifyAndSignIn();
    // Routing on success is handled automatically by GoRouter `refreshListenable` + `RouteGuards`.
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(authFlowDraftProvider);
    final otpState = ref.watch(otpVerificationControllerProvider);
    final controller = ref.read(otpVerificationControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    final formattedCooldown =
        '00:${otpState.resendSecondsRemaining.toString().padLeft(2, '0')}';

    return AuthScaffold(
      title: 'Verify Mobile OTP',
      subtitle: draft.phoneDigits.isNotEmpty
          ? 'Enter the 6-digit verification code sent to +91 ${draft.phoneDigits}.'
          : 'Enter the 6-digit verification code sent to your mobile number.',
      showBackButton: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draft.devOtpHint != null && draft.devOtpHint!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.brandOrange50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.brandOrange500.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'Development Mode • Test OTP: ${draft.devOtpHint}',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.brandOrange600,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (otpState.errorMessage != null) ...[
            AuthErrorBanner(message: otpState.errorMessage!),
            const SizedBox(height: AppSpacing.md),
          ],
          _OtpBoxInput(
            controller: _pinController,
            focusNode: _pinFocusNode,
            value: otpState.otp,
            hasError: otpState.errorMessage != null,
            onChanged: (code) {
              controller.updateOtp(code);
              if (code.length == 6) {
                _verifyOtp();
              }
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('otp_verify_btn'),
            label: draft.purpose == 'REGISTER'
                ? 'Verify OTP & Submit'
                : 'Verify OTP',
            isLoading: otpState.isVerifying,
            onPressed: otpState.isVerifying ? null : _verifyOtp,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: otpState.isVerifying ? null : () => context.pop(),
                child: const Text('Change Number'),
              ),
              if (otpState.resendSecondsRemaining > 0)
                Text(
                  'Resend in $formattedCooldown',
                  key: const Key('otp_cooldown_text'),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                TextButton(
                  key: const Key('otp_resend_btn'),
                  onPressed: otpState.isResending
                      ? null
                      : () async {
                          final ok = await controller.resendOtp();
                          if (ok) {
                            _pinController.clear();
                          }
                        },
                  child: Text(
                    otpState.isResending ? 'Sending...' : 'Resend OTP',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OtpBoxInput extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String value;
  final bool hasError;
  final ValueChanged<String> onChanged;

  const _OtpBoxInput({
    required this.controller,
    required this.focusNode,
    required this.value,
    required this.hasError,
    required this.onChanged,
  });

  @override
  State<_OtpBoxInput> createState() => _OtpBoxInputState();
}

class _OtpBoxInputState extends State<_OtpBoxInput> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final activeIndex = widget.value.length.clamp(0, 5);

    return GestureDetector(
      onTap: () => widget.focusNode.requestFocus(),
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  final char =
                      index < widget.value.length ? widget.value[index] : '';
                  final isActive =
                      widget.focusNode.hasFocus && index == activeIndex;
                  final borderColor = widget.hasError
                      ? AppColors.error
                      : (isActive || char.isNotEmpty)
                          ? AppColors.brandBlue900
                          : AppColors.borderLight;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: char.isNotEmpty || isActive
                              ? AppColors.surfaceWhite
                              : AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: borderColor,
                            width: isActive ? 2 : 1.5,
                          ),
                        ),
                        child: Text(
                          char,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Opacity(
              opacity: 0.0,
              child: TextField(
                key: const Key('otp_pinput'),
                controller: widget.controller,
                focusNode: widget.focusNode,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: widget.onChanged,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
