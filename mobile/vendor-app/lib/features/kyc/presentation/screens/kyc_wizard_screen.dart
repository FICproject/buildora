import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/vendor_app_bar.dart';
import '../../../auth/data/models/auth_models.dart';
import '../../../auth/presentation/widgets/auth_alert_banner.dart';
import '../../../auth/presentation/widgets/legal_policy_sheet.dart';
import '../../data/models/kyc_models.dart';
import '../../domain/kyc_validators.dart';
import '../providers/kyc_status_controller.dart';
import '../providers/kyc_wizard_controller.dart';
import '../widgets/kyc_document_preview_sheet.dart';
import '../widgets/kyc_document_upload_card.dart';
import '../widgets/kyc_step_indicator.dart';

class KycWizardScreen extends ConsumerStatefulWidget {
  const KycWizardScreen({
    super.key,
    this.initialStep,
    this.returnTo,
  });

  final int? initialStep;
  final String? returnTo;

  @override
  ConsumerState<KycWizardScreen> createState() => _KycWizardScreenState();
}

class _KycWizardScreenState extends ConsumerState<KycWizardScreen> {
  final _ownerNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  final _legalNameCtrl = TextEditingController();
  final _storeNameCtrl = TextEditingController();
  final _yoeCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();

  final _pincodeCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final Map<String, TextEditingController> _warehouseCtrls =
      <String, TextEditingController>{};

  final _aadhaarCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _gstAppNoCtrl = TextEditingController();
  final _udyamCtrl = TextEditingController();
  final _msmeAppNoCtrl = TextEditingController();

  final _holderNameCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _accountNoCtrl = TextEditingController();
  final _confirmAccountNoCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();

