import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/new_launch_entities.dart';
import '../providers/new_launches_providers.dart';

/// Main New Launches showcase screen (`RouteNames.newLaunches`) displaying curated
/// promotional campaigns and published approved launch products.
class NewLaunchesScreen extends ConsumerStatefulWidget {
  const NewLaunchesScreen({super.key});

  @override
  ConsumerState<NewLaunchesScreen> createState() => _NewLaunchesScreenState();
}

class _NewLaunchesScreenState extends ConsumerState<NewLaunchesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(newLaunchesProvider.notifier).loadOverview();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newLaunchesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('New Launches')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(newLaunchesProvider.notifier)
              .loadOverview(forceRefresh: true),
          child: _buildBody(context, state),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, NewLaunchesState state) {
    if (state.isLoading && state.data.collections.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 3,
        itemBuilder: (_, __) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ShimmerBox(height: 140, borderRadius: AppRadius.lgAll),
        ),
      );
    }

    if (state.errorMessage != null && state.data.collections.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => ref
            .read(newLaunchesProvider.notifier)
            .loadOverview(forceRefresh: true),
      );
    }

    final collections = state.data.collections;
    final products = state.data.products;

    if (collections.isEmpty && products.isEmpty) {
      return BuildoraEmptyState(
        icon: Icons.rocket_launch_outlined,
        title: 'No New Launches Yet',
        subtitle: 'Check back soon for newly launched building products.',
        actionLabel: 'Back to Home',
        onAction: () => context.go(RouteNames.home),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 840,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (collections.isNotEmpty) ...[
              Text(
                'Promotional Launch Campaigns',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final col in collections) ...[
                _CollectionCampaignCard(
                  collection: col,
                  onTap: () =>
                      context.push(RouteNames.newLaunchBySlug(col.slug)),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              const SizedBox(height: AppSpacing.md),
            ],
            if (products.isNotEmpty) ...[
              Text(
                'Latest Approved Products (${products.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              StorefrontProductGrid(
                products: products,
                fallbackRoute: RouteNames.newLaunches,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CollectionCampaignCard extends StatelessWidget {
  final NewLaunchCollection collection;
  final VoidCallback onTap;

  const _CollectionCampaignCard({
    required this.collection,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('new_launch_col_${collection.slug}'),
      onTap: onTap,
      borderRadius: AppRadius.xlAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            if (collection.bannerImageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: AppRadius.mdAll,
                child: CachedNetworkImage(
                  imageUrl: collection.bannerImageUrl,
                  width: 82,
                  height: 82,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => _fallbackIcon(),
                ),
              )
            else
              _fallbackIcon(),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusBadge(
                    label: collection.badgeText.isNotEmpty
                        ? collection.badgeText
                        : 'NEW LAUNCH',
                    tone: StatusBadgeTone.orange,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    collection.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (collection.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      collection.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '${collection.productCount} products • Explore →',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.brandBlue700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackIcon() {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
      ),
      child: const Icon(
        Icons.rocket_launch_rounded,
        color: AppColors.brandBlue900,
        size: 32,
      ),
    );
  }
}
