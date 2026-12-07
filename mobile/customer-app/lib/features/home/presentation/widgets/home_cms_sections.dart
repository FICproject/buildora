import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/home_entities.dart';

/// Shared navigation helper for published Admin Website Content CTAs.
Future<void> openHomeCmsDestination(
  BuildContext context,
  String rawUrl,
) async {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) {
    context.push(RouteNames.productListing);
    return;
  }
  if (trimmed.startsWith('/')) {
    context.push(trimmed);
    return;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    return;
  }
  context.push(RouteNames.productListing);
}

/// Compact dismissible Top Announcement Bar (`ANNOUNCEMENT`) rendered inside Home.
class HomeAnnouncementBar extends StatefulWidget {
  final List<HomeCmsBlock> announcements;
  final Set<String> dismissedIds;
  final ValueChanged<String> onDismiss;

  const HomeAnnouncementBar({
    super.key,
    required this.announcements,
    required this.dismissedIds,
    required this.onDismiss,
  });

  @override
  State<HomeAnnouncementBar> createState() => _HomeAnnouncementBarState();
}

class _HomeAnnouncementBarState extends State<HomeAnnouncementBar> {
  int _activeIndex = 0;

  @override
  Widget build(BuildContext context) {
    final visible = widget.announcements
        .where((a) => !widget.dismissedIds.contains(a.id))
        .toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    final current = visible[_activeIndex % visible.length];

    return Container(
      key: const Key('home_top_announcement_bar'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandBlue950,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.brandBlue800),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (current.badge.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.brandOrange500,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                current.badge.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: InkWell(
              onTap: current.ctaUrl.isNotEmpty
                  ? () => openHomeCmsDestination(context, current.ctaUrl)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    current.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (current.subtitle.isNotEmpty)
                    Text(
                      current.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 10.5,
                      ),
                    ),
                  if (current.ctaLabel.isNotEmpty && current.ctaUrl.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${current.ctaLabel} ->',
                        style: const TextStyle(
                          color: AppColors.brandOrange100,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (visible.length > 1)
            IconButton(
              tooltip: 'Next Announcement',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                setState(
                    () => _activeIndex = (_activeIndex + 1) % visible.length);
              },
              icon: const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white70,
                size: 18,
              ),
            ),
          IconButton(
            key: Key('dismiss_announcement_${current.id}'),
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onDismiss(current.id),
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white70,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders Admin-published Featured Deal Blocks (`DEAL`) cleanly on Home and DealsScreen.
class HomeCmsDealBlocksSection extends StatelessWidget {
  final List<HomeCmsBlock> deals;

  const HomeCmsDealBlocksSection({
    super.key,
    required this.deals,
  });

  @override
  Widget build(BuildContext context) {
    if (deals.isEmpty) return const SizedBox.shrink();

    return Column(
      key: const Key('home_cms_deal_blocks'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Featured Deal Highlights',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: deals.any((d) => d.imageUrl.isNotEmpty) ? 210 : 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: deals.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (ctx, idx) {
              final deal = deals[idx];
              return InkWell(
                borderRadius: AppRadius.lgAll,
                onTap: () => openHomeCmsDestination(ctx, deal.ctaUrl),
                child: Container(
                  width: 268,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: AppRadius.lgAll,
                    border: Border.all(
                      color: AppColors.brandOrange500.withValues(alpha: 0.35),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (BuildoraNetworkImage.isValidRemoteUrl(deal.imageUrl))
                        SizedBox(
                          height: 76,
                          width: double.infinity,
                          child: BuildoraNetworkImage(
                            imageUrl: deal.imageUrl,
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.local_offer_outlined,
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (deal.badge.isNotEmpty) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.brandOrange50,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        deal.badge,
                                        style: const TextStyle(
                                          color: AppColors.brandOrange600,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    deal.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  if (deal.subtitle.isNotEmpty)
                                    Text(
                                      deal.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                              if (deal.ctaLabel.isNotEmpty)
                                Text(
                                  '${deal.ctaLabel} ->',
                                  style: const TextStyle(
                                    color: AppColors.brandOrange600,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Renders Admin-published New Launch Highlight spotlights (`NEW_LAUNCH`).
class HomeCmsNewLaunchHighlights extends StatelessWidget {
  final List<HomeCmsBlock> highlights;

  const HomeCmsNewLaunchHighlights({
    super.key,
    required this.highlights,
  });

  @override
  Widget build(BuildContext context) {
    if (highlights.isEmpty) return const SizedBox.shrink();

    return Column(
      key: const Key('home_cms_new_launch_highlights'),
      children: [
        for (final item in highlights) ...[
          InkWell(
            borderRadius: AppRadius.lgAll,
            onTap: () => openHomeCmsDestination(
              context,
              item.ctaUrl.isNotEmpty ? item.ctaUrl : RouteNames.newLaunches,
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.brandBlue950, AppColors.brandBlue800],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: AppRadius.lgAll,
              ),
              child: Row(
                children: [
                  if (BuildoraNetworkImage.isValidRemoteUrl(item.imageUrl)) ...[
                    ClipRRect(
                      borderRadius: AppRadius.mdAll,
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: BuildoraNetworkImage(
                          imageUrl: item.imageUrl,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.new_releases_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.badge.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandOrange500,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              item.badge,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (item.subtitle.isNotEmpty)
                          Text(
                            item.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                            ),
                          ),
                        if (item.ctaLabel.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${item.ctaLabel} ->',
                              style: const TextStyle(
                                color: AppColors.brandOrange100,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

/// Renders Admin-configured Custom Homepage Sections (`HOMEPAGE_SECTION`) dynamically.
class HomeCmsCustomSections extends StatelessWidget {
  final List<HomeCmsBlock> sections;

  const HomeCmsCustomSections({
    super.key,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const SizedBox.shrink();

    return Column(
      key: const Key('home_cms_custom_sections'),
      children: [
        for (final section in sections) ...[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.xlAll,
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (BuildoraNetworkImage.isValidRemoteUrl(section.imageUrl))
                  SizedBox(
                    height: 136,
                    width: double.infinity,
                    child: BuildoraNetworkImage(
                      imageUrl: section.imageUrl,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.view_carousel_outlined,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (section.badge.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brandBlue50,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            section.badge,
                            style: const TextStyle(
                              color: AppColors.brandBlue900,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      Text(
                        section.title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (section.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          section.subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (section.highlights.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: section.highlights
                              .take(6)
                              .map(
                                (chip) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceSubtle,
                                    borderRadius: AppRadius.smAll,
                                  ),
                                  child: Text(
                                    chip,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      if (section.ctaLabel.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        TextButton.icon(
                          onPressed: () =>
                              openHomeCmsDestination(context, section.ctaUrl),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon:
                              const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: Text(section.ctaLabel),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }
}
