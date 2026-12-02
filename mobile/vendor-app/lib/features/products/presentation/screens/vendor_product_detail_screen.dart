import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/product_models.dart';
import '../../domain/product_validators.dart';
import '../providers/product_providers.dart';
import '../widgets/product_status_badge.dart';

class VendorProductDetailScreen extends ConsumerStatefulWidget {
  const VendorProductDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  ConsumerState<VendorProductDetailScreen> createState() =>
      _VendorProductDetailScreenState();
}

class _VendorProductDetailScreenState
    extends ConsumerState<VendorProductDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(productDetailControllerProvider(widget.productId).notifier)
          .load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = productDetailControllerProvider(widget.productId);
    final state = ref.watch(provider);

    ref.listen<String?>(provider.select((s) => s.feedbackMessage), (_, next) {
      if (next != null && next.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next)));
        ref.read(provider.notifier).clearFeedback();
      }
    });

    final product = state.product;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(product?.name ?? 'Product Details'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          if (product != null) ...<Widget>[
            IconButton(
              tooltip: 'Edit product',
              onPressed: state.isMutating
                  ? null
                  : () => context.push('/products/${product.id}/edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete product',
              onPressed:
                  state.isMutating ? null : () => _confirmDelete(product),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.danger),
            ),
          ],
        ],
      ),
      body: state.isLoading && product == null
          ? const Center(child: CircularProgressIndicator())
          : product == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 48,
                          color: AppColors.danger,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          state.errorMessage ?? 'Product not found.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: () => ref
                              .read(provider.notifier)
                              .load(forceRefresh: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(provider.notifier).load(forceRefresh: true),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: <Widget>[
                      _buildStatusBanners(context, product),
                      _buildHeaderCard(product),
                      const SizedBox(height: AppSpacing.md),
                      if (product.imageItems.isNotEmpty) ...<Widget>[
                        _buildGalleryCard(product),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _buildPricingAndStockCard(product, state.isMutating),
                      const SizedBox(height: AppSpacing.md),
                      if (product.variants.isNotEmpty ||
                          product.bulkPricing.isNotEmpty ||
                          product.categoryAttributes.isNotEmpty ||
                          product.specifications.isNotEmpty) ...<Widget>[
                        _buildAttributesAndVariantsCard(product),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _buildContentAndPolicyCard(product),
                      const SizedBox(height: AppSpacing.md),
                      if (product.rejectionHistory.isNotEmpty ||
                          product.versionHistory.isNotEmpty)
                        _buildApprovalAuditCard(product),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
      bottomNavigationBar: product == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: <Widget>[
                    if (product.canToggleActive) ...<Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: state.isMutating
                              ? null
                              : () =>
                                  ref.read(provider.notifier).toggleActive(),
                          icon: Icon(
                            product.isActive
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          label: Text(
                            product.isActive ? 'Mark Inactive' : 'Mark Active',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: state.isMutating
                            ? null
                            : () =>
                                context.push('/products/${product.id}/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(
                          product.approvalStatus ==
                                  ProductApprovalStatus.rejected
                              ? 'Correct & Resubmit'
                              : 'Edit Product',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatusBanners(BuildContext context, VendorProductModel product) {
    final banners = <Widget>[];
    if (product.approvalStatus == ProductApprovalStatus.rejected &&
        (product.rejectionReason ?? '').isNotEmpty) {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.report_problem_outlined,
                      color: AppColors.danger, size: 18),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Rejected by Company Admin',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.danger),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                product.rejectionReason!,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      );
    }
    if (product.isSuspended) {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
          ),
          child: Text(
            'Suspended by Admin: ${product.suspensionReason ?? 'Compliance review in progress.'}',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.danger),
          ),
        ),
      );
    }
    if (product.isRevisionPending) {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.pending_actions_rounded,
                  color: AppColors.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Catalog revision submitted and pending Company Admin review. Your previously approved version stays live.',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!product.categoryHierarchyActive) {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Notice: This product’s category hierarchy is currently inactive. Select an active category if resubmitting or changing category.',
            style: AppTextStyles.caption.copyWith(color: AppColors.textPrimary),
          ),
        ),
      );
    }
    return Column(children: banners);
  }

  Widget _buildHeaderCard(VendorProductModel product) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ProductStatusBadge(status: product.displayStatus),
                const SizedBox(width: AppSpacing.xs),
                ProductTagChip(
                  label: 'v${product.version}',
                  color: AppColors.textSecondary,
                  backgroundColor: AppColors.surfaceSubtle,
                ),
                if (product.isNewLaunch &&
                    (product.newLaunchCollectionTitle ?? '')
                        .isNotEmpty) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  ProductTagChip(
                    label: product.newLaunchCollectionTitle!,
                    color: AppColors.primary,
                    backgroundColor: AppColors.primarySoft,
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(product.name, style: AppTextStyles.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'SKU: ${product.sku}  ·  Brand: ${product.brand}',
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              product.categoryPathLabel,
              style: AppTextStyles.caption.copyWith(color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGalleryCard(VendorProductModel product) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Product Photos (${product.imageItems.length})',
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: product.imageItems.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (_, index) {
                  final img = product.imageItems[index];
                  final isPrimary =
                      img.id == product.primaryImageId || index == 0;
                  return Stack(
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 112,
                          height: 112,
                          color: AppColors.surfaceSubtle,
                          child: CachedNetworkImage(
                            imageUrl: img.url,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                      if (isPrimary)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Primary',
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPricingAndStockCard(
      VendorProductModel product, bool isMutating) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Pricing, Tax & Fulfilment',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _infoRow(
              'Selling Price / MRP',
              '${formatProductInr(product.price)} / ${formatProductInr(product.mrp)}'
                  '${product.discountPercent > 0 ? ' (${product.discountPercent}% OFF)' : ''}',
            ),
            _infoRow(
              'GST & HSN',
              '${product.gstRate}% GST${(product.hsnCode ?? '').isNotEmpty ? ' · HSN ${product.hsnCode}' : ''}',
            ),
            _infoRow(
              'Unit & Pack',
              '${product.unit}${(product.packSize ?? '').isNotEmpty ? ' · ${product.packSize}' : ''}',
            ),
            _infoRow(
              'Available Stock / MOQ',
              '${product.stockCount} ${product.unit} · MOQ ${product.moq}',
            ),
            if ((product.warehouseLocation ?? '').isNotEmpty)
              _infoRow('Dispatch Hub', product.warehouseLocation!),
            if (product.deliverySpeedAvailable.isNotEmpty)
              _infoRow(
                'Delivery Modes',
                product.deliverySpeedAvailable.join(', '),
              ),
            _infoRow('Cash on Delivery',
                product.codAvailable ? 'Enabled' : 'Disabled'),
          ],
        ),
      ),
    );
  }

  Widget _buildAttributesAndVariantsCard(VendorProductModel product) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Specifications, Variants & Bulk Tiers',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final entry in product.categoryAttributes.entries)
              _infoRow(
                entry.key,
                entry.value is List
                    ? (entry.value as List).join(', ')
                    : entry.value.toString(),
              ),
            for (final entry in product.specifications.entries)
              if (!product.categoryAttributes.containsKey(entry.key))
                _infoRow(entry.key, entry.value),
            if (product.variants.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text('Variants (${product.variants.length})',
                  style: AppTextStyles.labelLarge),
              const SizedBox(height: 6),
              for (final v in product.variants)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${v.label} (${v.sku})',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textPrimary),
                        ),
                      ),
                      Text(
                        '${formatProductInr(v.price)} · Stock ${v.stockCount}',
                        style: AppTextStyles.caption
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
            if (product.bulkPricing.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              const Text('Bulk Tier Pricing', style: AppTextStyles.labelLarge),
              const SizedBox(height: 6),
              for (final tier in product.bulkPricing)
                _infoRow(
                  '${tier.minQty}+ units',
                  '${formatProductInr(tier.price)} / unit',
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContentAndPolicyCard(VendorProductModel product) {
    final plainDescription = ProductValidators.stripHtmlToText(
      product.descriptionHtml.isNotEmpty
          ? product.descriptionHtml
          : product.description,
    );
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Highlights, Description & Return Policy',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (product.highlights.isNotEmpty) ...<Widget>[
              const Text('Key Highlights', style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              for (final hl in product.highlights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text('• ',
                          style: TextStyle(color: AppColors.primary)),
                      Expanded(
                          child: Text(hl, style: AppTextStyles.bodyMedium)),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (plainDescription.isNotEmpty) ...<Widget>[
              const Text('Description', style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              Text(plainDescription, style: AppTextStyles.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (product.faqs.isNotEmpty) ...<Widget>[
              Text('FAQs (${product.faqs.length})',
                  style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              for (final faq in product.faqs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Q: ${faq.question}',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.textPrimary),
                      ),
                      Text('A: ${faq.answer}', style: AppTextStyles.caption),
                    ],
                  ),
                ),
            ],
            const Divider(),
            const Text('Return & Exchange Policy',
                style: AppTextStyles.labelLarge),
            const SizedBox(height: 4),
            _infoRow(
                'Policy Type', product.returnExchangePolicy.policyType.label),
            if (product.returnExchangePolicy.policyType.allowsReturn)
              _infoRow(
                'Return Window',
                '${product.returnExchangePolicy.returnWindowDays} days',
              ),
            if (product.returnExchangePolicy.policyType.allowsExchange)
              _infoRow(
                'Exchange Window',
                '${product.returnExchangePolicy.exchangeWindowDays} days',
              ),
            const SizedBox(height: 6),
            Text(
              ProductValidators.mandatoryProtectionNote,
              style: AppTextStyles.caption.copyWith(color: AppColors.info),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApprovalAuditCard(VendorProductModel product) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Approval & Version History',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (product.rejectionHistory.isNotEmpty) ...<Widget>[
              Text('Previous Rejections',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: AppColors.danger)),
              const SizedBox(height: 4),
              for (final rej in product.rejectionHistory)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history_rounded,
                      size: 18, color: AppColors.danger),
                  title: Text(rej.reason, style: AppTextStyles.bodyMedium),
                  subtitle: Text(
                    'v${rej.version ?? 1} · ${rej.rejectedBy ?? 'Admin'} · ${rej.rejectedAt}',
                    style: AppTextStyles.caption,
                  ),
                ),
            ],
            for (final ver in product.versionHistory.take(6))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.timeline_rounded,
                    size: 18, color: AppColors.primary),
                title: Text('v${ver.version} · ${ver.action}',
                    style: AppTextStyles.labelMedium),
                subtitle: Text(
                  '${ver.actor ?? 'Vendor'} · ${ver.timestamp}',
                  style: AppTextStyles.caption,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 136,
            child: Text(label, style: AppTextStyles.caption),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(VendorProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text(
          'Permanently delete "${product.name}" (SKU: ${product.sku})?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final deleted = await ref
          .read(productDetailControllerProvider(widget.productId).notifier)
          .deleteProduct();
      if (deleted && mounted) {
        context.pop();
      }
    }
  }
}
