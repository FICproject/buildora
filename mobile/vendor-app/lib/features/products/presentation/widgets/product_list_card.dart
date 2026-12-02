import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/product_models.dart';
import 'product_status_badge.dart';

class ProductListCard extends StatelessWidget {
  const ProductListCard({
    super.key,
    required this.product,
    required this.isMutating,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onToggleActive,
  });

  final VendorProductModel product;
  final bool isMutating;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onToggleActive;

  @override
  Widget build(BuildContext context) {
    final thumbnail = product.primaryThumbnailUrl;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _buildThumbnail(thumbnail),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                product.name,
                                style: AppTextStyles.titleMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            ProductStatusBadge(
                              status: product.displayStatus,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'SKU: ${product.sku}${product.brand.isNotEmpty ? ' · ${product.brand}' : ''}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.categoryPathLabel,
                          style: AppTextStyles.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              formatProductInr(product.price),
                              style: AppTextStyles.titleMedium.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                            if (product.mrp > product.price)
                              Text(
                                formatProductInr(product.mrp),
                                style: AppTextStyles.caption.copyWith(
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            if (product.discountPercent > 0)
                              ProductTagChip(
                                label: '${product.discountPercent}% OFF',
                                color: AppColors.success,
                                backgroundColor: AppColors.successSoft,
                              ),
                            ProductTagChip(
                              label:
                                  'Stock: ${product.stockCount} ${product.unit}',
                              color: product.stockCount <= 0
                                  ? AppColors.danger
                                  : (product.stockCount <=
                                          product.lowStockThreshold
                                      ? AppColors.warning
                                      : AppColors.textSecondary),
                              backgroundColor: product.stockCount <= 0
                                  ? AppColors.dangerSoft
                                  : (product.stockCount <=
                                          product.lowStockThreshold
                                      ? AppColors.warningSoft
                                      : AppColors.surfaceSubtle),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (product.isRevisionPending ||
                  !product.categoryHierarchyActive ||
                  (product.approvalStatus == ProductApprovalStatus.rejected &&
                      (product.rejectionReason ?? '').isNotEmpty)) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  children: <Widget>[
                    if (product.isRevisionPending)
                      const ProductTagChip(
                        label: 'Revision Pending Admin Approval',
                        color: AppColors.warning,
                        backgroundColor: AppColors.warningSoft,
                        icon: Icons.pending_actions_rounded,
                      ),
                    if (!product.categoryHierarchyActive)
                      const ProductTagChip(
                        label: 'Category Inactive',
                        color: AppColors.warning,
                        backgroundColor: AppColors.warningSoft,
                        icon: Icons.warning_amber_rounded,
                      ),
                  ],
                ),
                if (product.approvalStatus == ProductApprovalStatus.rejected &&
                    (product.rejectionReason ?? '').isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Admin Rejection Note: ${product.rejectionReason}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
              const Divider(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  if (product.canToggleActive && onToggleActive != null)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Switch.adaptive(
                            value: product.isActive,
                            activeTrackColor: AppColors.success,
                            onChanged:
                                isMutating ? null : (_) => onToggleActive!(),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            product.isActive ? 'Visible' : 'Hidden',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: product.isActive
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Expanded(
                      child: Text(
                        product.variants.isNotEmpty
                            ? '${product.variants.length} variant(s)'
                            : '${product.imageItems.length} photo(s)',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: isMutating ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(
                      product.approvalStatus == ProductApprovalStatus.rejected
                          ? 'Fix & Resubmit'
                          : 'Edit',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete product',
                    onPressed: isMutating ? null : onDelete,
                    icon: isMutating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.danger,
                            size: 20,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(String? url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 72,
        height: 72,
        color: AppColors.surfaceSubtle,
        child: url != null && url.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.textMuted,
                ),
              )
            : const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.textMuted,
              ),
      ),
    );
  }
}
