import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/live_tracking_entities.dart';

class LiveTrackingStatusPanel extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final ActiveTrackingStage stage;
  final GpsPermissionStatus permissionStatus;
  final LiveLocationFix? currentFix;
  final DateTime? lastTransmittedAt;
  final bool trackingAuthorized;
  final bool isTrackingActive;
  final bool isPausedByPartner;
  final String? trackingNotice;
  final VoidCallback onRequestPermission;
  final VoidCallback onRequestBackgroundPermission;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;
  final VoidCallback onNavigateExternal;
  final VoidCallback onOpenStageWorkflow;
  final VoidCallback onTogglePause;

  const LiveTrackingStatusPanel({
    super.key,
    required this.assignment,
    required this.stage,
    required this.permissionStatus,
    this.currentFix,
    this.lastTransmittedAt,
    required this.trackingAuthorized,
    required this.isTrackingActive,
    required this.isPausedByPartner,
    this.trackingNotice,
    required this.onRequestPermission,
    required this.onRequestBackgroundPermission,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
    required this.onNavigateExternal,
    required this.onOpenStageWorkflow,
    required this.onTogglePause,
  });

  static final DateFormat _timeFmt = DateFormat('hh:mm:ss a');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCustomer = stage == ActiveTrackingStage.toCustomer;

    final destTitle = isCustomer
        ? (assignment.delivery.contactName ?? 'Customer Site')
        : assignment.pickup.warehouseName;
    final destAddress =
        isCustomer ? assignment.delivery.address : assignment.pickup.address;
    final destInstructions = isCustomer
        ? assignment.delivery.instructions
        : assignment.pickup.instructions;
    final hasDestCoords = isCustomer
        ? assignment.delivery.hasValidCoordinates
        : assignment.pickup.hasValidCoordinates;

    final stageLabel = switch (stage) {
      ActiveTrackingStage.toPickup => 'EN ROUTE TO VENDOR PICKUP',
      ActiveTrackingStage.toCustomer => 'DELIVERING TO CUSTOMER SITE',
      ActiveTrackingStage.completed => 'DELIVERED • TRACKING STOPPED',
      ActiveTrackingStage.failed => 'FAILED ATTEMPT • STOPPED',
      ActiveTrackingStage.cancelled => 'CANCELLED • STOPPED',
      ActiveTrackingStage.none => 'NO ACTIVE DELIVERY',
    };

    final stageTone = switch (stage) {
      ActiveTrackingStage.toPickup => AppStatusTone.info,
      ActiveTrackingStage.toCustomer => AppStatusTone.warning,
      ActiveTrackingStage.completed => AppStatusTone.success,
      ActiveTrackingStage.failed ||
      ActiveTrackingStage.cancelled =>
        AppStatusTone.error,
      ActiveTrackingStage.none => AppStatusTone.neutral,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!permissionStatus.isGranted && stage.isTrackingEligible) ...[
          _PermissionPromptCard(
            permissionStatus: permissionStatus,
            onRequestPermission: onRequestPermission,
            onOpenLocationSettings: onOpenLocationSettings,
            onOpenAppSettings: onOpenAppSettings,
          ),
          const SizedBox(height: AppSpacing.md),
        ] else if (permissionStatus == GpsPermissionStatus.grantedForeground &&
            stage.isTrackingEligible &&
            trackingAuthorized) ...[
          AppCard(
            backgroundColor: AppColors.infoBg,
            borderColor: AppColors.brandBlue600.withValues(alpha: 0.3),
            child: Row(
              children: [
                const Icon(
                  Icons.my_location_rounded,
                  size: 18,
                  color: AppColors.brandBlue900,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Foreground GPS active. Enable Always-Allow location so live delivery updates continue while switching to Maps.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('live_map_allow_bg_btn'),
                  onPressed: onRequestBackgroundPermission,
                  child: const Text('Allow BG'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (trackingNotice != null && trackingNotice!.trim().isNotEmpty) ...[
          AppCard(
            backgroundColor: AppColors.warningBg,
            borderColor: AppColors.warning.withValues(alpha: 0.4),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.warning),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    trackingNotice!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Order #${assignment.orderNumber}',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                  AppStatusBadge(label: stageLabel, tone: stageTone),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${assignment.vendorName} • ${assignment.vendorOrderId}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isCustomer
                        ? Icons.location_on_outlined
                        : Icons.warehouse_outlined,
                    size: 18,
                    color: AppColors.brandBlue700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCustomer
                              ? 'Active Customer Destination'
                              : 'Assigned Vendor Pickup Location',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        Text(
                          destTitle,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandBlue900,
                          ),
                        ),
                        if (destAddress.isNotEmpty)
                          Text(
                            destAddress,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        if (!hasDestCoords)
                          Text(
                            'Exact map pin absent; external navigation falls back to street address.',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (destInstructions != null &&
                  destInstructions.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Instructions: $destInstructions',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 6,
                children: [
                  _TelemetryBadge(
                    icon: Icons.gps_fixed_rounded,
                    label: currentFix != null
                        ? '${currentFix!.latitude.toStringAsFixed(4)}, ${currentFix!.longitude.toStringAsFixed(4)}'
                        : 'GPS awaiting fix',
                  ),
                  if (currentFix?.accuracyMeters != null)
                    _TelemetryBadge(
                      icon: Icons.radar_rounded,
                      label:
                          'Accuracy ±${currentFix!.accuracyMeters!.toStringAsFixed(0)} m',
                    ),
                  _TelemetryBadge(
                    icon: Icons.schedule_rounded,
                    label: lastTransmittedAt != null
                        ? 'Synced ${_timeFmt.format(lastTransmittedAt!.toLocal())}'
                        : 'Not synced yet',
                  ),
                  if (assignment.metrics.distanceKm != null)
                    _TelemetryBadge(
                      icon: Icons.route_outlined,
                      label:
                          '${assignment.metrics.distanceKm!.toStringAsFixed(1)} km',
                    ),
                  if (assignment.metrics.estimatedMinutes != null)
                    _TelemetryBadge(
                      icon: Icons.timer_outlined,
                      label: 'ETA ~${assignment.metrics.estimatedMinutes} min',
                    ),
                ],
              ),
              if (assignment.metrics.distanceKm == null &&
                  assignment.metrics.estimatedMinutes == null) ...[
                const SizedBox(height: 6),
                Text(
                  'Turn-by-turn road ETA is provided by your external Maps app (no third-party routing API configured in-app).',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppButton(
                    key: const Key('live_map_navigate_btn'),
                    label: isCustomer
                        ? 'Navigate to Customer'
                        : 'Navigate to Pickup',
                    variant: AppButtonVariant.primary,
                    leadingIcon: Icons.directions_outlined,
                    expand: false,
                    onPressed: onNavigateExternal,
                  ),
                  if (stage.isTrackingEligible)
                    AppButton(
                      key: const Key('live_map_workflow_btn'),
                      label: isCustomer
                          ? 'Open Customer Delivery'
                          : 'Open Vendor Pickup',
                      variant: AppButtonVariant.secondary,
                      leadingIcon: isCustomer
                          ? Icons.fact_check_outlined
                          : Icons.warehouse_outlined,
                      expand: false,
                      onPressed: onOpenStageWorkflow,
                    ),
                  if (trackingAuthorized && permissionStatus.isGranted)
                    AppButton(
                      key: const Key('live_map_toggle_sharing_btn'),
                      label: isPausedByPartner
                          ? 'Resume Live Sharing'
                          : 'Pause Sharing',
                      variant: AppButtonVariant.outlined,
                      leadingIcon: isPausedByPartner
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      expand: false,
                      onPressed: onTogglePause,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionPromptCard extends StatelessWidget {
  final GpsPermissionStatus permissionStatus;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  const _PermissionPromptCard({
    required this.permissionStatus,
    required this.onRequestPermission,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = permissionStatus == GpsPermissionStatus.serviceDisabled;
    final forever = permissionStatus == GpsPermissionStatus.deniedForever;

    final title = disabled
        ? 'Device Location Services Disabled'
        : forever
            ? 'Location Permission Permanently Denied'
            : 'Location Permission Needed';
    final msg = disabled
        ? 'Turn on device GPS so BUILDORA can guide you and share authorized delivery progress.'
        : forever
            ? 'Enable location permission in device App Settings to resume active delivery tracking.'
            : 'BUILDORA uses GPS only while you handle an active assignment so customers and dispatch support see accurate progress.';

    return AppCard(
      backgroundColor: AppColors.errorBg,
      borderColor: AppColors.error.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.location_off_outlined, color: AppColors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            msg,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (disabled)
            AppButton(
              key: const Key('live_map_open_loc_settings_btn'),
              label: 'Open GPS Settings',
              variant: AppButtonVariant.outlined,
              expand: false,
              onPressed: onOpenLocationSettings,
            )
          else if (forever)
            AppButton(
              key: const Key('live_map_open_app_settings_btn'),
              label: 'Open App Settings',
              variant: AppButtonVariant.outlined,
              expand: false,
              onPressed: onOpenAppSettings,
            )
          else
            AppButton(
              key: const Key('live_map_grant_perm_btn'),
              label: 'Allow Location Access',
              variant: AppButtonVariant.primary,
              expand: false,
              onPressed: onRequestPermission,
            ),
        ],
      ),
    );
  }
}

class _TelemetryBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _TelemetryBadge({required this.icon, required this.label});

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
            label,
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
