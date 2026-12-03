import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class CustomerOtpVerificationCard extends StatefulWidget {
  final DeliveryRequestEntity assignment;
  final String otpInput;
  final bool isVerifyingOtp;
  final ValueChanged<String> onOtpChanged;
  final VoidCallback onVerifyOtp;

  const CustomerOtpVerificationCard({
    super.key,
    required this.assignment,
    required this.otpInput,
    required this.isVerifyingOtp,
    required this.onOtpChanged,
    required this.onVerifyOtp,
  });

  @override
  State<CustomerOtpVerificationCard> createState() =>
      _CustomerOtpVerificationCardState();
}

class _CustomerOtpVerificationCardState
    extends State<CustomerOtpVerificationCard> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.otpInput);
  }

  @override
  void didUpdateWidget(covariant CustomerOtpVerificationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.otpInput != _controller.text &&
        widget.assignment.vendorOrderId != oldWidget.assignment.vendorOrderId) {
      _controller.text = widget.otpInput;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cap = widget.assignment.deliveryVerification;
    final readOnly = widget.assignment.isDelivered ||
        widget.assignment.isDeliveryFailed ||
        widget.assignment.requestStatus == DeliveryRequestStatus.cancelled;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Customer Delivery Verification',
            subtitle: cap.otpRequired
                ? 'Validated exclusively via backend server'
                : 'No delivery OTP required for this fulfilment',
            trailing: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs),
              child: AppStatusBadge(
                label: cap.otpVerified
                    ? 'OTP VERIFIED'
                    : cap.otpLocked
                        ? 'OTP LOCKED'
                        : 'OTP REQUIRED',
                tone: cap.otpVerified
                    ? AppStatusTone.success
                    : cap.otpLocked
                        ? AppStatusTone.error
                        : AppStatusTone.warning,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (cap.otpVerified)
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.safetyGreenDark,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '4-digit Customer Site Handover OTP verified by backend.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.safetyGreenDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (cap.otpLocked)
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: AppColors.error,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'OTP verification locked after ${cap.otpMaxAttempts} failed attempts. Report a Failed Delivery attempt to coordinate with Admin.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (cap.otpRequired) ...[
            Text(
              'Ask the customer or site engineer for the 4-digit OTP visible on their BUILDORA Order Tracking screen once Out for Delivery.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('delivery_otp_input'),
                    controller: _controller,
                    enabled: !readOnly && !widget.isVerifyingOtp,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: '4-Digit Handover OTP',
                      hintText: 'e.g. 4821',
                      counterText: '',
                    ),
                    onChanged: widget.onOtpChanged,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  key: const Key('delivery_verify_otp_btn'),
                  label: 'Verify OTP',
                  variant: AppButtonVariant.primary,
                  expand: false,
                  isLoading: widget.isVerifyingOtp,
                  onPressed: readOnly ||
                          widget.isVerifyingOtp ||
                          widget.otpInput.trim().length != 4
                      ? null
                      : widget.onVerifyOtp,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Verification attempts used: ${cap.otpAttemptsUsed} / ${cap.otpMaxAttempts}',
              style: textTheme.labelSmall?.copyWith(
                color: cap.otpAttemptsUsed > 0
                    ? AppColors.warning
                    : AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.qr_code_2_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    cap.qrSupported ? 'QR verification supported.' : cap.qrNote,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
