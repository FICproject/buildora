import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// My Support Tickets History Screen (`RouteNames.supportTickets`).
/// Displays backend-persisted customer tickets newest-first with status filters,
/// search, pull-to-refresh, and pagination.
class SupportTicketsScreen extends ConsumerStatefulWidget {
  const SupportTicketsScreen({super.key});

  @override
  ConsumerState<SupportTicketsScreen> createState() =>
      _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends ConsumerState<SupportTicketsScreen> {
  static final DateFormat _dtFmt = DateFormat('dd MMM yyyy, hh:mm a');
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(supportTicketsProvider.notifier).loadInitial();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      ref.read(supportTicketsProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportTicketsProvider);
    final notifier = ref.read(supportTicketsProvider.notifier);

    const statusOptions = [
      ('ALL', 'All'),
      ('OPEN', 'Open'),
      ('IN_PROGRESS', 'In Progress'),
      ('RESOLVED', 'Resolved'),
      ('CLOSED', 'Closed'),
    ];

    return Scaffold(
      key: const Key('support_tickets_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('My Support Tickets'),
        actions: [
          IconButton(
            key: const Key('tickets_new_btn'),
            tooltip: 'New Ticket',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => context.push(RouteNames.supportNewTicket),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tickets_fab_new'),
        backgroundColor: AppColors.brandOrange500,
        foregroundColor: Colors.white,
        onPressed: () => context.push(RouteNames.supportNewTicket),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Ticket'),
      ),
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
                    key: const Key('tickets_search_field'),
                    controller: _searchCtrl,
                    hintText: 'Search by ticket #, subject, or order...',
                    onSubmitted: notifier.setSearchQuery,
                    onClear: () => notifier.setSearchQuery(''),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (code, label) in statusOptions) ...[
                          ChoiceChip(
                            key: Key(
                                'ticket_status_filter_${code.toLowerCase()}'),
                            label: Text(label),
                            selected: state.statusFilter == code,
                            onSelected: (_) => notifier.setStatusFilter(code),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.brandOrange500,
                onRefresh: () => notifier.loadInitial(forceRefresh: true),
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
    SupportTicketsUiState state,
    SupportTicketsNotifier notifier,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (_, __) =>
            ShimmerBox(height: 112, borderRadius: AppRadius.lgAll),
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.loadInitial(forceRefresh: true),
      );
    }

    if (state.items.isEmpty) {
      return LayoutBuilder(
        builder: (ctx, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: BuildoraEmptyState(
              icon: Icons.support_agent_outlined,
              title: 'No Support Tickets Found',
              subtitle: state.statusFilter != 'ALL' ||
                      state.searchQuery.isNotEmpty
                  ? 'No tickets match your current filter criteria.'
                  : 'All your orders are running smoothly! Create a ticket if you ever need site or payment assistance.',
              actionLabel: state.statusFilter != 'ALL'
                  ? 'Show All Tickets'
                  : 'Raise Support Ticket',
              onAction: () {
                if (state.statusFilter != 'ALL') {
                  notifier.setStatusFilter('ALL');
                } else {
                  context.push(RouteNames.supportNewTicket);
                }
              },
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.separated(
          controller: _scrollCtrl,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxxl * 2,
          ),
          itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            if (index >= state.items.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            final t = state.items[index];
            return _TicketCard(
              ticket: t,
              createdLabel: _formatDate(t.createdAt),
              updatedLabel: _formatDate(t.updatedAt),
              onTap: () => context.push(RouteNames.supportTicketDetail(t.id)),
            );
          },
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dtFmt.format(dt);
  }
}

class _TicketCard extends StatelessWidget {
  final SupportTicketEntity ticket;
  final String createdLabel;
  final String updatedLabel;
  final VoidCallback onTap;

  const _TicketCard({
    required this.ticket,
    required this.createdLabel,
    required this.updatedLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        key: Key('ticket_card_${ticket.id}'),
        onTap: onTap,
        borderRadius: AppRadius.lgAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${ticket.ticketNumber} • ${ticket.category}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandOrange700,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  StatusBadge.fromStatus(ticket.status.apiValue),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ticket.subject,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (ticket.orderId != null && ticket.orderId!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Related Order: #${ticket.orderId}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.brandBlue800,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
              const Divider(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Created: $createdLabel',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                    ),
                  ),
                  Text(
                    'Updated: $updatedLabel',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
