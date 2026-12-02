import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/profile_security_entities.dart';
import '../providers/profile_providers.dart';

/// Verified Dual-OTP Registered Mobile Number Change Screen (`RouteNames.changePhone`).
/// Mirrors Customer Web `ChangePhoneNumberModal` + `/customer/phone-change/*` backend flow.
class ChangePhoneScreen extends ConsumerStatefulWidget {
  const ChangePhoneScreen({super.key});

  @override
  ConsumerState<ChangePhoneScreen> createState() => _ChangePhoneScreenState();
}

class _ChangePhoneScreenState extends ConsumerState<ChangePhoneScreen> {
  final _newPhoneCtrl = TextEditingController();
  final _oldOtpCtrl = TextEditingController();
  final _newOtpCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(customerProfileProvider).profile == null) {
        ref.read(customerProfileProvider.notifier).loadProfile();
      }
      ref.read(phoneChangeProvider.notifier).loadAuditLogs();
    });
  }

  @override
  void dispose() {
    _newPhoneCtrl.dispose();
    _oldOtpCtrl.dispose();
    _newOtpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(customerProfileProvider);
    final pcState = ref.watch(phoneChangeProvider);
    final pcNotifier = ref.read(phoneChangeProvider.notifier);
    final currentPhone = profileState.profile?.phone ?? '';

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          pcNotifier.resetSession();
        }
      },
      child: Scaffold(
        key: const Key('change_phone_screen_root'),
        appBar: AppBar(title: const Text('Change Registered Mobile')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: ResponsiveContainer(
              maxWidth: 600,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outline),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.phonelink_lock_rounded,
                                color: AppColors.brandBlue900),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Dual-OTP Security Verification',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            StatusBadge(
                              label: _stepBadge(pcState.step),
                              tone: pcState.step == PhoneChangeStep.completed
                                  ? StatusBadgeTone.success
                                  : StatusBadgeTone.info,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (pcState.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.errorBg,
                              borderRadius: AppRadius.mdAll,
                              border: Border.all(
                                  color:
                                      AppColors.error.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              pcState.errorMessage!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        _buildStepContent(
                          context,
                          currentPhone: currentPhone,
                          pcState: pcState,
                          pcNotifier: pcNotifier,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'Recent Mobile Change Security Logs',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (pcState.isLoadingLogs)
                    const LinearProgressIndicator()
                  else if (pcState.auditLogs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(
                            color: Theme.of(context).colorScheme.outline),
                      ),
                      child: Text(
                        'No mobile number changes recorded for this session.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  else
                    for (final log in pcState.auditLogs) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(
                              color: Theme.of(context).colorScheme.outline),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified_user_outlined,
                                color: AppColors.actionGreen, size: 18),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${log.oldPhoneMasked} → ${log.newPhoneMasked}',
                                    style:
                                        Theme.of(context).textTheme.labelLarge,
                                  ),
                                  Text(
                                    log.timestamp,
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge.fromStatus(log.status),
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _stepBadge(PhoneChangeStep step) => switch (step) {
        PhoneChangeStep.enterNew => 'STEP 1 OF 4',
        PhoneChangeStep.verifyOld => 'STEP 2 OF 4',
        PhoneChangeStep.verifyNew => 'STEP 3 OF 4',
        PhoneChangeStep.confirm => 'STEP 4 OF 4',
        PhoneChangeStep.completed => 'UPDATED',
      };

  Widget _buildStepContent(
    BuildContext context, {
    required String currentPhone,
    required PhoneChangeState pcState,
    required PhoneChangeNotifier pcNotifier,
  }) {
    switch (pcState.step) {
      case PhoneChangeStep.enterNew:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Current Registered Number: ${currentPhone.isNotEmpty ? '+91 $currentPhone' : 'Loaded from session'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraTextField(
              fieldKey: const Key('phone_change_new_phone_field'),
              label: 'New 10-Digit Mobile Number',
              hint: 'e.g. 9876501234',
              controller: _newPhoneCtrl,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: AppSpacing.lg),
            BuildoraPrimaryButton(
              key: const Key('phone_change_initiate_btn'),
              label: 'Continue & Send OTP',
              isLoading: pcState.isBusy,
              onPressed: () async {
                await pcNotifier.initiate(
                  newPhone: _newPhoneCtrl.text,
                  currentPhone: currentPhone,
                );
              },
            ),
          ],
        );

      case PhoneChangeStep.verifyOld:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Verify Current Number (+91 ${pcState.maskedOldPhone})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Enter the security OTP sent to your currently registered mobile number.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (pcState.devOtpHint != null) ...[
              const SizedBox(height: 6),
              StatusBadge(
                label: 'Demo OTP: ${pcState.devOtpHint}',
                tone: StatusBadgeTone.warning,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            BuildoraTextField(
              fieldKey: const Key('phone_change_old_otp_field'),
              label: 'Current Mobile OTP',
              controller: _oldOtpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              key: const Key('phone_change_verify_old_btn'),
              label: 'Verify Current Number',
              isLoading: pcState.isBusy,
              onPressed: () => pcNotifier.verifyOldOtp(_oldOtpCtrl.text),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: pcState.cooldownSeconds > 0 || pcState.isBusy
                      ? null
                      : () => pcNotifier.resendOtp('OLD'),
                  child: Text(pcState.cooldownSeconds > 0
                      ? 'Resend in ${pcState.cooldownSeconds}s'
                      : 'Resend OTP'),
                ),
                TextButton(
                  onPressed: () => pcNotifier.resetSession(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        );

      case PhoneChangeStep.verifyNew:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Verify New Number (+91 ${pcState.maskedNewPhone})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Enter the security OTP sent to your proposed new mobile number.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (pcState.devOtpHint != null) ...[
              const SizedBox(height: 6),
              StatusBadge(
                label: 'Demo OTP: ${pcState.devOtpHint}',
                tone: StatusBadgeTone.warning,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            BuildoraTextField(
              fieldKey: const Key('phone_change_new_otp_field'),
              label: 'New Mobile OTP',
              controller: _newOtpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              key: const Key('phone_change_verify_new_btn'),
              label: 'Verify New Number',
              isLoading: pcState.isBusy,
              onPressed: () => pcNotifier.verifyNewOtp(_newOtpCtrl.text),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: pcState.cooldownSeconds > 0 || pcState.isBusy
                      ? null
                      : () => pcNotifier.resendOtp('NEW'),
                  child: Text(pcState.cooldownSeconds > 0
                      ? 'Resend in ${pcState.cooldownSeconds}s'
                      : 'Resend OTP'),
                ),
                TextButton(
                  onPressed: () => pcNotifier.resetSession(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        );

      case PhoneChangeStep.confirm:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Both Mobile Numbers Verified',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Confirm switching your registered BUILDORA 60 number from +91 ${pcState.maskedOldPhone} to +91 ${pcState.maskedNewPhone}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            BuildoraPrimaryButton(
              key: const Key('phone_change_confirm_btn'),
              label: 'Confirm Mobile Number Update',
              isLoading: pcState.isBusy,
              onPressed: () async {
                final ok = await pcNotifier.confirmChange();
                if (!context.mounted) return;
                if (ok) {
                  BuildoraFeedback.showSnackbar(
                    context,
                    message: 'Registered mobile number updated.',
                    tone: BuildoraFeedbackTone.success,
                  );
                }
              },
            ),
          ],
        );

      case PhoneChangeStep.completed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.actionGreen, size: 52),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Mobile Number Updated',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Your account is now registered to +91 ${pcState.newPhone}.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            BuildoraPrimaryButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
    }
  }
}
