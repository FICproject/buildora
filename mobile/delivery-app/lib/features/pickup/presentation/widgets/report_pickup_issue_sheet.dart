import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/pickup_entities.dart';
import '../providers/pickup_providers.dart';

class ReportPickupIssueSheet extends ConsumerStatefulWidget {
  const ReportPickupIssueSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ReportPickupIssueSheet(),
    );
    return res ?? false;
  }

  @override
  ConsumerState<ReportPickupIssueSheet> createState() =>
      _ReportPickupIssueSheetState();
}

class _ReportPickupIssueSheetState
    extends ConsumerState<ReportPickupIssueSheet> {
  PickupIssueCategory _category = PickupIssueCategory.damagedPackaging;
  final _descCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    await ref.read(pickupControllerProvider.notifier).uploadEvidence(
          bytes: bytes,
          fileName: picked.name,
        );
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(pickupControllerProvider);
    final ctrl = ref.read(pickupControllerProvider.notifier);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Report Pickup Discrepancy',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Reports are escalated to Dispatch & Vendor. Orders are not cancelled automatically.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<PickupIssueCategory>(
                key: const Key('pickup_issue_category_dropdown'),
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Issue Category'),
                items: PickupIssueCategory.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('pickup_issue_desc_input'),
                controller: _descCtrl,
                maxLines: 3,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Discrepancy Description',
                  hintText: 'Specify missing SKU, count mismatch, or damage',
                ),
                validator: (val) {
                  if ((val ?? '').trim().length < 5) {
                    return 'Enter at least 5 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              if (st.uploadedEvidences.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: st.uploadedEvidences
                      .map(
                        (e) => Chip(
                          label: Text(
                            e.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onDeleted: () => ctrl.removeAttachedEvidence(e.id),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                label: 'Attach Evidence Photo (Optional)',
                variant: AppButtonVariant.outlined,
                leadingIcon: Icons.camera_alt_outlined,
                isLoading: st.isUploadingEvidence,
                onPressed: st.isUploadingEvidence ? null : _pickPhoto,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                key: const Key('pickup_issue_submit_btn'),
                label: 'Submit Issue Report',
                variant: AppButtonVariant.primary,
                isLoading: st.isSubmittingIssue,
                onPressed: st.isSubmittingIssue
                    ? null
                    : () async {
                        if (!(_formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final ok = await ctrl.reportIssue(
                          category: _category,
                          description: _descCtrl.text.trim(),
                        );
                        if (ok && context.mounted) {
                          Navigator.of(context).pop(true);
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