  bool _obscureAccountNo = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(kycWizardControllerProvider.notifier).initialize(
            initialStep: widget.initialStep,
          );
      if (mounted) {
        _syncControllers(ref.read(kycWizardControllerProvider));
      }
    });
  }

  @override
  void didUpdateWidget(covariant KycWizardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStep != null &&
        widget.initialStep != oldWidget.initialStep) {
      Future.microtask(() {
        ref
            .read(kycWizardControllerProvider.notifier)
            .setStep(widget.initialStep!);
      });
    }
  }

  @override
  void dispose() {
    _ownerNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _legalNameCtrl.dispose();
    _storeNameCtrl.dispose();
    _yoeCtrl.dispose();
    _websiteCtrl.dispose();
    _descriptionCtrl.dispose();
    _pincodeCtrl.dispose();
    _stateCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _addressCtrl.dispose();
    for (final ctrl in _warehouseCtrls.values) {
      ctrl.dispose();
    }
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();
    _gstinCtrl.dispose();
    _gstAppNoCtrl.dispose();
    _udyamCtrl.dispose();
    _msmeAppNoCtrl.dispose();
    _holderNameCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountNoCtrl.dispose();
    _confirmAccountNoCtrl.dispose();
    _ifscCtrl.dispose();
    super.dispose();
  }

  void _syncIfDifferent(TextEditingController ctrl, String nextValue) {
    if (ctrl.text != nextValue) {
      ctrl.value = TextEditingValue(
        text: nextValue,
        selection: TextSelection.collapsed(offset: nextValue.length),
      );
    }
  }

  void _syncControllers(KycWizardState s) {
    _syncIfDifferent(_ownerNameCtrl, s.ownerName);
    _syncIfDifferent(_emailCtrl, s.email);
    _syncIfDifferent(_phoneCtrl, s.phone);
    _syncIfDifferent(_legalNameCtrl, s.legalBusinessName);
    _syncIfDifferent(_storeNameCtrl, s.storeName);
    _syncIfDifferent(_yoeCtrl, s.yearOfEstablishment);
    _syncIfDifferent(_websiteCtrl, s.website);
    _syncIfDifferent(_descriptionCtrl, s.description);
    _syncIfDifferent(_pincodeCtrl, s.pincode);
    _syncIfDifferent(_stateCtrl, s.state);
    _syncIfDifferent(_districtCtrl, s.district);
    _syncIfDifferent(_cityCtrl, s.city);
    _syncIfDifferent(_areaCtrl, s.area);
    _syncIfDifferent(_addressCtrl, s.completeAddress);
    for (final wh in s.warehouses) {
      final ctrl = _warehouseCtrls.putIfAbsent(
        wh.id,
        () => TextEditingController(text: wh.warehouseName),
      );
      _syncIfDifferent(ctrl, wh.warehouseName);
    }
    _syncIfDifferent(_aadhaarCtrl, s.aadhaarNumber);
    _syncIfDifferent(_panCtrl, s.pan);
    _syncIfDifferent(_gstinCtrl, s.gstin);
    _syncIfDifferent(_gstAppNoCtrl, s.gstApplicationNumber);
    _syncIfDifferent(_udyamCtrl, s.udyamNumber);
    _syncIfDifferent(_msmeAppNoCtrl, s.msmeApplicationNumber);
    _syncIfDifferent(_holderNameCtrl, s.accountHolderName);
    _syncIfDifferent(_bankNameCtrl, s.bankName);
    _syncIfDifferent(_accountNoCtrl, s.accountNumber);
    _syncIfDifferent(_confirmAccountNoCtrl, s.confirmAccountNumber);
    _syncIfDifferent(_ifscCtrl, s.ifsc);
  }

  Future<void> _handleNext() async {
    final s = ref.read(kycWizardControllerProvider);
    final controller = ref.read(kycWizardControllerProvider.notifier);

    if (s.currentStep < 5) {
      final ok = await controller.validateAndSaveStep(
        step: s.currentStep,
        nextStep:
            widget.returnTo == 'review' ? s.currentStep : s.currentStep + 1,
      );
      if (ok && mounted && widget.returnTo == 'review') {
        context.go(RoutePaths.registrationReview);
      }
      return;
    }

    final ok = await controller.validateAndSaveStep(step: 5, nextStep: 5);
    if (ok && mounted) {
      context.go(RoutePaths.registrationReview);
    }
  }

  void _handleBack() {
    final s = ref.read(kycWizardControllerProvider);
    if (widget.returnTo == 'review') {
      context.go(RoutePaths.registrationReview);
      return;
    }
    if (s.currentStep > 1) {
      ref.read(kycWizardControllerProvider.notifier).setStep(s.currentStep - 1);
    } else {
      context.go(RoutePaths.kycIntro);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<KycWizardState>(
      kycWizardControllerProvider,
      (_, next) => _syncControllers(next),
    );

    final state = ref.watch(kycWizardControllerProvider);
    final controller = ref.read(kycWizardControllerProvider.notifier);

    return Scaffold(
      appBar: VendorAppBar(
        title: 'Vendor KYC & Verification',
        subtitle: state.storeName.isNotEmpty
            ? state.storeName
            : 'Complete & verify your supplier profile',
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _handleBack,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: state.isBusy
                ? null
                : () => controller.validateAndSaveStep(
                      step: state.currentStep,
                      nextStep: state.currentStep,
                    ),
            child: const Text('Save Draft'),
          ),
          IconButton(
            tooltip: 'Status Overview',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () => context.go(RoutePaths.applicationStatus),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  KycStepIndicator(
                    currentStep: state.currentStep,
                    onStepSelected: controller.setStep,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (state.isSyncingRemote) ...<Widget>[
                    const LinearProgressIndicator(minHeight: 3),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (state.errorMessage != null) ...<Widget>[
                    AuthAlertBanner(
                      message: state.errorMessage!,
                      isError: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (state.successMessage != null) ...<Widget>[
                    AuthAlertBanner(
                      message: state.successMessage!,
                      isError: false,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _buildActiveStep(context, state, controller),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          label: state.currentStep == 1
                              ? 'KYC Overview'
                              : 'Previous Step',
                          variant: AppButtonVariant.outline,
                          onPressed: state.isBusy ? null : _handleBack,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 2,
                        child: AppButton(
                          label: widget.returnTo == 'review'
                              ? 'Save & Return to Review'
                              : state.currentStep == 5
                                  ? 'Save & Review Application'
                                  : 'Save & Continue',
                          isLoading: state.isSavingDraft,
                          onPressed: state.isBusy ? null : _handleNext,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveStep(
    BuildContext context,
    KycWizardState state,
    KycWizardController controller,
  ) {
    return switch (state.currentStep) {
      1 => _buildStep1Personal(state, controller),
      2 => _buildStep2Business(state, controller),
      3 => _buildStep3AddressAndWarehouses(state, controller),
      4 => _buildStep4IdentityAndTax(context, state, controller),
      _ => _buildStep5BankAndConsent(context, state, controller),
    };
  }

  Widget _buildStep1Personal(
    KycWizardState state,
    KycWizardController controller,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Owner & Authorized Contact',
              style: AppTextStyles.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Prefilled from your Phase 3 vendor account. Ensure this matches your PAN & Aadhaar holder name.',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Owner / Authorized Contact Person Name',
            controller: _ownerNameCtrl,
            errorText: state.fieldErrors['ownerName'],
            onChanged: controller.updateOwnerName,
            textCapitalization: TextCapitalization.words,
            prefixIcon: const Icon(Icons.person_outline_rounded),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Business Email Address',
            controller: _emailCtrl,
            errorText: state.fieldErrors['email'],
            keyboardType: TextInputType.emailAddress,
            onChanged: controller.updateEmail,
            prefixIcon: const Icon(Icons.email_outlined),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: StatusBadge(
                label: state.isEmailVerified ? 'Verified' : 'Unverified',
                tone: state.isEmailVerified
                    ? StatusTone.success
                    : StatusTone.warning,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Mobile Number (10-digit Indian)',
            controller: _phoneCtrl,
            errorText: state.fieldErrors['phone'],
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: controller.updatePhone,
            prefixIcon: const Icon(Icons.phone_android_outlined),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: StatusBadge(
                label: state.isPhoneVerified ? 'Verified' : 'Pending',
                tone: state.isPhoneVerified
                    ? StatusTone.success
                    : StatusTone.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Business(
    KycWizardState state,
    KycWizardController controller,
  ) {
    final logoUpload = state.uploadStateForKey(kycLogoUploadSlotKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Business Identity', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Registered Legal Business Name',
                controller: _legalNameCtrl,
                errorText: state.fieldErrors['legalBusinessName'],
                onChanged: controller.updateLegalBusinessName,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Customer-Facing Store / Trade Name',
                controller: _storeNameCtrl,
                errorText: state.fieldErrors['storeName'],
                onChanged: controller.updateStoreName,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                key: ValueKey<String>('bizType-${state.businessType}'),
                initialValue: state.businessType,
                decoration: const InputDecoration(labelText: 'Business Type'),
                items: VendorBusinessType.values
                    .map(
                      (e) => DropdownMenuItem<String>(
                        value: e.apiValue,
                        child: Text(e.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) controller.updateBusinessType(v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                key: ValueKey<String>(
                    'regType-${state.businessRegistrationType}'),
                initialValue: state.businessRegistrationType,
                decoration: const InputDecoration(
                  labelText: 'Constitution / Registration Type',
                ),
                items: VendorBusinessRegistrationType.values
                    .map(
                      (e) => DropdownMenuItem<String>(
                        value: e.apiValue,
                        child: Text(e.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) controller.updateBusinessRegistrationType(v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Year of Establishment (Optional)',
                controller: _yoeCtrl,
                errorText: state.fieldErrors['yearOfEstablishment'],
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: controller.updateYearOfEstablishment,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Company Website (Optional)',
                controller: _websiteCtrl,
                hintText: 'https://yourcompany.in',
                errorText: state.fieldErrors['website'],
                keyboardType: TextInputType.url,
                onChanged: controller.updateWebsite,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Business Description (Optional)',
                controller: _descriptionCtrl,
                maxLines: 3,
                errorText: state.fieldErrors['description'],
                onChanged: controller.updateDescription,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Storefront Business Logo (Optional)',
                  style: AppTextStyles.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Upload a genuine JPG, PNG, or WEBP logo (max 5 MB).',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (logoUpload.isUploading) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                LinearProgressIndicator(
                  value: logoUpload.progress > 0 ? logoUpload.progress : null,
                ),
              ],
              if (state.logoUrl.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                StatusBadge(
                  label: 'Logo Uploaded (${state.logoUrl})',
                  tone: StatusTone.success,
                  icon: Icons.check_circle_outline_rounded,
                ),
              ],
              if (logoUpload.errorMessage != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  logoUpload.errorMessage!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: <Widget>[
                  AppButton(
                    label: state.logoUrl.isNotEmpty
                        ? 'Replace Logo'
                        : 'Upload Logo',
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    icon: Icons.image_outlined,
                    isLoading: logoUpload.isUploading,
                    onPressed: logoUpload.isUploading
                        ? null
                        : controller.pickAndUploadLogo,
                  ),
                  if (logoUpload.errorMessage != null)
                    AppButton(
                      label: 'Retry Logo',
                      variant: AppButtonVariant.outline,
                      fullWidth: false,
                      onPressed: controller.retryLogoUpload,
                    ),
                  if (state.logoUrl.isNotEmpty)
                    TextButton(
                      onPressed: controller.removeLogo,
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3AddressAndWarehouses(
    KycWizardState state,
    KycWizardController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Registered Business Address',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'PIN Code (6 digits)',
                controller: _pincodeCtrl,
                errorText:
                    state.fieldErrors['pincode'] ?? state.pincodeLookupError,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: controller.updatePincode,
                suffixIcon: state.isLookingUpPincode
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      label: 'State',
                      controller: _stateCtrl,
                      errorText: state.fieldErrors['state'],
                      onChanged: controller.updateStateName,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      label: 'District',
                      controller: _districtCtrl,
                      errorText: state.fieldErrors['district'],
                      onChanged: controller.updateDistrict,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      label: 'City / Town',
                      controller: _cityCtrl,
                      errorText: state.fieldErrors['city'],
                      onChanged: controller.updateCity,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      label: 'Area / Locality',
                      controller: _areaCtrl,
                      onChanged: controller.updateArea,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Complete Street & Building Address',
                controller: _addressCtrl,
                maxLines: 3,
                errorText: state.fieldErrors['completeAddress'],
                onChanged: controller.updateCompleteAddress,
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
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Vendor-Owned Dispatch Locations',
                      style: AppTextStyles.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: controller.addWarehouse,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Hub'),
                  ),
                ],
              ),
              Text(
                'Specify your business godowns, yards, or dispatch points using your registered business address.',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (state.fieldErrors['warehouses'] != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  state.fieldErrors['warehouses']!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              ...state.warehouses.asMap().entries.map((entry) {
                final index = entry.key;
                final wh = entry.value;
                final ctrl = _warehouseCtrls.putIfAbsent(
                  wh.id,
                  () => TextEditingController(text: wh.warehouseName),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          label: index == 0
                              ? 'Primary Dispatch Location Name'
                              : 'Additional Dispatch Location ${index + 1}',
                          controller: ctrl,
                          onChanged: (val) =>
                              controller.updateWarehouseName(wh.id, val),
                        ),
                      ),
                      if (state.warehouses.length > 1)
                        IconButton(
                          tooltip: 'Remove Location',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => controller.removeWarehouse(wh.id),
                        ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep4IdentityAndTax(
    BuildContext context,
    KycWizardState state,
    KycWizardController controller,
  ) {
    final kycStatusNotifier = ref.read(kycStatusControllerProvider.notifier);

    Future<void> previewIfRemote(KycDocumentRecord? doc) async {
      if (doc == null || doc.id.isEmpty) return;
      await KycDocumentPreviewSheet.show(
        context,
        document: doc,
        fetchBytes: kycStatusNotifier.fetchPrivateDocumentBytes,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Owner Identity & Business PAN',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Aadhaar Number (12 digits)',
                controller: _aadhaarCtrl,
                hintText: '12-digit Aadhaar (no Verhoeff/fake digits)',
                errorText: state.fieldErrors['aadhaarNumber'],
                keyboardType: TextInputType.number,
                maxLength: 12,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: controller.updateAadhaarNumber,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'PAN Number',
                controller: _panCtrl,
                hintText: 'ABCDE1234F',
                errorText: state.fieldErrors['pan'],
                maxLength: 10,
                textCapitalization: TextCapitalization.characters,
                onChanged: controller.updatePan,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KycDocumentUploadCard(
          title: 'Aadhaar Card Proof',
          subtitle: 'Clear front & back PDF or photo matching Aadhaar number',
          isMandatory: true,
          uploadState: state.uploadStateForKey(
            KycDocumentType.aadhaarCard.apiValue,
          ),
          document: state.documentForType(KycDocumentType.aadhaarCard),
          errorText: state.fieldErrors[KycDocumentType.aadhaarCard.apiValue],
          onUploadTap: () => controller.pickAndUploadDocument(
            KycDocumentType.aadhaarCard,
          ),
          onRetryTap: () => controller.retryDocumentUpload(
            KycDocumentType.aadhaarCard,
          ),
          onPreviewTap: () => previewIfRemote(
            state.documentForType(KycDocumentType.aadhaarCard),
          ),
          onRemoveTap: () =>
              controller.removeDocument(KycDocumentType.aadhaarCard),
        ),
        const SizedBox(height: AppSpacing.md),
        KycDocumentUploadCard(
          title: 'PAN Card Document',
          subtitle: 'Owner or registered entity PAN copy',
          isMandatory: true,
          uploadState:
              state.uploadStateForKey(KycDocumentType.panCard.apiValue),
          document: state.documentForType(KycDocumentType.panCard),
          errorText: state.fieldErrors[KycDocumentType.panCard.apiValue],
          onUploadTap: () => controller.pickAndUploadDocument(
            KycDocumentType.panCard,
          ),
          onRetryTap: () => controller.retryDocumentUpload(
            KycDocumentType.panCard,
          ),
          onPreviewTap: () =>
              previewIfRemote(state.documentForType(KycDocumentType.panCard)),
          onRemoveTap: () => controller.removeDocument(KycDocumentType.panCard),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('GST Registration Status',
                  style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              RadioGroup<VendorGstStatus>(
                groupValue: state.gstStatus,
                onChanged: (val) {
                  if (val != null) controller.updateGstStatus(val);
                },
                child: Column(
                  children: VendorGstStatus.values
                      .map(
                        (gstOption) => RadioListTile<VendorGstStatus>(
                          contentPadding: EdgeInsets.zero,
                          title: Text(gstOption.label),
                          value: gstOption,
                        ),
                      )
                      .toList(),
                ),
              ),
              if (state.gstStatus == VendorGstStatus.registered) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: '15-Digit GSTIN',
                  controller: _gstinCtrl,
                  hintText: '27ABCDE1234F1Z5',
                  errorText: state.fieldErrors['gstin'],
                  maxLength: 15,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: controller.updateGstin,
                ),
              ] else if (state.gstStatus ==
                  VendorGstStatus.applied) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'GST Application Reference / ARN (Optional)',
                  controller: _gstAppNoCtrl,
                  errorText: state.fieldErrors['gstApplicationNumber'],
                  textCapitalization: TextCapitalization.characters,
                  onChanged: controller.updateGstApplicationNumber,
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'No GSTIN or GST Certificate is required when Not Registered.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (state.gstStatus == VendorGstStatus.registered) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KycDocumentUploadCard(
            title: 'GST Registration Certificate (REG-06)',
            subtitle: 'Mandatory for GST-registered vendors',
            isMandatory: true,
            uploadState: state.uploadStateForKey(
              KycDocumentType.gstCertificate.apiValue,
            ),
            document: state.documentForType(KycDocumentType.gstCertificate),
            errorText:
                state.fieldErrors[KycDocumentType.gstCertificate.apiValue],
            onUploadTap: () => controller.pickAndUploadDocument(
              KycDocumentType.gstCertificate,
            ),
            onRetryTap: () => controller.retryDocumentUpload(
              KycDocumentType.gstCertificate,
            ),
            onPreviewTap: () => previewIfRemote(
              state.documentForType(KycDocumentType.gstCertificate),
            ),
            onRemoveTap: () =>
                controller.removeDocument(KycDocumentType.gstCertificate),
          ),
        ] else if (state.gstStatus == VendorGstStatus.applied) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KycDocumentUploadCard(
            title: 'GST Application Acknowledgement',
            subtitle: 'Optional ARN slip while GST registration is in progress',
            isMandatory: false,
            uploadState: state.uploadStateForKey(
              KycDocumentType.gstAcknowledgement.apiValue,
            ),
            document: state.documentForType(KycDocumentType.gstAcknowledgement),
            onUploadTap: () => controller.pickAndUploadDocument(
              KycDocumentType.gstAcknowledgement,
            ),
            onRetryTap: () => controller.retryDocumentUpload(
              KycDocumentType.gstAcknowledgement,
            ),
            onPreviewTap: () => previewIfRemote(
              state.documentForType(KycDocumentType.gstAcknowledgement),
            ),
            onRemoveTap: () =>
                controller.removeDocument(KycDocumentType.gstAcknowledgement),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'MSME / Udyam Status (Optional)',
                style: AppTextStyles.titleMedium,
              ),
              RadioGroup<VendorMsmeStatus>(
                groupValue: state.msmeStatus,
                onChanged: (val) {
                  if (val != null) controller.updateMsmeStatus(val);
                },
                child: Column(
                  children: VendorMsmeStatus.values
                      .map(
                        (msmeOption) => RadioListTile<VendorMsmeStatus>(
                          contentPadding: EdgeInsets.zero,
                          title: Text(msmeOption.label),
                          value: msmeOption,
                        ),
                      )
                      .toList(),
                ),
              ),
              if (state.msmeStatus == VendorMsmeStatus.registered) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'Udyam Registration Number',
                  controller: _udyamCtrl,
                  hintText: 'UDYAM-MH-01-0012345',
                  errorText: state.fieldErrors['udyamNumber'],
                  textCapitalization: TextCapitalization.characters,
                  onChanged: controller.updateUdyamNumber,
                ),
              ] else if (state.msmeStatus ==
                  VendorMsmeStatus.applied) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'MSME Application Number (Optional)',
                  controller: _msmeAppNoCtrl,
                  errorText: state.fieldErrors['msmeApplicationNumber'],
                  textCapitalization: TextCapitalization.characters,
                  onChanged: controller.updateMsmeApplicationNumber,
                ),
              ],
            ],
          ),
        ),
        if (state.msmeStatus == VendorMsmeStatus.registered) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KycDocumentUploadCard(
            title: 'Udyam / MSME Certificate',
            subtitle: 'Required because MSME status is Registered',
            isMandatory: true,
            uploadState: state.uploadStateForKey(
              KycDocumentType.udyamCertificate.apiValue,
            ),
            document: state.documentForType(KycDocumentType.udyamCertificate) ??
                state.documentForType(KycDocumentType.msmeCertificate),
            errorText:
                state.fieldErrors[KycDocumentType.udyamCertificate.apiValue],
            onUploadTap: () => controller.pickAndUploadDocument(
              KycDocumentType.udyamCertificate,
            ),
            onRetryTap: () => controller.retryDocumentUpload(
              KycDocumentType.udyamCertificate,
            ),
            onPreviewTap: () => previewIfRemote(
              state.documentForType(KycDocumentType.udyamCertificate),
            ),
            onRemoveTap: () =>
                controller.removeDocument(KycDocumentType.udyamCertificate),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        KycDocumentUploadCard(
          title: 'Business Registration Proof / Trade License',
          subtitle:
              'Mandatory for ${state.businessRegistrationType}: Trade License, Gumasta, Partnership Deed, or COI',
          isMandatory: KycValidators.isTradeLicenseRequired(
            state.businessRegistrationType,
          ),
          uploadState: state.uploadStateForKey(
            KycDocumentType.businessRegistration.apiValue,
          ),
          document: state.documentForType(KycDocumentType.businessRegistration),
          errorText:
              state.fieldErrors[KycDocumentType.businessRegistration.apiValue],
          onUploadTap: () => controller.pickAndUploadDocument(
            KycDocumentType.businessRegistration,
          ),
          onRetryTap: () => controller.retryDocumentUpload(
            KycDocumentType.businessRegistration,
          ),
          onPreviewTap: () => previewIfRemote(
            state.documentForType(KycDocumentType.businessRegistration),
          ),
          onRemoveTap: () =>
              controller.removeDocument(KycDocumentType.businessRegistration),
        ),
      ],
    );
  }

  Widget _buildStep5BankAndConsent(
    BuildContext context,
    KycWizardState state,
    KycWizardController controller,
  ) {
    final kycStatusNotifier = ref.read(kycStatusControllerProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Bank Settlement Details',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Account Holder Name',
                controller: _holderNameCtrl,
                errorText: state.fieldErrors['accountHolderName'],
                textCapitalization: TextCapitalization.words,
                onChanged: controller.updateAccountHolderName,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Bank Name',
                controller: _bankNameCtrl,
                hintText: 'HDFC Bank / State Bank of India',
                errorText: state.fieldErrors['bankName'],
                onChanged: controller.updateBankName,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Bank Account Number',
                controller: _accountNoCtrl,
                obscureText: _obscureAccountNo,
                errorText: state.fieldErrors['accountNumber'],
                keyboardType: TextInputType.number,
                maxLength: 18,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: controller.updateAccountNumber,
                suffixIcon: IconButton(
                  tooltip: _obscureAccountNo ? 'Show' : 'Hide',
                  icon: Icon(
                    _obscureAccountNo
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscureAccountNo = !_obscureAccountNo),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Confirm Bank Account Number',
                controller: _confirmAccountNoCtrl,
                errorText: state.fieldErrors['confirmAccountNumber'],
                keyboardType: TextInputType.number,
                maxLength: 18,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: controller.updateConfirmAccountNumber,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'IFSC Code (11 characters)',
                controller: _ifscCtrl,
                hintText: 'HDFC0001234',
                errorText: state.fieldErrors['ifsc'],
                maxLength: 11,
                textCapitalization: TextCapitalization.characters,
                onChanged: controller.updateIfsc,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<VendorBankAccountType>(
                key: ValueKey<VendorBankAccountType>(state.accountType),
                initialValue: state.accountType,
                decoration: const InputDecoration(labelText: 'Account Type'),
                items: VendorBankAccountType.values
                    .map(
                      (t) => DropdownMenuItem<VendorBankAccountType>(
                        value: t,
                        child: Text(t.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) controller.updateAccountType(v);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KycDocumentUploadCard(
          title: 'Cancelled Cheque / Bank Passbook',
          subtitle: 'Required to verify account holder name, account no & IFSC',
          isMandatory: true,
          uploadState: state.uploadStateForKey(
            KycDocumentType.cancelledCheque.apiValue,
          ),
          document: state.documentForType(KycDocumentType.cancelledCheque),
          errorText:
              state.fieldErrors[KycDocumentType.cancelledCheque.apiValue],
          onUploadTap: () => controller.pickAndUploadDocument(
            KycDocumentType.cancelledCheque,
          ),
          onRetryTap: () => controller.retryDocumentUpload(
            KycDocumentType.cancelledCheque,
          ),
          onPreviewTap: () {
            final doc = state.documentForType(KycDocumentType.cancelledCheque);
            if (doc != null && doc.id.isNotEmpty) {
              KycDocumentPreviewSheet.show(
                context,
                document: doc,
                fetchBytes: kycStatusNotifier.fetchPrivateDocumentBytes,
              );
            }
          },
          onRemoveTap: () =>
              controller.removeDocument(KycDocumentType.cancelledCheque),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Supplier Agreement & Privacy Consent',
                style: AppTextStyles.titleMedium,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: state.termsAccepted,
                onChanged: (v) => controller.setTermsAccepted(v ?? false),
                title: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    const Text('I accept the '),
                    InkWell(
                      onTap: () => LegalPolicySheet.show(
                        context,
                        type: LegalDocumentType.terms,
                      ),
                      child: Text(
                        'BUILDORA 60 Terms of Partnership',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (state.fieldErrors['termsAccepted'] != null)
                Text(
                  state.fieldErrors['termsAccepted']!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                  ),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: state.privacyAccepted,
                onChanged: (v) => controller.setPrivacyAccepted(v ?? false),
                title: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    const Text('I agree to the '),
                    InkWell(
                      onTap: () => LegalPolicySheet.show(
                        context,
                        type: LegalDocumentType.privacy,
                      ),
                      child: Text(
                        'BUILDORA 60 Privacy Policy',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (state.fieldErrors['privacyAccepted'] != null)
                Text(
                  state.fieldErrors['privacyAccepted']!,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.danger,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
