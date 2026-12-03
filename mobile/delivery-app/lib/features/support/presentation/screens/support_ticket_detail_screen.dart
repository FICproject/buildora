import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../providers/support_providers.dart';

/// Phase 12 Support Ticket Detail & Conversation Screen (`RoutePaths.supportTicketDetail`).
class SupportTicketDetailScreen extends ConsumerStatefulWidget {
  final String ticketId;

  const SupportTicketDetailScreen({
    super.key,
    required this.ticketId,
  });

  @override
  ConsumerState<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState
    extends ConsumerState<SupportTicketDetailScreen> {
  final TextEditingController _replyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(supportControllerProvider.notifier)
          .loadTicketDetail(widget.ticketId);
    });
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    final ok = await ref
        .read(supportControllerProvider.notifier)
        .addReply(ticketId: widget.ticketId, message: text);
    if (ok && mounted) {
      _replyCtrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportControllerProvider);
    final controller = ref.read(supportControllerProvider.notifier);

    final cachedMatch = state.tickets.where(
        (t) => t.id == widget.ticketId || t.ticketNumber == widget.ticketId);
    final ticket = state.selectedTicket?.id == widget.ticketId ||
            state.selectedTicket?.ticketNumber == widget.ticketId
        ? state.selectedTicket
        : (cachedMatch.isNotEmpty ? cachedMatch.first : null);

    return AppScaffold(
      appBar: AppHeader(
        title: ticket?.ticketNumber ?? 'Ticket Detail',
        actions: [
          IconButton(
            key: const Key('support_detail_refresh_btn'),
            onPressed: state.isLoadingDetail
                ? null
                : () => controller.loadTicketDetail(widget.ticketId),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoadingDetail && ticket == null) {
            return const AppLoadingIndicator(
                message: 'Loading ticket thread...');
          }

          if (ticket == null) {
            return AppErrorView(
              title: 'Support Ticket Unavailable',
              message: state.detailErrorMessage ??
                  'Unable to load this support ticket.',
              retryLabel: 'Retry',
              onRetry: () => controller.loadTicketDetail(widget.ticketId),
            );
          }

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: ResponsivePadding(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      ticket.ticketNumber,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: AppColors.brandBlue900,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  AppStatusBadge(
                                    label: ticket.status.replaceAll('_', ' '),
                                    tone: ticket.isClosedOrResolved
                                        ? AppStatusTone.success
                                        : AppStatusTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                ticket.subject,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  AppStatusBadge(
                                    label: ticket.category,
                                    tone: AppStatusTone.neutral,
                                  ),
                                  AppStatusBadge(
                                    label: 'Priority: ${ticket.priority}',
                                    tone: AppStatusTone.neutral,
                                  ),
                                  if (ticket.orderId != null)
                                    AppStatusBadge(
                                      label: '#${ticket.orderId}',
                                      tone: AppStatusTone.neutral,
                                    ),
                                ],
                              ),
                              if (ticket.resolutionNote != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.successBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Resolution: ${ticket.resolutionNote}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: AppColors.safetyGreenDark,
                                        ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const SectionHeader(title: 'Conversation Thread'),
                        const SizedBox(height: AppSpacing.sm),
                        ...ticket.messages.map(
                          (m) => Align(
                            alignment: m.isPartner
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin:
                                  const EdgeInsets.only(bottom: AppSpacing.sm),
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: m.isPartner
                                    ? AppColors.brandBlue50
                                    : AppColors.surfaceWhite,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: AppColors.borderLight),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.senderName ??
                                        (m.isPartner
                                            ? 'You'
                                            : 'BUILDORA Support'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: m.isPartner
                                              ? AppColors.brandBlue900
                                              : AppColors.brandOrange500,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    m.message,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatHistoryTimestamp(m.timestamp),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (state.actionErrorMessage != null)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    state.actionErrorMessage!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                child: ticket.isClosedOrResolved
                    ? Text(
                        'This support ticket is ${ticket.status.toLowerCase()}. Create a new ticket if you need further help.',
                        key: const Key('support_ticket_locked_banner'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('support_reply_field'),
                              controller: _replyCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Write a reply to support...',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          IconButton(
                            key: const Key('support_send_reply_btn'),
                            onPressed: state.isSendingReply ? null : _sendReply,
                            icon: const Icon(Icons.send_rounded),
                            color: AppColors.brandBlue900,
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
