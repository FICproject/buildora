import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/live_tracking_entities.dart';

class LiveTrackingMapWidget extends StatefulWidget {
  final DeliveryRequestEntity assignment;
  final ActiveTrackingStage stage;
  final LiveLocationFix? currentFix;
  final bool isTrackingActive;
  final bool enableOsmNetworkTiles;

  const LiveTrackingMapWidget({
    super.key,
    required this.assignment,
    required this.stage,
    this.currentFix,
    this.isTrackingActive = false,
    this.enableOsmNetworkTiles = true,
  });

  @override
  State<LiveTrackingMapWidget> createState() => _LiveTrackingMapWidgetState();
}

class _LiveTrackingMapWidgetState extends State<LiveTrackingMapWidget> {
  int _zoom = 13;

  List<({double lat, double lng})> _collectValidPoints() {
    final pts = <({double lat, double lng})>[];
    if (widget.assignment.pickup.hasValidCoordinates) {
      pts.add((
        lat: widget.assignment.pickup.latitude!,
        lng: widget.assignment.pickup.longitude!,
      ));
    }
    if (widget.assignment.delivery.hasValidCoordinates) {
      pts.add((
        lat: widget.assignment.delivery.latitude!,
        lng: widget.assignment.delivery.longitude!,
      ));
    }
    if (widget.currentFix?.isValid ?? false) {
      pts.add((
        lat: widget.currentFix!.latitude,
        lng: widget.currentFix!.longitude,
      ));
    }
    return pts;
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

  @override
  Widget build(BuildContext context) {
    final points = _collectValidPoints();
    final isCustomerStage = widget.stage == ActiveTrackingStage.toCustomer;

    return Container(
      key: const Key('live_tracking_map_container'),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 270,
        child: points.isEmpty
            ? _buildFallbackSurface(context)
            : _buildMapSurface(context, points, isCustomerStage),
      ),
    );
  }

