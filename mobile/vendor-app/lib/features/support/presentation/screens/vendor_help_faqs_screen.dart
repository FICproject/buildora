import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../providers/support_controller.dart';

class VendorHelpFaqsScreen extends ConsumerStatefulWidget {
  const VendorHelpFaqsScreen({super.key});

  @override
  ConsumerState<VendorHelpFaqsScreen> createState() =>
      _VendorHelpFaqsScreenState();
}

class _VendorHelpFaqsScreenState extends ConsumerState<VendorHelpFaqsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportControllerProvider.notifier).loadHelpContent();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(supportControllerProvider);
    final ctrl = ref.read(supportControllerProvider.notifier);
    final faqs = state.visibleFaqs;

    return Scaffold(
      appBar: AppBar(title: const Text('Help Centre & FAQs')),
      body: RefreshIndicator(
        onRefresh: () => ctrl.loadHelpContent(),
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            TextField(
              controller: _searchCtrl,
              onChanged: ctrl.setFaqSearch,
              decoration: const InputDecoration(
                hintText: 'Search FAQs by keyword or topic...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: state.availableFaqCategories.map((cat) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: state.faqCategory == cat,
                      onSelected: (_) => ctrl.setFaqCategory(cat),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (state.isLoadingFaqs && state.faqs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null && state.faqs.isEmpty)
              AppCard(
                child: Column(
                  children: <Widget>[
                    Text(
                      state.errorMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => ctrl.loadHelpContent(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (faqs.isEmpty)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: <Widget>[
                      const Icon(Icons.search_off_rounded, size: 36),
                      const SizedBox(height: 8),
                      Text(
                        'No matching FAQs found',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...faqs.map(
                (faq) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 8),
                      title: Text(
                        faq.question,
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: StatusBadge(
                            label: faq.category,
                            tone: StatusTone.info,
                          ),
                        ),
                      ),
                      children: <Widget>[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            faq.answer,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (state.articles.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text('Knowledge Guides', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              ...state.articles.map(
                (art) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(art.title, style: theme.textTheme.titleMedium),
                        if (art.summary.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(art.summary, style: theme.textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
