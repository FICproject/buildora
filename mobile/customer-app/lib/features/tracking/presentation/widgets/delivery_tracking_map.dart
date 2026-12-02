import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../orders/domain/entities/order_entities.dart';

/// Privacy-safe OpenStreetMap & coordinate tracking map card.
/// Renders ONLY actual backend coordinates (never fabricates GPS positions or movement).
class DeliveryTrackingMap extends StatelessWidget {
  final GeoCoordinatePoint? pickupCoordinates;
  final GeoCoordinatePoint? destinationCoordinates;
  final GeoCoordinatePoint? liveDriverCoordinates;
  final String? pickupLabel;
  final String? destinationLabel;
  final String? lastKnownLocationText;
  final String? lastUpdatedAt;
  final bool isLiveStale;
  final bool isOrderCompleted;
  final bool enableOsmNetworkTiles;

  const DeliveryTrackingMap({
    super.key,
    this.pickupCoordinates,
    this.destinationCoordinates,
    this.liveDriverCoordinates,
    this.pickupLabel,
    this.destinationLabel,
    this.lastKnownLocationText,
    this.lastUpdatedAt,
    this.isLiveStale = true,
    this.isOrderCompleted = false,
    this.enableOsmNetworkTiles = true,
  });

  static final DateFormat _dtFmt = DateFormat('dd MMM, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final validPoints = <GeoCoordinatePoint>[
      if (pickupCoordinates?.isValid ?? false) pickupCoordinates!,
      if (destinationCoordinates?.isValid ?? false) destinationCoordinates!,
      if (!isOrderCompleted &&
          !isLiveStale &&
          (liveDriverCoordinates?.isValid ?? false))
        liveDriverCoordinates!,
    ];

    final hasLiveDriver = !isOrderCompleted &&
        !isLiveStale &&
        (liveDriverCoordinates?.isValid ?? false);

