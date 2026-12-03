import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/support_models.dart';
import '../providers/support_controller.dart';

class VendorTicketDetailScreen extends ConsumerStatefulWidget {
  const VendorTicketDetailScreen({
    super.key,
    required this.ticketId,
  });

  final String ticketId;

  @override
  ConsumerState<VendorTicketDetailScreen> createState() =>
      _VendorTicketDetailScreenState();
}

class _VendorTicketDetailScreenState
    extends ConsumerState<VendorTicketDetailScreen> {
  final TextEditingController _replyCtrl = TextEditingController();
  final List<SupportAttachment> _replyAttachments = <SupportAttachment>[];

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

  Future<void> _attachToReply() async {
    final picked = await ref.read(kycFilePickerProvider).pickKycDocument();
    if (picked == null) return;
    final uploaded = await ref
        .read(supportControllerProvider.notifier)
        .uploadAttachment(bytes: picked.bytes, fileName: picked.fileName);
    if (uploaded != null && mounted) {
      setState(() => _replyAttachments.add(uploaded));
    }
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    final ok = await ref.read(supportControllerProvider.notifier).sendReply(
          ticketId: widget.ticketId,
          text: text,
          attachments: List<SupportAttachment>.from(_replyAttachments),
        );
    if (ok && mounted) {
      _replyCtrl.clear();
      setState(() => _replyAttachments.clear());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(supportControllerProvider);
    final ctrl = ref.read(supportControllerProvider.notifier);
    final ticket = state.selectedTicket?.id == widget.ticketId ||
            state.selectedTicket?.ticketNumber == widget.ticketId
        ? state.selectedTicket
        : state.tickets.cast<VendorSupportTicket?>().firstWhere(
              (t) =>
                  t?.id == widget.ticketId ||
                  t?.ticketNumber == widget.ticketId,
              orElse: () => null,
            );

    ref.listen<String?>(
      supportControllerProvider.select((s) => s.errorMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(next), backgroundColor: AppColors.danger),
            );
          ctrl.clearMessages();
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(ticket?.ticketNumber ?? 'Ticket Details'),
      ),
      body: state.isLoadingDetail && ticket == null
          ? const Center(child: CircularProgressIndicator())
          : ticket == null
              ? Center(
                  child: Padding(
                    padding: AppSpacing.screenPadding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          state.errorMessage ?? 'Support ticket not found.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () =>
                              ctrl.loadTicketDetail(widget.ticketId),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => ctrl.loadTicketDetail(ticket.id),
                        child: ListView(
                          padding: AppSpacing.screenPadding,
                          children: <Widget>[
                            AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          ticket.ticketNumber,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(color: colors.primary),
                                        ),
                                      ),
                                      StatusBadge(
                                        label:
                                            ticket.status.replaceAll('_', ' '),
                                        tone: ticket.status == 'RESOLVED'
                                            ? StatusTone.success
                                            : ticket.isClosed
                                                ? StatusTone.neutral
                                                : StatusTone.warning,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    ticket.subject,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${SupportCategoryOptions.labelFor(ticket.category)} · Priority: ${ticket.priority} · Created ${_formatTime(ticket.createdAt)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  if (ticket.relatedOrderId != null ||
                                      ticket.relatedProductId != null ||
                                      ticket.relatedWarehouseId != null ||
                                      ticket.relatedSettlementId !=
                                          null) ...<Widget>[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Reference: ${ticket.relatedOrderId ?? ticket.relatedProductId ?? ticket.relatedWarehouseId ?? ticket.relatedSettlementId}',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  if (ticket
                                      .attachments.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      children: ticket.attachments
                                          .map(
                                            (a) => Chip(
                                              avatar: const Icon(
                                                Icons.attach_file_rounded,
                                                size: 16,
                                              ),
                                              label: Text(a.fileName),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Conversation',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ...ticket.messages.map((msg) {
                              final alignRight = msg.isVendor;
                              return Align(
                                alignment: alignRight
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                            0.78,
                                  ),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: alignRight
                                        ? colors.primary
                                        : colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${msg.sender} · ${_formatTime(msg.timestamp)}',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: alignRight
                                              ? Colors.white70
                                              : colors.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        msg.text,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: alignRight
                                              ? Colors.white
                                              : colors.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    if (ticket.isClosed)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: colors.surfaceContainerHighest,
                        child: const Text(
                          'This ticket is closed and cannot receive new replies. Create a new ticket if you need further help.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      SafeArea(
                        top: false,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border(
                              top: BorderSide(color: colors.outline),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (_replyAttachments.isNotEmpty)
                                Wrap(
                                  spacing: 6,
                                  children: _replyAttachments
                                      .map(
                                        (a) => Chip(
                                          label: Text(a.fileName),
                                          onDeleted: () => setState(
                                            () => _replyAttachments.remove(a),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              Row(
                                children: <Widget>[
                                  IconButton(
                                    tooltip: 'Attach file',
                                    onPressed: state.isUploadingAttachment
                                        ? null
                                        : _attachToReply,
                                    icon: const Icon(Icons.attach_file_rounded),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _replyCtrl,
                                      decoration: const InputDecoration(
                                        hintText: 'Write a reply...',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filled(
                                    onPressed: state.isSendingReply
                                        ? null
                                        : _sendReply,
                                    icon: const Icon(Icons.send_rounded),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }

  String _formatTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }
}
