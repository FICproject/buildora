import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/entities/delivery_history_entities.dart';
import '../providers/history_providers.dart';
import '../widgets/history_summary_card.dart';
import '../widgets/history_timeline_widget.dart';

/// Phase 10 Read-Only Delivery History Detail Screen (`RoutePaths.historyDetail`).
/// Never initiates GPS streaming or mutates closed delivery records.
class DeliveryHistoryDetailScreen extends ConsumerStatefulWidget {
  final String historyId;

  const DeliveryHistoryDetailScreen({
    super.key,
    required this.historyId,
  });

  @override
  ConsumerState<DeliveryHistoryDetailScreen> createState() =>
      _DeliveryHistoryDetailScreenState();
}

class _DeliveryHistoryDetailScreenState
    extends ConsumerState<DeliveryHistoryDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(historyControllerProvider.notifier).loadDetail(widget.historyId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(historyControllerProvider);
    final controller = ref.read(historyControllerProvider.notifier);
    final detail = state.selectedDetail != null &&
            (state.selectedDetail!.vendorOrderId == widget.historyId ||
                state.selectedDetail!.shipmentId == widget.historyId)
        ? state.selectedDetail
        : null;

    return AppScaffold(
      appBar: AppHeader(
        title: detail != null ? '#${detail.orderNumber}' : 'Delivery Record',
        actions: [
          IconButton(
            key: const Key('history_detail_refresh_btn'),
            tooltip: 'Refresh Record',
            onPressed: state.isLoadingDetail
                ? null
                : () => controller.loadDetail(widget.historyId),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoadingDetail && detail == null) {
            return const AppLoadingIndicator(
              message: 'Loading archived delivery record...',
            );
          }

          if (detail == null) {
            return AppErrorView(
              title: 'History Record Unavailable',
              message: state.detailErrorMessage ??
                  'Unable to load this delivery history record.',
              retryLabel: 'Retry',
              onRetry: () => controller.loadDetail(widget.historyId),
            );
          }

          final (badgeLabel, badgeTone) =
              categoryBadgeMeta(detail.historyCategory);

          return RefreshIndicator(
            onRefresh: () => controller.loadDetail(widget.historyId),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ResponsivePadding(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.detailErrorMessage != null) ...[
                      AppCard(
                        backgroundColor: AppColors.errorBg,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Text(
                          state.detailErrorMessage!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.error,
                                  ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _ReadOnlyArchiveBanner(
                      categoryLabel: badgeLabel,
                      tone: badgeTone,
                      orderNumber: detail.orderNumber,
                      vendorOrderId: detail.vendorOrderId,
                      shipmentId: detail.shipmentId,
                      vendorName: detail.vendorName,
                      isMultiVendorSplit: detail.isMultiVendorSplit,
                      eventTimestamp: detail.eventTimestamp,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (detail.cancellation != null ||
                        detail.failure != null ||
                        detail.rejection != null ||
                        detail.expiry != null) ...[
                      _OutcomeDetailCard(item: detail),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _LocationsAndRouteCard(item: detail),
                    const SizedBox(height: AppSpacing.md),
                    if (detail.pod != null) ...[
                      _PodSummaryCard(
                          pod: detail.pod!, delivery: detail.delivery),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _OrderCargoCard(item: detail),
                    const SizedBox(height: AppSpacing.md),
                    _FinancialAndMetricsCard(metrics: detail.metrics),
                    const SizedBox(height: AppSpacing.md),
                    if (detail.pickupIssues.isNotEmpty ||
                        detail.tickets.isNotEmpty) ...[
                      _IncidentsCard(item: detail),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeader(
                            title: 'Status Timeline',
                            subtitle: 'Recorded backend lifecycle events',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          HistoryTimelineWidget(events: detail.timeline),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReadOnlyArchiveBanner extends StatelessWidget {
  final String categoryLabel;
  final AppStatusTone tone;
  final String orderNumber;
  final String vendorOrderId;
  final String? shipmentId;
  final String vendorName;
  final bool isMultiVendorSplit;
  final DateTime? eventTimestamp;

  const _ReadOnlyArchiveBanner({
    required this.categoryLabel,
    required this.tone,
    required this.orderNumber,
    required this.vendorOrderId,
    this.shipmentId,
    required this.vendorName,
    required this.isMultiVendorSplit,
    this.eventTimestamp,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #$orderNumber',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vendorName,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusBadge(label: categoryLabel, tone: tone),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              const AppStatusBadge(
                label: 'Read-Only Archive',
                tone: AppStatusTone.info,
              ),
              if (isMultiVendorSplit)
                const AppStatusBadge(
                  label: 'Multi-Vendor Split',
                  tone: AppStatusTone.neutral,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _MetaRow(label: 'Vendor Order ID', value: vendorOrderId),
          if (shipmentId != null)
            _MetaRow(label: 'Shipment ID', value: shipmentId!),
          _MetaRow(
            label: 'Recorded At',
            value: formatHistoryTimestamp(eventTimestamp),
          ),
        ],
      ),
    );
  }
}

class _OutcomeDetailCard extends StatelessWidget {
  final DeliveryHistoryItem item;

  const _OutcomeDetailCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (item.cancellation != null) {
      final c = item.cancellation!;
      return AppCard(
        backgroundColor: AppColors.warningBg,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancelled by ${c.cancelledByLabel}',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.warning,
              ),
            ),
            const SizedBox(height: 4),
            Text(c.reason, style: textTheme.bodyMedium),
            if (c.cancelledAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Cancelled at ${formatHistoryTimestamp(c.cancelledAt)}',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (item.failure != null) {
      final f = item.failure!;
      return AppCard(
        backgroundColor: AppColors.errorBg,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Failed Delivery • ${f.categoryLabel}',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 4),
            Text(f.reason, style: textTheme.bodyMedium),
            const SizedBox(height: 6),
            if (f.ticketNumber != null)
              _MetaRow(label: 'Ticket Reference', value: f.ticketNumber!),
            if (f.failedAt != null)
              _MetaRow(
                label: 'Reported At',
                value: formatHistoryTimestamp(f.failedAt),
              ),
          ],
        ),
      );
    }

    if (item.rejection != null) {
      final r = item.rejection!;
      return AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rejected by Delivery Partner',
              style:
                  textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(r.reason, style: textTheme.bodyMedium),
            if (r.rejectedAt != null) ...[
              const SizedBox(height: 6),
              _MetaRow(
                label: 'Rejected At',
                value: formatHistoryTimestamp(r.rejectedAt),
              ),
            ],
          ],
        ),
      );
    }

    final e = item.expiry!;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dispatch Offer Expired',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          if (e.offeredAt != null)
            _MetaRow(
              label: 'Offered At',
              value: formatHistoryTimestamp(e.offeredAt),
            ),
          if (e.expiredAt != null)
            _MetaRow(
              label: 'Expired At',
              value: formatHistoryTimestamp(e.expiredAt),
            ),
        ],
      ),
    );
  }
}

class _LocationsAndRouteCard extends StatelessWidget {
  final DeliveryHistoryItem item;

  const _LocationsAndRouteCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Pickup & Delivery Locations'),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Vendor Pickup',
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.brandBlue900,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.pickup.warehouseName,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(item.pickup.address, style: textTheme.bodySmall),
          if (item.pickup.pickedUpAt != null)
            _MetaRow(
              label: 'Picked Up At',
              value: formatHistoryTimestamp(item.pickup.pickedUpAt),
            ),
          if (item.pickup.hasCoordinates)
            _MetaRow(
              label: 'Pickup Coords',
              value:
                  '${item.pickup.latitude!.toStringAsFixed(4)}, ${item.pickup.longitude!.toStringAsFixed(4)}',
            ),
          const Divider(height: AppSpacing.lg),
          Text(
            'Customer Delivery',
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.brandOrange500,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.delivery.address,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (item.delivery.recipientName != null)
            _MetaRow(label: 'Recipient', value: item.delivery.recipientName!),
          if (item.delivery.maskedPhone != null)
            _MetaRow(
                label: 'Customer Contact', value: item.delivery.maskedPhone!),
          if (item.delivery.deliveredAt != null)
            _MetaRow(
              label: 'Delivered At',
              value: formatHistoryTimestamp(item.delivery.deliveredAt),
            ),
          if (item.delivery.hasCoordinates)
            _MetaRow(
              label: 'Drop Coords',
              value:
                  '${item.delivery.latitude!.toStringAsFixed(4)}, ${item.delivery.longitude!.toStringAsFixed(4)}',
            ),
        ],
      ),
    );
  }
}