    return Container(
      key: const Key('delivery_tracking_map_card'),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 230,
            child: validPoints.isEmpty
                ? _buildUnavailableMapSurface(context)
                : _buildCoordinateMapSurface(
                    context, validPoints, hasLiveDriver),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    StatusBadge(
                      label: isOrderCompleted
                          ? 'TRACKING STOPPED (COMPLETED)'
                          : hasLiveDriver
                              ? 'LIVE GPS ACTIVE'
                              : 'GPS TELEMETRY UNAVAILABLE',
                      tone: isOrderCompleted
                          ? StatusBadgeTone.success
                          : hasLiveDriver
                              ? StatusBadgeTone.info
                              : StatusBadgeTone.warning,
                    ),
                    if (lastUpdatedAt != null && lastUpdatedAt!.isNotEmpty)
                      Text(
                        'Updated ${_formatTimestamp(lastUpdatedAt!)}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (lastKnownLocationText != null &&
                    lastKnownLocationText!.isNotEmpty)
                  Text(
                    'Last Verified Checkpoint: $lastKnownLocationText',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  )
                else
                  Text(
                    isOrderCompleted
                        ? 'Order has reached terminal completion. Live location sharing ended.'
                        : 'Live driver GPS updates are not available yet for this shipment; status timeline updates automatically.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                if (validPoints.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _openExternalMaps(
                        liveDriverCoordinates?.isValid == true && !isLiveStale
                            ? liveDriverCoordinates!
                            : (destinationCoordinates?.isValid == true
                                ? destinationCoordinates!
                                : validPoints.first),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: const Text('Open Coordinates in Maps'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailableMapSurface(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.brandBlue50, AppColors.surfaceSubtle],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  isOrderCompleted
                      ? Icons.verified_rounded
                      : Icons.location_searching_rounded,
                  size: 32,
                  color: isOrderCompleted
                      ? AppColors.actionGreen
                      : AppColors.brandBlue700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                isOrderCompleted
                    ? 'Delivery Completed'
                    : 'Map Coordinates Unavailable',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                isOrderCompleted
                    ? 'Delivery confirmed. Live location tracking is turned off.'
                    : 'Authorized pickup & destination GPS coordinates are not attached to this shipment yet.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCoordinateMapSurface(
    BuildContext context,
    List<GeoCoordinatePoint> points,
    bool hasLiveDriver,
  ) {
    final centerLat =
        points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
    final centerLng =
        points.map((p) => p.longitude).reduce((a, b) => a + b) / points.length;
    const int zoom = 13;

    final centerTileX = _lngToTileX(centerLng, zoom);
    final centerTileY = _latToTileY(centerLat, zoom);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        Offset project(GeoCoordinatePoint pt) {
          if (points.length == 1) {
            return Offset(w * 0.5, h * 0.5);
          }
          final lats = points.map((p) => p.latitude);
          final lngs = points.map((p) => p.longitude);
          final minLat = lats.reduce(math.min);
          final maxLat = lats.reduce(math.max);
          final minLng = lngs.reduce(math.min);
          final maxLng = lngs.reduce(math.max);
          final spanLat = math.max(0.01, maxLat - minLat);
          final spanLng = math.max(0.01, maxLng - minLng);

          final nx = ((pt.longitude - minLng) / spanLng).clamp(0.0, 1.0);
          final ny = 1.0 - ((pt.latitude - minLat) / spanLat).clamp(0.0, 1.0);
          return Offset(
            44 + nx * (w - 88),
            40 + ny * (h - 80),
          );
        }

        final pickupPt = (pickupCoordinates?.isValid ?? false)
            ? project(pickupCoordinates!)
            : null;
        final destPt = (destinationCoordinates?.isValid ?? false)
            ? project(destinationCoordinates!)
            : null;
        final driverPt = hasLiveDriver ? project(liveDriverCoordinates!) : null;

        return Stack(
          fit: StackFit.expand,
          children: [
            if (enableOsmNetworkTiles)
              Row(
                children: [
                  for (var dx = -1; dx <= 1; dx++)
                    Expanded(
                      child: Image.network(
                        'https://tile.openstreetmap.org/$zoom/${centerTileX + dx}/$centerTileY.png',
                        fit: BoxFit.cover,
                        headers: const {
                          'User-Agent': 'BuildoraCustomerApp/1.0'
                        },
                        errorBuilder: (_, __, ___) =>
                            Container(color: AppColors.brandBlue50),
                      ),
                    ),
                ],
              )
            else
              Container(color: AppColors.brandBlue50),
            Container(color: Colors.white.withValues(alpha: 0.25)),
            CustomPaint(
              painter: _RouteConnectorPainter(
                pickup: pickupPt,
                destination: destPt,
                liveDriver: driverPt,
              ),
            ),
            if (pickupPt != null)
              Positioned(
                left: pickupPt.dx - 16,
                top: pickupPt.dy - 16,
                child: _MapPin(
                  icon: Icons.storefront_rounded,
                  color: AppColors.brandOrange600,
                  tooltip: pickupLabel ?? 'Supplier Pickup',
                ),
              ),
            if (destPt != null)
              Positioned(
                left: destPt.dx - 16,
                top: destPt.dy - 16,
                child: _MapPin(
                  icon: Icons.location_on_rounded,
                  color: AppColors.actionGreen,
                  tooltip: destinationLabel ?? 'Delivery Site',
                ),
              ),
            if (driverPt != null)
              Positioned(
                left: driverPt.dx - 16,
                top: driverPt.dy - 16,
                child: const _MapPin(
                  icon: Icons.local_shipping_rounded,
                  color: AppColors.brandBlue900,
                  tooltip: 'Authorized Partner',
                ),
              ),
            Positioned(
              right: 8,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.88),
                  borderRadius: AppRadius.smAll,
                ),
                child: const Text(
                  '© OpenStreetMap',
                  style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  int _lngToTileX(double lng, int zoom) =>
      ((lng + 180.0) / 360.0 * (1 << zoom)).floor();

  int _latToTileY(double lat, int zoom) {
    final rad = lat * math.pi / 180.0;
    return ((1.0 - math.log(math.tan(rad) + 1.0 / math.cos(rad)) / math.pi) /
            2.0 *
            (1 << zoom))
        .floor();
  }

  Future<void> _openExternalMaps(GeoCoordinatePoint pt) async {
    final uri = Uri.parse(
      'https://www.openstreetmap.org/?mlat=${pt.latitude}&mlon=${pt.longitude}#map=15/${pt.latitude}/${pt.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String _formatTimestamp(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dtFmt.format(dt);
  }
}

class _MapPin extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;

  const _MapPin({
    required this.icon,
    required this.color,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: AppShadows.card,
        ),
        child: Icon(icon, size: 17, color: Colors.white),
      ),
    );
  }
}

class _RouteConnectorPainter extends CustomPainter {
  final Offset? pickup;
  final Offset? destination;
  final Offset? liveDriver;

  const _RouteConnectorPainter({
    this.pickup,
    this.destination,
    this.liveDriver,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[
      if (pickup != null) pickup!,
      if (liveDriver != null) liveDriver!,
      if (destination != null) destination!,
    ];
    if (points.length < 2) return;

    final paint = Paint()
      ..color = AppColors.brandBlue700.withValues(alpha: 0.75)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < points.length - 1; i++) {
      _drawDashedLine(canvas, points[i], points[i + 1], paint);
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dashLen = 8.0;
    const gapLen = 5.0;
    final total = (p2 - p1).distance;
    if (total <= 0) return;
    final dir = (p2 - p1) / total;
    var dist = 0.0;
    while (dist < total) {
      final end = math.min(dist + dashLen, total);
      canvas.drawLine(p1 + dir * dist, p1 + dir * end, paint);
      dist += dashLen + gapLen;
    }
  }

  @override
  bool shouldRepaint(covariant _RouteConnectorPainter oldDelegate) =>
      pickup != oldDelegate.pickup ||
      destination != oldDelegate.destination ||
      liveDriver != oldDelegate.liveDriver;
}
