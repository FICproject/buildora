import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/membership_entities.dart';
import '../providers/membership_providers.dart';

/// Bottom sheet coordinating server-priced Membership Purchase, Renewal, or Upgrade
/// through the shared Phase 10 Razorpay gateway flow.
class MembershipPurchaseSheet extends ConsumerWidget {
  final MembershipPlan plan;
  final String action;

  const MembershipPurchaseSheet({
    super.key,
    required this.plan,
    required this.action,
  });

  static Future<void> show(
    BuildContext context, {
    required MembershipPlan plan,
    required String action,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MembershipPurchaseSheet(plan: plan, action: action),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memState = ref.watch(membershipProvider);
    final phase = memState.purchasePhase;
    final payable = _displayAmount(plan, action);

    ref.listen<MembershipState>(membershipProvider, (prev, next) {
      if (!context.mounted) return;
      if (prev?.purchasePhase != next.purchasePhase &&
          next.purchasePhase == MembershipPurchasePhase.success) {
        BuildoraFeedback.showSnackbar(
          context,
          message: '${plan.name} membership is now active!',
          tone: BuildoraFeedbackTone.success,
        );
      }
    });

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_actionLabel(action)} ${plan.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: memState.isPurchaseBusy
                        ? null
                        : () {
                            ref
                                .read(membershipProvider.notifier)
                                .resetPurchaseFlow();
                            Navigator.of(context).pop();
                          },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(color: AppColors.brandBlue100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Server-Verified Total',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        Text(
                          NumberFormat.currency(
                                  locale: 'en_IN',
                                  symbol: '₹',
                                  decimalDigits: 0)
                              .format(payable),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: AppColors.brandBlue900,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Validity: ${plan.validityDays} days • Priority Razorpay Verification',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Note: Buildora Cash wallet balances are managed separately and are not altered by membership fees.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (phase == MembershipPurchasePhase.success) ...[
                _OutcomeBanner(
                  icon: Icons.verified_rounded,
                  color: AppColors.success,
                  bg: AppColors.successBg,
                  title: 'Membership Activated',
                  message: memState.purchaseOutcome?.membership?.expiresAt !=
                          null
                      ? 'Active until ${DateFormat('dd MMM yyyy').format(memState.purchaseOutcome!.membership!.expiresAt!.toLocal())}.'
                      : 'Your BUILDORA 60 membership benefits are now active.',
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraPrimaryButton(
                  label: 'Done',
                  onPressed: () {
                    ref.read(membershipProvider.notifier).resetPurchaseFlow();
                    Navigator.of(context).pop();
                  },
                ),
              ] else if (phase == MembershipPurchasePhase.pending) ...[
                _OutcomeBanner(
                  icon: Icons.hourglass_top_rounded,
                  color: AppColors.warning,
                  bg: AppColors.warningBg,
                  title: 'Payment Awaiting Confirmation',
                  message: memState.purchaseErrorMessage ??
                      'Your bank/UPI authorization is being verified by Razorpay.',
                ),
                const SizedBox(height: AppSpacing.md),
                if (memState.activeOrderSession != null)
                  BuildoraPrimaryButton(
                    label: memState.reconcilingTxId != null
                        ? 'Checking Status...'
                        : 'Refresh Status',
                    isLoading: memState.reconcilingTxId != null,
                    onPressed: () {
                      ref
                          .read(membershipProvider.notifier)
                          .reconcileTransaction(
                            memState.activeOrderSession!.transactionId,
                          );
                    },
                  ),
              ] else if (phase == MembershipPurchasePhase.failed ||
                  phase == MembershipPurchasePhase.configError) ...[
                _OutcomeBanner(
                  icon: Icons.error_outline_rounded,
                  color: AppColors.error,
                  bg: AppColors.errorBg,
                  title: phase == MembershipPurchasePhase.configError
                      ? 'Gateway Unavailable'
                      : 'Payment Not Completed',
                  message: memState.purchaseErrorMessage ??
                      'Unable to verify payment. No duplicate charge occurred.',
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraPrimaryButton(
                  label: 'Retry Razorpay Payment',
                  onPressed: () {
                    ref.read(membershipProvider.notifier).initiatePurchase(
                          planCode: plan.code,
                          action: action,
                        );
                  },
                ),
              ] else ...[
                BuildoraPrimaryButton(
                  key: const Key('membership_pay_now_btn'),
                  label: phase == MembershipPurchasePhase.creatingOrder
                      ? 'Preparing Razorpay Order...'
                      : phase == MembershipPurchasePhase.gatewayOpen
                          ? 'Opening Razorpay...'
                          : phase == MembershipPurchasePhase.verifying
                              ? 'Verifying Signature...'
                              : 'Pay ₹${payable.round()} with Razorpay',
                  isLoading: memState.isPurchaseBusy,
                  onPressed: memState.isPurchaseBusy
                      ? null
                      : () {
                          final isAuth =
                              ref.read(authFoundationProvider).isAuthenticated;
                          if (!isAuth) {
                            Navigator.of(context).pop();
                            context.push(
                              '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.membership)}',
                            );
                            return;
                          }
                          ref
                              .read(membershipProvider.notifier)
                              .initiatePurchase(
                                planCode: plan.code,
                                action: action,
                              );
                        },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  double _displayAmount(MembershipPlan plan, String action) {
    switch (action.toUpperCase()) {
      case 'UPGRADE':
        return plan.upgradePayableAmount ?? plan.effectivePayableAmount;
      case 'RENEWAL':
        return plan.renewalPrice;
      default:
        return plan.price;
    }
  }

  String _actionLabel(String action) {
    switch (action.toUpperCase()) {
      case 'UPGRADE':
        return 'Upgrade to';
      case 'RENEWAL':
        return 'Renew';
      default:
        return 'Join';
    }
  }
}

class _OutcomeBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final String title;
  final String message;

  const _OutcomeBanner({
    required this.icon,
    required this.color,
    required this.bg,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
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
