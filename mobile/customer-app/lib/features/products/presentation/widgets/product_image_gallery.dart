import 'package:flutter/material.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../wishlist/presentation/widgets/animated_wishlist_button.dart';

/// Swipeable product image gallery supporting primary-image ordering,
/// non-intrusive carousel dot indicators (only when multiple images exist),
/// top-left discount badge, and top-right wishlist toggle button.
class ProductImageGallery extends StatefulWidget {
  final List<String> imageUrls;
  final int activeIndex;
  final int discountPercent;
  final String productName;
  final ValueChanged<int> onIndexChanged;
  final bool showWishlistButton;
  final bool isWishlisted;
  final bool isWishlistLoading;
  final bool hasWishlistError;
  final VoidCallback? onToggleWishlist;

  const ProductImageGallery({
    super.key,
    required this.imageUrls,
    required this.activeIndex,
    required this.discountPercent,
    required this.productName,
    required this.onIndexChanged,
    this.showWishlistButton = false,
    this.isWishlisted = false,
    this.isWishlistLoading = false,
    this.hasWishlistError = false,
    this.onToggleWishlist,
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

  @override
  Widget build(BuildContext context) {
    final images = widget.imageUrls;
    final safeIdx =
        images.isEmpty ? 0 : widget.activeIndex.clamp(0, images.length - 1);
    final showDots = images.length > 1;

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
          child: Column(
            children: [
              Expanded(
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
                        key: const Key('pdp_gallery_pageview'),
                        physics: const BouncingScrollPhysics(),
                        controller: _pageController,
                        itemCount: images.length,
                        onPageChanged: widget.onIndexChanged,
                        itemBuilder: (context, index) {
                          final url = images[index];
                          return Padding(
                            key: Key('pdp_gallery_page_$index'),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.md,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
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
                    if (widget.showWishlistButton)
                      Positioned(
                        top: AppSpacing.md,
                        right: AppSpacing.md,
                        child: AnimatedWishlistButton(
                          key: const Key('pdp_wishlist_hook_button'),
                          isWishlisted: widget.isWishlisted,
                          isLoading: widget.isWishlistLoading,
                          hasError: widget.hasWishlistError,
                          outlinedBorder: false,
                          size: 36,
                          onPressed: widget.onToggleWishlist,
                        ),
                      ),
                  ],
                ),
              ),
              if (showDots)
                Padding(
                  key: const Key('pdp_gallery_dots'),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(images.length, (i) {
                      final active = i == safeIdx;
                      return AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : BuildoraMotion.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 14 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.brandBlue800
                              : const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
