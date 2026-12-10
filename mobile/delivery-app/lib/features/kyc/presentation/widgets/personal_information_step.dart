import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../shared/widgets/indian_location_picker.dart';
import '../providers/kyc_providers.dart';

/// Step 1: Personal Information (prefills verified registration fields and extends DOB/Address/District).
class PersonalInformationStep extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final bool allowEdit;

  const PersonalInformationStep({
    super.key,
    required this.formKey,
    required this.allowEdit,
  });

  @override
  ConsumerState<PersonalInformationStep> createState() =>
      _PersonalInformationStepState();
}

class _PersonalInformationStepState
    extends ConsumerState<PersonalInformationStep> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _pincodeCtrl;

  @override
  void initState() {
    super.initState();
    final form = ref.read(kycWorkflowControllerProvider).form;
    _nameCtrl = TextEditingController(text: form.fullName);
    _dobCtrl = TextEditingController(text: form.dateOfBirth);
    _addressCtrl = TextEditingController(text: form.residentialAddress);
    _districtCtrl = TextEditingController(text: form.district);
    _cityCtrl = TextEditingController(text: form.city);
    _stateCtrl = TextEditingController(text: form.state);
    _pincodeCtrl = TextEditingController(text: form.pincode);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _addressCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final personal = kycState.snapshot?.personalInfo;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Personal & Contact Details',
                  subtitle: 'Verified mobile & registration info prefilled',
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_outlined,
                          size: 18, color: AppColors.safetyGreen),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Registered Mobile: +91 ${personal?.phone ?? ''}${personal != null && personal.email.isNotEmpty ? ' • ${personal.email}' : ''}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_personal_name'),
                  label: 'Full Legal Name *',
                  controller: _nameCtrl,
                  enabled: widget.allowEdit,
                  validator: (v) => Validators.personName(v),
                  onChanged: (v) =>
                      controller.updateForm((f) => f.copyWith(fullName: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_personal_dob'),
                  label: 'Date of Birth (YYYY-MM-DD) *',
                  hint: '1994-06-15',
                  controller: _dobCtrl,
                  enabled: widget.allowEdit,
                  validator: Validators.dateOfBirth18Plus,
                  suffixIcon: widget.allowEdit
                      ? IconButton(
                          icon: const Icon(Icons.calendar_today_outlined),
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate:
                                  DateTime(now.year - 25, now.month, now.day),
                              firstDate: DateTime(now.year - 75),
                              lastDate:
                                  DateTime(now.year - 18, now.month, now.day),
                            );
                            if (picked != null) {
                              final formatted =
                                  '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                              _dobCtrl.text = formatted;
                              controller.updateForm(
                                  (f) => f.copyWith(dateOfBirth: formatted));
                            }
                          },
                        )
                      : null,
                  onChanged: (v) =>
                      controller.updateForm((f) => f.copyWith(dateOfBirth: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Gender (Optional)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  children: ['MALE', 'FEMALE', 'OTHER'].map((g) {
                    final selected = kycState.form.gender == g;
                    return ChoiceChip(
                      label: Text(g),
                      selected: selected,
                      onSelected: widget.allowEdit
                          ? (_) => controller
                              .updateForm((f) => f.copyWith(gender: g))
                          : null,
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_personal_address'),
                  label: 'Residential Address *',
                  hint: 'House no, street, locality',
                  controller: _addressCtrl,
                  enabled: widget.allowEdit,
                  maxLines: 2,
                  validator: (v) {
                    final req = Validators.requiredField(v,
                        label: 'Residential address');
                    if (req != null) return req;
                    if (v!.trim().length < 5) {
                      return 'Enter complete street address.';
                    }
                    return null;
                  },
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(residentialAddress: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cityField = AppTextField(
                      key: const Key('kyc_personal_city'),
                      label: 'City *',
                      controller: _cityCtrl,
                      enabled: widget.allowEdit,
                      suffixIcon: widget.allowEdit
                          ? IconButton(
                              icon: const Icon(Icons.arrow_drop_down_rounded),
                              onPressed: () async {
                                final opts = kIndianStatesAndDistricts[
                                        _stateCtrl.text.trim()] ??
                                    kIndianStatesAndDistricts.values
                                        .expand((e) => e)
                                        .toList();
                                final picked = await showSearchableLocationPicker(
                                  context: context,
                                  title: 'Select City',
                                  options: opts,
                                  currentValue: _cityCtrl.text.trim(),
                                );
                                if (picked != null) {
                                  _cityCtrl.text = picked;
                                  controller.updateForm(
                                      (f) => f.copyWith(city: picked));
                                }
                              },
                            )
                          : null,
                      validator: (v) =>
                          Validators.requiredField(v, label: 'City'),
                      onChanged: (v) =>
                          controller.updateForm((f) => f.copyWith(city: v)),
                    );
                    final districtField = AppTextField(
                      key: const Key('kyc_personal_district'),
                      label: 'District',
                      controller: _districtCtrl,
                      enabled: widget.allowEdit,
                      suffixIcon: widget.allowEdit
                          ? IconButton(
                              icon: const Icon(Icons.arrow_drop_down_rounded),
                              onPressed: () async {
                                final opts = kIndianStatesAndDistricts[
                                        _stateCtrl.text.trim()] ??
                                    kIndianStatesAndDistricts.values
                                        .expand((e) => e)
                                        .toList();
                                final picked = await showSearchableLocationPicker(
                                  context: context,
                                  title: 'Select District',
                                  options: opts,
                                  currentValue: _districtCtrl.text.trim(),
                                );
                                if (picked != null) {
                                  _districtCtrl.text = picked;
                                  controller.updateForm(
                                      (f) => f.copyWith(district: picked));
                                }
                              },
                            )
                          : null,
                      onChanged: (v) =>
                          controller.updateForm((f) => f.copyWith(district: v)),
                    );
                    if (constraints.maxWidth < 320) {
                      return Column(
                        children: [
                          cityField,
                          const SizedBox(height: AppSpacing.md),
                          districtField,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: cityField),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: districtField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stateField = AppTextField(
                      key: const Key('kyc_personal_state'),
                      label: 'State *',
                      controller: _stateCtrl,
                      enabled: widget.allowEdit,
                      suffixIcon: widget.allowEdit
                          ? IconButton(
                              icon: const Icon(Icons.arrow_drop_down_rounded),
                              onPressed: () async {
                                final picked = await showSearchableLocationPicker(
                                  context: context,
                                  title: 'Select State / UT',
                                  options:
                                      kIndianStatesAndDistricts.keys.toList(),
                                  currentValue: _stateCtrl.text.trim(),
                                );
                                if (picked != null) {
                                  _stateCtrl.text = picked;
                                  controller.updateForm(
                                      (f) => f.copyWith(state: picked));
                                }
                              },
                            )
                          : null,
                      validator: (v) =>
                          Validators.requiredField(v, label: 'State'),
                      onChanged: (v) =>
                          controller.updateForm((f) => f.copyWith(state: v)),
                    );
                    final pincodeField = AppTextField(
                      key: const Key('kyc_personal_pincode'),
                      label: 'PIN Code *',
                      controller: _pincodeCtrl,
                      enabled: widget.allowEdit,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      validator: Validators.indianPincode,
                      onChanged: (v) =>
                          controller.updateForm((f) => f.copyWith(pincode: v)),
                    );
                    if (constraints.maxWidth < 320) {
                      return Column(
                        children: [
                          stateField,
                          const SizedBox(height: AppSpacing.md),
                          pincodeField,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: stateField),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: pincodeField),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
