import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class AvailabilityCard extends StatelessWidget {
  final DashboardAvailabilityState availability;
  final DeviceReadinessSnapshot readiness;
  final bool isToggling;
  final String? availabilityError;
  final String? availabilitySuccessMessage;
  final ValueChanged<bool> onToggleRequested;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  const AvailabilityCard({
    super.key,
    required this.availability,
    required this.readiness,
    required this.isToggling,
    this.availabilityError,
    this.availabilitySuccessMessage,
    required this.onToggleRequested,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isOnline = availability.isOnline;
    final isBusy = availability.status == PartnerAvailabilityStatus.busy;

    final statusColor = isBusy
        ? AppColors.brandOrange600
        : isOnline
            ? AppColors.safetyGreen
            : AppColors.textMuted;

    final badgeTone = isBusy
        ? AppStatusTone.warning
        : isOnline
            ? AppStatusTone.success
            : AppStatusTone.neutral;

    final description = isBusy
        ? 'You are on an active delivery. Going offline is locked until completion.'
        : isOnline
            ? 'You are Online and visible to dispatch for eligible construction loads.'
            : 'You are Offline. Switch Online when your vehicle and location are ready.';

    return AppCard(
      borderColor: isOnline
          ? AppColors.brandBlue900.withValues(alpha: 0.35)
          : AppColors.borderLight,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isOnline
                      ? AppColors.brandBlue50
                      : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isBusy
                      ? Icons.local_shipping_rounded
                      : isOnline
                          ? Icons.radio_button_checked_rounded
                          : Icons.power_settings_new_rounded,
                  color:
                      isOnline ? AppColors.brandBlue900 : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Shift Availability',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AppStatusBadge(
                      key: const Key('dashboard_availability_badge'),
                      label: availability.status.label.toUpperCase(),
                      tone: badgeTone,
                    ),
                  ],
                ),
              ),
              if (isToggling)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                Switch.adaptive(
                  key: const Key('dashboard_availability_switch'),
                  value: isOnline,
                  activeThumbColor: AppColors.surfaceWhite,
                  activeTrackColor: AppColors.brandBlue900,
                  onChanged: (next) async {
                    if (next &&
                        !readiness.locationPermissionGranted &&
                        !readiness.locationPermissionPermanentlyDenied) {
                      final confirmed =
                          await _showLocationDisclosureDialog(context);
                      if (!confirmed) return;
                    }
                    onToggleRequested(next);
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (availability.updatedAt != null &&
              availability.updatedAt!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Last updated: ${_formatCompactTimestamp(availability.updatedAt!)}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
          ],
          if (availability.blockedReason != null &&
              availability.blockedReason!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.brandOrange50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.brandOrange500.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_clock_outlined,
                    size: 16,
                    color: AppColors.brandOrange600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      availability.blockedReason!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.brandOrange600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (availabilityError != null &&
              availabilityError!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              key: const Key('dashboard_availability_error'),
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    availabilityError!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (readiness.locationPermissionPermanentlyDenied)
                    TextButton(
                      onPressed: onOpenAppSettings,
                      child: const Text('Open App Settings'),
                    )
                  else if (!readiness.locationServiceEnabled)
                    TextButton(
                      onPressed: onOpenLocationSettings,
                      child: const Text('Open Location Settings'),
                    ),
                ],
              ),
            ),
          ],
          if (availabilitySuccessMessage != null &&
              availabilitySuccessMessage!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.brandBlue50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                availabilitySuccessMessage!,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<bool> _showLocationDisclosureDialog(BuildContext context) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Location Permission Needed'),
        content: const Text(
          'BUILDORA 60 verifies foreground location readiness before switching you Online so dispatch matches nearby construction pickups. No background GPS tracking runs on this screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow & Continue'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  String _formatCompactTimestamp(String iso) {
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return iso;
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')} $hh:$mm';
  }
}
