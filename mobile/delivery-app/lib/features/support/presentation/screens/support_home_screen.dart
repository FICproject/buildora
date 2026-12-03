import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../providers/support_providers.dart';

/// Phase 12 Delivery Partner Support Home & My Tickets Screen (`RoutePaths.support`).
class SupportHomeScreen extends ConsumerStatefulWidget {
  const SupportHomeScreen({super.key});

  @override
  ConsumerState<SupportHomeScreen> createState() => _SupportHomeScreenState();
}

class _SupportHomeScreenState extends ConsumerState<SupportHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  static const _statuses = ['ALL', 'OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportControllerProvider.notifier).initialize();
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
    final auth = ref.watch(authSessionProvider);
    final contact = state.metadata?.contact;

    return AppScaffold(
      appBar: AppHeader(
        title: 'Support & Help Centre',
        actions: [
          IconButton(
            key: const Key('support_help_centre_btn'),
            tooltip: 'Help Centre & FAQs',
            onPressed: () => context.push(RoutePaths.helpCentre),
            icon: const Icon(Icons.menu_book_outlined),
          ),
          IconButton(
            key: const Key('support_refresh_btn'),
            tooltip: 'Refresh Tickets',
            onPressed: state.isRefreshing ? null : () => controller.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: auth.isAuthenticated
          ? FloatingActionButton.extended(
              key: const Key('support_create_ticket_fab'),
              onPressed: () => context.push(RoutePaths.createSupportTicket),
              icon: const Icon(Icons.add_comment_outlined),
              label: const Text('New Ticket'),
            )
          : null,
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner session...',
            );
          }

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  border: Border(
                    bottom: BorderSide(color: AppColors.borderLight),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('support_open_faqs_btn'),
                          onPressed: () => context.push(RoutePaths.helpCentre),
                          icon:
                              const Icon(Icons.help_outline_rounded, size: 18),
                          label: const Text('FAQs & Guides'),
                        ),
                        ElevatedButton.icon(
                          key: const Key('support_open_new_ticket_btn'),
                          onPressed: () =>
                              context.push(RoutePaths.createSupportTicket),
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: const Text('Create Ticket'),
                        ),
                      ],
                    ),
                    if (contact != null &&
                        (contact.supportPhone != null ||
                            contact.supportEmail != null)) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        [
                          if (contact.supportPhone != null)
                            'Helpdesk: ${contact.supportPhone}',
                          if (contact.supportEmail != null)
                            contact.supportEmail!,
                        ].join(' • '),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      key: const Key('support_search_field'),
                      controller: _searchController,
                      onSubmitted: controller.applySearch,
                      decoration: InputDecoration(
                        hintText: 'Search ticket #, Order #, or subject...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              controller.applySearch(_searchController.text),
                          icon:
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _statuses.map((st) {
                          final selected = state.statusFilter == st;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              key: Key('support_filter_${st.toLowerCase()}'),
                              label: Text(st.replaceAll('_', ' ')),
                              selected: selected,
                              onSelected: (_) => controller.setStatusFilter(st),
                              selectedColor: AppColors.brandBlue900,
                              backgroundColor: AppColors.surfaceSubtle,
                              labelStyle: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: selected
                                        ? AppColors.surfaceWhite
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildTicketsBody(context, state, controller)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTicketsBody(
    BuildContext context,
    SupportState state,
    SupportController controller,
  ) {
    if (state.isLoading && state.tickets.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading support tickets...');
    }

    if (state.errorMessage != null && state.tickets.isEmpty) {
      return AppErrorView(
        title: 'Unable to Load Tickets',
        message: state.errorMessage!,
        retryLabel: 'Retry',
        onRetry: () => controller.initialize(),
      );
    }

    if (state.tickets.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => controller.refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppEmptyView(
              icon: Icons.support_agent_outlined,
              title: 'No Support Tickets',
              message:
                  'Check our Help Centre FAQs or raise a new ticket if you need operational or payout support.',
              actionLabel: 'Browse FAQs',
              onAction: () => context.push(RoutePaths.helpCentre),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => controller.refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: state.tickets.length,
        itemBuilder: (context, index) {
          final t = state.tickets[index];
          final tone = switch (t.status.toUpperCase()) {
            'RESOLVED' || 'CLOSED' => AppStatusTone.success,
            'IN_PROGRESS' => AppStatusTone.warning,
            _ => AppStatusTone.info,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              key: Key('support_ticket_card_${t.id}'),
              onTap: () =>
                  context.push(RoutePaths.supportTicketDetailFor(t.id)),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.ticketNumber,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      AppStatusBadge(
                        label: t.status.replaceAll('_', ' '),
                        tone: tone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.subject,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      AppStatusBadge(
                        label: t.category,
                        tone: AppStatusTone.neutral,
                      ),
                      if (t.orderId != null)
                        AppStatusBadge(
                          label: '#${t.orderId}',
                          tone: AppStatusTone.neutral,
                        ),
                      Text(
                        formatHistoryTimestamp(t.updatedAt ?? t.createdAt),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
