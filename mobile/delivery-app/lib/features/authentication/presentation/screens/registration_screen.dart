import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../shared/widgets/indian_location_picker.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

/// Delivery Partner registration form collecting core identity & service location details.
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _cityController = TextEditingController(text: 'Bengaluru');
  final _stateController = TextEditingController(text: 'Karnataka');
  final _pincodeController = TextEditingController();
  final _referralController = TextEditingController();

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  Future<void> _submitRegistration() async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final ok = await ref.read(registrationControllerProvider.notifier).submit(
          fullName: _fullNameController.text,
          phone: _phoneController.text,
          email: _emailController.text,
          city: _cityController.text,
          stateName: _stateController.text,
          pincode: _pincodeController.text,
          referralCode: _referralController.text,
        );

    if (ok && mounted) {
      context.push(RoutePaths.otpVerification);
    }
  }

  void _showTermsDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ListView(
                controller: scrollController,
                children: [
                  Text(
                    'Delivery Partner Terms & Privacy Policy',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    '1. Independent Partner Onboarding: Account activation requires completion of identity and vehicle KYC review (Phase 4) before dispatch access.\n\n'
                    '2. Location Privacy: Foreground and background GPS telemetry runs strictly while you are Online on active duty to share live site arrival ETA with vendors and customers.\n\n'
                    '3. Delivery Integrity: High-value construction materials require warehouse pickup verification and customer OTP proof-of-delivery.\n\n'
                    '4. Account Security: Tokens are stored securely on-device and never shared across customer or vendor portals.',
                    style:
                        TextStyle(height: 1.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Accept & Close',
                    onPressed: () {
                      ref
                          .read(registrationControllerProvider.notifier)
                          .setTermsAccepted(true);
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final regState = ref.watch(registrationControllerProvider);
    final controller = ref.read(registrationControllerProvider.notifier);

    return AuthScaffold(
      title: 'Register as Delivery Partner',
      subtitle:
          'Create your BUILDORA 60 fleet account. Next, verify your mobile number via OTP.',
      showBackButton: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (regState.errorMessage != null) ...[
              AuthErrorBanner(message: regState.errorMessage!),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              key: const Key('reg_fullname_field'),
              label: 'Full Name *',
              hint: 'As per Aadhaar / Driving Licence',
              controller: _fullNameController,
              textInputAction: TextInputAction.next,
              prefixIcon: const Icon(Icons.person_outline_rounded),
              validator: (v) => Validators.personName(v),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('reg_phone_field'),
              label: 'Mobile Number (+91) *',
              hint: '10-digit mobile number',
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              prefixIcon: const Icon(Icons.phone_android_rounded),
              validator: Validators.indianMobile,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('reg_email_field'),
              label: 'Email Address (Optional)',
              hint: 'partner@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              prefixIcon: const Icon(Icons.email_outlined),
              validator: (v) => Validators.emailAddress(v, required: false),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    key: const Key('reg_city_field'),
                    label: 'City *',
                    hint: 'Bengaluru',
                    controller: _cityController,
                    textInputAction: TextInputAction.next,
                    suffixIcon: IconButton(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      icon: const Icon(Icons.arrow_drop_down_rounded, size: 20),
                      tooltip: 'Choose City',
                      onPressed: () async {
                        final stateCities = kIndianStatesAndDistricts[
                                _stateController.text.trim()] ??
                            kIndianStatesAndDistricts.values
                                .expand((e) => e)
                                .toList();
                        final picked = await showSearchableLocationPicker(
                          context: context,
                          title: 'Select City / District',
                          options: stateCities,
                          currentValue: _cityController.text.trim(),
                        );
                        if (picked != null) {
                          _cityController.text = picked;
                        }
                      },
                    ),
                    validator: (v) =>
                        Validators.requiredField(v, label: 'City'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    key: const Key('reg_state_field'),
                    label: 'State *',
                    hint: 'Karnataka',
                    controller: _stateController,
                    textInputAction: TextInputAction.next,
                    suffixIcon: IconButton(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      icon: const Icon(Icons.arrow_drop_down_rounded, size: 20),
                      tooltip: 'Choose State',
                      onPressed: () async {
                        final picked = await showSearchableLocationPicker(
                          context: context,
                          title: 'Select State / UT',
                          options: kIndianStatesAndDistricts.keys.toList(),
                          currentValue: _stateController.text.trim(),
                        );
                        if (picked != null) {
                          _stateController.text = picked;
                          final cities = kIndianStatesAndDistricts[picked] ?? [];
                          if (cities.isNotEmpty &&
                              !cities.contains(_cityController.text.trim())) {
                            _cityController.text = cities.first;
                          }
                        }
                      },
                    ),
                    validator: (v) =>
                        Validators.requiredField(v, label: 'State'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    key: const Key('reg_pincode_field'),
                    label: 'PIN Code *',
                    hint: '560001',
                    controller: _pincodeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    validator: Validators.indianPincode,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    key: const Key('reg_referral_field'),
                    label: 'Referral Code',
                    hint: 'Optional (e.g. BLR60)',
                    controller: _referralController,
                    textInputAction: TextInputAction.done,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Checkbox(
                    key: const Key('reg_terms_checkbox'),
                    value: regState.termsAccepted,
                    onChanged: (v) => controller.setTermsAccepted(v ?? false),
                  ),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'I agree to the ',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        InkWell(
                          onTap: _showTermsDialog,
                          child: Text(
                            'Terms & Privacy Policy',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.brandBlue900,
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
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('reg_submit_btn'),
              label: 'Verify Mobile & Continue',
              isLoading: regState.isSubmitting,
              leadingIcon: Icons.arrow_forward_rounded,
              onPressed: regState.isSubmitting ? null : _submitRegistration,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Already Registered? Back to Login',
              variant: AppButtonVariant.text,
              onPressed: () => context.go(RoutePaths.login),
            ),
          ],
        ),
      ),
    );
  }
}
