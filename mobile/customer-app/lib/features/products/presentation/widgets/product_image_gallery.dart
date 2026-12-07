import 'package:flutter/material.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';

/// Swipeable product image gallery supporting primary-image ordering,
/// thumbnail switching, discount pill, and full-screen interactive pinch-to-zoom preview.
class ProductImageGallery extends StatefulWidget {
  final List<String> imageUrls;
  final int activeIndex;
  final int discountPercent;
  final String productName;
  final ValueChanged<int> onIndexChanged;

  const ProductImageGallery({
    super.key,
    required this.imageUrls,
    required this.activeIndex,
    required this.discountPercent,
    required this.productName,
    required this.onIndexChanged,
  });

  @override
  State<ProductImageGallery> createState() => _ProductImageGalleryState();
}

class _ProductImageGalleryState extends State<ProductImageGallery> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.activeIndex);
  }

  @override
  void didUpdateWidget(covariant ProductImageGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex &&
        _pageController.hasClients) {
      final currentPage = _pageController.page?.round();
      if (currentPage != widget.activeIndex) {
        final duration = MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : BuildoraMotion.fast;
        _pageController.animateToPage(
          widget.activeIndex,
          duration: duration,
          curve: BuildoraMotion.defaultCurve,
        );
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openFullScreenPreview(int initialIndex) {
    if (widget.imageUrls.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _FullScreenGalleryDialog(
        imageUrls: widget.imageUrls,
        initialIndex: initialIndex,
        productName: widget.productName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.imageUrls;
    final safeIdx =
        images.isEmpty ? 0 : widget.activeIndex.clamp(0, images.length - 1);

    return Column(
      key: const Key('pdp_image_gallery'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 290,
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (images.isEmpty)
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 56,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: AppSpacing.xs),
                      Text(
                        'No product image available',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                PageView.builder(
                  controller: _pageController,
                  itemCount: images.length,
                  onPageChanged: widget.onIndexChanged,
                  itemBuilder: (context, index) {
                    final url = images[index];
                    return GestureDetector(
                      key: Key('pdp_gallery_page_$index'),
                      onTap: () => _openFullScreenPreview(index),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: BuildoraNetworkImage.isValidRemoteUrl(url)
                            ? BuildoraNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.contain,
                                fallbackIcon: Icons.inventory_2_outlined,
                              )
                            : const Icon(
                                Icons.inventory_2_outlined,
                                size: 56,
                                color: AppColors.textMuted,
                              ),
                      ),
                    );
                  },
                ),
              if (widget.discountPercent > 0)
                Positioned(
                  top: AppSpacing.md,
                  left: AppSpacing.md,
                  child: StatusBadge(
                    label: '${widget.discountPercent}% OFF',
                    tone: StatusBadgeTone.orange,
                  ),
                ),
              if (images.isNotEmpty)
                Positioned(
                  bottom: AppSpacing.md,
                  right: AppSpacing.md,
                  child: InkWell(
                    key: const Key('pdp_zoom_preview_button'),
                    onTap: () => _openFullScreenPreview(safeIdx),
                    borderRadius: AppRadius.smAll,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: AppRadius.smAll,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.zoom_out_map_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            images.length > 1
                                ? '${safeIdx + 1}/${images.length}'
                                : 'Zoom',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 62,
            child: ListView.separated(
              key: const Key('pdp_thumbnails_list'),
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, idx) {
                final isSelected = idx == safeIdx;
                return InkWell(
                  key: Key('pdp_thumb_$idx'),
                  onTap: () => widget.onIndexChanged(idx),
                  borderRadius: AppRadius.mdAll,
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandBlue600
                            : AppColors.border,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: BuildoraNetworkImage.isValidRemoteUrl(images[idx])
                        ? BuildoraNetworkImage(
                            imageUrl: images[idx],
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.inventory_2_outlined,
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        const Wrap(
          key: Key('pdp_gallery_guarantee_badges'),
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            _GalleryGuaranteeChip(
              icon: Icons.verified_rounded,
              label: 'Brand Certified Fresh Stock',
              tint: AppColors.actionGreen,
              bg: AppColors.successBg,
            ),
            _GalleryGuaranteeChip(
              icon: Icons.receipt_long_outlined,
              label: 'Instant B2B GST ITC Invoicing',
              tint: AppColors.brandBlue800,
              bg: AppColors.brandBlue50,
            ),
          ],
        ),
      ],
    );
  }
}

class _GalleryGuaranteeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color tint;
  final Color bg;

  const _GalleryGuaranteeChip({
    required this.icon,
    required this.label,
    required this.tint,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: tint),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: tint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullScreenGalleryDialog extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String productName;

  const _FullScreenGalleryDialog({
    required this.imageUrls,
    required this.initialIndex,
    required this.productName,
  });

  @override
  State<_FullScreenGalleryDialog> createState() =>
      _FullScreenGalleryDialogState();
}

class _FullScreenGalleryDialogState extends State<_FullScreenGalleryDialog> {
  late final PageController _controller;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.productName} (${_currentIndex + 1}/${widget.imageUrls.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('pdp_lightbox_close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.imageUrls.length,
                onPageChanged: (i) => setState(() => _currentIndex = i),
                itemBuilder: (_, idx) {
                  return InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Center(
                      child: BuildoraNetworkImage.isValidRemoteUrl(
                        widget.imageUrls[idx],
                      )
                          ? BuildoraNetworkImage(
                              imageUrl: widget.imageUrls[idx],
                              fit: BoxFit.contain,
                              fallbackIcon: Icons.inventory_2_outlined,
                            )
                          : const Icon(
                              Icons.inventory_2_outlined,
                              color: Colors.white54,
                              size: 64,
                            ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
