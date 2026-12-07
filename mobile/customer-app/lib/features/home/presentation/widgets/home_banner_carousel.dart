import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';

/// Promotional banner carousel backed by `/api/v1/config/store` active banners.
class HomeBannerCarousel extends StatefulWidget {
  final HomeSectionSlice<List<HomeBanner>> slice;
  final VoidCallback onRetry;
  final int etaMinutes;
  final bool isServiceable;
  final String storeCity;

  const HomeBannerCarousel({
    super.key,
    required this.slice,
    required this.onRetry,
    this.etaMinutes = 60,
    this.isServiceable = true,
    this.storeCity = 'Bengaluru',
  });

  @override
  State<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<HomeBannerCarousel> {
  final PageController _pageController = PageController();
  Timer? _autoPlayTimer;
  int _activeIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configureAutoPlay();
  }

  @override
  void didUpdateWidget(covariant HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slice.data.length != widget.slice.data.length) {
      _activeIndex = 0;
      _configureAutoPlay();
    }
  }

  void _configureAutoPlay() {
    _autoPlayTimer?.cancel();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final banners = widget.slice.data;
    if (reduceMotion || banners.length <= 1) return;

    _autoPlayTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients || banners.length <= 1)
        return;
      final next = (_activeIndex + 1) % banners.length;
      _pageController.animateToPage(
        next,
        duration: BuildoraMotion.normal,
        curve: BuildoraMotion.defaultCurve,
      );
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _navigateBanner(BuildContext context, String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      context.push(RouteNames.productListing);
      return;
    }
    if (trimmed.startsWith('/')) {
      context.push(trimmed);
      return;
    }
    context.push(RouteNames.productListing);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slice.isLoading && widget.slice.data.isEmpty) {
      return ShimmerBox(height: 176, borderRadius: AppRadius.xlAll);
    }

    if (widget.slice.errorMessage != null && widget.slice.data.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.campaign_outlined, color: AppColors.brandBlue700),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                widget.slice.errorMessage!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(
              onPressed: widget.onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final banners = widget.slice.data;
    if (banners.isEmpty) {
      // Honest non-promotional architectural header strip when zero banners are configured
      return Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.brandBlue900, AppColors.brandBlue700],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: AppRadius.xlAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusBadge(
              label: 'BUILDORA 60',
              tone: StatusBadgeTone.orange,
              icon: Icons.bolt_rounded,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Build Smart. Deliver Fast.',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              'Direct construction materials from verified vendors with GST billing.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
            ),
          ],
        ),
      );
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final cityLabel =
        widget.storeCity.trim().isNotEmpty ? widget.storeCity.trim() : 'Bengaluru';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 196,
              child: PageView.builder(
                controller: _pageController,
                itemCount: banners.length,
                onPageChanged: (idx) => setState(() => _activeIndex = idx),
                itemBuilder: (ctx, idx) {
                  final banner = banners[idx];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _BannerSlideCard(
                      banner: banner,
                      reserveArrowPadding: banners.length > 1,
                      onTap: () => _navigateBanner(ctx, banner.ctaUrl),
                    ),
                  );
                },
              ),
            ),
            if (banners.length > 1) ...[
              Positioned(
                left: 8,
                child: _BannerArrowButton(
                  key: const Key('home_banner_prev_btn'),
                  tooltip: 'Previous banner',
                  icon: Icons.chevron_left_rounded,
                  onTap: () {
                    final prev =
                        (_activeIndex - 1 + banners.length) % banners.length;
                    _pageController.animateToPage(
                      prev,
                      duration:
                          reduceMotion ? Duration.zero : BuildoraMotion.normal,
                      curve: BuildoraMotion.defaultCurve,
                    );
                  },
                ),
              ),
              Positioned(
                right: 8,
                child: _BannerArrowButton(
                  key: const Key('home_banner_next_btn'),
                  tooltip: 'Next banner',
                  icon: Icons.chevron_right_rounded,
                  onTap: () {
                    final next = (_activeIndex + 1) % banners.length;
                    _pageController.animateToPage(
                      next,
                      duration:
                          reduceMotion ? Duration.zero : BuildoraMotion.normal,
                      curve: BuildoraMotion.defaultCurve,
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        _LiveDarkStoreStatusBar(
          cityLabel: cityLabel,
          etaMinutes: widget.etaMinutes,
          isServiceable: widget.isServiceable,
        ),
        if (banners.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(banners.length, (idx) {
              final active = idx == _activeIndex;
              return AnimatedContainer(
                duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: active ? 20 : 6,
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.brandOrange500
                      : AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _BannerSlideCard extends StatelessWidget {
  final HomeBanner banner;
  final bool reserveArrowPadding;
  final VoidCallback onTap;

  const _BannerSlideCard({
    required this.banner,
    this.reserveArrowPadding = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = BuildoraNetworkImage.isValidRemoteUrl(banner.imageUrl);

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.xlAll,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          gradient: const LinearGradient(
            colors: [AppColors.brandBlue950, AppColors.brandBlue800],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: AppShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              BuildoraNetworkImage(
                imageUrl: banner.imageUrl,
                fit: BoxFit.cover,
              ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.brandBlue950
                        .withValues(alpha: hasImage ? 0.90 : 0.3),
                    AppColors.brandBlue900
                        .withValues(alpha: hasImage ? 0.55 : 0.1),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: reserveArrowPadding ? 44 : AppSpacing.lg,
                vertical: AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (banner.badge.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandOrange500,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        banner.badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        banner.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                      ),
                      if (banner.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          banner.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.86),
                                  ),
                        ),
                      ],
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        banner.ctaLabel,
                        style: const TextStyle(
                          color: AppColors.brandOrange100,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: AppColors.brandOrange100,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerArrowButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _BannerArrowButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
              ),
            ),
            child: Icon(icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _LiveDarkStoreStatusBar extends StatelessWidget {
  final String cityLabel;
  final int etaMinutes;
  final bool isServiceable;

  const _LiveDarkStoreStatusBar({
    required this.cityLabel,
    required this.etaMinutes,
    required this.isServiceable,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home_dark_store_status_bar'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandBlue950,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: AppColors.brandBlue800.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isServiceable
                  ? const Color(0xFF34D399)
                  : AppColors.brandOrange500,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Live $cityLabel Dark Store Network • Online',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isServiceable
                  ? const Color(0xFF064E3B)
                  : AppColors.brandOrange700,
              borderRadius: AppRadius.smAll,
              border: Border.all(
                color: isServiceable
                    ? const Color(0xFF10B981).withValues(alpha: 0.45)
                    : AppColors.brandOrange500,
              ),
            ),
            child: Text(
              isServiceable
                  ? (etaMinutes > 0 ? '${etaMinutes}m ETA' : 'Active Fleet')
                  : 'Check Zone',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
