import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'shimmer_loading.dart';

/// Centralized cached remote image helper with shimmer placeholder and safe fallback.
class BuildoraNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;

  const BuildoraNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallbackIcon = Icons.inventory_2_outlined,
  });

  static bool isValidRemoteUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      color: AppColors.surfaceSubtle,
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        color: AppColors.textMuted,
        size: 28,
      ),
    );

    final resolvedMemWidth = (width != null && width!.isFinite && width! > 0)
        ? (width! * 2.5).round().clamp(96, 1200)
        : 900;
    final resolvedMemHeight =
        (height != null && height!.isFinite && height! > 0)
            ? (height! * 2.5).round().clamp(96, 1200)
            : null;

    final content = isValidRemoteUrl(imageUrl)
        ? CachedNetworkImage(
            imageUrl: imageUrl!.trim(),
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: resolvedMemWidth,
            memCacheHeight: resolvedMemHeight,
            maxWidthDiskCache: 1200,
            placeholder: (_, __) => ShimmerBox(
              width: width,
              height: height ?? 120,
              borderRadius: borderRadius,
            ),
            errorWidget: (_, __, ___) => fallback,
          )
        : fallback;

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}
