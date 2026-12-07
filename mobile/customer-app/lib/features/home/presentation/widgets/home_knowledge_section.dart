import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../support/domain/entities/support_entities.dart';
import '../../../support/presentation/providers/support_providers.dart';

/// Homepage "Knowledge Hub & Construction Tips" horizontal preview strip
/// backed by `/api/v1/knowledge-hub` via [helpCentreProvider].
class HomeKnowledgeSection extends ConsumerStatefulWidget {
  const HomeKnowledgeSection({super.key});

  @override
  ConsumerState<HomeKnowledgeSection> createState() =>
      _HomeKnowledgeSectionState();
}

class _HomeKnowledgeSectionState extends ConsumerState<HomeKnowledgeSection> {
  bool _requestedLoad = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted || _requestedLoad) return;
      _requestedLoad = true;
      final s = ref.read(helpCentreProvider);
      if (s.articles.isEmpty && !s.hasInitialized && !s.isLoading) {
        ref.read(helpCentreProvider.notifier).load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(
      helpCentreProvider.select((s) => s.articles),
    );
    if (articles.isEmpty) {
      return const SizedBox.shrink();
    }

    final preview = articles.take(3).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        key: const Key('home_knowledge_section'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BuildoraSectionHeader(
            title: 'Knowledge Hub & Construction Tips',
            subtitle:
                'Expert structural guidance, IS code standards & renovation advice.',
            actionLabel: 'Read Articles',
            onActionTap: () => context.push(RouteNames.knowledgeHub),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 236,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: preview.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (ctx, idx) {
                final article = preview[idx];
                return _HomeKnowledgeCard(
                  article: article,
                  onTap: () => ctx.push(
                    RouteNames.knowledgeArticleBySlug(article.slug),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeKnowledgeCard extends StatelessWidget {
  final KnowledgeArticleEntity article;
  final VoidCallback onTap;

  const _HomeKnowledgeCard({
    required this.article,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = BuildoraNetworkImage.isValidRemoteUrl(article.image);
    return SizedBox(
      width: 264,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.xlAll,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 102,
                width: double.infinity,
                child: hasImage
                    ? BuildoraNetworkImage(
                        imageUrl: article.image,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.brandBlue900,
                              AppColors.brandBlue700,
                            ],
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.menu_book_rounded,
                            color: Colors.white70,
                            size: 32,
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article.category.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: AppColors.brandOrange600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        article.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${article.readTimeMinutes} min read',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text(
                              'Read Article →',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.brandBlue800,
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
}
