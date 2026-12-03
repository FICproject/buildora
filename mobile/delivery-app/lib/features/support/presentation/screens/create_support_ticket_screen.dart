import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// Phase 12 Create Support Ticket Screen (`RoutePaths.createSupportTicket`).
class CreateSupportTicketScreen extends ConsumerStatefulWidget {
  const CreateSupportTicketScreen({super.key});

  @override
  ConsumerState<CreateSupportTicketScreen> createState() =>
      _CreateSupportTicketScreenState();
}

class _CreateSupportTicketScreenState
    extends ConsumerState<CreateSupportTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _orderCtrl = TextEditingController();

  String _selectedCategory = 'ASSIGNMENT';
  String _selectedPriority = 'MEDIUM';
  final List<SupportAttachmentEntity> _attachments = [];
  late final String _idempotencyKey;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _idempotencyKey =
        'dp-tkt-${DateTime.now().millisecondsSinceEpoch}-${hashCode.abs()}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportControllerProvider.notifier).loadMetadata();
    });
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _orderCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty || !mounted) return;
    final f = files.first;
    final bytes = await f.readAsBytes();
    if (bytes.isEmpty) return;

    final ext = (f.extension ?? 'jpg').toLowerCase();
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    setState(() => _uploading = true);
    final uploaded = await ref
        .read(supportControllerProvider.notifier)
        .uploadAttachment(fileName: f.name, bytes: bytes, mimeType: mime);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (uploaded != null) {
        _attachments.add(uploaded);
      }
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final created =
        await ref.read(supportControllerProvider.notifier).createTicket(
              category: _selectedCategory,
              priority: _selectedPriority,
              subject: _subjectCtrl.text.trim(),
              description: _descCtrl.text.trim(),
              orderId: _orderCtrl.text.trim(),
              attachments: List<SupportAttachmentEntity>.from(_attachments),
              idempotencyKey: _idempotencyKey,
            );
    if (!mounted || created == null) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.pushReplacement(RoutePaths.supportTicketDetailFor(created.id));
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportControllerProvider);
    final categories = state.metadata?.categories ??
        const [
          SupportCategoryOption(
            code: 'ASSIGNMENT',
            label: 'Delivery Assignment Issues',
            description: '',
          ),
          SupportCategoryOption(
            code: 'PICKUP',
            label: 'Vendor Pickup Issues',
            description: '',
          ),
          SupportCategoryOption(
            code: 'DELIVERY',
            label: 'Customer Delivery & POD Issues',
            description: '',
          ),
          SupportCategoryOption(
            code: 'NAVIGATION',
            label: 'GPS & Navigation Issues',
            description: '',
          ),
          SupportCategoryOption(
            code: 'EARNINGS',
            label: 'Earnings & Settlement Queries',
            description: '',
          ),
          SupportCategoryOption(
            code: 'KYC',
            label: 'KYC & Verification',
            description: '',
          ),
          SupportCategoryOption(
            code: 'TECHNICAL',
            label: 'App Technical Issue',
            description: '',
          ),
          SupportCategoryOption(
            code: 'OTHER',
            label: 'Other Inquiry',
            description: '',
          ),
        ];

    if (!categories.any((c) => c.code == _selectedCategory) &&
        categories.isNotEmpty) {
      _selectedCategory = categories.first.code;
    }

    return AppScaffold(
      appBar: const AppHeader(title: 'Create Support Ticket'),
      body: SingleChildScrollView(
        child: ResponsivePadding(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.actionErrorMessage != null) ...[
                  AppCard(
                    backgroundColor: AppColors.errorBg,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Text(
                      state.actionErrorMessage!,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.error),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  key: const Key('support_category_dropdown'),
                  initialValue: _selectedCategory,
                  decoration:
                      const InputDecoration(labelText: 'Issue Category'),
                  items: categories
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.code,
                          child: Text(c.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedCategory = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  key: const Key('support_priority_dropdown'),
                  initialValue: _selectedPriority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const [
                    DropdownMenuItem(value: 'LOW', child: Text('Low')),
                    DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                    DropdownMenuItem(
                      value: 'HIGH',
                      child: Text('High (Urgent Dispatch Issue)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedPriority = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const Key('support_subject_field'),
                  controller: _subjectCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Subject *',
                    hintText: 'Brief summary of your issue',
                  ),
                  validator: (val) {
                    final s = (val ?? '').trim();
                    if (s.length < 3 || s.length > 200) {
                      return 'Subject must be between 3 and 200 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const Key('support_order_field'),
                  controller: _orderCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Related Order / Delivery ID (Optional)',
                    hintText: 'e.g. ORD-2026-0041 or vord-...',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const Key('support_description_field'),
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description *',
                    hintText: 'Explain the issue clearly...',
                  ),
                  validator: (val) {
                    final d = (val ?? '').trim();
                    if (d.length < 5 || d.length > 4000) {
                      return 'Description must be at least 5 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('support_attach_btn'),
                      onPressed: _uploading || _attachments.length >= 3
                          ? null
                          : _pickAttachment,
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: Text(
                        _uploading ? 'Uploading...' : 'Attach Photo/PDF',
                      ),
                    ),
                    ..._attachments.map(
                      (att) => Chip(
                        label: Text(att.fileName),
                        onDeleted: () =>
                            setState(() => _attachments.remove(att)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  key: const Key('support_submit_ticket_btn'),
                  label: 'Submit Support Ticket',
                  isLoading: state.isSubmittingTicket,
                  onPressed: state.isSubmittingTicket ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
