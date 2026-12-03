import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';

class VendorLogoPickerCard extends StatelessWidget {
  const VendorLogoPickerCard({
    super.key,
    required this.storeName,
    this.logoUrl,
    this.logoFileName,
    this.isUploading = false,
    this.uploadProgress = 0,
    this.canEdit = true,
    required this.onUploadTap,
    this.onRemoveTap,
  });

  final String storeName;
  final String? logoUrl;
  final String? logoFileName;
  final bool isUploading;
  final double uploadProgress;
  final bool canEdit;
  final VoidCallback onUploadTap;
  final VoidCallback? onRemoveTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasLogo = logoUrl != null && logoUrl!.trim().isNotEmpty;
    final trimmedStore = storeName.trim();
    final initial = trimmedStore.isNotEmpty
        ? trimmedStore.substring(0, 1).toUpperCase()
        : 'V';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: colors.outline),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: colors.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasLogo
                ? Image.network(
                    logoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        Icons.storefront_rounded,
                        color: colors.primary,
                        size: 28,
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      initial,
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Business Logo', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  logoFileName != null && logoFileName!.isNotEmpty
                      ? 'Uploaded: $logoFileName'
                      : 'JPG, PNG, or WEBP up to 5 MB',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (isUploading) ...<Widget>[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: uploadProgress > 0 ? uploadProgress : null,
                    minHeight: 4,
                  ),
                ] else if (canEdit) ...<Widget>[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: onUploadTap,
                        icon: const Icon(Icons.upload_rounded, size: 16),
                        label: Text(hasLogo ? 'Change Logo' : 'Upload Logo'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      if (hasLogo && onRemoveTap != null)
                        TextButton.icon(
                          onPressed: onRemoveTap,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: AppColors.danger,
                          ),
                          label: const Text(
                            'Remove',
                            style: TextStyle(color: AppColors.danger),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
