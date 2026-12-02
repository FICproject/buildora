import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/kyc_providers.dart';
import 'kyc_document_card.dart';

/// Step 3: Driving Licence Details & Front/Back Uploads.
class DrivingLicenceStep extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final bool allowEdit;
  final bool allowRemoveDraft;

  const DrivingLicenceStep({
    super.key,
    required this.formKey,
    required this.allowEdit,
    required this.allowRemoveDraft,
  });

  @override
  ConsumerState<DrivingLicenceStep> createState() => _DrivingLicenceStepState();
}

class _DrivingLicenceStepState extends ConsumerState<DrivingLicenceStep> {
  late final TextEditingController _dlNumberCtrl;
  late final TextEditingController _holderCtrl;
  late final TextEditingController _issueCtrl;
  late final TextEditingController _expiryCtrl;

  @override
  void initState() {
    super.initState();
    final form = ref.read(kycWorkflowControllerProvider).form;
    _dlNumberCtrl = TextEditingController(text: form.licenceNumber);
    _holderCtrl = TextEditingController(text: form.licenceHolderName);
    _issueCtrl = TextEditingController(text: form.licenceIssueDate);
    _expiryCtrl = TextEditingController(text: form.licenceExpiryDate);
  }

  @override
  void dispose() {
    _dlNumberCtrl.dispose();
    _holderCtrl.dispose();
    _issueCtrl.dispose();
    _expiryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(kycWorkflowControllerProvider.select((s) => s.form),
        (prev, next) {
      if (next.licenceNumber.isEmpty && _dlNumberCtrl.text.isNotEmpty) {
        _dlNumberCtrl.clear();
      }
    });

    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final dlInfo = snap?.drivingLicence;
    final categories = snap?.requirements.supportedLicenceCategories ??
        const ['MCWOG', 'MCWG', 'LMV', 'LMV-TR', 'TRANS', 'HGV'];
    final selectedVehicleType = kycState.form.vehicleType;
    final matchedVehicle = (snap?.requirements.vehicleCatalog ?? const [])
        .where((v) => v.code == selectedVehicleType)
        .toList();
    final allowedForVehicle = matchedVehicle.isNotEmpty
        ? matchedVehicle.first.allowedLicenceCategories
        : const <String>[];

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Driving Licence Information',
                  subtitle:
                      'Valid unexpired Indian DL required for motor fleet',
                ),
                const SizedBox(height: AppSpacing.md),
                if (dlInfo != null && dlInfo.hasLicenceNumber) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.safetyGreenBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Saved Licence on file: ${dlInfo.licenceNumberMasked}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.safetyGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                AppTextField(
                  key: const Key('kyc_dl_number_field'),
                  label: dlInfo?.hasLicenceNumber == true
                      ? 'Update Driving Licence Number (Optional)'
                      : 'Driving Licence Number *',
                  hint: 'e.g., KA0120180012345',
                  controller: _dlNumberCtrl,
                  enabled: widget.allowEdit,
                  validator: (v) {
                    if (dlInfo?.hasLicenceNumber == true &&
                        (v == null || v.trim().isEmpty)) {
                      return null;
                    }
                    return Validators.drivingLicenceNumber(v);
                  },
                  onChanged: (v) => controller.updateForm(
                    (f) => f.copyWith(licenceNumber: v.toUpperCase()),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_dl_holder_field'),
                  label: 'Licence Holder Name *',
                  controller: _holderCtrl,
                  enabled: widget.allowEdit,
                  validator: (v) =>
                      Validators.personName(v, label: 'Holder name'),
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(licenceHolderName: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Licence Category *',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (matchedVehicle.isNotEmpty &&
                    allowedForVehicle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Compatible with ${matchedVehicle.first.label}: ${allowedForVehicle.join(', ')}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: categories.map((cat) {
                    final selected = kycState.form.licenceCategory == cat;
                    final compatible = allowedForVehicle.isEmpty ||
                        allowedForVehicle.contains(cat);
                    return ChoiceChip(
                      key: Key('kyc_dl_cat_$cat'),
                      label: Text(cat),
                      selected: selected,
                      onSelected: (widget.allowEdit && compatible)
                          ? (_) => controller.updateForm(
                              (f) => f.copyWith(licenceCategory: cat))
                          : null,
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        key: const Key('kyc_dl_issue_field'),
                        label: 'Issue Date',
                        hint: 'YYYY-MM-DD',
                        controller: _issueCtrl,
                        enabled: widget.allowEdit,
                        validator: (v) => Validators.drivingLicenceIssueDate(
                          v,
                          expiryRaw: _expiryCtrl.text,
                        ),
                        suffixIcon: widget.allowEdit
                            ? IconButton(
                                icon: const Icon(Icons.calendar_today_outlined,
                                    size: 18),
                                onPressed: () async {
                                  final now = DateTime.now();
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: DateTime(
                                        now.year - 5, now.month, now.day),
                                    firstDate: DateTime(1970),
                                    lastDate: now,
                                  );
                                  if (picked != null) {
                                    final formatted =
                                        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                                    _issueCtrl.text = formatted;
                                    controller.updateForm((f) => f.copyWith(
                                        licenceIssueDate: formatted));
                                  }
                                },
                              )
                            : null,
                        onChanged: (v) => controller
                            .updateForm((f) => f.copyWith(licenceIssueDate: v)),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppTextField(
                        key: const Key('kyc_dl_expiry_field'),
                        label: 'Expiry Date *',
                        hint: 'YYYY-MM-DD',
                        controller: _expiryCtrl,
                        enabled: widget.allowEdit,
                        validator: (v) => Validators.drivingLicenceExpiry(
                          v,
                          issueRaw: _issueCtrl.text,
                        ),
                        suffixIcon: widget.allowEdit
                            ? IconButton(
                                icon: const Icon(Icons.calendar_today_outlined,
                                    size: 18),
                                onPressed: () async {
                                  final now = DateTime.now();
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: DateTime(
                                        now.year + 5, now.month, now.day),
                                    firstDate: now.add(const Duration(days: 1)),
                                    lastDate: DateTime(now.year + 35),
                                  );
                                  if (picked != null) {
                                    final formatted =
                                        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                                    _expiryCtrl.text = formatted;
                                    controller.updateForm((f) => f.copyWith(
                                        licenceExpiryDate: formatted));
                                  }
                                },
                              )
                            : null,
                        onChanged: (v) => controller.updateForm(
                          (f) => f.copyWith(licenceExpiryDate: v),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KycDocumentCard(
            docType: 'DRIVING_LICENCE_FRONT',
            title: 'Driving Licence (Front Side) *',
            helperTip:
                'Must show photo, licence number, classes & validity date.',
            allowEdit: widget.allowEdit,
            allowRemoveDraft: widget.allowRemoveDraft,
            existingDoc: snap?.documentForType('DRIVING_LICENCE_FRONT'),
          ),
          const SizedBox(height: AppSpacing.md),
          KycDocumentCard(
            docType: 'DRIVING_LICENCE_BACK',
            title: 'Driving Licence (Back Side)',
            helperTip:
                'Optional unless vehicle classes appear on reverse side.',
            mandatory: false,
            allowEdit: widget.allowEdit,
            allowRemoveDraft: widget.allowRemoveDraft,
            existingDoc: snap?.documentForType('DRIVING_LICENCE_BACK'),
          ),
        ],
      ),
    );
  }
}
