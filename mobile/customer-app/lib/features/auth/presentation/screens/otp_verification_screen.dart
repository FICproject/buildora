import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_widgets.dart';

/// 4-digit OTP Verification screen backed by `/api/v1/auth/verify-otp`
/// and `/api/v1/auth/request-otp` resend cooldown enforcement.
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  static const int _otpLength = 4;

  late final List<TextEditingController> _digitControllers;
  late final List<FocusNode> _digitFocusNodes;
  int _focusedIndex = 0;

  @override
  void initState() {
    super.initState();
    _digitControllers =
        List.generate(_otpLength, (_) => TextEditingController());
    _digitFocusNodes = List.generate(_otpLength, (idx) {
      final node = FocusNode();
      node.addListener(() {
        if (node.hasFocus && mounted) {
          setState(() => _focusedIndex = idx);
        }
      });
      return node;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final draft = ref.read(authDraftProvider);
      if (draft.phoneDigits.isEmpty) {
        context.go(RouteNames.login);
        return;
      }
      _digitFocusNodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final c in _digitControllers) {
      c.dispose();
    }
    for (final f in _digitFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncProviderOtpFromBoxes() {
    final code = _digitControllers.map((c) => c.text).join();
    ref.read(otpVerificationProvider.notifier).updateOtp(code);
  }

  void _applyFullOtp(String rawDigits) {
    final clean = rawDigits.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return;
    final clipped =
        clean.length > _otpLength ? clean.substring(0, _otpLength) : clean;
    for (var i = 0; i < _otpLength; i++) {
      _digitControllers[i].text = i < clipped.length ? clipped[i] : '';
    }
    final nextFocus =
        clipped.length >= _otpLength ? _otpLength - 1 : clipped.length;
    _digitFocusNodes[nextFocus].requestFocus();
    _syncProviderOtpFromBoxes();
  }

  void _handleDigitChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // Full OTP pasted or filled via Android SMS autofill
      _applyFullOtp(digits);
      return;
    }

    if (digits.isEmpty) {
      _digitControllers[index].clear();
      _syncProviderOtpFromBoxes();
      if (index > 0) {
        _digitFocusNodes[index - 1].requestFocus();
      }
      return;
    }

    _digitControllers[index].text = digits;
    _digitControllers[index].selection =
        const TextSelection.collapsed(offset: 1);
    _syncProviderOtpFromBoxes();

    if (index < _otpLength - 1) {
      _digitFocusNodes[index + 1].requestFocus();
    } else {
      _digitFocusNodes[index].unfocus();
    }
  }

  void _handleChangeMobileNumber() {
    ref.read(otpVerificationProvider.notifier).clearForNumberChange();
    for (final c in _digitControllers) {
      c.clear();
    }
    if (context.canPop()) {
      context.pop();
    } else {
      final isReg = ref.read(authDraftProvider).isRegistrationFlow;
      context.go(isReg ? RouteNames.register : RouteNames.login);
    }
  }

  Future<void> _handleVerify() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(otpVerificationProvider.notifier).verifyOtp();
    if (ok && mounted) {
      final mismatch = ref.read(otpVerificationProvider).nameMismatch;
      if (mismatch != null) {
        final shouldUpdate = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Confirm Profile Name'),
            content: Text(
              'Your account already has the saved name "${mismatch.existingName}". Would you like to keep it or update your profile to "${mismatch.submittedName}"?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Keep ${mismatch.existingName}'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text('Update to ${mismatch.submittedName}'),
              ),
            ],
          ),
        );
        if (shouldUpdate == true) {
          await ref
              .read(otpVerificationProvider.notifier)
              .confirmProfileNameUpdate(mismatch.submittedName);
        }
      } else {
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        await Future<void>.delayed(
          reduceMotion
              ? const Duration(milliseconds: 80)
              : const Duration(milliseconds: 650),
        );
      }
      if (!mounted) return;
      final dest = ref.read(authDraftProvider).redirectTo;
      ref.read(authDraftProvider.notifier).resetAll();
      ref.read(otpVerificationProvider.notifier).clearForNumberChange();
      if (dest != null && dest.startsWith('/') && dest != RouteNames.otp) {
        context.go(dest);
      } else {
        context.go(RouteNames.home);
      }
    }
  }

  Future<void> _handleResend() async {
    for (final c in _digitControllers) {
      c.clear();
    }
    _digitFocusNodes.first.requestFocus();
    await ref.read(otpVerificationProvider.notifier).resendOtp();
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(authDraftProvider);
    final otpState = ref.watch(otpVerificationProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return AuthScreenShell(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: otpState.isVerifying ? null : _handleChangeMobileNumber,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthBrandHeader(
            title: 'Verify Your Mobile Number',
            subtitle: 'Enter the 4-digit OTP sent to ${draft.maskedMobile}',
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
              child: otpState.isVerified
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BuildoraSuccessCheckmark(size: 72),
                            SizedBox(height: AppSpacing.md),
                            Text(
                              'Verification Successful!',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: AppSpacing.xs),
                            Text(
                              'Loading your BUILDORA 60 experience...',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (otpState.successMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.successBg,
                              borderRadius: AppRadius.mdAll,
                              border: Border.all(
                                color: AppColors.actionGreen
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline_rounded,
                                  color: AppColors.actionGreen,
                                  size: 18,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    otpState.successMessage!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: AppColors.actionGreenDark,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        if (draft.devOtp != null) ...[
                          DevOtpBanner(
                            devOtp: draft.devOtp!,
                            onFillOtp: () => _applyFullOtp(draft.devOtp!),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // 4-Digit OTP Boxes wrapped in AutofillGroup for Android SMS autofill
                        AutofillGroup(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(_otpLength, (idx) {
                              final isFocused =
                                  _focusedIndex == idx && !otpState.isVerifying;
                              final hasDigit =
                                  _digitControllers[idx].text.isNotEmpty;
                              return AnimatedScale(
                                scale:
                                    (isFocused && !reduceMotion) ? 1.04 : 1.0,
                                duration: reduceMotion
                                    ? Duration.zero
                                    : BuildoraMotion.fast,
                                child: AnimatedContainer(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : BuildoraMotion.fast,
                                  width: 56,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    color: hasDigit
                                        ? AppColors.brandBlue50
                                            .withValues(alpha: 0.45)
                                        : AppColors.surfaceWhite,
                                    borderRadius: AppRadius.mdAll,
                                    border: Border.all(
                                      color: otpState.errorMessage != null
                                          ? AppColors.error
                                          : isFocused
                                              ? AppColors.brandBlue700
                                              : AppColors.borderStrong,
                                      width: isFocused ? 2 : 1.3,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Semantics(
                                    label: 'OTP digit ${idx + 1}',
                                    child: Focus(
                                      onKeyEvent: (node, event) {
                                        if (event is KeyDownEvent &&
                                            event.logicalKey ==
                                                LogicalKeyboardKey.backspace &&
                                            _digitControllers[idx]
                                                .text
                                                .isEmpty &&
                                            idx > 0) {
                                          _digitControllers[idx - 1].clear();
                                          _digitFocusNodes[idx - 1]
                                              .requestFocus();
                                          _syncProviderOtpFromBoxes();
                                          return KeyEventResult.handled;
                                        }
                                        return KeyEventResult.ignored;
                                      },
                                      child: TextField(
                                        key: Key('otp_box_$idx'),
                                        controller: _digitControllers[idx],
                                        focusNode: _digitFocusNodes[idx],
                                        enabled: !otpState.isVerifying,
                                        textAlign: TextAlign.center,
                                        keyboardType: TextInputType.number,
                                        autofillHints: idx == 0
                                            ? const [AutofillHints.oneTimeCode]
                                            : null,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(
                                            idx == 0 ? _otpLength : 1,
                                          ),
                                        ],
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.textPrimary,
                                        ),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                        onChanged: (val) =>
                                            _handleDigitChanged(idx, val),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),

                        if (otpState.errorMessage != null) ...[
                          const SizedBox(height: AppSpacing.lg),
                          AuthErrorBanner(
                            message: otpState.errorMessage!,
                            shakeKey: otpState.shakeKey,
                          ),
                        ],

                        const SizedBox(height: AppSpacing.xl),

                        BuildoraTapFeedback(
                          child: BuildoraPrimaryButton(
                            label: 'Verify OTP',
                            leadingIcon: Icons.key_rounded,
                            isLoading: otpState.isVerifying,
                            onPressed:
                                otpState.isVerifying ? null : _handleVerify,
                          ),
                        ),

                        const SizedBox(height: AppSpacing.lg),
                        const Divider(),
                        const SizedBox(height: AppSpacing.sm),

                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            TextButton(
                              onPressed: otpState.isVerifying
                                  ? null
                                  : _handleChangeMobileNumber,
                              child: const Text(
                                'Change Mobile Number',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            TextButton.icon(
                              onPressed:
                                  otpState.canResend ? _handleResend : null,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(
                                otpState.resendSecondsRemaining > 0
                                    ? 'Resend OTP (${otpState.resendSecondsRemaining}s)'
                                    : 'Resend OTP',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: otpState.canResend
                                      ? AppColors.brandBlue800
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
