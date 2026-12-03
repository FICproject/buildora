import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../../auth/presentation/widgets/legal_policy_sheet.dart';
import '../../data/models/support_models.dart';
import '../providers/support_controller.dart';

class VendorSupportCentreScreen extends ConsumerStatefulWidget {
  const VendorSupportCentreScreen({super.key});

  @override
  ConsumerState<VendorSupportCentreScreen> createState() =>
      _VendorSupportCentreScreenState();
}

class _VendorSupportCentreScreenState
    extends ConsumerState<VendorSupportCentreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportControllerProvider.notifier).loadTickets();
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
    final colors = theme.colorScheme;
    final state = ref.watch(supportControllerProvider);
    final ctrl = ref.read(supportControllerProvider.notifier);
    final visibleTickets = state.visibleTickets;

    return VendorShellScaffold(
      currentRoute: RoutePaths.support,
      appBar: AppBar(
        title: const Text('Support & Help Centre'),
        actions: <Widget>[
          IconButton(
            tooltip: state.sortNewestFirst ? 'Newest First' : 'Oldest First',
            onPressed: ctrl.toggleSortOrder,
            icon: Icon(
              state.sortNewestFirst
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.supportCreateTicket),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New Ticket'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ctrl.loadTickets(),
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            AppCard(
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Partner Support Desk',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Helpline: 1800-419-6060 (Mon–Sat, 08:00 AM–08:00 PM) · Response SLA: 4 business hours',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.tonalIcon(
                        onPressed: () => context.push(RoutePaths.supportFaqs),
                        icon: const Icon(Icons.help_outline_rounded, size: 18),
                        label: const Text('Help Centre & FAQs'),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            context.push(RoutePaths.supportCreateTicket),
                        icon: const Icon(Icons.confirmation_number_outlined,
                            size: 18),
                        label: const Text('Create Ticket'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => LegalPolicySheet.show(
                          context,
                          type: LegalDocumentType.terms,
                        ),
                        icon: const Icon(Icons.policy_outlined, size: 18),
                        label: const Text('Policies'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _searchCtrl,
              onChanged: ctrl.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search by Ticket ID or subject...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <String>[
                  'ALL',
                  'OPEN',
                  'IN_PROGRESS',
                  'RESOLVED',
                  'CLOSED',
                ].map((status) {
                  final selected = state.statusFilter == status;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status.replaceAll('_', ' ')),
                      selected: selected,
                      onSelected: (_) => ctrl.setStatusFilter(status),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'My Support Tickets (${visibleTickets.length})',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (state.isLoadingTickets && state.tickets.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null && state.tickets.isEmpty)
              AppCard(
                child: Column(
                  children: <Widget>[
                    Text(
                      state.errorMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => ctrl.loadTickets(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (visibleTickets.isEmpty)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.support_agent_outlined,
                        size: 40,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No support tickets found',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Browse Help Centre FAQs or create a new support ticket.',
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...visibleTickets.map(
                (tkt) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _TicketSummaryCard(
                    ticket: tkt,
                    onTap: () =>
                        context.push('${RoutePaths.support}/${tkt.id}'),
                  ),
                ),
              ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

class _TicketSummaryCard extends StatelessWidget {
  const _TicketSummaryCard({
    required this.ticket,
    required this.onTap,
  });

  final VendorSupportTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusTone = switch (ticket.status) {
      'RESOLVED' => StatusTone.success,
      'CLOSED' => StatusTone.neutral,
      'IN_PROGRESS' || 'ASSIGNED' => StatusTone.info,
      _ => StatusTone.warning,
    };
    final priorityTone = switch (ticket.priority) {
      'HIGH' || 'URGENT' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
    final dateText = _formatDate(
        ticket.updatedAt.isNotEmpty ? ticket.updatedAt : ticket.createdAt);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  ticket.ticketNumber,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              StatusBadge(label: ticket.priority, tone: priorityTone),
              const SizedBox(width: 6),
              StatusBadge(
                label: ticket.status.replaceAll('_', ' '),
                tone: statusTone,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            ticket.subject,
            style: theme.textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            '${SupportCategoryOptions.labelFor(ticket.category)} · Updated $dateText · ${ticket.messages.length} message(s)',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy').format(dt);
  }
}