class _PodSummaryCard extends StatelessWidget {
  final HistoryPodSummary pod;
  final HistoryDeliverySummary delivery;

  const _PodSummaryCard({required this.pod, required this.delivery});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Proof of Delivery & Verification'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              AppStatusBadge(
                label: pod.otpVerified
                    ? 'Customer OTP Verified'
                    : (pod.otpRequired
                        ? 'OTP Not Verified'
                        : 'OTP Not Required'),
                tone: pod.otpVerified
                    ? AppStatusTone.success
                    : AppStatusTone.neutral,
              ),
              if (pod.proofOfDeliveryUrl != null)
                const AppStatusBadge(
                  label: 'POD Photo Recorded',
                  tone: AppStatusTone.info,
                ),
              if (pod.hasSignature)
                const AppStatusBadge(
                  label: 'Signature Captured',
                  tone: AppStatusTone.info,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (pod.otpVerifiedAt != null)
            _MetaRow(
              label: 'OTP Verified At',
              value: formatHistoryTimestamp(pod.otpVerifiedAt),
            ),
          if (delivery.recipientName != null)
            _MetaRow(label: 'Received By', value: delivery.recipientName!),
          if (pod.deliveryRemarks != null)
            _MetaRow(label: 'Delivery Notes', value: pod.deliveryRemarks!),
        ],
      ),
    );
  }
}

