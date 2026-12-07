import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// FAQ & Help Centre Screen (`RouteNames.helpCentre` / `RouteNames.faqs`).
/// Renders backend-configured FAQ categories, searchable expandable questions,
/// and Knowledge Hub engineering guides.
class HelpCentreScreen extends ConsumerStatefulWidget {
  const HelpCentreScreen({super.key});

  @override
  ConsumerState<HelpCentreScreen> createState() => _HelpCentreScreenState();
}

class _HelpCentreScreenState extends ConsumerState<HelpCentreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(helpCentreProvider.notifier).load();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(helpCentreProvider);
    final notifier = ref.read(helpCentreProvider.notifier);

    return Scaffold(
      key: const Key('help_centre_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Help Centre & FAQs')),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: AppColors.surfaceWhite,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                children: [
                  BuildoraSearchField(
                    key: const Key('faq_search_field'),
                    controller: _searchCtrl,
                    hintText: 'Search FAQs (delivery, GST, wallet, returns)...',
                    onChanged: notifier.setSearchQuery,
                    onSubmitted: notifier.setSearchQuery,
                    onClear: () => notifier.setSearchQuery(''),
                  ),
                  if (state.categories.length > 1) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final cat in state.categories) ...[
                            ChoiceChip(
                              key: Key('faq_cat_${cat.toLowerCase()}'),
                              label: Text(cat),
                              selected: state.selectedCategory == cat,
                              onSelected: (_) => notifier.setCategory(cat),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.brandOrange500,
                onRefresh: () => notifier.load(forceRefresh: true),
                child: _buildBody(context, state, notifier),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    HelpCentreUiState state,
    HelpCentreNotifier notifier,
  ) {
    if (state.isLoading && !state.hasInitialized) {
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (_, __) =>
            ShimmerBox(height: 76, borderRadius: AppRadius.lgAll),
      );
    }

    if (state.errorMessage != null && state.allFaqs.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.load(forceRefresh: true),
      );
    }

    final faqs = state.filteredFaqs;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxxl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (faqs.isEmpty)
                BuildoraEmptyState(
                  icon: Icons.help_outline_rounded,
                  title: 'No Matching FAQs',
                  subtitle:
                      'Try a different keyword or raise a direct support ticket with our team.',
                  actionLabel: 'Clear Search',
                  onAction: () {
                    _searchCtrl.clear();
                    notifier.setCategory('All');
                    notifier.setSearchQuery('');
                  },
                )
              else
                Material(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.lgAll,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.lgAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < faqs.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          ExpansionTile(
                            key: Key('faq_item_${faqs[i].id}'),
                            title: Text(
                              faqs[i].question,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                faqs[i].category,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: AppColors.brandOrange700),
                              ),
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              0,
                              AppSpacing.lg,
                              AppSpacing.md,
                            ),
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  faqs[i].answer,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                        height: 1.45,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (state.articles.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Help Guides & Knowledge Hub',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final art in state.articles) ...[
                  _GuideCard(
                    article: art,
                    onTap: () => context.push(
                      RouteNames.knowledgeArticleBySlug(art.slug),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  final KnowledgeArticleEntity article;
  final VoidCallback onTap;

  const _GuideCard({required this.article, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: AppColors.brandBlue50,
                child: Icon(Icons.menu_book_outlined,
                    color: AppColors.brandBlue900, size: 18),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${article.category} • ${article.readTimeMinutes} min read',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandOrange700,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      article.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (article.summary.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        article.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                    if (article.tags.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final tag in article.tags.take(3))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandBlue50,
                                borderRadius: AppRadius.smAll,
                              ),
                              child: Text(
                                tag,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.brandBlue900,
                                      fontSize: 10,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Knowledge Hub Directory & Article Viewer (`RouteNames.knowledgeHub` & `RouteNames.knowledgeArticle`).
class KnowledgeHubScreen extends ConsumerStatefulWidget {
  final String? articleSlug;

  const KnowledgeHubScreen({super.key, this.articleSlug});

  @override
  ConsumerState<KnowledgeHubScreen> createState() => _KnowledgeHubScreenState();
}

class _KnowledgeHubScreenState extends ConsumerState<KnowledgeHubScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(helpCentreProvider.notifier).load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(helpCentreProvider);
    final slug = widget.articleSlug;
    final article = slug != null
        ? state.articles.cast<KnowledgeArticleEntity?>().firstWhere(
              (a) => a?.slug == slug,
              orElse: () => null,
            )
        : null;

    return Scaffold(
      key: const Key('knowledge_hub_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(article != null ? article.category : 'Knowledge Hub'),
      ),
      body: SafeArea(
        child: state.isLoading && state.articles.isEmpty
            ? ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: 3,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (_, __) =>
                    ShimmerBox(height: 120, borderRadius: AppRadius.lgAll),
              )
            : article != null
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: AppRadius.xlAll,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusBadge(
                                label: article.category.toUpperCase(),
                                tone: StatusBadgeTone.orange,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                article.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                [
                                  article.author,
                                  '${article.readTimeMinutes} min read',
                                  if (article.publishedAt.isNotEmpty)
                                    article.publishedAt,
                                ].join(' • '),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: AppColors.textMuted),
                              ),
                              if (article.image.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.md),
                                AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: BuildoraNetworkImage(
                                    imageUrl: article.image,
                                    fit: BoxFit.cover,
                                    borderRadius: AppRadius.lgAll,
                                    fallbackIcon: Icons.menu_book_outlined,
                                  ),
                                ),
                              ],
                              const Divider(height: AppSpacing.xl),
                              Text(
                                article.content,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(height: 1.55),
                              ),
                              if (article.tags.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    for (final tag in article.tags)
                                      Chip(
                                        label: Text(tag),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                              ],
                              if (state.articles
                                  .any((a) => a.id != article.id)) ...[
                                const Divider(height: AppSpacing.xl),
                                Text(
                                  'Related Engineering Guides',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                for (final rel in state.articles
                                    .where((a) => a.id != article.id)
                                    .take(3)) ...[
                                  _GuideCard(
                                    article: rel,
                                    onTap: () => context.push(
                                      RouteNames.knowledgeArticleBySlug(
                                        rel.slug,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : state.articles.isEmpty
                    ? BuildoraEmptyState(
                        icon: Icons.menu_book_outlined,
                        title: 'No Guides Published',
                        subtitle:
                            'Construction guides and material best practices will appear here.',
                        actionLabel: 'Refresh',
                        onAction: () => ref
                            .read(helpCentreProvider.notifier)
                            .load(forceRefresh: true),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: state.articles.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final art = state.articles[index];
                          return _GuideCard(
                            article: art,
                            onTap: () => context.push(
                              RouteNames.knowledgeArticleBySlug(art.slug),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
