import 'package:flutter/material.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/cart_entities.dart';
import 'cart_quantity_selector.dart';

/// Displays one vendor's grouped cart lines with verified supplier attribution,
/// vendor subtotal, stock/price alerts, quantity updates, Save for Later & removal.
class CartVendorGroupCard extends StatelessWidget {
  final CartVendorGroup group;
  final Set<String> pendingLineKeys;
  final ValueChanged<CartItemEntity> onOpenProduct;
  final void Function(CartItemEntity item, int nextQuantity) onChangeQuantity;
  final ValueChanged<CartItemEntity> onRemoveItem;
  final ValueChanged<CartItemEntity> onMoveToWishlist;

  const CartVendorGroupCard({
    super.key,
    required this.group,
    required this.pendingLineKeys,
    required this.onOpenProduct,
    required this.onChangeQuantity,
    required this.onRemoveItem,
    required this.onMoveToWishlist,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('cart_vendor_group_${group.vendorId}'),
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
          // Vendor Ownership Header
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceSubtle,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue50,
                    borderRadius: AppRadius.smAll,
                  ),
                  child: const Icon(
                    Icons.storefront_outlined,
                    size: 17,
                    color: AppColors.brandBlue800,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              group.vendorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (group.vendorVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified_rounded,
                              size: 15,
                              color: AppColors.brandBlue700,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '${group.items.length} ${group.items.length == 1 ? 'item' : 'items'}${group.vendorCity.isNotEmpty ? ' • Ships from ${group.vendorCity}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Vendor Subtotal',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 10,
                          ),
                    ),
                    Text(
                      AppConstants.formatInr(group.vendorSubtotal),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: AppColors.brandBlue900,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Vendor Cart Lines
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: group.items.length,
            separatorBuilder: (_, __) => const Divider(
              height: 1,
              color: AppColors.border,
            ),
            itemBuilder: (context, idx) {
              final item = group.items[idx];
              final isBusy = pendingLineKeys.contains(item.lineKey);
              return _CartLineTile(
                item: item,
                isBusy: isBusy,
                onOpenProduct: () => onOpenProduct(item),
                onChangeQuantity: (q) => onChangeQuantity(item, q),
                onRemove: () => onRemoveItem(item),
                onMoveToWishlist: () => onMoveToWishlist(item),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CartLineTile extends StatelessWidget {
  final CartItemEntity item;
  final bool isBusy;
  final VoidCallback onOpenProduct;
  final ValueChanged<int> onChangeQuantity;
  final VoidCallback onRemove;
  final VoidCallback onMoveToWishlist;

  const _CartLineTile({
    required this.item,
    required this.isBusy,
    required this.onOpenProduct,
    required this.onChangeQuantity,
    required this.onRemove,
    required this.onMoveToWishlist,
  });

  @override
  Widget build(BuildContext context) {
    final unavailable =
        !item.isAvailable || !item.inStock || item.effectiveMaxCap <= 0;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: unavailable ? 0.82 : 1.0,
      child: Padding(
        key: Key('cart_line_${item.lineKey}'),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onOpenProduct,
                  child: ClipRRect(
                    borderRadius: AppRadius.mdAll,
                    child: Container(
                      width: 72,
                      height: 72,
                      color: AppColors.surfaceSubtle,
                      child: BuildoraNetworkImage(
                        imageUrl: item.imageUrl,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.inventory_2_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.brand.isNotEmpty)
                        Text(
                          item.brand.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.brandBlue700,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                        ),
                      GestureDetector(
                        onTap: onOpenProduct,
                        child: Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                        ),
                      ),
                      if (item.selectedOptions.isNotEmpty ||
                          (item.variantName != null &&
                              item.variantName!.isNotEmpty)) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: item.selectedOptions.isNotEmpty
                              ? item.selectedOptions.entries
                                  .map(
                                    (e) => _MetaChip(
                                      label: '${e.key}: ${e.value}',
                                    ),
                                  )
                                  .toList()
                              : [_MetaChip(label: item.variantName!)],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            AppConstants.formatInr(item.effectiveUnitPrice),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (item.mrp > item.effectiveUnitPrice)
                            Text(
                              AppConstants.formatInr(item.mrp),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                    color: AppColors.textMuted,
                                  ),
                            ),
                          Text(
                            '/ ${item.unit}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (item.bulkDiscountPercentage > 0)
                            StatusBadge(
                              label:
                                  '${item.bulkDiscountPercentage.toStringAsFixed(0)}% BULK OFF',
                              tone: StatusBadgeTone.success,
                            ),
                        ],
                      ),
                      if (item.rewardPointsPerUnit > 0) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.stars_rounded,
                                size: 13,
                                color: Color(0xFFD97706),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                item.quantity > 1
                                    ? '+${item.totalEstimatedRewardPoints} pts (${item.rewardPointsPerUnit} pts/unit)'
                                    : '+${item.totalEstimatedRewardPoints} reward pts',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: const Color(0xFF92400E),
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  key: Key('cart_remove_${item.lineKey}'),
                  tooltip: 'Remove item',
                  onPressed: isBusy ? null : onRemove,
                  constraints:
                      const BoxConstraints.tightFor(width: 32, height: 32),
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),

            // Stock, Price Change & Unavailable Feedback
            if (unavailable) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: AppRadius.smAll,
                  border:
                      Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.issueMessage ??
                            'Unavailable for checkout. Please remove this item.',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: isBusy ? null : onRemove,
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              if (item.hasPriceChanged) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.brandOrange50,
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: AppColors.brandOrange500.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.trending_up_rounded,
                        size: 14,
                        color: AppColors.brandOrange600,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Price updated from ${AppConstants.formatInr(item.previousUnitPrice!)} to ${AppConstants.formatInr(item.effectiveUnitPrice)}',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.brandOrange700,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (item.hasInsufficientStock) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_outlined,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Only ${item.effectiveMaxCap} units available (${item.quantity} selected).',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                      TextButton(
                        onPressed: isBusy
                            ? null
                            : () => onChangeQuantity(item.effectiveMaxCap),
                        child: Text('Set ${item.effectiveMaxCap}'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusBadge(
                              label: item.effectiveMaxCap <= 5
                                  ? 'Only ${item.effectiveMaxCap} left'
                                  : 'In Stock',
                              tone: item.effectiveMaxCap <= 5
                                  ? StatusBadgeTone.warning
                                  : StatusBadgeTone.success,
                            ),
                            if (item.isAsap60)
                              const StatusBadge(
                                label: '60 MIN',
                                tone: StatusBadgeTone.info,
                                icon: Icons.bolt_rounded,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          key: Key('cart_move_wishlist_${item.lineKey}'),
                          onTap: isBusy ? null : onMoveToWishlist,
                          borderRadius: AppRadius.smAll,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bookmark_border_rounded,
                                  size: 15,
                                  color: AppColors.brandBlue700,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Move to Wishlist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: AppColors.brandBlue700,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CartQuantitySelector(
                        key: Key('cart_qty_selector_${item.lineKey}'),
                        quantity: item.quantity,
                        minQuantity: item.minDecreaseFloor,
                        maxQuantity: item.effectiveMaxCap,
                        isLoading: isBusy,
                        onDecrement: () => onChangeQuantity(item.quantity - 1),
                        onIncrement: () => onChangeQuantity(item.quantity + 1),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.lineMrpTotal > item.totalPrice) ...[
                            Text(
                              AppConstants.formatInr(item.lineMrpTotal),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                    color: AppColors.textMuted,
                                  ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            AppConstants.formatInr(item.totalPrice),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final String label;

  const _MetaChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
