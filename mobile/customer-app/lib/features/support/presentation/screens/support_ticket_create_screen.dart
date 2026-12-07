import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// Support Ticket Creation Screen (`RouteNames.supportNewTicket`).
/// Fetches verified backend categories & customer's own orders, supports optional
/// attachment uploads with magic-byte backend verification, prevents duplicates,
/// and displays backend-assigned ticket reference number on success.
class SupportTicketCreateScreen extends ConsumerStatefulWidget {
  final String? initialOrderId;
  final String? initialProductId;
  final String? initialCategory;
  final String? initialPaymentId;
  final String? initialMembershipTxId;

  const SupportTicketCreateScreen({
    super.key,
    this.initialOrderId,
    this.initialProductId,
    this.initialCategory,
    this.initialPaymentId,
    this.initialMembershipTxId,
  });

  @override
  ConsumerState<SupportTicketCreateScreen> createState() =>
      _SupportTicketCreateScreenState();
}

class _SupportTicketCreateScreenState
    extends ConsumerState<SupportTicketCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _affectedQtyCtrl = TextEditingController(text: '1');

  late String _category;
  String? _issueTypeId;
  String _priority = 'NORMAL';
  String _preferredContactMethod = 'IN_APP';
  String? _selectedOrderId;
  String? _relatedProductId;
  SupportTicketEntity? _createdTicket;

  @override
  void initState() {
    super.initState();
    _category = (widget.initialCategory ?? 'ORDER').trim().toUpperCase();
    _selectedOrderId = widget.initialOrderId?.trim().isNotEmpty == true
        ? widget.initialOrderId!.trim()
        : null;
    _relatedProductId = widget.initialProductId?.trim().isNotEmpty == true
        ? widget.initialProductId!.trim()
        : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(supportCreateTicketProvider.notifier).resetFormAttachments();
        ref.read(supportCreateTicketProvider.notifier).loadFormDependencies();
      }
    });
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _affectedQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final picked = files.first;
    final bytes = await picked.readAsBytes();

    final ok =
        await ref.read(supportCreateTicketProvider.notifier).uploadAttachment(
              fileName: picked.name,
              fileSizeBytes: bytes.length,
              bytes: bytes,
              filePath: picked.path,
            );
    if (!mounted) return;
    if (!ok) {
      final err = ref.read(supportCreateTicketProvider).errorMessage;
      if (err != null) {
        BuildoraFeedback.showSnackbar(
          context,
          message: err,
          tone: BuildoraFeedbackTone.error,
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final created =
        await ref.read(supportCreateTicketProvider.notifier).submitTicket(
              category: _category,
              priority: _priority,
              issueTypeId: _issueTypeId,
              subject: _subjectCtrl.text,
              description: _descCtrl.text,
              orderId: _selectedOrderId,
              relatedProductId: _relatedProductId,
              affectedQuantity: _relatedProductId != null
                  ? int.tryParse(_affectedQtyCtrl.text.trim())
                  : null,
              preferredContactMethod: _preferredContactMethod,
              paymentId: widget.initialPaymentId,
              membershipTransactionId: widget.initialMembershipTxId,
            );

    if (!mounted) return;
    if (created == null) {
      final err = ref.read(supportCreateTicketProvider).errorMessage;
      if (err != null) {
        BuildoraFeedback.showSnackbar(
          context,
          message: err,
          tone: BuildoraFeedbackTone.error,
        );
      }
      return;
    }

    setState(() => _createdTicket = created);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportCreateTicketProvider);

    if (_createdTicket != null) {
      return _TicketCreatedConfirmation(
        ticket: _createdTicket!,
        onViewTicket: () => context.pushReplacement(
          RouteNames.supportTicketDetail(_createdTicket!.id),
        ),
        onBackToTickets: () =>
            context.pushReplacement(RouteNames.supportTickets),
      );
    }

    final categories = state.metadata.categories;
    if (categories.isNotEmpty && !categories.any((c) => c.code == _category)) {
      _category = categories.first.code;
    }
    final selectedCatInfo = categories.cast<SupportCategoryInfo?>().firstWhere(
          (c) => c?.code == _category,
          orElse: () => null,
        );
    final issueTypes = selectedCatInfo?.issueTypes ?? const <SupportIssueTypeInfo>[];
    if (issueTypes.isNotEmpty &&
        !issueTypes.any((it) => it.id == _issueTypeId)) {
      _issueTypeId = issueTypes.first.id;
    } else if (issueTypes.isEmpty) {
      _issueTypeId = null;
    }

    final prioOptions = state.metadata.priorities.isNotEmpty
        ? state.metadata.priorities
        : const [
            SupportPriorityOption(code: 'LOW', label: 'Low (General)'),
            SupportPriorityOption(code: 'NORMAL', label: 'Normal (Standard)'),
            SupportPriorityOption(code: 'HIGH', label: 'High (Urgent Site Need)'),
            SupportPriorityOption(
              code: 'URGENT',
              label: 'Urgent (Dispatch / Safety Critical)',
            ),
          ];
    if (!prioOptions.any((p) => p.code == _priority)) {
      _priority = prioOptions.any((p) => p.code == 'NORMAL')
          ? 'NORMAL'
          : (prioOptions.any((p) => p.code == 'MEDIUM')
              ? 'MEDIUM'
              : prioOptions.first.code);
    }

    final orderOptions = <String>{
      if (_selectedOrderId != null) _selectedOrderId!,
      ...state.customerOrders.map((o) => o.orderNumber),
    }.toList();
    final selectedOrderObj = _selectedOrderId == null
        ? null
        : state.customerOrders.cast<CustomerOrderEntity?>().firstWhere(
              (o) =>
                  o?.orderNumber == _selectedOrderId ||
                  o?.id == _selectedOrderId,
              orElse: () => null,
            );
    final orderItems = selectedOrderObj?.items ?? const <OrderItemSnapshot>[];
    final validSelectedProductId = _relatedProductId != null &&
            (orderItems.isEmpty ||
                orderItems.any((it) => it.productId == _relatedProductId))
        ? _relatedProductId
        : null;
    final showsRefundBanner = _category == 'REFUND' ||
        _category == 'ORDER' ||
        _category == 'PRODUCT' ||
        (_issueTypeId ?? '').toUpperCase().contains('REFUND') ||
        (_issueTypeId ?? '').toUpperCase().contains('DAMAGED');
    final refundBannerText = state.metadata.refundPolicySummary ??
        'Refund & return requests undergo specialist review before approval. Raising a ticket does not auto-approve a refund.';

    return Scaffold(
      key: const Key('support_ticket_create_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Raise Support Request')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: state.isLoadingMetadata && categories.isEmpty
                  ? const Column(
                      children: [
                        ShimmerBox(height: 80),
                        SizedBox(height: AppSpacing.md),
                        ShimmerBox(height: 280),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadius.xlAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Submit a Support Ticket',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Our support specialists review your request and respond directly in this ticket thread.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            if (categories.isNotEmpty)
                              DropdownButtonFormField<String>(
                                key: const Key('ticket_category_dropdown'),
                                isExpanded: true,
                                initialValue: _category,
                                decoration: const InputDecoration(
                                  labelText: 'Issue Category *',
                                ),
                                items: categories
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c.code,
                                        child: Text(c.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _category = v;
                                      _issueTypeId = null;
                                    });
                                  }
                                },
                              )
                            else
                              DropdownButtonFormField<String>(
                                key: const Key('ticket_category_dropdown'),
                                isExpanded: true,
                                initialValue: _category,
                                decoration: const InputDecoration(
                                  labelText: 'Issue Category *',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'ORDER',
                                      child: Text('Order Assistance')),
                                  DropdownMenuItem(
                                      value: 'DELIVERY',
                                      child: Text('Delivery & Offloading')),
                                  DropdownMenuItem(
                                      value: 'PAYMENT',
                                      child: Text('Payment & GST Billing')),
                                  DropdownMenuItem(
                                      value: 'PRODUCT',
                                      child: Text('Damaged / Wrong Material')),
                                  DropdownMenuItem(
                                      value: 'REFUND',
                                      child: Text('Returns & Refunds')),
                                  DropdownMenuItem(
                                      value: 'ACCOUNT',
                                      child: Text('Account & Membership')),
                                  DropdownMenuItem(
                                      value: 'OTHER',
                                      child: Text('General Inquiry')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _category = v;
                                      _issueTypeId = null;
                                    });
                                  }
                                },
                              ),
                            if (issueTypes.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              DropdownButtonFormField<String>(
                                key: const Key('ticket_issue_type_dropdown'),
                                isExpanded: true,
                                initialValue: _issueTypeId,
                                decoration: const InputDecoration(
                                  labelText: 'Issue Type *',
                                ),
                                items: issueTypes
                                    .map(
                                      (it) => DropdownMenuItem(
                                        value: it.id,
                                        child: Text(it.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    final found = issueTypes
                                        .cast<SupportIssueTypeInfo?>()
                                        .firstWhere(
                                          (it) => it?.id == v,
                                          orElse: () => null,
                                        );
                                    setState(() {
                                      _issueTypeId = v;
                                      if (found?.defaultPriority != null &&
                                          prioOptions.any((p) =>
                                              p.code ==
                                              found!.defaultPriority)) {
                                        _priority = found!.defaultPriority!;
                                      }
                                    });
                                  }
                                },
                              ),
                            ],
                            if (showsRefundBanner) ...[
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                key: const Key('ticket_refund_policy_banner'),
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.warningBg,
                                  borderRadius: AppRadius.mdAll,
                                  border: Border.all(
                                    color: AppColors.warningBorder,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.verified_user_outlined,
                                      size: 18,
                                      color: AppColors.brandOrange700,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        refundBannerText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.brandOrange700,
                                              height: 1.35,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<String>(
                              key: const Key('ticket_priority_dropdown'),
                              isExpanded: true,
                              initialValue: _priority,
                              decoration: const InputDecoration(
                                labelText: 'Urgency / Priority',
                              ),
                              items: prioOptions
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p.code,
                                      child: Text(p.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _priority = v);
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<String>(
                              key: const Key('ticket_contact_method_dropdown'),
                              isExpanded: true,
                              initialValue: _preferredContactMethod,
                              decoration: const InputDecoration(
                                labelText: 'Preferred Contact Method',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'IN_APP',
                                  child: Text('In-App Ticket Updates'),
                                ),
                                DropdownMenuItem(
                                  value: 'PHONE',
                                  child: Text('Phone Call'),
                                ),
                                DropdownMenuItem(
                                  value: 'WHATSAPP',
                                  child: Text('WhatsApp'),
                                ),
                                DropdownMenuItem(
                                  value: 'EMAIL',
                                  child: Text('Email'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _preferredContactMethod = v);
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (orderOptions.isNotEmpty) ...[
                              DropdownButtonFormField<String?>(
                                key: const Key('ticket_order_dropdown'),
                                isExpanded: true,
                                initialValue: _selectedOrderId,
                                decoration: const InputDecoration(
                                  labelText: 'Related Order (Optional)',
                                ),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('No specific order'),
                                  ),
                                  ...orderOptions.map(
                                    (ord) => DropdownMenuItem<String?>(
                                      value: ord,
                                      child: Text('Order #$ord'),
                                    ),
                                  ),
                                ],
                                onChanged: (v) => setState(() {
                                  _selectedOrderId = v;
                                  _relatedProductId = null;
                                  _affectedQtyCtrl.text = '1';
                                }),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (orderItems.isNotEmpty) ...[
                                DropdownButtonFormField<String?>(
                                  key: const Key('ticket_product_dropdown'),
                                  isExpanded: true,
                                  initialValue: validSelectedProductId,
                                  decoration: const InputDecoration(
                                    labelText: 'Affected Item in Order',
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(
                                        'Whole Order / Specific Item Optional',
                                      ),
                                    ),
                                    ...orderItems.map(
                                      (item) => DropdownMenuItem<String?>(
                                        value: item.productId,
                                        child: Text(
                                          '${item.name} (Qty: ${item.quantity})',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _relatedProductId = v;
                                    if (v != null &&
                                        _affectedQtyCtrl.text.trim().isEmpty) {
                                      _affectedQtyCtrl.text = '1';
                                    }
                                  }),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (validSelectedProductId != null) ...[
                                BuildoraTextField(
                                  key: const Key('ticket_affected_qty_field'),
                                  label: 'Affected Quantity',
                                  hint: 'e.g. 1',
                                  controller: _affectedQtyCtrl,
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                            ],
                            if (widget.initialPaymentId != null &&
                                widget.initialPaymentId!.isNotEmpty) ...[
                              _ReferenceChip(
                                label: 'Payment Ref',
                                value: widget.initialPaymentId!,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (widget.initialMembershipTxId != null &&
                                widget.initialMembershipTxId!.isNotEmpty) ...[
                              _ReferenceChip(
                                label: 'Membership Txn',
                                value: widget.initialMembershipTxId!,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            BuildoraTextField(
                              key: const Key('ticket_subject_field'),
                              label: 'Subject *',
                              hint: 'e.g. Need offloading support at Gate 2',
                              controller: _subjectCtrl,
                              validator: (val) {
                                final clean = (val ?? '').trim();
                                if (clean.length < 3) {
                                  return 'Subject must be at least 3 characters.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('ticket_description_field'),
                              label: 'Detailed Description *',
                              hint:
                                  'Explain what happened and how we can resolve it...',
                              controller: _descCtrl,
                              maxLines: 4,
                              validator: (val) {
                                final clean = (val ?? '').trim();
                                if (clean.length < 5) {
                                  return 'Description must be at least 5 characters.';
                                }
                                return null;
                              },
                            ),
                            if (state.metadata.attachmentRules.supported) ...[
                              const SizedBox(height: AppSpacing.lg),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Attachments (Optional, max ${state.metadata.attachmentRules.maxFiles})',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  TextButton.icon(
                                    key: const Key('ticket_add_attachment_btn'),
                                    onPressed: state.isUploadingAttachment ||
                                            state.attachments.length >=
                                                state.metadata.attachmentRules
                                                    .maxFiles
                                        ? null
                                        : _pickAndUploadFile,
                                    icon: const Icon(Icons.attach_file_rounded,
                                        size: 18),
                                    label: const Text('Add File'),
                                  ),
                                ],
                              ),
                              Text(
                                'Allowed: ${state.metadata.attachmentRules.allowedExtensions.join(', ').toUpperCase()} up to ${(state.metadata.attachmentRules.maxSizeBytes / (1024 * 1024)).toStringAsFixed(0)} MB each',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: AppColors.textMuted),
                              ),
                              if (state.isUploadingAttachment) ...[
                                const SizedBox(height: AppSpacing.sm),
                                LinearProgressIndicator(
                                  value: state.uploadProgress > 0
                                      ? state.uploadProgress
                                      : null,
                                ),
                              ],
                              if (state.attachments.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    for (final att in state.attachments)
                                      InputChip(
                                        avatar: Icon(
                                          att.isImage
                                              ? Icons.image_outlined
                                              : Icons.picture_as_pdf_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          '${att.fileName} (${att.formattedSize})',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        onDeleted: () => ref
                                            .read(supportCreateTicketProvider
                                                .notifier)
                                            .removeAttachment(att.id),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                            const SizedBox(height: AppSpacing.xl),
                            BuildoraPrimaryButton(
                              key: const Key('ticket_submit_btn'),
                              label: 'Submit Support Request',
                              isLoading: state.isSubmitting,
                              onPressed:
                                  state.isUploadingAttachment ? null : _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReferenceChip extends StatelessWidget {
  final String label;
  final String value;

  const _ReferenceChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.brandBlue100),
      ),
      child: Row(
        children: [
          const Icon(Icons.link_rounded,
              size: 16, color: AppColors.brandBlue800),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '$label: ',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.brandBlue900,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketCreatedConfirmation extends StatelessWidget {
  final SupportTicketEntity ticket;
  final VoidCallback onViewTicket;
  final VoidCallback onBackToTickets;

  const _TicketCreatedConfirmation({
    required this.ticket,
    required this.onViewTicket,
    required this.onBackToTickets,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('ticket_created_confirmation_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Request Submitted')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.brandBlue50,
                      child: Icon(
                        Icons.mark_email_read_outlined,
                        size: 32,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const StatusBadge(
                      label: 'TICKET REGISTERED',
                      tone: StatusBadgeTone.info,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      ticket.ticketNumber,
                      key: const Key('created_ticket_number'),
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: AppColors.brandBlue900,
                              ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      ticket.subject,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Your support request has been logged with BUILDORA 60 Support Desk. You can track status updates and reply directly in the conversation thread.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    BuildoraPrimaryButton(
                      key: const Key('view_created_ticket_btn'),
                      label: 'View Ticket Conversation',
                      onPressed: onViewTicket,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    BuildoraOutlinedButton(
                      label: 'All Support Tickets',
                      onPressed: onBackToTickets,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
