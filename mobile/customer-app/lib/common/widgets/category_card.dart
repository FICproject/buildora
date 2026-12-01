import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Mobile-first category card matching BUILDORA 60 Explore Categories grid.
class BuildoraCategoryCard extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final String? badgeText;
  final VoidCallback? onTap;

  const BuildoraCategoryCard({
    super.key,
    required this.name,
    this.imageUrl,
    this.badgeText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.lgAll,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: AppRadius.mdAll,
                ),
                clipBehavior: Clip.antiAlias,
                child: (imageUrl != null && imageUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: imageUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.category_outlined,
                          color: AppColors.brandBlue700,
                          size: 28,
                        ),
                      )
                    : const Icon(
                        Icons.category_outlined,
                        color: AppColors.brandBlue700,
                        size: 28,
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
            ),
            if (badgeText != null && badgeText!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                badgeText!,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.brandOrange600,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
