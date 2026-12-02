import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../providers/dashboard_providers.dart';

class DashboardHeaderCard extends ConsumerStatefulWidget {
  final DashboardPartnerSummary partner;
  final VoidCallback onProfileTap;

  const DashboardHeaderCard({
    super.key,
    required this.partner,
    required this.onProfileTap,
  });

  @override
  ConsumerState<DashboardHeaderCard> createState() =>
      _DashboardHeaderCardState();
}

class _DashboardHeaderCardState extends ConsumerState<DashboardHeaderCard> {
  Future<Uint8List>? _photoFuture;
  String? _loadedPath;

  @override
  void initState() {
    super.initState();
    _syncPhotoFuture();
  }

  @override
  void didUpdateWidget(covariant DashboardHeaderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partner.profilePhotoPath != widget.partner.profilePhotoPath) {
      _syncPhotoFuture();
    }
  }

  void _syncPhotoFuture() {
    final path = widget.partner.profilePhotoPath;
    if (path != null && path.isNotEmpty && path != _loadedPath) {
      _loadedPath = path;
      _photoFuture = ref
          .read(dashboardControllerProvider.notifier)
          .loadProfilePhotoBytes(path);
    } else if (path == null || path.isEmpty) {
      _loadedPath = null;
      _photoFuture = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final p = widget.partner;
    final initials = _initials(p.fullName);

    return AppCard(
      onTap: widget.onProfileTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          _AvatarView(initials: initials, photoFuture: _photoFuture),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      p.fullName.isNotEmpty ? p.fullName : 'Delivery Partner',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    AppStatusBadge(
                      label: p.status,
                      tone: AppStatusTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _subtitleText(p),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }

  String _subtitleText(DashboardPartnerSummary p) {
    final parts = <String>[];
    if (p.vehicleLabel != null && p.vehicleLabel!.isNotEmpty) {
      parts.add(p.vehicleLabel!);
    }
    if (p.vehicleNumber != null && p.vehicleNumber!.isNotEmpty) {
      parts.add(p.vehicleNumber!);
    }
    if (p.city.isNotEmpty) {
      parts.add(p.city);
    }
    return parts.isEmpty ? '+91 ${p.phone}' : parts.join(' • ');
  }

  String _initials(String name) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return 'DP';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

class _AvatarView extends StatelessWidget {
  final String initials;
  final Future<Uint8List>? photoFuture;

  const _AvatarView({required this.initials, required this.photoFuture});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.brandBlue900.withValues(alpha: 0.2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: photoFuture == null
          ? Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: AppColors.brandBlue900,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            )
          : FutureBuilder<Uint8List>(
              future: photoFuture,
              builder: (context, snap) {
                if (snap.hasData && snap.data!.isNotEmpty) {
                  return Image.memory(snap.data!, fit: BoxFit.cover);
                }
                return Center(
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: AppColors.brandBlue900,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                );
              },
            ),
    );
  }
}
