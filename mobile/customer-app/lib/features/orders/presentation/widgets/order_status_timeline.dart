import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';

class _MilestoneSpec {
  final String key;
  final String title;
  final String subtitle;
  final int minRank;
  final List<String> matchStatuses;

  const _MilestoneSpec({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.minRank,
    required this.matchStatuses,
  });
}

/// Server-driven vertical lifecycle timeline.
/// Never shows future steps as completed and respects reduced-motion settings.
class OrderLifecycleTimeline extends StatefulWidget {
  final String currentStatus;
  final String paymentMethod;
  final String paymentStatus;
  final bool hasAssignedPartner;
  final List<OrderTimelineEntry> events;
  final String? cancellationReason;

  const OrderLifecycleTimeline({
    super.key,
    required this.currentStatus,
    required this.paymentMethod,
    required this.paymentStatus,
    this.hasAssignedPartner = false,
    this.events = const [],
    this.cancellationReason,
  });

  @override
  State<OrderLifecycleTimeline> createState() => _OrderLifecycleTimelineState();
}

class _OrderLifecycleTimelineState extends State<OrderLifecycleTimeline> {
  static final DateFormat _dtFmt = DateFormat('dd MMM, hh:mm a');
  bool _showFullHistory = false;

  static const List<_MilestoneSpec> _standardStages = [
    _MilestoneSpec(
      key: 'ORDER_PLACED',
      title: 'Order Placed',
      subtitle: 'Order received and inventory verified.',
      minRank: 0,
      matchStatuses: ['ORDER_PLACED', 'NEW', 'PAYMENT_PENDING'],
    ),
    _MilestoneSpec(
      key: 'PAYMENT_CONFIRMED',
      title: 'Payment Confirmed',
      subtitle: 'Online / wallet payment verified or COD confirmed.',
      minRank: 2,
      matchStatuses: ['PAYMENT_VERIFIED'],
    ),
    _MilestoneSpec(
      key: 'VENDOR_ACCEPTED',
      title: 'Vendor Accepted',
      subtitle: 'Supplier accepted material fulfilment.',
      minRank: 3,
      matchStatuses: ['VENDOR_ACCEPTED', 'ACCEPTED', 'PARTIALLY_ACCEPTED'],
    ),
    _MilestoneSpec(
      key: 'PREPARING',
      title: 'Preparing Your Order',
      subtitle: 'Picking, weighing & packing construction materials.',
      minRank: 4,
      matchStatuses: [
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PACKING_IN_PROGRESS',
        'PROCESSING',
        'PICKING',
        'PACKED',
      ],
    ),
    _MilestoneSpec(
      key: 'READY_FOR_PICKUP',
      title: 'Ready for Pickup',
      subtitle: 'Packed at supplier depot and ready for handover.',
      minRank: 5,
      matchStatuses: ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'],
    ),
    _MilestoneSpec(
      key: 'PARTNER_ASSIGNED',
      title: 'Delivery Partner Assigned',
      subtitle: 'Authorized vehicle & partner dispatched for pickup.',
      minRank: 6,
      matchStatuses: ['ASSIGNED'],
    ),
    _MilestoneSpec(
      key: 'PICKED_UP',
      title: 'Picked Up',
      subtitle: 'Materials loaded and departed pickup hub.',
      minRank: 7,
      matchStatuses: [
        'PICKED_UP',
        'DISPATCHED',
        'PARTIALLY_DISPATCHED',
        'IN_TRANSIT'
      ],
    ),
    _MilestoneSpec(
      key: 'OUT_FOR_DELIVERY',
      title: 'Out for Delivery',
      subtitle: 'On the way to your delivery site.',
      minRank: 9,
      matchStatuses: ['OUT_FOR_DELIVERY'],
    ),
    _MilestoneSpec(
      key: 'DELIVERED',
      title: 'Delivered',
      subtitle: 'Handed over & confirmed at destination.',
      minRank: 10,
      matchStatuses: ['DELIVERED', 'COMPLETED', 'PARTIALLY_DELIVERED'],
    ),
  ];

