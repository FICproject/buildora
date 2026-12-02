import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../../../kyc/presentation/screens/kyc_status_screen.dart';

/// Account gate screen displayed when partner status is SUSPENDED, or embeds live
/// KYC Status Tracking for PENDING_VERIFICATION / REJECTED partners.
class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authSessionProvider);
    final authNotifier = ref.read(authSessionProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    if (auth.status != AuthStatus.suspended) {
      return AppScaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
          ),
          actions: [
            IconButton(
              key: const Key('account_status_logout_action'),
              tooltip: 'Logout',
              onPressed: auth.isBusy ? null : () => authNotifier.logout(),
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: const KycStatusScreen(embedMode: true),
      );
    }

    final isInactive = auth.accountStatus == 'INACTIVE';

    return AppScaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
        ),
        actions: [
          IconButton(
            key: const Key('account_status_logout_action'),
            tooltip: 'Logout',
            onPressed: auth.isBusy ? null : () => authNotifier.logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: ResponsivePadding(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color:
                          isInactive ? AppColors.warningBg : AppColors.errorBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isInactive
                          ? Icons.pause_circle_outline_rounded
                          : Icons.block_rounded,
                      size: 34,
                      color: isInactive ? AppColors.warning : AppColors.error,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: AppStatusBadge(
                    label: isInactive ? 'INACTIVE' : 'SUSPENDED',
                    tone: isInactive
                        ? AppStatusTone.warning
                        : AppStatusTone.error,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  isInactive ? 'Account Inactive' : 'Account Suspended',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isInactive
                      ? 'Your BUILDORA 60 Delivery Partner account is currently inactive. Operational availability and dispatch queues are disabled until reactivated.'
                      : 'Your BUILDORA 60 Delivery Partner access is currently suspended. Operational delivery queues are disabled until resolved with support.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (auth.statusReason != null &&
                    auth.statusReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(
                      'Reason: ${auth.statusReason}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  key: const Key('account_status_refresh_btn'),
                  label: 'Refresh Account Status',
                  isLoading: auth.isBusy,
                  leadingIcon: Icons.refresh_rounded,
                  onPressed:
                      auth.isBusy ? null : () => authNotifier.restoreSession(),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Contact Support',
                  variant: AppButtonVariant.outlined,
                  leadingIcon: Icons.support_agent_outlined,
                  onPressed: () => context.push(RoutePaths.support),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  key: const Key('account_status_logout_btn'),
                  label: 'Sign Out',
                  variant: AppButtonVariant.text,
                  onPressed: auth.isBusy ? null : () => authNotifier.logout(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
