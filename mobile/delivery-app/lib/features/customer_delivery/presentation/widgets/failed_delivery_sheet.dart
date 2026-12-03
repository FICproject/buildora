import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/customer_delivery_entities.dart';
import '../providers/customer_delivery_providers.dart';

class FailedDeliverySheet extends ConsumerStatefulWidget {
  const FailedDeliverySheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FailedDeliverySheet(),
    );
    return res ?? false;
  }

  @override
  ConsumerState<FailedDeliverySheet> createState() =>
      _FailedDeliverySheetState();
}

class _FailedDeliverySheetState extends ConsumerState<FailedDeliverySheet> {
  FailedDeliveryCategory _category = FailedDeliveryCategory.customerUnavailable;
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
    await ref
        .read(customerDeliveryControllerProvider.notifier)
        .uploadFailureEvidence(
          bytes: bytes,
          fileName: picked.name,
        );
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(customerDeliveryControllerProvider);
    final ctrl = ref.read(customerDeliveryControllerProvider.notifier);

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
                'Report Failed Delivery Attempt',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Escalates to Dispatch Admin for re-coordination. Orders are never auto-cancelled or rescheduled here.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<FailedDeliveryCategory>(
                key: const Key('failed_delivery_category_dropdown'),
                initialValue: _category,
                decoration:
                    const InputDecoration(labelText: 'Exception Category'),
                items: FailedDeliveryCategory.values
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
                key: const Key('failed_delivery_desc_input'),
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Site Situation & Details *',
                  hintText: 'Describe unavailability, refusal, or access block',
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 5) {
                    return 'Enter at least 5 characters describing the issue.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          st.isUploadingFailureEvidence ? null : _pickPhoto,
                      icon: st.isUploadingFailureEvidence
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.camera_alt_outlined),
                      label: const Text('Attach Photo Proof'),
                    ),
                  ),
                ],
              ),
              if (st.failureEvidences.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: st.failureEvidences
                      .map(
                        (e) => Chip(
                          label: Text(
                            e.fileName,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                key: const Key('failed_delivery_submit_btn'),
                label: 'Submit Failed Delivery Report',
                variant: AppButtonVariant.primary,
                leadingIcon: Icons.report_problem_outlined,
                isLoading: st.isSubmittingFailure,
                onPressed: st.isSubmittingFailure
                    ? null
                    : () async {
                        if (!_formKey.currentState!.validate()) return;
                        final ok = await ctrl.reportFailedDelivery(
                          category: _category,
                          description: _descCtrl.text,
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
