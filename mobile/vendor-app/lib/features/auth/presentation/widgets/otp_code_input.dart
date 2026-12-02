import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';

/// Reusable 6-digit OTP input with paste support, masked target label,
/// backend cooldown timer, and optional server-issued dev hint display.
class OtpCodeInput extends StatelessWidget {
  const OtpCodeInput({
    super.key,
    required this.controller,
    required this.label,
    this.maskedRecipient,
    this.errorText,
    this.cooldownSeconds = 0,
    this.isSending = false,
    this.devOtpHint,
    this.enabled = true,
    this.onResend,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? maskedRecipient;
  final String? errorText;
  final int cooldownSeconds;
  final bool isSending;
  final String? devOtpHint;
  final bool enabled;
  final VoidCallback? onResend;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.labelLarge.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            if (onResend != null)
              TextButton(
                onPressed: (!enabled || isSending || cooldownSeconds > 0)
                    ? null
                    : onResend,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  minimumSize: const Size(0, 36),
                ),
                child: Text(
                  cooldownSeconds > 0
                      ? 'Resend in ${cooldownSeconds}s'
                      : isSending
                          ? 'Sending...'
                          : 'Resend OTP',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: (!enabled || isSending || cooldownSeconds > 0)
                        ? AppColors.textMuted
                        : AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
        if (maskedRecipient != null && maskedRecipient!.isNotEmpty) ...<Widget>[
          Text(
            'Enter the 6-digit code sent to $maskedRecipient',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (devOtpHint != null && devOtpHint!.isNotEmpty) ...<Widget>[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: AppColors.gold),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Dev OTP: $devOtpHint',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                InkWell(
                  onTap: () {
                    controller.text = devOtpHint!;
                    onChanged?.call(devOtpHint!);
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'Auto-fill',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.number,
          autofillHints: const <String>[AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 8,
          ),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: '• • • • • •',
            hintStyle: const TextStyle(letterSpacing: 6),
            prefixIcon: const Icon(Icons.key_rounded, size: 18),
            errorText: errorText,
          ),
        ),
      ],
    );
  }
}
