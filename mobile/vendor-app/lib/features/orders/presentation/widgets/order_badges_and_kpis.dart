import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/order_models.dart';

final NumberFormat _inrFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

String formatOrderInr(double amount) => _inrFmt.format(amount);

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({
    super.key,
    required this.bucket,
    this.isRejected = false,
    this.isCancelled = false,
    this.compact = false,
  });

  final OrderStatusBucket bucket;
  final bool isRejected;
  final bool isCancelled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final String label = isRejected
        ? 'Rejected'
        : isCancelled
            ? 'Cancelled'
            : bucket.label;

    final (Color fg, Color bg) = switch (bucket) {
      OrderStatusBucket.delivered => (AppColors.success, AppColors.successSoft),
      OrderStatusBucket.newOrders => (AppColors.warning, AppColors.warningSoft),
      OrderStatusBucket.rejected ||
      OrderStatusBucket.cancelled ||
      OrderStatusBucket.rejectedCancelled =>
        (AppColors.danger, AppColors.dangerSoft),
      OrderStatusBucket.readyForPickup ||
      OrderStatusBucket.pickedUp ||
      OrderStatusBucket.outForDelivery =>
        (AppColors.info, AppColors.infoSoft),
      OrderStatusBucket.accepted ||
      OrderStatusBucket.preparing ||
      OrderStatusBucket.all =>
        (AppColors.primary, AppColors.primarySoft),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: compact ? 11 : 12,
        ),
      ),
    );
  }
}

class PaymentStatusBadge extends StatelessWidget {
  const PaymentStatusBadge({
    super.key,
    required this.status,
    required this.method,
  });

  final OrderPaymentStatus status;
  final String method;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (status) {
      OrderPaymentStatus.paid || OrderPaymentStatus.authorized => (
          AppColors.success,
          AppColors.successSoft
        ),
      OrderPaymentStatus.failed => (AppColors.danger, AppColors.dangerSoft),
      OrderPaymentStatus.refunded ||
      OrderPaymentStatus.partiallyRefunded ||
      OrderPaymentStatus.refundInitiated =>
        (AppColors.info, AppColors.infoSoft),
      OrderPaymentStatus.pending || OrderPaymentStatus.all => (
          AppColors.warning,
          AppColors.warningSoft
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$method · ${status.label}',
        style: AppTextStyles.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

class OrderKpiGrid extends StatelessWidget {
  const OrderKpiGrid({
    super.key,
    required this.counts,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  final OrderSummaryCounts counts;
  final OrderStatusBucket selectedStatus;
  final ValueChanged<OrderStatusBucket> onSelectStatus;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _OrderKpiCard(
        title: 'Total Orders',
        value: '${counts.totalOrders}',
        color: AppColors.primary,
        bgColor: AppColors.primarySoft,
        icon: Icons.receipt_long_outlined,
        selected: selectedStatus == OrderStatusBucket.all,
        onTap: () => onSelectStatus(OrderStatusBucket.all),
      ),
      _OrderKpiCard(
        title: 'New / Pending',
        value: '${counts.newOrders}',
        color: AppColors.warning,
        bgColor: AppColors.warningSoft,
        icon: Icons.mark_email_unread_outlined,
        selected: selectedStatus == OrderStatusBucket.newOrders,
        onTap: () => onSelectStatus(OrderStatusBucket.newOrders),
      ),
      _OrderKpiCard(
        title: 'Accepted',
        value: '${counts.accepted}',
        color: AppColors.primary,
        bgColor: AppColors.primarySoft,
        icon: Icons.task_alt_rounded,
        selected: selectedStatus == OrderStatusBucket.accepted,
        onTap: () => onSelectStatus(OrderStatusBucket.accepted),
      ),
      _OrderKpiCard(
        title: 'Processing',
        value: '${counts.preparing}',
        color: AppColors.info,
        bgColor: AppColors.infoSoft,
        icon: Icons.inventory_2_outlined,
        selected: selectedStatus == OrderStatusBucket.preparing,
        onTap: () => onSelectStatus(OrderStatusBucket.preparing),
      ),
      _OrderKpiCard(
        title: 'Ready for Pickup',
        value: '${counts.readyForPickup}',
        color: AppColors.info,
        bgColor: AppColors.infoSoft,
        icon: Icons.local_shipping_outlined,
        selected: selectedStatus == OrderStatusBucket.readyForPickup,
        onTap: () => onSelectStatus(OrderStatusBucket.readyForPickup),
      ),
      _OrderKpiCard(
        title: 'Completed',
        value: '${counts.delivered}',
        color: AppColors.success,
        bgColor: AppColors.successSoft,
        icon: Icons.check_circle_outline_rounded,
        selected: selectedStatus == OrderStatusBucket.delivered,
        onTap: () => onSelectStatus(OrderStatusBucket.delivered),
      ),
      _OrderKpiCard(
        title: 'Rejected',
        value: '${counts.rejectedCount}',
        color: AppColors.danger,
        bgColor: AppColors.dangerSoft,
        icon: Icons.block_rounded,
        selected: selectedStatus == OrderStatusBucket.rejected,
        onTap: () => onSelectStatus(OrderStatusBucket.rejected),
      ),
      _OrderKpiCard(
        title: 'Cancelled',
        value: '${counts.cancelledCount}',
        color: AppColors.textSecondary,
        bgColor: AppColors.surfaceSubtle,
        icon: Icons.cancel_outlined,
        selected: selectedStatus == OrderStatusBucket.cancelled,
        onTap: () => onSelectStatus(OrderStatusBucket.cancelled),
      ),
    ];

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, idx) => cards[idx],
      ),
    );
  }
}

class _OrderKpiCard extends StatelessWidget {
  const _OrderKpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.bgColor,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String value;
  final Color color;
  final Color bgColor;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 132,
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: AppTextStyles.headlineMedium.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
