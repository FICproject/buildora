import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/kyc_providers.dart';
import 'kyc_document_card.dart';

/// Step 2: Identity Details (Profile Photo, Masked/Validated Aadhaar Front+Back, PAN Card).
class IdentityDocumentsStep extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final bool allowEdit;
  final bool allowRemoveDraft;

  const IdentityDocumentsStep({
    super.key,
    required this.formKey,
    required this.allowEdit,
    required this.allowRemoveDraft,
  });

  @override
  ConsumerState<IdentityDocumentsStep> createState() =>
      _IdentityDocumentsStepState();
}

class _IdentityDocumentsStepState extends ConsumerState<IdentityDocumentsStep> {
  late final TextEditingController _aadhaarCtrl;
  late final TextEditingController _panCtrl;

  @override
  void initState() {
    super.initState();
    final form = ref.read(kycWorkflowControllerProvider).form;
    _aadhaarCtrl = TextEditingController(text: form.aadhaarNumber);
    _panCtrl = TextEditingController(text: form.panNumber);
  }

  @override
  void dispose() {
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(kycWorkflowControllerProvider.select((s) => s.form),
        (prev, next) {
      if (next.aadhaarNumber.isEmpty && _aadhaarCtrl.text.isNotEmpty) {
        _aadhaarCtrl.clear();
      }
      if (next.panNumber.isEmpty && _panCtrl.text.isNotEmpty) {
        _panCtrl.clear();
      }
    });

    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final reqs = snap?.requirements;
    final idInfo = snap?.identityInfo;
    final showPhoto = reqs?.profilePhotoRequired ?? true;
    final showAadhaarFront = reqs?.aadhaarFrontRequired ?? true;
    final showAadhaarBack = reqs?.aadhaarBackRequired ?? true;
    final showPan = reqs?.panRequired ?? true;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showPhoto) ...[
            KycDocumentCard(
              docType: 'PROFILE_PHOTO',
              title: 'Profile Selfie Photo *',
              helperTip:
                  'Take a clear well-lit photo without sunglasses or mask. JPG/PNG <= 5 MB.',
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('PROFILE_PHOTO'),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Identity Numbers',
                  subtitle: 'Encrypted on upload and masked across all views',
                ),
                const SizedBox(height: AppSpacing.md),
                if (showAadhaarFront || showAadhaarBack) ...[
                  if (idInfo != null && idInfo.hasAadhaar) ...[
                    _SavedMaskPill(
                        label: 'Saved Aadhaar',
                        masked: idInfo.aadhaarNumberMasked),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  AppTextField(
                    key: const Key('kyc_aadhaar_field'),
                    label: idInfo?.hasAadhaar == true
                        ? 'Update Aadhaar Number (Optional)'
                        : 'Aadhaar Number (12 Digits) *',
                    hint: 'Enter 12-digit Aadhaar number',
                    controller: _aadhaarCtrl,
                    enabled: widget.allowEdit,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                    ],
                    validator: (v) {
                      if (idInfo?.hasAadhaar == true &&
                          (v == null || v.trim().isEmpty)) {
                        return null;
                      }
                      return Validators.aadhaarNumber(v);
                    },
                    onChanged: (v) => controller
                        .updateForm((f) => f.copyWith(aadhaarNumber: v)),
                  ),
                ],
                if (showPan) ...[
                  const SizedBox(height: AppSpacing.md),
                  if (idInfo != null && idInfo.hasPan) ...[
                    _SavedMaskPill(
                        label: 'Saved PAN', masked: idInfo.panNumberMasked),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  AppTextField(
                    key: const Key('kyc_pan_field'),
                    label: idInfo?.hasPan == true
                        ? 'Update PAN Number (Optional)'
                        : 'PAN Number (10 Characters) *',
                    hint: 'e.g., ABCPD1234F',
                    controller: _panCtrl,
                    enabled: widget.allowEdit,
                    inputFormatters: [LengthLimitingTextInputFormatter(10)],
                    validator: (v) {
                      if (idInfo?.hasPan == true &&
                          (v == null || v.trim().isEmpty)) {
                        return null;
                      }
                      return Validators.panNumber(v);
                    },
                    onChanged: (v) => controller.updateForm(
                        (f) => f.copyWith(panNumber: v.toUpperCase())),
                  ),
                ],
              ],
            ),
          ),
          if (showAadhaarFront) ...[
            const SizedBox(height: AppSpacing.md),
            KycDocumentCard(
              docType: 'AADHAAR_FRONT',
              title: 'Aadhaar Card (Front) *',
              helperTip:
                  'Ensure photo, name & last 4 digits are clearly readable. JPG/PNG/PDF <= 5 MB.',
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('AADHAAR_FRONT'),
            ),
          ],
          if (showAadhaarBack) ...[
            const SizedBox(height: AppSpacing.md),
            KycDocumentCard(
              docType: 'AADHAAR_BACK',
              title: 'Aadhaar Card (Back) *',
              helperTip:
                  'Full address section must be visible without blur. JPG/PNG/PDF <= 5 MB.',
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('AADHAAR_BACK'),
            ),
          ],
          if (showPan) ...[
            const SizedBox(height: AppSpacing.md),
            KycDocumentCard(
              docType: 'PAN_CARD',
              title: 'PAN Card *',
              helperTip:
                  'Clear photo or PDF scan showing PAN & holder name. JPG/PNG/PDF <= 5 MB.',
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('PAN_CARD'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SavedMaskPill extends StatelessWidget {
  final String label;
  final String masked;

  const _SavedMaskPill({required this.label, required this.masked});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.safetyGreenBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label on file: $masked',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.safetyGreenDark,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
