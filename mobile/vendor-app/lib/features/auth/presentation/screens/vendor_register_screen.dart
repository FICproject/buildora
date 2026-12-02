import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/auth_models.dart';
import '../../domain/vendor_validators.dart';
import '../providers/registration_controller.dart';
import '../widgets/auth_alert_banner.dart';
import '../widgets/legal_policy_sheet.dart';
import '../widgets/otp_code_input.dart';
import '../widgets/password_strength_checklist.dart';
import '../widgets/vendor_auth_layout.dart';

/// Phase 3 Vendor Registration Wizard (Steps 1–3).
///
/// Matches `apps/vendor-web` `VendorRegisterPage` Steps 1–3:
/// - Step 1: Personal Info, inline Email & Mobile OTP verification, Password (`POST /vendor/registration/step1`)
/// - Step 2: Business Classification & Store Identity (`PUT /vendor/registration/save-draft`)
/// - Step 3: Registered Address, Smart Pincode Lookup (`GET /vendor/pincode-lookup/:pincode`), Terms (`PUT /vendor/registration/save-draft`)
///
/// Detailed KYC document upload and Bank verification belong to Phase 4.
class VendorRegisterScreen extends ConsumerStatefulWidget {
  const VendorRegisterScreen({super.key});

  @override
  ConsumerState<VendorRegisterScreen> createState() =>
      _VendorRegisterScreenState();
}

class _VendorRegisterScreenState extends ConsumerState<VendorRegisterScreen> {
  // Step 1
  late final TextEditingController _ownerNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _emailOtpCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _mobileOtpCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _confirmPasswordCtrl;

  // Step 2
  late final TextEditingController _legalNameCtrl;
  late final TextEditingController _storeNameCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _descriptionCtrl;

  // Step 3
  late final TextEditingController _pincodeCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _addressCtrl;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(registrationControllerProvider);
    _ownerNameCtrl = TextEditingController(text: initial.ownerName);
    _emailCtrl = TextEditingController(text: initial.email);
    _emailOtpCtrl = TextEditingController();
    _phoneCtrl = TextEditingController(text: initial.phone);
    _mobileOtpCtrl = TextEditingController();
    _passwordCtrl = TextEditingController(text: initial.password);
    _confirmPasswordCtrl = TextEditingController(text: initial.confirmPassword);

    _legalNameCtrl = TextEditingController(text: initial.legalBusinessName);
    _storeNameCtrl = TextEditingController(text: initial.storeName);
    _yearCtrl = TextEditingController(text: initial.yearOfEstablishment);
    _websiteCtrl = TextEditingController(text: initial.website);
    _descriptionCtrl = TextEditingController(text: initial.description);

