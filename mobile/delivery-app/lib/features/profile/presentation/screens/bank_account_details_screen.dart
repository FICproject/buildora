import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../earnings/presentation/widgets/masked_bank_account_card.dart';
import '../providers/profile_providers.dart';

/// Phase 13 Masked Bank Details Screen reusing Phase 11 & Phase 4 verification (`RoutePaths.profileBankAccount`).
class BankAccountDetailsScreen extends ConsumerStatefulWidget {
  const BankAccountDetailsScreen({super.key});

  @override
  ConsumerState<BankAccountDetailsScreen> createState() =>
      _BankAccountDetailsScreenState();
}

class _BankAccountDetailsScreenState
    extends ConsumerState<BankAccountDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(profileControllerProvider.notifier);
      if (ref.read(profileControllerProvider).snapshot == null) {
        ctrl.initialize();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final snap = state.snapshot;

    return AppScaffold(
      appBar: const AppHeader(title: 'Bank Account Details'),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading masked bank details...',
            );
          }
          if (snap == null) {
            return AppErrorView(
              title: 'Bank Details Unavailable',
              message: state.errorMessage ?? 'Unable to load payout account.',
              retryLabel: 'Retry',
              onRetry: () =>
                  ref.read(profileControllerProvider.notifier).initialize(),
            );
          }

          final bank = snap.bankDetails;
          return SingleChildScrollView(
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MaskedBankAccountCard(
                    bank: bank,
                    onManageInKyc: bank.canEditInKyc
                        ? () => GoRouter.maybeOf(context)?.push(RoutePaths.kyc)
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    backgroundColor: AppColors.surfaceSubtle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Payout & Security Policy'),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Account numbers are stored encrypted by backend and masked before delivery to mobile devices. Bank payouts and withdrawals remain pending backend tariff & RazorpayX settlement activation (Phase 11).',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!bank.canEditInKyc) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      key: const Key('bank_request_change_support_btn'),
                      label: 'Request Bank Change via Support',
                      variant: AppButtonVariant.outlined,
                      leadingIcon: Icons.support_agent_outlined,
                      onPressed: () => GoRouter.maybeOf(context)
                          ?.push(RoutePaths.createSupportTicket),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
