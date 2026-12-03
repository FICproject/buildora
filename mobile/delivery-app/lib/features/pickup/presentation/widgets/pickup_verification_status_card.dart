import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class PickupVerificationStatusCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;

  const PickupVerificationStatusCard({
    super.key,
    required this.assignment,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final verify = assignment.pickupVerification;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'Pickup Verification Method',
            subtitle: 'Backend-configured handover checks',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _RuleChip(
                label: verify.otpRequired
                    ? 'Pickup OTP Required'
                    : 'Pickup OTP: Not Configured',
                active: verify.otpRequired,
              ),
              _RuleChip(
                label: verify.qrRequired
                    ? 'Pickup QR Required'
                    : 'Pickup QR: Not Configured',
                active: verify.qrRequired,
              ),
              _RuleChip(
                label: verify.geofenceConfigured
                    ? 'Geofence: ${verify.geofenceRadiusMeters ?? 0}m'
                    : 'Geofence: Not Configured',
                active: verify.geofenceConfigured,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            verify.note,
            style:
                textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          if (assignment.packing.fragileHandling ||
              (assignment.packing.loadingRequirements ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                [
                  if (assignment.packing.fragileHandling)
                    'FRAGILE LOAD: Handle with protective cushioning.',
                  if ((assignment.packing.loadingRequirements ?? '').isNotEmpty)
                    'Loading Note: ${assignment.packing.loadingRequirements!}',
                ].join('\n'),
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  final String label;
  final bool active;

  const _RuleChip({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.infoBg : AppColors.surfaceSubtle;
    final fg = active ? AppColors.brandBlue900 : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
