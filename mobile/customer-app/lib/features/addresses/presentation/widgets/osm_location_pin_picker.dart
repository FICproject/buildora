import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../data/services/bengaluru_location_directory.dart';

/// Interactive OpenStreetMap site-pin picker matching Website `DeliveryLocationMap.tsx`.
/// Allows tapping or dragging across the map canvas, zooming, searching landmarks,
/// snapping to Bengaluru GPS hubs, and returning reverse-geocoded coordinates.
class OsmLocationPinPickerSheet extends StatefulWidget {
  final double initialLatitude;
  final double initialLongitude;
  final bool enableOsmNetworkTiles;

  const OsmLocationPinPickerSheet({
    super.key,
    this.initialLatitude = BengaluruLocationDirectory.defaultLat,
    this.initialLongitude = BengaluruLocationDirectory.defaultLng,
    this.enableOsmNetworkTiles = true,
  });

  static Future<GeocodedPinLocation?> show(
    BuildContext context, {
    double? initialLatitude,
    double? initialLongitude,
    bool enableOsmNetworkTiles = true,
  }) {
    return showModalBottomSheet<GeocodedPinLocation>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.88,
        child: OsmLocationPinPickerSheet(
          initialLatitude:
              initialLatitude ?? BengaluruLocationDirectory.defaultLat,
          initialLongitude:
              initialLongitude ?? BengaluruLocationDirectory.defaultLng,
          enableOsmNetworkTiles: enableOsmNetworkTiles,
        ),
      ),
    );
  }

  @override
  State<OsmLocationPinPickerSheet> createState() =>
      _OsmLocationPinPickerSheetState();
}

class _OsmLocationPinPickerSheetState extends State<OsmLocationPinPickerSheet> {
  final TextEditingController _jumpCtrl = TextEditingController();
  late double _lat;
  late double _lng;
  int _zoom = 15;
  late GeocodedPinLocation _geocoded;
  List<BengaluruLocationSuggestion> _matches = const [];

  @override
  void initState() {
    super.initState();
    _lat = widget.initialLatitude;
    _lng = widget.initialLongitude;
    _geocoded = BengaluruLocationDirectory.reverseGeocode(_lat, _lng);
  }

  @override
  void dispose() {
    _jumpCtrl.dispose();
    super.dispose();
  }

  void _updateCoordinates(double nextLat, double nextLng) {
    final clampedLat = nextLat.clamp(12.6, 13.4);
    final clampedLng = nextLng.clamp(77.2, 78.0);
    setState(() {
      _lat = clampedLat;
      _lng = clampedLng;
      _geocoded = BengaluruLocationDirectory.reverseGeocode(
        clampedLat,
        clampedLng,
      );
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    final metersPerPixel = (156543.03392 * math.cos(_lat * math.pi / 180)) /
        math.pow(2, _zoom);
    final latShift = (details.delta.dy * metersPerPixel) / 111320;
    final lngShift = -(details.delta.dx * metersPerPixel) /
        (111320 * math.cos(_lat * math.pi / 180));
    _updateCoordinates(_lat + latShift, _lng + lngShift);
  }

  int _lngToTileX(double lon, int z) =>
      ((lon + 180.0) / 360.0 * math.pow(2, z)).floor();

  int _latToTileY(double lat, int z) {
    final rad = lat * math.pi / 180.0;
    return ((1.0 - math.log(math.tan(rad) + 1.0 / math.cos(rad)) / math.pi) /
            2.0 *
            math.pow(2, z))
        .floor();
  }

  @override
  Widget build(BuildContext context) {
    final tileX = _lngToTileX(_lng, _zoom);
    final tileY = _latToTileY(_lat, _zoom);

    return SafeArea(
      key: const Key('osm_pin_picker_sheet'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pin_drop_outlined,
                  color: AppColors.brandOrange600,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Pin Site Delivery Location',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              key: const Key('osm_picker_search_input'),
              controller: _jumpCtrl,
              decoration: const InputDecoration(
                hintText: 'Jump to Bengaluru area or pincode...',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (v) {
                setState(() {
                  _matches = v.trim().isEmpty
                      ? const []
                      : BengaluruLocationDirectory.searchSuggestions(v);
                });
              },
            ),
            if (_matches.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 130),
                child: Material(
                  color: AppColors.scaffoldBg,
                  borderRadius: AppRadius.mdAll,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _matches.length,
                    itemBuilder: (_, idx) {
                      final s = _matches[idx];
                      return ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.brandOrange600,
                        ),
                        title: Text(
                          s.mainText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          s.secondaryText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onTap: () {
                          _jumpCtrl.text = s.mainText;
                          setState(() => _matches = const []);
                          _updateCoordinates(s.latitude, s.longitude);
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: GestureDetector(
                key: const Key('osm_pin_drag_surface'),
                onPanUpdate: _handlePanUpdate,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue50,
                    borderRadius: AppRadius.lgAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (widget.enableOsmNetworkTiles)
                        BuildoraNetworkImage(
                          imageUrl:
                              'https://tile.openstreetmap.org/$_zoom/$tileX/$tileY.png',
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.map_outlined,
                        )
                      else
                        _MapGridFallback(),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandBlue900,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: AppShadows.card,
                              ),
                              child: Text(
                                '${_geocoded.locality} • ${_geocoded.pincode}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Icon(
                              Icons.location_pin,
                              size: 42,
                              color: AppColors.brandOrange600,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Column(
                          children: [
                            _MapZoomButton(
                              key: const Key('osm_zoom_in_btn'),
                              icon: Icons.add_rounded,
                              onPressed: () {
                                if (_zoom < 18) setState(() => _zoom++);
                              },
                            ),
                            const SizedBox(height: 6),
                            _MapZoomButton(
                              key: const Key('osm_zoom_out_btn'),
                              icon: Icons.remove_rounded,
                              onPressed: () {
                                if (_zoom > 11) setState(() => _zoom--);
                              },
                            ),
                            const SizedBox(height: 6),
                            _MapZoomButton(
                              key: const Key('osm_recenter_btn'),
                              icon: Icons.my_location_rounded,
                              onPressed: () => _updateCoordinates(
                                BengaluruLocationDirectory.defaultLat,
                                BengaluruLocationDirectory.defaultLng,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.scaffoldBg,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _geocoded.fullAddress,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Coordinates: ${_geocoded.latitude.toStringAsFixed(4)}, ${_geocoded.longitude.toStringAsFixed(4)}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              key: const Key('osm_confirm_pin_btn'),
              label: 'Confirm Site Location (${_geocoded.pincode})',
              onPressed: () => Navigator.of(context).pop(_geocoded),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _MapZoomButton({
    super.key,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      elevation: 2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: AppColors.brandBlue900),
        ),
      ),
    );
  }
}

class _MapGridFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.brandBlue500.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
