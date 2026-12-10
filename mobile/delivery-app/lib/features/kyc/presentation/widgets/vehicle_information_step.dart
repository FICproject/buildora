import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/kyc_providers.dart';
import 'kyc_document_card.dart';

/// Step 4: Vehicle Details strictly grounded in BUILDORA 60 `VEHICLE_CAPACITY_SPECS`.
class VehicleInformationStep extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final bool allowEdit;
  final bool allowRemoveDraft;

  const VehicleInformationStep({
    super.key,
    required this.formKey,
    required this.allowEdit,
    required this.allowRemoveDraft,
  });

  @override
  ConsumerState<VehicleInformationStep> createState() =>
      _VehicleInformationStepState();
}

class _VehicleInformationStepState
    extends ConsumerState<VehicleInformationStep> {
  late final TextEditingController _regNumberCtrl;
  late final TextEditingController _makeModelCtrl;

  @override
  void initState() {
    super.initState();
    final form = ref.read(kycWorkflowControllerProvider).form;
    _regNumberCtrl =
        TextEditingController(text: form.vehicleRegistrationNumber);
    _makeModelCtrl = TextEditingController(text: form.vehicleMakeModel);
  }

  @override
  void dispose() {
    _regNumberCtrl.dispose();
    _makeModelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final catalog = snap?.requirements.vehicleCatalog ?? const [];
    final textTheme = Theme.of(context).textTheme;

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
                  title: 'Select Vehicle Class *',
                  subtitle:
                      'Capacity determines eligible BUILDORA construction loads',
                ),
                const SizedBox(height: AppSpacing.md),
                if (catalog.isEmpty)
                  Text(
                    'Vehicle capacity catalog unavailable. Refresh status to reload supported fleet classes.',
                    style:
                        textTheme.bodySmall?.copyWith(color: AppColors.error),
                  )
                else
                  ...catalog.map((spec) {
                    final selected = kycState.form.vehicleType == spec.code;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: InkWell(
                        key: Key('kyc_vehicle_type_${spec.code}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: widget.allowEdit
                            ? () => controller.updateForm(
                                  (f) => f.copyWith(vehicleType: spec.code),
                                )
                            : null,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.brandBlue50
                                : AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppColors.brandBlue900
                                  : AppColors.borderLight,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected
                                    ? AppColors.brandBlue900
                                    : AppColors.textMuted,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            spec.label,
                                            style:
                                                textTheme.titleSmall?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        AppStatusBadge(
                                          label: 'Max ${spec.maxWeightKg} kg',
                                          tone: AppStatusTone.info,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      spec.suitability,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    if (spec.allowedLicenceCategories
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Eligible DL: ${spec.allowedLicenceCategories.join(' / ')}',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.brandBlue900,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_vehicle_reg_field'),
                  label: 'Vehicle Registration Number *',
                  hint: 'e.g., KA01AB1234',
                  controller: _regNumberCtrl,
                  enabled: widget.allowEdit,
                  validator: Validators.vehicleRegistration,
                  onChanged: (v) => controller.updateForm(
                    (f) =>
                        f.copyWith(vehicleRegistrationNumber: v.toUpperCase()),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_vehicle_model_field'),
                  label: 'Make & Model (Optional)',
                  hint: 'e.g., Tata Ace Gold Diesel',
                  controller: _makeModelCtrl,
                  enabled: widget.allowEdit,
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(vehicleMakeModel: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Ownership Type',
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  children: ['OWNED', 'RENTED', 'FLEET'].map((own) {
                    final selected = kycState.form.vehicleOwnershipType == own;
                    return ChoiceChip(
                      label: Text(own),
                      selected: selected,
                      onSelected: widget.allowEdit
                          ? (_) => controller.updateForm(
                              (f) => f.copyWith(vehicleOwnershipType: own))
                          : null,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          if (kycState.form.vehicleType.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            KycDocumentCard(
              docType: 'VEHICLE_RC',
              title: 'Vehicle Registration Certificate (RC) *',
              helperTip:
                  'Must clearly show vehicle plate, owner & chassis details.',
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('VEHICLE_RC'),
            ),
            const SizedBox(height: AppSpacing.md),
            KycDocumentCard(
              docType: 'INSURANCE',
              title: 'Vehicle Insurance Document',
              helperTip: 'Recommended active motor/commercial insurance policy.',
              mandatory: false,
              allowEdit: widget.allowEdit,
              allowRemoveDraft: widget.allowRemoveDraft,
              existingDoc: snap?.documentForType('INSURANCE'),
            ),
            if (kycState.form.vehicleType != 'TWO_WHEELER') ...[
              const SizedBox(height: AppSpacing.md),
              KycDocumentCard(
                docType: 'POLLUTION_CERTIFICATE',
                title: 'Fitness Certificate / PUC / Permit',
                helperTip:
                    'Applicable for 3W / Mini Truck / LCV / Heavy Goods commercial vehicles.',
                mandatory: false,
                allowEdit: widget.allowEdit,
                allowRemoveDraft: widget.allowRemoveDraft,
                existingDoc: snap?.documentForType('POLLUTION_CERTIFICATE'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