  int _statusRank(String raw) {
    final s = raw.trim().toUpperCase();
    return switch (s) {
      'ORDER_PLACED' || 'NEW' => 0,
      'PAYMENT_PENDING' => 1,
      'PAYMENT_VERIFIED' || 'CONFIRMED' => 2,
      'PARTIALLY_ACCEPTED' || 'VENDOR_ACCEPTED' || 'ACCEPTED' => 3,
      'PREPARING' ||
      'PICKING_IN_PROGRESS' ||
      'PACKING_IN_PROGRESS' ||
      'PROCESSING' ||
      'PICKING' ||
      'PACKED' =>
        4,
      'READY_FOR_PICKUP' || 'READY_FOR_DISPATCH' => 5,
      'ASSIGNED' => 6,
      'PARTIALLY_DISPATCHED' || 'PICKED_UP' || 'DISPATCHED' => 7,
      'IN_TRANSIT' => 8,
      'OUT_FOR_DELIVERY' => 9,
      'PARTIALLY_DELIVERED' || 'DELIVERED' || 'COMPLETED' => 10,
      _ => -1,
    };
  }

  bool _isSyntheticLegacyEvent(OrderTimelineEntry evt) {
    final st = evt.status.trim().toUpperCase();
    final title = evt.title.trim();
    return st == 'CONFIRMED' && title == 'Vendor Dispatch Allocation';
  }

  List<OrderTimelineEntry> get _effectiveEvents =>
      widget.events.where((e) => !_isSyntheticLegacyEvent(e)).toList();

  bool get _isExceptionTerminal {
    final s = widget.currentStatus.trim().toUpperCase();
    return const {
      'CANCELLED',
      'REJECTED',
      'FAILED',
      'FAILED_DELIVERY',
      'RETURN_REQUESTED',
      'RETURNED',
      'REFUND_PROCESSING',
      'REFUNDED',
    }.contains(s);
  }