    _pincodeCtrl = TextEditingController(text: initial.pincode);
    _stateCtrl = TextEditingController(text: initial.stateName);
    _districtCtrl = TextEditingController(text: initial.district);
    _cityCtrl = TextEditingController(text: initial.city);
    _areaCtrl = TextEditingController(text: initial.area);
    _addressCtrl = TextEditingController(text: initial.completeAddress);
  }

  @override
  void dispose() {
    _ownerNameCtrl.dispose();
    _emailCtrl.dispose();
    _emailOtpCtrl.dispose();
    _phoneCtrl.dispose();
    _mobileOtpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _legalNameCtrl.dispose();
    _storeNameCtrl.dispose();
    _yearCtrl.dispose();
    _websiteCtrl.dispose();
    _descriptionCtrl.dispose();
    _pincodeCtrl.dispose();
    _stateCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _syncController(TextEditingController ctrl, String value) {
    if (ctrl.text != value) {
      ctrl.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registrationControllerProvider);
    final controller = ref.read(registrationControllerProvider.notifier);
    final authState = ref.watch(authSessionProvider);

    ref.listen<RegistrationFormState>(registrationControllerProvider, (
      RegistrationFormState? prev,
      RegistrationFormState next,
    ) {
      if (next.emailDevOtpHint != null &&
          next.emailDevOtpHint != prev?.emailDevOtpHint) {
        _emailOtpCtrl.text = next.emailDevOtpHint!;
      }
      if (next.mobileDevOtpHint != null &&
          next.mobileDevOtpHint != prev?.mobileDevOtpHint) {
        _mobileOtpCtrl.text = next.mobileDevOtpHint!;
      }
      if (next.stateName != prev?.stateName) {
        _syncController(_stateCtrl, next.stateName);
      }
      if (next.district != prev?.district) {
        _syncController(_districtCtrl, next.district);
      }
      if (next.city != prev?.city) {
        _syncController(_cityCtrl, next.city);
      }
      if (next.area != prev?.area) {
        _syncController(_areaCtrl, next.area);
      }
    });

    final subtitle = switch (state.currentStep) {
      1 => 'Step 1 of 3 · Account & Contact Verification',
      2 => 'Step 2 of 3 · Business Information',
      _ => 'Step 3 of 3 · Business Address & Terms',
    };

    return VendorAuthLayout(
      title: 'Vendor Registration',
      subtitle: subtitle,
      badgeIcon: Icons.app_registration_rounded,
      topLeading: authState.isAuthenticated
          ? TextButton(
              onPressed: () => context.go(RoutePaths.applicationStatus),
              child: const Text(
                'Status',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : TextButton(
              onPressed: () => context.go(RoutePaths.login),
              child: const Text(
                'Sign In',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _RegistrationStepBar(
            currentStep: state.currentStep,
            onStepTap: (int step) {
              if (step < state.currentStep) {
                controller.goToStep(step);
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.errorMessage != null) ...<Widget>[
            AuthAlertBanner(
              message: state.errorMessage!,
              isError: true,
              onDismiss: controller.clearError,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.noticeMessage != null) ...<Widget>[
            AuthAlertBanner(
              message: state.noticeMessage!,
              isError: false,
              onDismiss: controller.clearError,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.currentStep == 1)
            _buildStep1(state, controller)
          else if (state.currentStep == 2)
            _buildStep2(state, controller)
          else
            _buildStep3(state, controller),
        ],
      ),
    );
  }

  Widget _buildStep1(
    RegistrationFormState state,
    RegistrationController controller,
  ) {
    final isExistingDraft =
        state.vendorId != null && state.vendorId!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppTextField(
          label: 'Owner / Authorized Person Full Name *',
          controller: _ownerNameCtrl,
          hintText: 'e.g. Rajesh Sharma',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['ownerName'],
          prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
          onChanged: controller.setOwnerName,
        ),
        const SizedBox(height: AppSpacing.md),

        // Business Email + inline OTP verification
        AppTextField(
          label: 'Business Email Address *',
          controller: _emailCtrl,
          hintText: 'contact@yourcompany.com',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['email'],
          prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
          suffixIcon: state.isEmailVerified
              ? const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: Icon(
                    Icons.verified_rounded,
                    color: AppColors.success,
                    size: 20,
                  ),
                )
              : null,
          onChanged: (String val) {
            if (!state.isEmailVerified) _emailOtpCtrl.clear();
            controller.setEmail(val);
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: state.isEmailVerified
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: StatusBadge(
                        label: 'Email Verified',
                        tone: StatusTone.success,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                    )
                  : Text(
                      state.isEmailOtpSent
                          ? 'Enter 6-digit code below'
                          : 'OTP verification required',
                      style: AppTextStyles.caption,
                    ),
            ),
            if (!state.isEmailVerified) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              AppButton(
                label: state.emailCooldownSeconds > 0
                    ? 'Resend (${state.emailCooldownSeconds}s)'
                    : state.isEmailOtpSent
                        ? 'Resend Email OTP'
                        : 'Send Email OTP',
                variant: AppButtonVariant.outline,
                fullWidth: false,
                isLoading: state.isSendingEmailOtp,
                onPressed:
                    (state.isSendingEmailOtp || state.emailCooldownSeconds > 0)
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            controller.sendEmailOtp();
                          },
              ),
            ],
          ],
        ),
        if (state.isEmailOtpSent && !state.isEmailVerified) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          OtpCodeInput(
            controller: _emailOtpCtrl,
            label: 'Email Verification Code',
            maskedRecipient: VendorValidators.maskIdentifier(state.email),
            cooldownSeconds: state.emailCooldownSeconds,
            isSending: state.isSendingEmailOtp,
            devOtpHint: state.emailDevOtpHint,
            onResend: controller.sendEmailOtp,
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: state.isVerifyingEmailOtp
                ? 'Verifying Email...'
                : 'Verify Email Code',
            variant: AppButtonVariant.secondary,
            isLoading: state.isVerifyingEmailOtp,
            onPressed: () {
              FocusScope.of(context).unfocus();
              controller.verifyEmailOtp(_emailOtpCtrl.text);
            },
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // Mobile Number + inline OTP verification
        AppTextField(
          label: 'Mobile Number (10-digit Indian) *',
          controller: _phoneCtrl,
          hintText: '9845012345',
          keyboardType: TextInputType.phone,
          maxLength: 10,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['phone'],
          prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
          suffixIcon: state.isPhoneVerified
              ? const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: Icon(
                    Icons.verified_rounded,
                    color: AppColors.success,
                    size: 20,
                  ),
                )
              : null,
          onChanged: (String val) {
            if (!state.isPhoneVerified) _mobileOtpCtrl.clear();
            controller.setPhone(val);
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: state.isPhoneVerified
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: StatusBadge(
                        label: 'Mobile Verified',
                        tone: StatusTone.success,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                    )
                  : Text(
                      state.isMobileOtpSent
                          ? 'Enter 6-digit SMS code below'
                          : 'OTP verification required',
                      style: AppTextStyles.caption,
                    ),
            ),
            if (!state.isPhoneVerified) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              AppButton(
                label: state.mobileCooldownSeconds > 0
                    ? 'Resend (${state.mobileCooldownSeconds}s)'
                    : state.isMobileOtpSent
                        ? 'Resend Mobile OTP'
                        : 'Send Mobile OTP',
                variant: AppButtonVariant.outline,
                fullWidth: false,
                isLoading: state.isSendingMobileOtp,
                onPressed: (state.isSendingMobileOtp ||
                        state.mobileCooldownSeconds > 0)
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        controller.sendMobileOtp();
                      },
              ),
            ],
          ],
        ),
        if (state.isMobileOtpSent && !state.isPhoneVerified) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          OtpCodeInput(
            controller: _mobileOtpCtrl,
            label: 'Mobile Verification Code',
            maskedRecipient: VendorValidators.maskIdentifier(state.phone),
            cooldownSeconds: state.mobileCooldownSeconds,
            isSending: state.isSendingMobileOtp,
            devOtpHint: state.mobileDevOtpHint,
            onResend: controller.sendMobileOtp,
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: state.isVerifyingMobileOtp
                ? 'Verifying Mobile...'
                : 'Verify Mobile Code',
            variant: AppButtonVariant.secondary,
            isLoading: state.isVerifyingMobileOtp,
            onPressed: () {
              FocusScope.of(context).unfocus();
              controller.verifyMobileOtp(_mobileOtpCtrl.text);
            },
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        AppTextField(
          label: isExistingDraft
              ? 'Password (Optional to keep existing)'
              : 'Password *',
          controller: _passwordCtrl,
          hintText: 'Create a strong password',
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['password'],
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
          suffixIcon: IconButton(
            onPressed: () {
              setState(() => _obscurePassword = !_obscurePassword);
            },
            tooltip: _obscurePassword ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 18,
            ),
          ),
          onChanged: controller.setPassword,
        ),
        const SizedBox(height: AppSpacing.xs),
        PasswordStrengthChecklist(password: state.password),
        const SizedBox(height: AppSpacing.md),

        AppTextField(
          label: isExistingDraft ? 'Confirm Password' : 'Confirm Password *',
          controller: _confirmPasswordCtrl,
          hintText: 'Re-enter your password',
          obscureText: _obscureConfirmPassword,
          textInputAction: TextInputAction.done,
          errorText: state.fieldErrors['confirmPassword'],
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
          suffixIcon: IconButton(
            onPressed: () {
              setState(
                () => _obscureConfirmPassword = !_obscureConfirmPassword,
              );
            },
            tooltip:
                _obscureConfirmPassword ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 18,
            ),
          ),
          onChanged: controller.setConfirmPassword,
        ),
        const SizedBox(height: AppSpacing.lg),

        AppButton(
          label: state.isSubmitting
              ? 'Creating Account...'
              : 'Continue to Business Details',
          isLoading: state.isSubmitting,
          icon: Icons.arrow_forward_rounded,
          onPressed: () {
            FocusScope.of(context).unfocus();
            controller.submitStep1();
          },
        ),
      ],
    );
  }

  Widget _buildStep2(
    RegistrationFormState state,
    RegistrationController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppTextField(
          label: 'Legal Entity Business Name *',
          controller: _legalNameCtrl,
          hintText: 'e.g. Apex Construction Supplies Pvt Ltd',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['legalBusinessName'],
          prefixIcon: const Icon(Icons.business_rounded, size: 18),
          onChanged: controller.setLegalBusinessName,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Trade Name / Store Name *',
          controller: _storeNameCtrl,
          hintText: 'e.g. Apex Materials Bengaluru',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['storeName'],
          prefixIcon: const Icon(Icons.storefront_rounded, size: 18),
          onChanged: controller.setStoreName,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Business Supplier Type *',
          style: AppTextStyles.labelLarge.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: state.businessType.isEmpty ? null : state.businessType,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Select supplier type',
            errorText: state.fieldErrors['businessType'],
            prefixIcon: const Icon(Icons.category_outlined, size: 18),
          ),
          items: VendorBusinessType.values
              .map(
                (VendorBusinessType t) => DropdownMenuItem<String>(
                  value: t.apiValue,
                  child: Text(t.label),
                ),
              )
              .toList(),
          onChanged: (String? value) {
            if (value != null) controller.setBusinessType(value);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Business Registration Constitution *',
          style: AppTextStyles.labelLarge.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: state.businessRegistrationType.isEmpty
              ? null
              : state.businessRegistrationType,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Select constitution',
            errorText: state.fieldErrors['businessRegistrationType'],
            prefixIcon: const Icon(Icons.account_balance_outlined, size: 18),
          ),
          items: VendorBusinessRegistrationType.values
              .map(
                (VendorBusinessRegistrationType t) => DropdownMenuItem<String>(
                  value: t.apiValue,
                  child: Text(t.label),
                ),
              )
              .toList(),
          onChanged: (String? value) {
            if (value != null) controller.setBusinessRegistrationType(value);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Year of Establishment (Optional)',
          controller: _yearCtrl,
          hintText: 'e.g. 2018',
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['yearOfEstablishment'],
          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onChanged: controller.setYearOfEstablishment,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Company Website (Optional)',
          controller: _websiteCtrl,
          hintText: 'https://www.yourcompany.com',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          errorText: state.fieldErrors['website'],
          prefixIcon: const Icon(Icons.language_rounded, size: 18),
          onChanged: controller.setWebsite,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Business Capabilities / Description (Optional)',
          controller: _descriptionCtrl,
          hintText: 'Describe your product categories and supply capacity...',
          maxLines: 3,
          textInputAction: TextInputAction.newline,
          errorText: state.fieldErrors['description'],
          onChanged: controller.setDescription,
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: AppButton(
                label: 'Back',
                variant: AppButtonVariant.outline,
                icon: Icons.arrow_back_rounded,
                onPressed:
                    state.isSubmitting ? null : () => controller.goToStep(1),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 3,
              child: AppButton(
                label: state.isSubmitting ? 'Saving...' : 'Save & Continue',
                isLoading: state.isSubmitting,
                icon: Icons.arrow_forward_rounded,
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  controller.submitStep2();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep3(
    RegistrationFormState state,
    RegistrationController controller,
  ) {
    final showLocalityDropdown =
        state.availableLocalities.isNotEmpty && !state.isManualAddress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppTextField(
          label: '6-Digit PIN Code *',
          controller: _pincodeCtrl,
          hintText: '560058',
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textInputAction: TextInputAction.next,
          errorText: state.pincodeError ?? state.fieldErrors['pincode'],
          prefixIcon: const Icon(Icons.pin_drop_outlined, size: 18),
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
          onChanged: controller.setPincode,
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            const Text(
              'Enter location manually',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            Switch.adaptive(
              value: state.isManualAddress,
              activeTrackColor: AppColors.primary,
              onChanged: controller.toggleManualAddress,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        AppTextField(
          label: 'State *',
          controller: _stateCtrl,
          hintText: 'Karnataka',
          readOnly: !state.isManualAddress && state.stateName.isNotEmpty,
          textCapitalization: TextCapitalization.words,
          errorText: state.fieldErrors['state'],
          onChanged: controller.setStateName,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                label: 'District',
                controller: _districtCtrl,
                hintText: 'Bengaluru Urban',
                readOnly: !state.isManualAddress && state.district.isNotEmpty,
                textCapitalization: TextCapitalization.words,
                onChanged: controller.setDistrict,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'City / Region *',
                controller: _cityCtrl,
                hintText: 'Bengaluru',
                readOnly: !state.isManualAddress && state.city.isNotEmpty,
                textCapitalization: TextCapitalization.words,
                errorText: state.fieldErrors['city'],
                onChanged: controller.setCity,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (showLocalityDropdown) ...<Widget>[
          Text(
            'Locality / Area',
            style: AppTextStyles.labelLarge.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          DropdownButtonFormField<String>(
            initialValue: state.availableLocalities.contains(state.area)
                ? state.area
                : state.availableLocalities.first,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.location_city_outlined, size: 18),
            ),
            items: state.availableLocalities
                .map(
                  (String loc) => DropdownMenuItem<String>(
                    value: loc,
                    child: Text(loc),
                  ),
                )
                .toList(),
            onChanged: (String? val) {
              if (val != null) controller.setArea(val);
            },
          ),
        ] else
          AppTextField(
            label: 'Locality / Area',
            controller: _areaCtrl,
            hintText: 'Peenya Industrial Area',
            textCapitalization: TextCapitalization.words,
            onChanged: controller.setArea,
          ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Complete Registered Business Address *',
          controller: _addressCtrl,
          hintText: 'Plot 88, 2nd Stage, Industrial Estate...',
          maxLines: 3,
          errorText: state.fieldErrors['completeAddress'],
          prefixIcon: const Icon(Icons.home_work_outlined, size: 18),
          onChanged: controller.setCompleteAddress,
        ),
        const SizedBox(height: AppSpacing.md),

        // Terms & Privacy Acceptance
        _ConsentCheckboxTile(
          value: state.termsAccepted,
          errorText: state.fieldErrors['termsAccepted'],
          labelPrefix: 'I accept the ',
          linkLabel: 'BUILDORA 60 Terms of Partnership',
          onChanged: controller.setTermsAccepted,
          onLinkTap: () =>
              LegalPolicySheet.show(context, type: LegalDocumentType.terms),
        ),
        const SizedBox(height: AppSpacing.xs),
        _ConsentCheckboxTile(
          value: state.privacyAccepted,
          errorText: state.fieldErrors['privacyAccepted'],
          labelPrefix: 'I accept the ',
          linkLabel: 'Privacy Policy & Data Accuracy Declaration',
          onChanged: controller.setPrivacyAccepted,
          onLinkTap: () =>
              LegalPolicySheet.show(context, type: LegalDocumentType.privacy),
        ),
        const SizedBox(height: AppSpacing.lg),

        Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: AppButton(
                label: 'Back',
                variant: AppButtonVariant.outline,
                icon: Icons.arrow_back_rounded,
                onPressed:
                    state.isSubmitting ? null : () => controller.goToStep(2),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 3,
              child: AppButton(
                label: state.isSubmitting
                    ? 'Saving Draft...'
                    : 'Save Registration Profile',
                isLoading: state.isSubmitting,
                icon: Icons.check_circle_outline_rounded,
                onPressed: () async {
                  FocusScope.of(context).unfocus();
                  final ok = await controller.submitStep3();
                  if (!mounted || !ok) return;
                  context.go(RoutePaths.applicationStatus);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RegistrationStepBar extends StatelessWidget {
  const _RegistrationStepBar({
    required this.currentStep,
    required this.onStepTap,
  });

  final int currentStep;
  final ValueChanged<int> onStepTap;

  @override
  Widget build(BuildContext context) {
    const labels = <String>['Account', 'Business', 'Address'];

    return Row(
      children: List<Widget>.generate(3, (int index) {
        final step = index + 1;
        final isActive = step == currentStep;
        final isDone = step < currentStep;
        final color = isActive || isDone ? AppColors.primary : AppColors.border;

        return Expanded(
          child: InkWell(
            onTap: isDone ? () => onStepTap(step) : null,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Column(
                children: <Widget>[
                  Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$step. ${labels[index]}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      color: isActive || isDone
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _ConsentCheckboxTile extends StatelessWidget {
  const _ConsentCheckboxTile({
    required this.value,
    required this.labelPrefix,
    required this.linkLabel,
    required this.onChanged,
    required this.onLinkTap,
    this.errorText,
  });

  final bool value;
  final String labelPrefix;
  final String linkLabel;
  final ValueChanged<bool> onChanged;
  final VoidCallback onLinkTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: value,
                activeColor: AppColors.primary,
                onChanged: (bool? v) => onChanged(v ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Wrap(
                children: <Widget>[
                  GestureDetector(
                    onTap: () => onChanged(!value),
                    child: Text(
                      labelPrefix,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onLinkTap,
                    child: Text(
                      linkLabel,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (errorText != null && errorText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 2),
            child: Text(
              errorText!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.danger,
              ),
            ),
          ),
      ],
    );
  }
}