class _OrderCargoCard extends StatelessWidget {
  final DeliveryHistoryItem item;

  const _OrderCargoCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Order Items & Packing'),
          const SizedBox(height: AppSpacing.sm),
          if (item.items.isNotEmpty)
            ...item.items.map(
              (it) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        it.variantName != null
                            ? '${it.name} (${it.variantName})'
                            : it.name,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'x${it.quantity} ${it.unit}',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Text(item.productSummary, style: textTheme.bodyMedium),
          const Divider(height: AppSpacing.lg),
          _MetaRow(label: 'Packages', value: '${item.packageCount}'),
          if (item.totalWeightKg != null)
            _MetaRow(
              label: 'Total Weight',
              value: '${item.totalWeightKg!.toStringAsFixed(1)} kg',
            ),
          if (item.packing?.dimensions != null)
            _MetaRow(label: 'Dimensions', value: item.packing!.dimensions!),
          if (item.packing?.fragileHandling == true)
            const _MetaRow(
                label: 'Handling', value: 'Fragile Handling Required'),
        ],
      ),
    );
  }
}

class _FinancialAndMetricsCard extends StatelessWidget {
  final HistoryMetricsInfo metrics;

  const _FinancialAndMetricsCard({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Trip Payout & Distance'),
          const SizedBox(height: AppSpacing.sm),
          if (metrics.partnerEarningConfigured &&
              metrics.partnerEarning != null)
            _MetaRow(
              label: 'Trip Earning',
              value: '₹${metrics.partnerEarning!.toStringAsFixed(2)}',
            )
          else
            Text(
              metrics.unavailableReason ??
                  'Earnings & settlement ledger will be enabled in Phase 11.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          if (metrics.distanceKm != null)
            _MetaRow(
              label: 'Recorded Distance',
              value: '${metrics.distanceKm!.toStringAsFixed(1)} km',
            ),
        ],
      ),
    );
  }
}

class _IncidentsCard extends StatelessWidget {
  final DeliveryHistoryItem item;

  const _IncidentsCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Recorded Issues & Support Tickets'),
          const SizedBox(height: AppSpacing.sm),
          ...item.pickupIssues.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${p.ticketNumber} (${p.category}): ${p.description}',
                style: textTheme.bodySmall,
              ),
            ),
          ),
          ...item.tickets.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${t.ticketNumber} [${t.status}]: ${t.description}',
                style: textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
