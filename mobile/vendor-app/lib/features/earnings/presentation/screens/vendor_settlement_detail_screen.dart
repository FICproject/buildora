import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/earnings_models.dart';
import '../providers/earnings_providers.dart';
import '../widgets/earnings_badges_and_dialogs.dart';

class VendorSettlementDetailScreen extends ConsumerStatefulWidget {
  const VendorSettlementDetailScreen({
    super.key,
    required this.settlementId,
  });

  final String settlementId;

  @override
  ConsumerState<VendorSettlementDetailScreen> createState() =>
      _VendorSettlementDetailScreenState();
}

class _VendorSettlementDetailScreenState
    extends ConsumerState<VendorSettlementDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(
              settlementDetailControllerProvider(widget.settlementId).notifier)
          .load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncSettlement = ref.watch(
      settlementDetailControllerProvider(widget.settlementId),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settlement Details'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh settlement status',
            onPressed: () => ref
                .read(
                  settlementDetailControllerProvider(widget.settlementId)
                      .notifier,
                )
                .load(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: asyncSettlement.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline_rounded,
                    size: 48, color: AppColors.danger),
                const SizedBox(height: AppSpacing.md),
                Text(err.toString(), textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () => ref
                      .read(
                        settlementDetailControllerProvider(widget.settlementId)
                            .notifier,
                      )
                      .load(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (stl) => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: <Widget>[
            _card(
              title: stl.settlementNumber,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(stl.displayPeriod, style: AppTextStyles.caption),
                    SettlementStatusBadge(status: stl.status),
                  ],
                ),
                const Divider(height: AppSpacing.md),
                _row('Settlement ID', stl.id),
                if ((stl.orderNumber ?? '').isNotEmpty)
                  _row('Related Order', '#${stl.orderNumber}'),
                _row('Orders Included', '${stl.orderCount}'),
                _row('Initiated At', _fmtDate(stl.createdAt)),
                if ((stl.paidAt ?? '').isNotEmpty)
                  _row('Processed At', _fmtDate(stl.paidAt!)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _card(
              title: 'Financial Summary',
              children: <Widget>[
                _row('Gross Sales', formatInr(stl.grossRevenue)),
                _row(
                  'Platform Commission',
                  '- ${formatInr(stl.platformCommission)}',
                ),
                _row('Tax / TDS Deductions',
                    '- ${formatInr(stl.taxDeductions)}'),
                if (stl.refundDeductions > 0)
                  _row(
                    'Refund Deductions',
                    '- ${formatInr(stl.refundDeductions)}',
                  ),
                const Divider(height: AppSpacing.md),
                _row('Net Payout', formatInr(stl.netPayable), bold: true),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _card(
              title: 'Payout Reference & Destination',
              children: <Widget>[
                _row('Payment Mode', stl.paymentMode ?? 'NEFT'),
                _row('UTR / Reference', stl.utr ?? 'Pending'),
                if (stl.maskedDestinationBank != null)
                  _row(
                    'Bank Account',
                    '${stl.maskedDestinationBank!.bankName} (${stl.maskedDestinationBank!.accountNumberMasked})',
                  ),
                if ((stl.settledBy ?? '').isNotEmpty)
                  _row('Processed By', stl.settledBy!),
                if ((stl.failureReason ?? '').isNotEmpty)
                  _row(
                    stl.status == SettlementStatusFilter.failed ||
                            stl.status == SettlementStatusFilter.reversed
                        ? 'Failure / Reversal Reason'
                        : 'Remarks',
                    stl.failureReason!,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 145, child: Text(k, style: AppTextStyles.caption)),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style:
                  bold ? AppTextStyles.titleMedium : AppTextStyles.labelMedium,
            ),
          ),
        ],
      ),
    );
  }

  String _fmtDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }
}
