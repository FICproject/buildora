import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/domain/vendor_validators.dart';
import '../../data/models/vendor_profile_models.dart';
import '../providers/profile_controller.dart';
import '../widgets/vendor_logo_picker_card.dart';

class VendorProfileEditScreen extends ConsumerStatefulWidget {
  const VendorProfileEditScreen({super.key});

  @override
  ConsumerState<VendorProfileEditScreen> createState() =>
      _VendorProfileEditScreenState();
}

class _VendorProfileEditScreenState
    extends ConsumerState<VendorProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _storeNameCtrl;
  late final TextEditingController _legalNameCtrl;
  late final TextEditingController _ownerNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _regTypeCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _countryCtrl;
  late final TextEditingController _pincodeCtrl;

  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _storeNameCtrl = TextEditingController();
    _legalNameCtrl = TextEditingController();
    _ownerNameCtrl = TextEditingController();
    _emailCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
    _regTypeCtrl = TextEditingController();
    _yearCtrl = TextEditingController();
    _websiteCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _streetCtrl = TextEditingController();
    _cityCtrl = TextEditingController();
    _stateCtrl = TextEditingController();
    _countryCtrl = TextEditingController(text: 'India');
    _pincodeCtrl = TextEditingController();

    final existing = ref.read(profileControllerProvider).profile;
    if (existing != null) {
      _hydrateFromProfile(existing);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await ref.read(profileControllerProvider.notifier).loadAll();
        final loaded = ref.read(profileControllerProvider).profile;
        if (mounted && loaded != null && !_hydrated) {
          _hydrateFromProfile(loaded);
        }
      });
    }
  }

  void _hydrateFromProfile(VendorProfileDetails p) {
    _hydrated = true;
    _storeNameCtrl.text = p.storeName;
    _legalNameCtrl.text = p.legalName;
    _ownerNameCtrl.text = p.ownerName;
    _emailCtrl.text = p.email;
    _phoneCtrl.text = p.phone;
    _regTypeCtrl.text = p.businessRegistrationType;
    _yearCtrl.text = p.yearOfEstablishment;
    _websiteCtrl.text = p.website;
    _descCtrl.text = p.description;
    _streetCtrl.text = p.address.streetLine;
    _cityCtrl.text = p.address.city;
    _stateCtrl.text = p.address.state;
    _countryCtrl.text =
        p.address.country.isNotEmpty ? p.address.country : 'India';
    _pincodeCtrl.text = p.address.pincode;
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _legalNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _regTypeCtrl.dispose();
    _yearCtrl.dispose();
    _websiteCtrl.dispose();
    _descCtrl.dispose();
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _countryCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final phoneNormalized =
        VendorValidators.validateIndianMobile(_phoneCtrl.text.trim())
                .normalized ??
            _phoneCtrl.text.trim();

    final payload = VendorProfileUpdatePayload(
      storeName: _storeNameCtrl.text.trim(),
      legalName: _legalNameCtrl.text.trim(),
      ownerName: _ownerNameCtrl.text.trim(),
      email: _emailCtrl.text.trim().toLowerCase(),
      phone: phoneNormalized,
      businessRegistrationType: _regTypeCtrl.text.trim(),
      yearOfEstablishment: _yearCtrl.text.trim(),
      website: _websiteCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      street: _streetCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      state: _stateCtrl.text.trim(),
      country:
          _countryCtrl.text.trim().isEmpty ? 'India' : _countryCtrl.text.trim(),
      pincode: _pincodeCtrl.text.trim(),
    );

    final ok =
        await ref.read(profileControllerProvider.notifier).saveProfile(payload);
    if (ok && mounted) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final ctrl = ref.read(profileControllerProvider.notifier);
    final profile = state.profile;

    ref.listen<String?>(
      profileControllerProvider.select((s) => s.errorMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(next),
                backgroundColor: AppColors.danger,
              ),
            );
        }
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Business Profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            VendorLogoPickerCard(
              storeName: _storeNameCtrl.text,
              logoUrl: profile?.logoUrl,
              logoFileName: profile?.logoFileName,
              isUploading: state.isUploadingLogo,
              uploadProgress: state.logoUploadProgress,
              canEdit: !(profile?.isRestricted ?? false),
              onUploadTap: () => ctrl.pickAndUploadLogo(),
              onRemoveTap: () => ctrl.removeLogo(),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Personal & Contact Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _ownerNameCtrl,
                    label: 'Authorized Contact / Owner Name *',
                    validator: (v) => VendorValidators.validateName(
                      v ?? '',
                      fieldLabel: 'Owner Name',
                    ).error,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _emailCtrl,
                    label: 'Business Email *',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        VendorValidators.validateEmail(v ?? '').error,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _phoneCtrl,
                    label: 'Mobile Number *',
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        VendorValidators.validateIndianMobile(v ?? '').error,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Business Information',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _storeNameCtrl,
                    label: 'Store Display Name *',
                    validator: (v) =>
                        VendorValidators.validateStoreName(v ?? '').error,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _legalNameCtrl,
                    label: 'Legal Business Name *',
                    validator: (v) =>
                        VendorValidators.validateLegalBusinessName(v ?? '')
                            .error,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _regTypeCtrl,
                    label: 'Business Constitution / Registration Type',
                    hintText: 'e.g. Private Limited, LLP, Proprietorship',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _yearCtrl,
                    label: 'Year of Establishment',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) return null;
                      return VendorValidators.validateYearOfEstablishment(
                        trimmed,
                      ).error;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _websiteCtrl,
                    label: 'Website URL',
                    hintText: 'https://company.com',
                    keyboardType: TextInputType.url,
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) return null;
                      return VendorValidators.validateWebsite(trimmed).error;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _descCtrl,
                    label: 'Business & Inventory Capabilities',
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Registered Business Address',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _streetCtrl,
                    label: 'Street / Building Address',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          controller: _cityCtrl,
                          label: 'City',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: _stateCtrl,
                          label: 'State',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          controller: _countryCtrl,
                          label: 'Country',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: _pincodeCtrl,
                          label: 'Pincode',
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            final trimmed = (v ?? '').trim();
                            if (trimmed.isEmpty) return null;
                            return VendorValidators.validatePincode(trimmed)
                                .error;
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Verified GSTIN, PAN, Aadhaar, and bank details are compliance-locked and updated via the KYC Vault or Payments module.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Save Business Profile',
              isLoading: state.isSavingProfile,
              onPressed: (profile?.isRestricted ?? false) ? null : _submit,
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
