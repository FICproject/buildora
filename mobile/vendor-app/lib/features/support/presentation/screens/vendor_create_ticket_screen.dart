import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/models/support_models.dart';
import '../providers/support_controller.dart';

class VendorCreateTicketScreen extends ConsumerStatefulWidget {
  const VendorCreateTicketScreen({super.key});

  @override
  ConsumerState<VendorCreateTicketScreen> createState() =>
      _VendorCreateTicketScreenState();
}

class _VendorCreateTicketScreenState
    extends ConsumerState<VendorCreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();

  String _category = 'DARK_STORE_LOGISTICS';
  String _priority = 'MEDIUM';
  final List<SupportAttachment> _attachments = <SupportAttachment>[];

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descriptionCtrl.dispose();
    _referenceCtrl.dispose();
    super.dispose();
  }

  Future<void> _attachFile() async {
    final picked = await ref.read(kycFilePickerProvider).pickKycDocument();
    if (picked == null) return;
    final uploaded = await ref
        .read(supportControllerProvider.notifier)
        .uploadAttachment(bytes: picked.bytes, fileName: picked.fileName);
    if (uploaded != null && mounted) {
      setState(() => _attachments.add(uploaded));
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final refId = _referenceCtrl.text.trim();
    final created =
        await ref.read(supportControllerProvider.notifier).createTicket(
              CreateSupportTicketPayload(
                subject: _subjectCtrl.text.trim(),
                category: _category,
                priority: _priority,
                description: _descriptionCtrl.text.trim(),
                relatedOrderId: _category == 'ORDERS' ? refId : null,
                relatedProductId: _category == 'CATALOG' ? refId : null,
                relatedWarehouseId:
                    _category == 'DARK_STORE_LOGISTICS' ? refId : null,
                relatedSettlementId:
                    _category == 'PAYMENT_SETTLEMENT' ? refId : null,
                attachments: _attachments,
              ),
            );
    if (created != null && mounted) {
      context.pushReplacement('${RoutePaths.support}/${created.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportControllerProvider);
    final ctrl = ref.read(supportControllerProvider.notifier);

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
      appBar: AppBar(title: const Text('Create Support Ticket')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppTextField(
                    controller: _subjectCtrl,
                    label: 'Subject *',
                    hintText: 'Brief summary of the issue',
                    validator: (v) => (v == null || v.trim().length < 4)
                        ? 'Enter a clear subject (min 4 characters).'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category *'),
                    items: SupportCategoryOptions.values
                        .map(
                          (opt) => DropdownMenuItem<String>(
                            value: opt.apiValue,
                            child: Text(opt.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: _priority,
                    decoration: const InputDecoration(labelText: 'Priority *'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: 'LOW', child: Text('Low')),
                      DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                      DropdownMenuItem(value: 'HIGH', child: Text('High')),
                      DropdownMenuItem(value: 'URGENT', child: Text('Urgent')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _priority = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _referenceCtrl,
                    label: 'Related Reference ID (Optional)',
                    hintText:
                        'Order #, Product SKU, Warehouse ID, or Payout ID',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _descriptionCtrl,
                    label: 'Description *',
                    hintText:
                        'Include order ID, invoice number, or issue details...',
                    maxLines: 5,
                    validator: (v) => (v == null || v.trim().length < 10)
                        ? 'Please describe the issue (min 10 characters).'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Attachments (${_attachments.length}/5)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      OutlinedButton.icon(
                        onPressed: (state.isUploadingAttachment ||
                                _attachments.length >= 5)
                            ? null
                            : _attachFile,
                        icon: const Icon(Icons.attach_file_rounded, size: 18),
                        label: Text(
                          state.isUploadingAttachment
                              ? 'Uploading...'
                              : 'Attach File',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PDF, JPG, PNG, or WEBP up to 5 MB',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_attachments.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _attachments
                          .map(
                            (att) => Chip(
                              label: Text(att.fileName),
                              onDeleted: () => setState(
                                () => _attachments.remove(att),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Submit Ticket',
              isLoading: state.isCreating,
              onPressed: state.isUploadingAttachment ? null : _submit,
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
