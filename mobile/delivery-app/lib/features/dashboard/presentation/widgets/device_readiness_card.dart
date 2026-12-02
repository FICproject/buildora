import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class DeviceReadinessCard extends StatelessWidget {
  final DeviceReadinessSnapshot readiness;
  final SocketConnectionState socketState;
  final VoidCallback onRequestLocationPermission;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  const DeviceReadinessCard({
    super.key,
    required this.readiness,
    required this.socketState,
    required this.onRequestLocationPermission,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  @override
  Widget build(BuildContext context) {
    final allReady = readiness.isReadyToGoOnline;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Device Readiness',
            subtitle: allReady
                ? 'Ready for dispatch availability'
                : 'Complete items below before going Online',
            trailing: AppStatusBadge(
              label: allReady ? 'READY' : 'ACTION NEEDED',
              tone: allReady ? AppStatusTone.success : AppStatusTone.warning,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ReadinessRow(
            icon: Icons.wifi_rounded,
            label: 'Internet Connection',
            ok: readiness.networkConnected,
            statusLabel: readiness.networkConnected ? 'Connected' : 'Offline',
          ),
          _ReadinessRow(
            icon: Icons.location_on_outlined,
            label: 'Location Permission',
            ok: readiness.locationPermissionGranted,
            statusLabel: readiness.locationPermissionGranted
                ? 'Allowed'
                : readiness.locationPermissionPermanentlyDenied
                    ? 'Blocked'
                    : 'Not Granted',
            actionLabel: readiness.locationPermissionGranted
                ? null
                : readiness.locationPermissionPermanentlyDenied
                    ? 'Settings'
                    : 'Allow',
            onAction: readiness.locationPermissionGranted
                ? null
                : readiness.locationPermissionPermanentlyDenied
                    ? onOpenAppSettings
                    : onRequestLocationPermission,
          ),
          _ReadinessRow(
            icon: Icons.gps_fixed_rounded,
            label: 'Location Services (GPS)',
            ok: readiness.locationServiceEnabled,
            statusLabel:
                readiness.locationServiceEnabled ? 'Enabled' : 'Disabled',
            actionLabel: readiness.locationServiceEnabled ? null : 'Enable',
            onAction: readiness.locationServiceEnabled
                ? null
                : onOpenLocationSettings,
          ),
          _ReadinessRow(
            icon: Icons.notifications_none_rounded,
            label: 'Notification Permission',
            ok: readiness.notificationPermissionGranted,
            statusLabel: readiness.notificationPermissionGranted
                ? 'Enabled'
                : 'Optional',
            neutralWhenFalse: true,
          ),
          _ReadinessRow(
            icon: Icons.sync_rounded,
            label: 'Real-Time Sync',
            ok: socketState == SocketConnectionState.connected,
            statusLabel: switch (socketState) {
              SocketConnectionState.connected => 'Live',
              SocketConnectionState.connecting ||
              SocketConnectionState.reconnecting =>
                'Syncing',
              SocketConnectionState.disconnected ||
              SocketConnectionState.error =>
                'Polling',
            },
            neutralWhenFalse: true,
          ),
        ],
      ),
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool ok;
  final String statusLabel;
  final bool neutralWhenFalse;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _ReadinessRow({
    required this.icon,
    required this.label,
    required this.ok,
    required this.statusLabel,
    this.neutralWhenFalse = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final color = ok
        ? AppColors.safetyGreen
        : neutralWhenFalse
            ? AppColors.textMuted
            : AppColors.brandOrange600;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          Text(
            statusLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
