import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../products/domain/entities/product_entities.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/repositories/cart_repository.dart';
import '../providers/cart_providers.dart';
import '../providers/product_card_actions.dart';
import 'cart_quantity_selector.dart';

/// Compact bottom sheet allowing customers to pick an exact purchasable
/// variant from Home, Search, or Wishlist product cards without guessing.
class QuickVariantPickerSheet extends ConsumerStatefulWidget {
  final String productSlug;
  final String productName;
  final VoidCallback? onAddedToCart;

  const QuickVariantPickerSheet({
    super.key,
    required this.productSlug,
    required this.productName,
    this.onAddedToCart,
  });

  static Future<void> show(
    BuildContext context, {
    required String productSlug,
    required String productName,
    VoidCallback? onAddedToCart,
  }) {
    return BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Select Option',
      child: QuickVariantPickerSheet(
        productSlug: productSlug,
        productName: productName,
        onAddedToCart: onAddedToCart,
      ),
    );
  }

  @override
  ConsumerState<QuickVariantPickerSheet> createState() =>
      _QuickVariantPickerSheetState();
}

class _QuickVariantPickerSheetState
    extends ConsumerState<QuickVariantPickerSheet> {
  ProductDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prod = await ref
          .read(productRepositoryProvider)
          .loadProductDetail(widget.productSlug);
      if (!mounted) return;
      setState(() {
        _detail = prod;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load product options right now.';
      });
    }
  }

  Future<void> _addVariant(ProductDetail prod, ProductVariantItem v) async {
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: '/products/${Uri.encodeComponent(prod.slug)}',
    )) {
      return;
    }
    if (!mounted) return;
    final res = await ref.read(cartProvider.notifier).addItem(
          CartAddRequest(
            productId: prod.id,
            variantId: v.id,
            quantity: v.moq,
            expectedUnitPrice: v.price,
            name: '${prod.name} (${v.name})',
            slug: prod.slug,
            brand: prod.brand,
            imageUrl: v.imageUrl.isNotEmpty
                ? v.imageUrl
                : (prod.imageUrls.isNotEmpty ? prod.imageUrls.first : ''),
            unit: v.name,
            price: v.price,
            mrp: v.mrp,
            gstRate: prod.gstRate ?? 18,
            moq: v.moq,
            maxStock: v.stock ?? prod.availableStock,
            isAsap60: prod.isAsap60,
            vendorId: prod.vendorId,
            vendorName: prod.vendorName,
            variantName: v.name,
            selectedOptions: v.attributes,
          ),
        );
    if (!mounted) return;
    if (res.success) {
      widget.onAddedToCart?.call();
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Added ${prod.name} (${v.name}) to cart.',
        tone: BuildoraFeedbackTone.success,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);

    if (_loading) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShimmerBox(height: 60),
          SizedBox(height: AppSpacing.sm),
          ShimmerBox(height: 60),
        ],
      );
    }

    if (_error != null || _detail == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_error ?? 'Options unavailable.',
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          BuildoraPrimaryButton(label: 'Retry', onPressed: _load),
        ],
      );
    }

    final prod = _detail!;
    final variants = prod.variants;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            prod.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: variants.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, idx) {
                final v = variants[idx];
                final qty = cartState.quantityFor(prod.id, v.id);
                final busy = cartState.isLineBusy(prod.id, v.id);
                final cap = v.stock ?? prod.availableStock;
                final available = v.isCombinable && cap > 0;
                final thumbUrl = v.imageUrl.isNotEmpty
                    ? v.imageUrl
                    : (prod.imageUrls.isNotEmpty ? prod.imageUrls.first : '');
                final savings = (v.mrp > v.price) ? (v.mrp - v.price) : 0.0;

                return Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(
                      color: qty > 0 ? AppColors.actionGreen : AppColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: AppRadius.smAll,
                        child: Container(
                          width: 44,
                          height: 44,
                          color: AppColors.surfaceSubtle,
                          child: BuildoraNetworkImage.isValidRemoteUrl(thumbUrl)
                              ? BuildoraNetworkImage(
                                  imageUrl: thumbUrl,
                                  fit: BoxFit.cover,
                                )
                              : const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 20,
                                  color: AppColors.textMuted,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  AppConstants.formatInr(v.price),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                                if (v.mrp > v.price)
                                  Text(
                                    AppConstants.formatInr(v.mrp),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          decoration:
                                              TextDecoration.lineThrough,
                                          color: AppColors.textMuted,
                                        ),
                                  ),
                                if (savings > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.successBg,
                                      borderRadius: AppRadius.smAll,
                                    ),
                                    child: Text(
                                      'Save ${AppConstants.formatInr(savings)}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.actionGreen,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              !available
                                  ? 'Out of Stock'
                                  : (cap <= 10
                                      ? 'Only $cap units left'
                                      : 'In Stock ($cap available)'),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: !available
                                        ? AppColors.error
                                        : (cap <= 10
                                            ? AppColors.warning
                                            : AppColors.actionGreen),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      if (!available)
                        const Text(
                          'Unavailable',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        )
                      else if (qty > 0)
                        CartQuantitySelector(
                          quantity: qty,
                          compact: true,
                          minQuantity: v.moq,
                          maxQuantity: cap,
                          isLoading: busy,
                          onDecrement: () =>
                              ref.read(cartProvider.notifier).updateQuantity(
                                    productId: prod.id,
                                    variantId: v.id,
                                    quantity: qty - 1,
                                  ),
                          onIncrement: () =>
                              ref.read(cartProvider.notifier).updateQuantity(
                                    productId: prod.id,
                                    variantId: v.id,
                                    quantity: qty + 1,
                                  ),
                        )
                      else
                        SizedBox(
                          height: 36,
                          child: OutlinedButton(
                            onPressed: busy ? null : () => _addVariant(prod, v),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.actionGreen,
                                width: 1.3,
                              ),
                              foregroundColor: AppColors.actionGreen,
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.smAll,
                              ),
                            ),
                            child: busy
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text(
                                    'ADD',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: AppRadius.smAll,
            ),
            child: Text(
              '${(prod.gstRate ?? 18).round()}% GST • ${prod.isAsap60 ? '60-Min Site Delivery' : 'Verified Site Dispatch'}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.push('/products/${Uri.encodeComponent(prod.slug)}');
            },
            child: const Text('View Full Product Details'),
          ),
        ],
      ),
    );
  }
}