  OrderTimelineEntry? _findMatchingEvent(_MilestoneSpec spec) {
    for (final evt in _effectiveEvents.reversed) {
      final st = evt.status.trim().toUpperCase();
      if (spec.matchStatuses.contains(st)) return evt;
      if (spec.key == 'PAYMENT_CONFIRMED' && st == 'CONFIRMED') return evt;
      if (spec.key == 'PARTNER_ASSIGNED' &&
          evt.title.toLowerCase().contains('partner')) {
        return evt;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final rawUpper = widget.currentStatus.trim().toUpperCase();

    // Compute highest actually reached rank from currentStatus & completed non-synthetic events only
    var highestRank = _statusRank(rawUpper);
    for (final evt in _effectiveEvents) {
      if (evt.completed) {
        final r = _statusRank(evt.status);
        if (r > highestRank) highestRank = r;
      }
    }
    if (highestRank < 0) highestRank = 0;

    final bool paymentConfirmed =
        widget.paymentStatus.toUpperCase() == 'PAID' ||
            widget.paymentMethod.toUpperCase() == 'COD' ||
            highestRank >= 2;

    return Container(
      key: const Key('order_lifecycle_timeline'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timeline_rounded,
                size: 20,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Order Fulfilment Timeline',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (widget.events.isNotEmpty)
                TextButton(
                  key: const Key('timeline_toggle_history_btn'),
                  onPressed: () =>
                      setState(() => _showFullHistory = !_showFullHistory),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _showFullHistory
                        ? 'Hide Event Log'
                        : 'Event Log (${widget.events.length})',
                  ),
                ),
            ],
          ),
          if (_isExceptionTerminal) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color:
                    rawUpper.contains('RETURN') || rawUpper.contains('REFUND')
                        ? AppColors.warningBg
                        : AppColors.errorBg,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color: (rawUpper.contains('RETURN') ||
                              rawUpper.contains('REFUND')
                          ? AppColors.warning
                          : AppColors.error)
                      .withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    rawUpper.contains('REFUND') || rawUpper.contains('RETURN')
                        ? Icons.assignment_return_outlined
                        : Icons.cancel_outlined,
                    color: rawUpper.contains('RETURN') ||
                            rawUpper.contains('REFUND')
                        ? AppColors.brandOrange700
                        : AppColors.error,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rawUpper.replaceAll('_', ' '),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: rawUpper.contains('RETURN') ||
                                            rawUpper.contains('REFUND')
                                        ? AppColors.brandOrange700
                                        : AppColors.error,
                                  ),
                        ),
                        if (widget.cancellationReason != null &&
                            widget.cancellationReason!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.cancellationReason!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < _standardStages.length; i++)
            _buildStageRow(
              context: context,
              spec: _standardStages[i],
              isLast: i == _standardStages.length - 1,
              highestRank: highestRank,
              paymentConfirmed: paymentConfirmed,
              reduceMotion: reduceMotion,
            ),
          if (_showFullHistory && widget.events.isNotEmpty) ...[
            const Divider(height: AppSpacing.xl),
            Text(
              'Verified Backend Event History',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final evt in widget.events.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.circle,
                      size: 8,
                      color: AppColors.brandBlue600,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            evt.title.isNotEmpty
                                ? evt.title
                                : evt.status.replaceAll('_', ' '),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (evt.description.isNotEmpty)
                            Text(
                              evt.description,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    if (evt.timestamp.isNotEmpty)
                      Text(
                        _formatTime(evt.timestamp),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildStageRow({
    required BuildContext context,
    required _MilestoneSpec spec,
    required bool isLast,
    required int highestRank,
    required bool paymentConfirmed,
    required bool reduceMotion,
  }) {
    final matchedEvent = _findMatchingEvent(spec);

    late bool isCompleted;
    late bool isCurrent;

    if (spec.key == 'PAYMENT_CONFIRMED') {
      isCompleted = paymentConfirmed && !_isExceptionTerminal;
      isCurrent =
          !paymentConfirmed && widget.paymentStatus.toUpperCase() == 'PENDING';
    } else if (spec.key == 'PARTNER_ASSIGNED') {
      // Strictly gate Delivery Partner Assigned behind Ready for Pickup (rank >= 5)
      isCompleted = highestRank >= 5 &&
          (widget.hasAssignedPartner || highestRank >= 6) &&
          !_isExceptionTerminal;
      isCurrent = highestRank == 5 && widget.hasAssignedPartner && !_isExceptionTerminal;
    } else if (_isExceptionTerminal) {
      // On cancelled/failed orders, only mark milestones genuinely present in history as reached
      isCompleted = matchedEvent != null && matchedEvent.completed;
      isCurrent = false;
    } else if (spec.key == 'DELIVERED') {
      isCompleted = highestRank >= 10;
      isCurrent = false;
    } else {
      final reachedPartnerGate = highestRank >= 5 &&
          (widget.hasAssignedPartner || highestRank >= 6);
      isCompleted = highestRank >= spec.minRank;
      isCurrent = (highestRank == spec.minRank &&
              !(spec.key == 'READY_FOR_PICKUP' && reachedPartnerGate)) ||
          (spec.key == 'PICKED_UP' && (highestRank == 7 || highestRank == 8));
    }

    final Color dotColor = isCurrent
        ? AppColors.brandBlue700
        : isCompleted
            ? AppColors.actionGreen
            : AppColors.borderStrong;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  width: isCurrent ? 20 : 18,
                  height: isCurrent ? 20 : 18,
                  decoration: BoxDecoration(
                    color: isCompleted || isCurrent
                        ? dotColor
                        : AppColors.surfaceWhite,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotColor,
                      width: 2,
                    ),
                  ),
                  child: isCompleted && !isCurrent
                      ? const Icon(Icons.check_rounded,
                          size: 12, color: Colors.white)
                      : isCurrent
                          ? const Icon(Icons.local_shipping_rounded,
                              size: 11, color: Colors.white)
                          : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: isCompleted
                          ? AppColors.actionGreen.withValues(alpha: 0.45)
                          : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spec.title,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: isCurrent
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: (isCompleted || isCurrent)
                                        ? AppColors.textPrimary
                                        : AppColors.textMuted,
                                  ),
                        ),
                      ),
                      if ((isCompleted || isCurrent) &&
                          matchedEvent != null &&
                          matchedEvent.timestamp.isNotEmpty)
                        Text(
                          _formatTime(matchedEvent.timestamp),
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (isCompleted || isCurrent) &&
                            matchedEvent != null &&
                            matchedEvent.description.isNotEmpty
                        ? matchedEvent.description
                        : spec.subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: (isCompleted || isCurrent)
                              ? AppColors.textSecondary
                              : AppColors.textMuted,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dtFmt.format(dt);
  }
}
