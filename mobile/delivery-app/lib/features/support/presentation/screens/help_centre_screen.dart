import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../providers/support_providers.dart';

/// Phase 12 Admin-Managed Help Centre & FAQs Screen (`RoutePaths.helpCentre`).
class HelpCentreScreen extends ConsumerStatefulWidget {
  const HelpCentreScreen({super.key});

  @override
  ConsumerState<HelpCentreScreen> createState() => _HelpCentreScreenState();
}

class _HelpCentreScreenState extends ConsumerState<HelpCentreScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportControllerProvider.notifier).loadHelpCentre();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportControllerProvider);
    final controller = ref.read(supportControllerProvider.notifier);

    final cats = <String>{'ALL'};
    for (final f in state.faqs) {
      cats.add(f.category);
    }

    return AppScaffold(
      appBar: AppHeader(
        title: 'Help Centre & FAQs',
        actions: [
          IconButton(
            onPressed: state.isLoadingHelpCentre
                ? null
                : () => controller.loadHelpCentre(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surfaceWhite,
              border: Border(bottom: BorderSide(color: AppColors.borderLight)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('help_faq_search_field'),
                  controller: _searchController,
                  onSubmitted: (q) => controller.loadHelpCentre(query: q),
                  decoration: InputDecoration(
                    hintText: 'Search FAQs and delivery guides...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    suffixIcon: IconButton(
                      key: const Key('help_faq_search_btn'),
                      onPressed: () => controller.loadHelpCentre(
                          query: _searchController.text),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: cats.map((c) {
                      final selected = state.faqCategoryFilter.toUpperCase() ==
                          c.toUpperCase();
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: selected,
                          onSelected: (_) => controller.loadHelpCentre(
                            category: c,
                            query: _searchController.text,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (state.isLoadingHelpCentre &&
                    state.faqs.isEmpty &&
                    state.articles.isEmpty) {
                  return const AppLoadingIndicator(
                    message: 'Loading Help Centre...',
                  );
                }

                if (state.errorMessage != null &&
                    state.faqs.isEmpty &&
                    state.articles.isEmpty) {
                  return AppErrorView(
                    title: 'Help Centre Unavailable',
                    message: state.errorMessage!,
                    retryLabel: 'Retry',
                    onRetry: () => controller.loadHelpCentre(),
                  );
                }

                if (state.faqs.isEmpty && state.articles.isEmpty) {
                  return AppEmptyView(
                    icon: Icons.menu_book_outlined,
                    title: 'No Published Help Content Found',
                    message:
                        'Try a broader search keyword or contact BUILDORA Support directly.',
                    actionLabel: 'Reload',
                    onAction: () {
                      _searchController.clear();
                      controller.loadHelpCentre(category: 'ALL', query: '');
                    },
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    if (state.faqs.isNotEmpty) ...[
                      const SectionHeader(title: 'Frequently Asked Questions'),
                      const SizedBox(height: AppSpacing.sm),
                      ...state.faqs.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            child: ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: Text(
                                f.question,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                f.category,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: AppColors.textMuted),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      f.answer,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (state.articles.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const SectionHeader(title: 'Operational Guides'),
                      const SizedBox(height: AppSpacing.sm),
                      ...state.articles.map(
                        (a) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppStatusBadge(
                                  label: a.category,
                                  tone: AppStatusTone.info,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  a.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  a.body ?? a.summary,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
