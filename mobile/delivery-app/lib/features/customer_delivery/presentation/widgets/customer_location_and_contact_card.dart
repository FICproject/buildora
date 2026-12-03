import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class CustomerLocationAndContactCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final bool isMarkingOutForDelivery;
  final VoidCallback onStartOutForDelivery;
  final VoidCallback onNavigate;
  final VoidCallback onCallCustomer;

  const CustomerLocationAndContactCard({
    super.key,
    required this.assignment,
    required this.isMarkingOutForDelivery,
    required this.onStartOutForDelivery,
    required this.onNavigate,
    required this.onCallCustomer,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final d = assignment.delivery;
    final packing = assignment.packing;
    final canCall = (d.contactPhone ?? '').trim().isNotEmpty;
    final isLockedTerminal = assignment.isDelivered ||
        assignment.isDeliveryFailed ||
        assignment.requestStatus == DeliveryRequestStatus.cancelled;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Customer Site & Handover Details',
            subtitle:
                'Multi-vendor split: ${assignment.vendorName} (${assignment.vendorOrderId})',
          ),
          const SizedBox(height: AppSpacing.sm),
          if ((d.contactName ?? '').trim().isNotEmpty) ...[
            _InfoRow(
              icon: Icons.person_outline_rounded,
              label: 'Recipient / Site Contact',
              value: d.contactName!,
            ),
            const SizedBox(height: 6),
          ],
          _InfoRow(
            icon: Icons.location_on_outlined,
            label: 'Customer Delivery Address',
            value: d.address.isNotEmpty ? d.address : d.area,
          ),
          if (d.hasValidCoordinates) ...[
            const SizedBox(height: 4),
            Text(
              'Verified site coordinates: ${d.latitude!.toStringAsFixed(4)}, ${d.longitude!.toStringAsFixed(4)}',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.safetyGreenDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'GPS coordinates not attached on order; navigation uses the formatted delivery address.',
              style: textTheme.labelSmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
          if ((d.instructions ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppColors.brandBlue600,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Delivery Instructions: ${d.instructions}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 6,
            children: [
              _BadgeInfo(
                icon: Icons.inventory_2_outlined,
                text:
                    '${packing.packageCount ?? assignment.items.length} package(s)',
              ),
              if (packing.totalWeightKg != null)
                _BadgeInfo(
                  icon: Icons.scale_outlined,
                  text: '${packing.totalWeightKg!.toStringAsFixed(1)} kg',
                ),
              if ((packing.dimensions ?? '').isNotEmpty)
                _BadgeInfo(
                  icon: Icons.straighten_outlined,
                  text: packing.dimensions!,
                ),
              if (assignment.metrics.distanceKm != null)
                _BadgeInfo(
                  icon: Icons.route_outlined,
                  text:
                      '${assignment.metrics.distanceKm!.toStringAsFixed(1)} km',
                ),
              if (assignment.metrics.estimatedMinutes != null)
                _BadgeInfo(
                  icon: Icons.schedule_outlined,
                  text: '~${assignment.metrics.estimatedMinutes} min',
                ),
            ],
          ),
          if (assignment.items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Items in This Fulfilment (${assignment.items.length})',
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.brandBlue900,
              ),
            ),
            const SizedBox(height: 4),
            ...assignment.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${item.quantity} ${item.unit}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (assignment.isPickedUp &&
                  !assignment.isOutForDelivery &&
                  !isLockedTerminal)
                AppButton(
                  key: const Key('delivery_start_ofd_btn'),
                  label: 'Start Out for Delivery',
                  variant: AppButtonVariant.primary,
                  leadingIcon: Icons.local_shipping_outlined,
                  expand: false,
                  isLoading: isMarkingOutForDelivery,
                  onPressed:
                      isMarkingOutForDelivery ? null : onStartOutForDelivery,
                ),
              AppButton(
                key: const Key('delivery_navigate_btn'),
                label: 'Navigate to Site',
                variant: AppButtonVariant.outlined,
                leadingIcon: Icons.directions_outlined,
                expand: false,
                onPressed: onNavigate,
              ),
              AppButton(
                key: const Key('delivery_call_customer_btn'),
                label: canCall
                    ? 'Call Customer (${d.maskedPhone ?? 'Verified'})'
                    : 'Contact Restricted',
                variant: AppButtonVariant.outlined,
                leadingIcon: Icons.call_outlined,
                expand: false,
                onPressed: canCall ? onCallCustomer : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.brandBlue600),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                value,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BadgeInfo extends StatelessWidget {
  final IconData icon;
  final String text;

  const _BadgeInfo({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.brandBlue700),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.brandBlue900,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
