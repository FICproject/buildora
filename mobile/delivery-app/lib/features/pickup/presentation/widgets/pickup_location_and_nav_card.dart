import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class PickupLocationAndNavCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final bool isMarkingArrival;
  final VoidCallback onNavigate;
  final VoidCallback onMarkArrived;
  final VoidCallback? onCallVendor;

  const PickupLocationAndNavCard({
    super.key,
    required this.assignment,
    required this.isMarkingArrival,
    required this.onNavigate,
    required this.onMarkArrived,
    this.onCallVendor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pk = assignment.pickup;
    final arrivedAt = pk.arrivedAtPickupAt;
    final canArrive = !assignment.isPickedUp &&
        assignment.requestStatus != DeliveryRequestStatus.cancelled;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Vendor Dispatch Location',
            subtitle: assignment.vendorName,
            trailing: AppStatusBadge(
              label: pk.hasValidCoordinates ? 'GPS Pin Ready' : 'Address Route',
              tone: pk.hasValidCoordinates
                  ? AppStatusTone.success
                  : AppStatusTone.neutral,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warehouse_outlined,
                  size: 20, color: AppColors.brandBlue900),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pk.warehouseName,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pk.address.isNotEmpty ? pk.address : pk.area,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (!pk.hasValidCoordinates) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Warehouse coordinates unavailable — external navigation opens using the dispatch address.',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      Text(
                        'Coordinates: ${pk.latitude!.toStringAsFixed(4)}, ${pk.longitude!.toStringAsFixed(4)}',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.safetyGreenDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (pk.contactPerson != null || pk.contactPhone != null) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Icon(Icons.call_outlined,
                    size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [pk.contactPerson, pk.contactPhone]
                        .whereType<String>()
                        .where((s) => s.isNotEmpty)
                        .join(' • '),
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (pk.contactPhone != null &&
                    !pk.contactMasked &&
                    onCallVendor != null)
                  TextButton(
                    key: const Key('pickup_call_vendor_btn'),
                    onPressed: onCallVendor,
                    child: const Text('Call'),
                  ),
              ],
            ),
          ],
          if (pk.instructions != null && pk.instructions!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Pickup Instructions: ${pk.instructions!}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final navBtn = AppButton(
                key: const Key('pickup_navigate_btn'),
                label: 'Navigate to Pickup',
                variant: AppButtonVariant.outlined,
                leadingIcon: Icons.directions_outlined,
                onPressed: onNavigate,
              );
              final arriveBtn = AppButton(
                key: const Key('pickup_arrived_btn'),
                label: arrivedAt != null
                    ? 'Arrived Confirmed'
                    : 'Arrived at Pickup',
                variant: arrivedAt != null
                    ? AppButtonVariant.safety
                    : AppButtonVariant.secondary,
                leadingIcon: arrivedAt != null
                    ? Icons.check_circle_outline
                    : Icons.location_on_outlined,
                isLoading: isMarkingArrival,
                onPressed: (!canArrive || arrivedAt != null || isMarkingArrival)
                    ? null
                    : onMarkArrived,
              );

              if (constraints.maxWidth < 310) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    navBtn,
                    const SizedBox(height: AppSpacing.sm),
                    arriveBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: navBtn),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: arriveBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
