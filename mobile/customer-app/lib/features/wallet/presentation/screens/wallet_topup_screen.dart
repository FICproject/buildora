import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/wallet_entities.dart';
import '../providers/wallet_providers.dart';

/// Secure Razorpay-backed Buildora Cash Top-Up screen (`${RouteNames.wallet}/topup`).
/// Wallet balance is only credited after backend Razorpay HMAC & capture verification.
class WalletTopUpScreen extends ConsumerStatefulWidget {
  const WalletTopUpScreen({super.key});

  @override
  ConsumerState<WalletTopUpScreen> createState() => _WalletTopUpScreenState();
}

class _WalletTopUpScreenState extends ConsumerState<WalletTopUpScreen>
    with WidgetsBindingObserver {
  static const List<int> _quickAmounts = [500, 1000, 2500, 5000];
  final TextEditingController _amountController = TextEditingController(
    text: '1000',
  );
  String? _validationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(walletProvider.notifier);
      notifier.resetTopupState();
      if (!ref.read(walletProvider).hasInitialized) {
        notifier.loadWallet();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _amountController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(walletProvider.notifier).onAppResumed();
    }
  }

  void _selectQuickAmount(int amount) {
    setState(() {
      _amountController.text = amount.toString();
      _validationError = null;
    });
  }

  void _submitTopup() {
    final topup = ref.read(walletTopUpProvider);
    if (topup.isBusy) return;

    final parsed = double.tryParse(_amountController.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(
          () => _validationError = 'Enter a valid positive top-up amount.');
      return;
    }
    if (parsed < topup.minTopup || parsed > topup.maxTopup) {
      setState(
        () => _validationError =
            'Amount must be between ${AppConstants.formatInr(topup.minTopup)} and ${AppConstants.formatInr(topup.maxTopup)}.',
      );
      return;
    }
    setState(() => _validationError = null);
    ref.read(walletProvider.notifier).initiateTopup(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final balanceState = ref.watch(walletBalanceProvider);
    final topupState = ref.watch(walletTopUpProvider);
    final walletState = ref.watch(walletProvider);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Add Money to Wallet'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth =
                constraints.maxWidth >= 720 ? 640.0 : constraints.maxWidth;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxxl,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildBalanceHeader(
                          context, balanceState.availableBalance),
                      const SizedBox(height: AppSpacing.lg),
                      if (topupState.phase == WalletTopupPhase.success &&
                          topupState.outcome != null)
                        _buildSuccessCard(context, topupState.outcome!)
                      else if (topupState.isBusy)
                        _buildProcessingCard(context, topupState.phase)
                      else ...[
                        if (topupState.phase == WalletTopupPhase.pending ||
                            topupState.phase == WalletTopupPhase.failed ||
                            topupState.phase == WalletTopupPhase.cancelled ||
                            topupState.phase ==
                                WalletTopupPhase.configError) ...[
                          _buildOutcomeBanner(
                            context,
                            topupState,
                            walletState.activeTopupSession?.transactionId,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        _buildAmountSelectorCard(context, topupState),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBalanceHeader(BuildContext context, double balance) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.brandBlue50,
              borderRadius: AppRadius.mdAll,
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: AppColors.brandBlue900,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current Buildora Cash Balance',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                Text(
                  AppConstants.formatInr(balance),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountSelectorCard(
    BuildContext context,
    ({
      WalletTopupPhase phase,
      WalletTopupVerifyOutcome? outcome,
      String? errorMessage,
      bool isBusy,
      double minTopup,
      double maxTopup,
    }) topupState,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Enter Top-Up Amount',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const StatusBadge(
                label: 'RAZORPAY SECURE',
                tone: StatusBadgeTone.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Allowed range: ${AppConstants.formatInr(topupState.minTopup)} – ${AppConstants.formatInr(topupState.maxTopup)} per transaction.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          BuildoraTextField(
            key: const Key('wallet_topup_amount_field'),
            label: 'Amount (INR)',
            hint: 'Enter amount in ₹',
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            prefixIcon: const Icon(Icons.currency_rupee_rounded, size: 18),
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
          ),
          if (_validationError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _validationError!,
              key: const Key('wallet_topup_validation_error'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: _quickAmounts.map((amt) {
              final selected = _amountController.text.trim() == amt.toString();
              return ChoiceChip(
                key: Key('wallet_quick_amount_$amt'),
                label: Text('+${AppConstants.formatInr(amt)}'),
                selected: selected,
                onSelected: (_) => _selectQuickAmount(amt),
                selectedColor: AppColors.brandBlue900,
                backgroundColor: AppColors.surfaceSubtle,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          BuildoraButton(
            key: const Key('wallet_topup_proceed_btn'),
            label: 'Proceed with Razorpay',
            leadingIcon: Icons.lock_outline_rounded,
            variant: BuildoraButtonVariant.actionGreen,
            isLoading: topupState.isBusy,
            onPressed: topupState.isBusy ? null : _submitTopup,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Supports UPI, Cards & NetBanking via Razorpay. Balance updates only after server signature verification.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingCard(BuildContext context, WalletTopupPhase phase) {
    final label = switch (phase) {
      WalletTopupPhase.creatingOrder =>
        'Creating secure Razorpay top-up order...',
      WalletTopupPhase.gatewayOpen => 'Completing payment in Razorpay...',
      WalletTopupPhase.verifying =>
        'Verifying payment signature with Buildora server...',
      _ => 'Processing...',
    };

    return Container(
      key: const Key('wallet_topup_processing_card'),
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSpacing.lg),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Do not force close the app. Wallet credit is confirmed by the backend ledger.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessCard(
    BuildContext context,
    WalletTopupVerifyOutcome outcome,
  ) {
    return Container(
      key: const Key('wallet_topup_success_card'),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.success),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: AppRadius.xlAll,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 34,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Wallet Credited Successfully',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Updated Balance: ${AppConstants.formatInr(outcome.newBalance)}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.actionGreen,
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (outcome.walletCreditRef != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Credit Ref: ${outcome.walletCreditRef}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
          if (outcome.razorpayPaymentId != null) ...[
            const SizedBox(height: 2),
            Text(
              'Payment ID: ${outcome.razorpayPaymentId}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          BuildoraButton(
            label: 'Back to Wallet',
            variant: BuildoraButtonVariant.navy,
            onPressed: () {
              ref.read(walletProvider.notifier).resetTopupState();
              context.pop();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOutcomeBanner(
    BuildContext context,
    ({
      WalletTopupPhase phase,
      WalletTopupVerifyOutcome? outcome,
      String? errorMessage,
      bool isBusy,
      double minTopup,
      double maxTopup,
    }) topupState,
    String? activeTxId,
  ) {
    final isPending = topupState.phase == WalletTopupPhase.pending;
    final bg = isPending ? AppColors.warningBg : AppColors.errorBg;
    final fg = isPending ? AppColors.brandOrange700 : AppColors.error;

    return Container(
      key: const Key('wallet_topup_outcome_banner'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPending ? Icons.hourglass_top_rounded : Icons.error_outline,
                color: fg,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  isPending
                      ? 'Top-Up Pending Confirmation'
                      : topupState.phase == WalletTopupPhase.cancelled
                          ? 'Top-Up Cancelled'
                          : 'Top-Up Not Credited',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            topupState.errorMessage ??
                'Payment was not verified. Your wallet balance was not modified.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
          if (isPending && activeTxId != null) ...[
            const SizedBox(height: AppSpacing.sm),
            BuildoraButton(
              label: 'Refresh Status',
              height: 40,
              fullWidth: false,
              variant: BuildoraButtonVariant.outline,
              onPressed: () => ref
                  .read(walletProvider.notifier)
                  .reconcilePendingTopup(activeTxId),
            ),
          ],
        ],
      ),
    );
  }
}