  Widget _buildFallbackSurface(BuildContext context) {
    final targetAddress = widget.stage == ActiveTrackingStage.toCustomer
        ? widget.assignment.delivery.address
        : widget.assignment.pickup.address;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.infoBg, AppColors.surfaceSubtle],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.map_outlined,
              size: 36,
              color: AppColors.brandBlue700,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Map Coordinates Unavailable',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue900,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              targetAddress.isNotEmpty
                  ? targetAddress
                  : 'Waiting for GPS or verified warehouse/customer coordinates.',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapSurface(
    BuildContext context,
    List<({double lat, double lng})> points,
    bool isCustomerStage,
  ) {
    final centerLat =
        points.map((p) => p.lat).reduce((a, b) => a + b) / points.length;
    final centerLng =
        points.map((p) => p.lng).reduce((a, b) => a + b) / points.length;
    final centerTileX = _lngToTileX(centerLng, _zoom);
    final centerTileY = _latToTileY(centerLat, _zoom);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        Offset project(double lat, double lng) {
          if (points.length == 1) {
            return Offset(w * 0.5, h * 0.5);
          }
          final lats = points.map((p) => p.lat);
          final lngs = points.map((p) => p.lng);
          final minLat = lats.reduce(math.min);
          final maxLat = lats.reduce(math.max);
          final minLng = lngs.reduce(math.min);
          final maxLng = lngs.reduce(math.max);
          final spanLat = math.max(0.008, maxLat - minLat);
          final spanLng = math.max(0.008, maxLng - minLng);

          final nx = ((lng - minLng) / spanLng).clamp(0.0, 1.0);
          final ny = 1.0 - ((lat - minLat) / spanLat).clamp(0.0, 1.0);
          return Offset(42 + nx * (w - 84), 42 + ny * (h - 84));
        }

        final pickupPt = widget.assignment.pickup.hasValidCoordinates
            ? project(
                widget.assignment.pickup.latitude!,
                widget.assignment.pickup.longitude!,
              )
            : null;
        final customerPt = widget.assignment.delivery.hasValidCoordinates
            ? project(
                widget.assignment.delivery.latitude!,
                widget.assignment.delivery.longitude!,
              )
            : null;
        final partnerPt = (widget.currentFix?.isValid ?? false)
            ? project(
                widget.currentFix!.latitude,
                widget.currentFix!.longitude,
              )
            : null;

        final activeDestinationPt = isCustomerStage ? customerPt : pickupPt;

        return Stack(
          fit: StackFit.expand,
          children: [
            if (widget.enableOsmNetworkTiles)
              Row(
                children: [
                  for (var dx = -1; dx <= 1; dx++)
                    Expanded(
                      child: Image.network(
                        'https://tile.openstreetmap.org/$_zoom/${centerTileX + dx}/$centerTileY.png',
                        fit: BoxFit.cover,
                        headers: const {
                          'User-Agent': 'BuildoraDeliveryPartnerApp/1.0',
                        },
                        errorBuilder: (_, __, ___) =>
                            Container(color: AppColors.infoBg),
                      ),
                    ),
                ],
              )
            else
              Container(color: AppColors.infoBg),
            Container(color: Colors.white.withValues(alpha: 0.22)),
            CustomPaint(
              painter: _ConnectorPainter(
                partner: partnerPt,
                activeDestination: activeDestinationPt,
                secondaryTarget: isCustomerStage ? pickupPt : customerPt,
              ),
            ),
            if (pickupPt != null)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                left: pickupPt.dx - 16,
                top: pickupPt.dy - 16,
                child: _MapMarkerPin(
                  key: const Key('map_marker_pickup'),
                  icon: Icons.storefront_rounded,
                  color: !isCustomerStage
                      ? AppColors.brandOrange500
                      : AppColors.textSecondary,
                  label: widget.assignment.pickup.warehouseName,
                ),
              ),
            if (customerPt != null)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                left: customerPt.dx - 16,
                top: customerPt.dy - 16,
                child: _MapMarkerPin(
                  key: const Key('map_marker_customer'),
                  icon: Icons.location_on_rounded,
                  color: isCustomerStage
                      ? AppColors.safetyGreen
                      : AppColors.brandBlue700,
                  label:
                      widget.assignment.delivery.contactName ?? 'Customer Site',
                ),
              ),
            if (partnerPt != null)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                left: partnerPt.dx - 18,
                top: partnerPt.dy - 18,
                child: _MapMarkerPin(
                  key: const Key('map_marker_partner'),
                  icon: Icons.local_shipping_rounded,
                  color: AppColors.brandBlue900,
                  label: 'Your Live GPS',
                  size: 36,
                  showPulseRing: widget.isTrackingActive,
                ),
              ),
            Positioned(
              left: 8,
              top: 8,
              child: AppStatusBadge(
                label: widget.isTrackingActive
                    ? 'GPS LIVE'
                    : (widget.currentFix != null ? 'LAST FIX' : 'NO GPS FIX'),
                tone: widget.isTrackingActive
                    ? AppStatusTone.success
                    : AppStatusTone.warning,
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  _ZoomButton(
                    key: const Key('live_map_zoom_in_btn'),
                    icon: Icons.add_rounded,
                    onTap: _zoom < 17 ? () => setState(() => _zoom += 1) : null,
                  ),
                  const SizedBox(height: 4),
                  _ZoomButton(
                    key: const Key('live_map_zoom_out_btn'),
                    icon: Icons.remove_rounded,
                    onTap: _zoom > 10 ? () => setState(() => _zoom -= 1) : null,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 8,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: AppRadius.smAll,
                ),
                child: Text(
                  isCustomerStage
                      ? 'Target: Customer Site'
                      : 'Target: Vendor Pickup',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandBlue900,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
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
}

class _MapMarkerPin extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final double size;
  final bool showPulseRing;

  const _MapMarkerPin({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    this.size = 32,
    this.showPulseRing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.2),
          boxShadow: showPulseRing
              ? [
                  BoxShadow(
                    color: AppColors.brandBlue600.withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 3,
                  ),
                ]
              : null,
        ),
        child: Icon(icon, size: size * 0.54, color: Colors.white),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _ZoomButton({super.key, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: AppRadius.smAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.smAll,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 18,
            color: onTap == null ? AppColors.textMuted : AppColors.brandBlue900,
          ),
        ),
      ),
    );
  }
}

class _ConnectorPainter extends CustomPainter {
  final Offset? partner;
  final Offset? activeDestination;
  final Offset? secondaryTarget;

  const _ConnectorPainter({
    this.partner,
    this.activeDestination,
    this.secondaryTarget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (partner != null && activeDestination != null) {
      final paint = Paint()
        ..color = AppColors.brandBlue700
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      _drawDashedLine(canvas, partner!, activeDestination!, paint);
    } else if (secondaryTarget != null && activeDestination != null) {
      final paint = Paint()
        ..color = AppColors.textMuted.withValues(alpha: 0.65)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      _drawDashedLine(canvas, secondaryTarget!, activeDestination!, paint);
    }
  }

  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dashLen = 7.0;
    const gapLen = 5.0;
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final total = math.sqrt(dx * dx + dy * dy);
    if (total <= 1) return;
    final ux = dx / total;
    final uy = dy / total;
    double dist = 0;
    while (dist < total) {
      final end = math.min(dist + dashLen, total);
      canvas.drawLine(
        Offset(a.dx + ux * dist, a.dy + uy * dist),
        Offset(a.dx + ux * end, a.dy + uy * end),
        paint,
      );
      dist += dashLen + gapLen;
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectorPainter oldDelegate) => true;
}
