import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../providers/compare_provider.dart';

/// Side-by-side technical specifications comparison screen (`/compare`, up to 4 items),
/// matching Customer Website `ComparePage.tsx`.
class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key});

  String _formatDelivery(CompareProductItem item) {
    if (item.deliverySpeedAvailable.contains('ASAP_60') || item.isAsap60) {
      return '60-Min Express';
    }
    if (item.deliverySpeedAvailable.contains('EXPRESS_90')) {
      return '90-Min Express';
    }
    if (item.deliverySpeedAvailable.contains('SCHEDULED')) {
      return 'Scheduled Slot';
    }
    if (item.deliverySpeedAvailable.contains('NEXT_DAY')) {
      return 'Next-Day Dispatch';
    }
    return 'Standard Dispatch';
  }

  String _specValueFor(CompareProductItem item, String label) {
    for (final s in item.specifications) {
      if (s.label.trim().toLowerCase() == label.toLowerCase()) {
        return s.value;
      }
    }
    return '—';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(compareProvider);

    final specKeys = <String>[];
    final seenKeys = <String>{};
    for (final item in items) {
      for (final s in item.specifications) {
        final clean = s.label.trim();
        if (clean.isNotEmpty && seenKeys.add(clean.toLowerCase())) {
          specKeys.add(clean);
        }
      }
    }

    return Scaffold(
      key: const Key('compare_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text('Compare Specs (${items.length}/4)'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              key: const Key('compare_clear_btn'),
              onPressed: () => ref.read(compareProvider.notifier).clear(),
              child: const Text('Clear All'),
            ),
        ],
      ),
      body: SafeArea(
        child: items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BuildoraEmptyState(
                        icon: Icons.compare_arrows_rounded,
                        title: 'No Products in Compare',
                        subtitle:
                            'Open any construction material page and tap "Compare Specs" to compare prices, brands, and technical grades side by side.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      BuildoraPrimaryButton(
                        label: 'Browse Materials',
                        onPressed: () => context.go(RouteNames.productListing),
                      ),
                    ],
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue50,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: AppColors.brandBlue100),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 18,
                            color: AppColors.brandBlue800,
                          ),
                          SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Scroll horizontally to compare technical specifications, pricing, and delivery speed.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.brandBlue900,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Table(
                          defaultColumnWidth: const FixedColumnWidth(168),
                          columnWidths: const {
                            0: FixedColumnWidth(124),
                          },
                          border: const TableBorder(
                            horizontalInside:
                                BorderSide(color: AppColors.border, width: 1),
                            verticalInside:
                                BorderSide(color: AppColors.border, width: 1),
                          ),
                          children: [
                            // Header Product Cards Row
                            TableRow(
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceSubtle,
                              ),
                              children: [
                                const _HeaderCell(label: 'Material'),
                                for (final item in items)
                                  _ProductHeaderCell(
                                    item: item,
                                    onTap: () => context.push(
                                      '/products/${Uri.encodeComponent(item.slug)}',
                                    ),
                                    onRemove: () => ref
                                        .read(compareProvider.notifier)
                                        .removeItem(item.id),
                                  ),
                              ],
                            ),
                            _buildRow(
                              'Price',
                              items
                                  .map(
                                    (e) =>
                                        '${AppConstants.formatInr(e.price)}${e.mrp > e.price ? ' (MRP ${AppConstants.formatInr(e.mrp)})' : ''}',
                                  )
                                  .toList(),
                              boldValues: true,
                            ),
                            _buildRow(
                              'Brand',
                              items
                                  .map(
                                    (e) => e.brand.isNotEmpty ? e.brand : '—',
                                  )
                                  .toList(),
                            ),
                            _buildRow(
                              'Rating',
                              items
                                  .map(
                                    (e) => e.rating != null && e.rating! > 0
                                        ? '${e.rating!.toStringAsFixed(1)} ★ (${e.reviewCount})'
                                        : 'New',
                                  )
                                  .toList(),
                            ),
                            _buildRow(
                              'Stock',
                              items
                                  .map(
                                    (e) => e.inStock && e.availableStock > 0
                                        ? 'In Stock (${e.availableStock})'
                                        : 'Out of Stock',
                                  )
                                  .toList(),
                            ),
                            _buildRow(
                              'Delivery',
                              items.map(_formatDelivery).toList(),
                            ),
                            _buildRow(
                              'Min Order',
                              items
                                  .map((e) => '${e.moq} ${e.unit}')
                                  .toList(),
                            ),
                            if (items.any((e) => e.rewardPointsPerUnit > 0))
                              _buildRow(
                                'Rewards',
                                items
                                    .map(
                                      (e) => e.rewardPointsPerUnit > 0
                                          ? '+${e.rewardPointsPerUnit} pts/unit'
                                          : '—',
                                    )
                                    .toList(),
                              ),
                            for (final key in specKeys)
                              _buildRow(
                                key,
                                items
                                    .map((item) => _specValueFor(item, key))
                                    .toList(),
                              ),
                            // Action Row: Add to Cart
                            TableRow(
                              children: [
                                const _HeaderCell(label: 'Action'),
                                for (final item in items)
                                  Padding(
                                    padding: const EdgeInsets.all(AppSpacing.sm),
                                    child: SizedBox(
                                      height: 36,
                                      child: ElevatedButton(
                                        key: Key('compare_add_${item.id}'),
                                        onPressed: item.inStock &&
                                                item.availableStock > 0
                                            ? () async {
                                                final res = await ref
                                                    .read(cartProvider.notifier)
                                                    .addItem(
                                                      CartAddRequest(
                                                        productId: item.id,
                                                        quantity: item.moq,
                                                        expectedUnitPrice:
                                                            item.price,
                                                        name: item.name,
                                                        slug: item.slug,
                                                        brand: item.brand,
                                                        imageUrl: item.imageUrl,
                                                        unit: item.unit,
                                                        price: item.price,
                                                        mrp: item.mrp,
                                                        gstRate: item.gstRate,
                                                        moq: item.moq,
                                                        rewardPointsPerUnit: item
                                                            .rewardPointsPerUnit,
                                                        maxStock:
                                                            item.availableStock,
                                                        isAsap60: item.isAsap60,
                                                        vendorId: item.vendorId,
                                                        vendorName:
                                                            item.vendorName,
                                                      ),
                                                    );
                                                if (!context.mounted) return;
                                                BuildoraFeedback.showSnackbar(
                                                  context,
                                                  message: res.success
                                                      ? '${item.name} added to cart.'
                                                      : (res.message ??
                                                          'Unable to add to cart.'),
                                                  tone: res.success
                                                      ? BuildoraFeedbackTone
                                                          .success
                                                      : BuildoraFeedbackTone
                                                          .error,
                                                );
                                              }
                                            : null,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.actionGreen,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          elevation: 0,
                                        ),
                                        child: const Text(
                                          'ADD TO CART',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  TableRow _buildRow(
    String label,
    List<String> values, {
    bool boldValues = false,
  }) {
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        for (final val in values)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Text(
              val,
              style: TextStyle(
                fontSize: 12,
                fontWeight: boldValues ? FontWeight.w900 : FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
      ],
    );
  }
}

class _HeaderCell extends StatelessWidget {
  final String label;
  const _HeaderCell({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _ProductHeaderCell extends StatelessWidget {
  final CompareProductItem item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ProductHeaderCell({
    required this.item,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (item.discount > 0)
                StatusBadge(
                  label: '${item.discount}% OFF',
                  tone: StatusBadgeTone.orange,
                )
              else
                const SizedBox.shrink(),
              const Spacer(),
              InkWell(
                key: Key('compare_remove_${item.id}'),
                onTap: onRemove,
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: AppRadius.smAll,
                  child: Container(
                    height: 76,
                    width: double.infinity,
                    color: AppColors.surfaceWhite,
                    child: BuildoraNetworkImage.isValidRemoteUrl(item.imageUrl)
                        ? BuildoraNetworkImage(
                            imageUrl: item.imageUrl,
                            fit: BoxFit.cover,
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.textMuted,
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
