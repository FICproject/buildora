import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';

class PartnerHomeOverview extends StatelessWidget {
  final PartnerDashboardSnapshot snap;
  final DeviceReadinessSnapshot readiness;
  final SocketConnectionState socketState;
  final bool isTogglingAvailability;
  final String? availabilityError;
  final String? availabilitySuccessMessage;
  final ValueChanged<bool> onToggleAvailability;
  final VoidCallback onRequestLocationPermission;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  const PartnerHomeOverview({
    super.key,
    required this.snap,
    required this.readiness,
    required this.socketState,
    required this.isTogglingAvailability,
    this.availabilityError,
    this.availabilitySuccessMessage,
    required this.onToggleAvailability,
    required this.onRequestLocationPermission,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'DP';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner = snap.partner;
    final avail = snap.availability;
    final isOnline = avail.isOnline;
    final isBusy = avail.status == PartnerAvailabilityStatus.busy;
    final hasReadinessIssue = !readiness.networkConnected ||
        !readiness.locationServiceEnabled ||
        !readiness.locationPermissionGranted;

    final heroGradient = isOnline
        ? const [Color(0xFF0D1E42), Color(0xFF17346E)]
        : const [Color(0xFF2B3445), Color(0xFF3E4A5E)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Hero Duty & Partner Card
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: heroGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => context.go(RoutePaths.profile),
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      child: Text(
                        _initials(partner.fullName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Hi, ${partner.fullName}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF34D399).withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  partner.status,
                                  style: const TextStyle(
                                    color: Color(0xFF6EE7B7),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [
                              if ((partner.vehicleLabel ?? partner.vehicleType ?? '').isNotEmpty)
                                partner.vehicleLabel ?? partner.vehicleType!,
                              if ((partner.vehicleNumber ?? '').isNotEmpty)
                                partner.vehicleNumber!,
                              if (partner.city.isNotEmpty) partner.city,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isBusy
                            ? const Color(0xFFF59E0B)
                            : isOnline
                                ? const Color(0xFF10B981)
                                : const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isBusy
                                ? 'On Active Delivery'
                                : isOnline
                                    ? 'You are Online'
                                    : 'You are Offline',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            isOnline
                                ? 'Receiving eligible orders in your zone'
                                : 'Go online to start receiving orders',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isTogglingAvailability)
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    else
                      Switch.adaptive(
                        value: isOnline,
                        activeThumbColor: const Color(0xFF10B981),
                        activeTrackColor: const Color(0xFF10B981).withValues(alpha: 0.45),
                        onChanged: isBusy ? null : onToggleAvailability,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Compact GPS & Sync Status Bar
              Row(
                children: [
                  Icon(
                    hasReadinessIssue
                        ? Icons.warning_amber_rounded
                        : Icons.verified_user_rounded,
                    size: 15,
                    color: hasReadinessIssue
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFF6EE7B7),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      hasReadinessIssue
                          ? (!readiness.networkConnected
                              ? 'No internet connection'
                              : !readiness.locationServiceEnabled
                                  ? 'Turn on GPS Location Services'
                                  : 'Allow Location permission for dispatch')
                          : 'GPS & Network Ready • ${socketState == SocketConnectionState.connected ? 'Live Sync' : 'Connecting...'}',
                      style: TextStyle(
                        color: hasReadinessIssue
                            ? const Color(0xFFFDE68A)
                            : Colors.white.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (hasReadinessIssue)
                    TextButton(
                      onPressed: !readiness.locationServiceEnabled
                          ? onOpenLocationSettings
                          : readiness.locationPermissionPermanentlyDenied
                              ? onOpenAppSettings
                              : onRequestLocationPermission,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFDE68A),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                      ),
                      child: const Text('Fix Now', style: TextStyle(fontSize: 11.5)),
                    ),
                ],
              ),
            ],
          ),
        ),

        if (availabilityError != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              availabilityError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        const SizedBox(height: AppSpacing.md),

        // 2. Priority Action Banner (Current Active Order OR Pending Requests)
        if (snap.activeDeliverySummary != null)
          InkWell(
            onTap: () => context.go(RoutePaths.deliveryRequests),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF4FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.brandBlue900.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.brandBlue900.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.local_shipping_rounded,
                          color: AppColors.brandBlue900,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Order • #${snap.activeDeliverySummary!.orderNumber}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: AppColors.brandBlue900,
                              ),
                            ),
                            Text(
                              'Tap to open map, pickup & drop details',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.brandBlue900.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandOrange500,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          snap.activeDeliverySummary!.status.replaceAll('_', ' '),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.storefront_rounded,
                              size: 15,
                              color: AppColors.brandBlue900,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Pickup: ${snap.activeDeliverySummary!.pickupWarehouseName}${snap.activeDeliverySummary!.pickupArea.isNotEmpty ? ' (${snap.activeDeliverySummary!.pickupArea})' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 15,
                              color: AppColors.brandOrange500,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Drop: ${snap.activeDeliverySummary!.dropArea}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (snap.activeDeliverySummary!.totalWeightKg != null)
                        Text(
                          'Load: ${snap.activeDeliverySummary!.totalWeightKg!.toStringAsFixed(1)} kg${snap.activeDeliverySummary!.packageCount != null ? ' • ${snap.activeDeliverySummary!.packageCount} pkg' : ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      const Row(
                        children: [
                          Text(
                            'Open Deliveries & Map',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandBlue900,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else if (snap.deliverySummary.newAvailableCount > 0)
          _PriorityBannerCard(
            icon: Icons.notifications_active_rounded,
            accentColor: AppColors.brandOrange500,
            bgColor: const Color(0xFFFFF4EC),
            title:
                '${snap.deliverySummary.newAvailableCount} Delivery Request${snap.deliverySummary.newAvailableCount > 1 ? 's' : ''} Available',
            subtitle: 'Tap to review load weight & accept before timeout.',
            buttonLabel: 'View Requests',
            onTap: () => context.go(RoutePaths.deliveryRequests),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(
                  isOnline ? Icons.radar_rounded : Icons.pause_circle_outline_rounded,
                  color: isOnline ? const Color(0xFF10B981) : AppColors.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isOnline
                        ? 'Looking for nearby orders matching your vehicle...'
                        : 'You are currently off duty. Switch Online to get requests.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: AppSpacing.md),

        // 3. Today's Earnings & Today's Trips 2-Column Hero Cards
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                title: "Today's Earnings",
                value: '₹${(snap.earnings.todayEarnings ?? 0).toStringAsFixed(0)}',
                subtitle: snap.earnings.availableBalance != null
                    ? 'Wallet: ₹${snap.earnings.availableBalance!.toStringAsFixed(0)}'
                    : 'View Earnings',
                icon: Icons.account_balance_wallet_rounded,
                iconColor: const Color(0xFF10B981),
                onTap: () => context.go(RoutePaths.earnings),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _KpiTile(
                title: "Today's Trips",
                value: '${snap.todaySummary.completedCount}',
                subtitle:
                    '${snap.todaySummary.activeCount} Active • ${snap.todaySummary.assignedCount} Assigned',
                icon: Icons.route_rounded,
                iconColor: AppColors.brandBlue900,
                onTap: () => context.go(RoutePaths.deliveryRequests),
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.md),

        // 4. Clean Performance Strip
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your Performance',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _PerfStat(
                      label: 'Total Trips',
                      value: '${snap.performance.completedDeliveries}',
                    ),
                  ),
                  Expanded(
                    child: _PerfStat(
                      label: 'Success Rate',
                      value: snap.performance.deliverySuccessRate != null
                          ? '${snap.performance.deliverySuccessRate!.toStringAsFixed(0)}%'
                          : '—',
                    ),
                  ),
                  Expanded(
                    child: _PerfStat(
                      label: 'Rating',
                      value: snap.performance.customerRating != null
                          ? '${snap.performance.customerRating!.toStringAsFixed(1)} ★'
                          : '—',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 5. Recent Deliveries (replaces duplicate bottom-tab quick actions)
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: 'Recent Deliveries',
                trailing: TextButton(
                  onPressed: () => context.go(RoutePaths.history),
                  child: const Text('View All'),
                ),
              ),
              const SizedBox(height: 6),
              if (snap.recentActivity.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_shipping_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No recent deliveries yet. Completed and active trips will appear here.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...snap.recentActivity.take(4).map(
                      (item) => InkWell(
                        onTap: () => context.go(RoutePaths.history),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.brandBlue900.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 18,
                                  color: AppColors.brandBlue900,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '#${item.orderNumber} • ${item.pickupWarehouseName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Drop: ${item.dropArea}${item.totalWeightKg != null ? ' • ${item.totalWeightKg!.toStringAsFixed(0)} kg' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandBlue900.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  item.status,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brandBlue900,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 6. Vehicle Capacity & Support Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_outlined,
                size: 18,
                color: AppColors.brandBlue900,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  partner.maxWeightKg != null && partner.maxWeightKg! > 0
                      ? 'Vehicle Capacity: Up to ${partner.maxWeightKg} kg'
                      : 'Need help with a trip or payout?',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push(RoutePaths.support),
                icon: const Icon(Icons.headset_mic_outlined, size: 16),
                label: const Text('Support', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriorityBannerCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final Color bgColor;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onTap;

  const _PriorityBannerCard({
    required this.icon,
    required this.accentColor,
    required this.bgColor,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: accentColor,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
            ),
            child: Text(buttonLabel, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _KpiTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: iconColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PerfStat extends StatelessWidget {
  final String label;
  final String value;

  const _PerfStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
