import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// Detailed Support Ticket & Conversation Screen (`RouteNames.supportTicketDetails`).
/// Renders ticket metadata, attachments, chronological customer/support messages,
/// and authenticated customer reply composer (disabled when CLOSED).
class SupportTicketDetailScreen extends ConsumerStatefulWidget {
  final String ticketIdOrNumber;

  const SupportTicketDetailScreen({
    super.key,
    required this.ticketIdOrNumber,
  });

  @override
  ConsumerState<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState
    extends ConsumerState<SupportTicketDetailScreen> {
  static final DateFormat _dtFmt = DateFormat('dd MMM, hh:mm a');
  final TextEditingController _replyCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
            .load();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SupportTicketDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ticketIdOrNumber != widget.ticketIdOrNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(
                  supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
              .load();
        }
      });
    }
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAttachment(SupportAttachmentEntity att) async {
    try {
      final bytes = await ref
          .read(supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
          .downloadAttachment(att.storageKey);
      if (!mounted) return;
      if (bytes.isEmpty) {
        BuildoraFeedback.showSnackbar(
          context,
          message: 'Attachment file is empty.',
          tone: BuildoraFeedbackTone.error,
        );
        return;
      }

      if (att.isImage) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBar(
                  title: Text(att.fileName, overflow: TextOverflow.ellipsis),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ],
            ),
          ),
        );
        return;
      }

      if (kIsWeb) {
        BuildoraFeedback.showSnackbar(
          context,
          message: 'Downloaded ${att.fileName} (${bytes.length} bytes).',
          tone: BuildoraFeedbackTone.success,
        );
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${att.fileName}');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: att.mimeType)],
          subject: att.fileName,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Unable to open attachment: $e',
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _pickReplyAttachment() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final picked = files.first;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Attachment must not exceed 5 MB.',
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }

    final ok = await ref
        .read(supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
        .uploadReplyAttachment(
          fileName: picked.name,
          bytes: bytes,
          filePath: picked.path,
        );
    if (!mounted) return;
    if (!ok) {
      final err = ref
          .read(supportTicketDetailProvider(widget.ticketIdOrNumber))
          .errorMessage;
      if (err != null) {
        BuildoraFeedback.showSnackbar(
          context,
          message: err,
          tone: BuildoraFeedbackTone.error,
        );
      }
    }
  }

  Future<void> _sendReply() async {
    final notifier =
        ref.read(supportTicketDetailProvider(widget.ticketIdOrNumber).notifier);
    final ok = await notifier.sendReply(_replyCtrl.text);
    if (!mounted) return;
    if (ok) {
      _replyCtrl.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } else {
      final err = ref
          .read(supportTicketDetailProvider(widget.ticketIdOrNumber))
          .errorMessage;
      if (err != null) {
        BuildoraFeedback.showSnackbar(
          context,
          message: err,
          tone: BuildoraFeedbackTone.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(supportTicketDetailProvider(widget.ticketIdOrNumber));
    final ticket = state.ticket;

    return Scaffold(
      key: const Key('support_ticket_detail_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(ticket != null ? ticket.ticketNumber : 'Ticket Details'),
        actions: [
          IconButton(
            tooltip: 'Refresh conversation',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref
                .read(supportTicketDetailProvider(widget.ticketIdOrNumber)
                    .notifier)
                .load(),
          ),
        ],
      ),
      body: SafeArea(
        child: _buildBody(context, state),
      ),
    );
  }

  Widget _buildBody(BuildContext context, SupportTicketDetailUiState state) {
    if (state.isLoading && state.ticket == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: const [
          ShimmerBox(height: 140),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 220),
        ],
      );
    }

    final ticket = state.ticket;
    if (ticket == null) {
      return BuildoraErrorState(
        message: state.errorMessage ?? 'Support ticket not found.',
        onRetry: () => ref
            .read(supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
            .load(),
      );
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref
                .read(supportTicketDetailProvider(widget.ticketIdOrNumber)
                    .notifier)
                .load(),
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TicketSummaryCard(
                        ticket: ticket,
                        formattedCreated: _formatTimestamp(ticket.createdAt),
                        onOpenOrder:
                            ticket.orderId != null && ticket.orderId!.isNotEmpty
                                ? () => context.push(
                                      '${RouteNames.orders}/${Uri.encodeComponent(ticket.orderId!)}',
                                    )
                                : null,
                        onOpenAttachment: _openAttachment,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Conversation History',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (ticket.messages.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: AppRadius.lgAll,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            'No messages yet.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        )
                      else
                        for (final msg in ticket.messages) ...[
                          _ConversationBubble(
                            message: msg,
                            formattedTime: _formatTimestamp(msg.timestamp),
                            onOpenAttachment: _openAttachment,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        _ReplyBar(
          ticket: ticket,
          state: state,
          controller: _replyCtrl,
          onPickAttachment: _pickReplyAttachment,
          onRemoveAttachment: (id) => ref
              .read(
                  supportTicketDetailProvider(widget.ticketIdOrNumber).notifier)
              .removePendingAttachment(id),
          onSend: _sendReply,
          onCreateNewTicket: () => context.push(
            ticket.orderId != null
                ? '${RouteNames.supportNewTicket}?orderId=${Uri.encodeComponent(ticket.orderId!)}&category=${Uri.encodeComponent(ticket.category)}'
                : RouteNames.supportNewTicket,
          ),
        ),
      ],
    );
  }

  String _formatTimestamp(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return _dtFmt.format(dt);
  }
}

class _TicketSummaryCard extends StatelessWidget {
  final SupportTicketEntity ticket;
  final String formattedCreated;
  final VoidCallback? onOpenOrder;
  final ValueChanged<SupportAttachmentEntity> onOpenAttachment;

  const _TicketSummaryCard({
    required this.ticket,
    required this.formattedCreated,
    this.onOpenOrder,
    required this.onOpenAttachment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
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
                  '${ticket.category} • Priority: ${ticket.priority}',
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ref: ${ticket.ticketNumber} • Created $formattedCreated',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
          ),
          const Divider(height: AppSpacing.lg),
          Text(
            ticket.description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
          ),
          if (onOpenOrder != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: onOpenOrder,
              icon: const Icon(Icons.receipt_long_outlined, size: 16),
              label: Text('View Linked Order #${ticket.orderId}'),
            ),
          ],
          if (ticket.attachments.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Attachments',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final att in ticket.attachments)
                  ActionChip(
                    avatar: Icon(
                      att.isImage
                          ? Icons.image_outlined
                          : Icons.picture_as_pdf_outlined,
                      size: 16,
                    ),
                    label: Text(att.fileName),
                    onPressed: () => onOpenAttachment(att),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ConversationBubble extends StatelessWidget {
  final SupportMessageEntity message;
  final String formattedTime;
  final ValueChanged<SupportAttachmentEntity> onOpenAttachment;

  const _ConversationBubble({
    required this.message,
    required this.formattedTime,
    required this.onOpenAttachment,
  });

  @override
  Widget build(BuildContext context) {
    final isCustomer = message.isCustomer;
    return Align(
      alignment: isCustomer ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment:
              isCustomer ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: isCustomer
                    ? AppColors.brandBlue900
                    : AppColors.surfaceWhite,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(AppRadius.lg),
                  topRight: const Radius.circular(AppRadius.lg),
                  bottomLeft: Radius.circular(isCustomer ? AppRadius.lg : 4),
                  bottomRight: Radius.circular(isCustomer ? 4 : AppRadius.lg),
                ),
                border: isCustomer ? null : Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCustomer ? 'You' : 'BUILDORA 60 Support',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isCustomer
                              ? Colors.white.withValues(alpha: 0.78)
                              : AppColors.brandOrange700,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message.message,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              isCustomer ? Colors.white : AppColors.textPrimary,
                          height: 1.4,
                        ),
                  ),
                  if (message.attachments.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final att in message.attachments)
                          ActionChip(
                            avatar:
                                const Icon(Icons.attach_file_rounded, size: 14),
                            label: Text(att.fileName),
                            onPressed: () => onOpenAttachment(att),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                formattedTime,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReplyBar extends StatelessWidget {
  final SupportTicketEntity ticket;
  final SupportTicketDetailUiState state;
  final TextEditingController controller;
  final VoidCallback onPickAttachment;
  final ValueChanged<String> onRemoveAttachment;
  final VoidCallback onSend;
  final VoidCallback onCreateNewTicket;

  const _ReplyBar({
    required this.ticket,
    required this.state,
    required this.controller,
    required this.onPickAttachment,
    required this.onRemoveAttachment,
    required this.onSend,
    required this.onCreateNewTicket,
  });

  @override
  Widget build(BuildContext context) {
    if (ticket.isClosed) {
      return Container(
        key: const Key('ticket_closed_banner'),
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: const BoxDecoration(
          color: AppColors.surfaceWhite,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 18, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'This support ticket is closed and replies are disabled.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            TextButton(
              onPressed: onCreateNewTicket,
              child: const Text('New Request'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.isUploadingAttachment)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: LinearProgressIndicator(
                value: state.uploadProgress > 0 ? state.uploadProgress : null,
              ),
            ),
          if (state.pendingReplyAttachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final att in state.pendingReplyAttachments)
                    InputChip(
                      label: Text(att.fileName),
                      onDeleted: () => onRemoveAttachment(att.id),
                    ),
                ],
              ),
            ),
          Row(
            children: [
              IconButton(
                key: const Key('ticket_reply_attach_btn'),
                tooltip: 'Attach file',
                onPressed: state.isUploadingAttachment ||
                        state.pendingReplyAttachments.length >= 3
                    ? null
                    : onPickAttachment,
                icon: const Icon(Icons.attach_file_rounded),
              ),
              Expanded(
                child: TextField(
                  key: const Key('ticket_reply_input'),
                  controller: controller,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Write a reply...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton.filled(
                key: const Key('ticket_reply_send_btn'),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.brandBlue900,
                  foregroundColor: Colors.white,
                ),
                onPressed: state.isSendingReply || state.isUploadingAttachment
                    ? null
                    : onSend,
                icon: state.isSendingReply
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
