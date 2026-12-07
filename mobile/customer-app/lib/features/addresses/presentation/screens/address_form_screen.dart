import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/address_entities.dart';
import '../../domain/repositories/address_repository.dart';
import '../providers/address_providers.dart';
import '../widgets/osm_location_pin_picker.dart';

/// Add / Edit Delivery Address screen with backend PIN lookup & serviceability check,
/// required/optional indicators, keyboard safety, and recoverable-error preservation.
class AddressFormScreen extends ConsumerStatefulWidget {
  final CustomerAddress? editingAddress;
  final String? addressId;

  const AddressFormScreen({
    super.key,
    this.editingAddress,
    this.addressId,
  });

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  late final TextEditingController _pincodeController;
  late final TextEditingController _buildingController;
  late final TextEditingController _streetController;
  late final TextEditingController _areaController;
  late final TextEditingController _landmarkController;
  late final TextEditingController _cityController;
  late final TextEditingController _districtController;
  late final TextEditingController _stateController;
  late final TextEditingController _countryController;
  late final TextEditingController _customLabelController;
  late final TextEditingController _instructionsController;

  late DeliveryAddressType _addressType;
  late bool _isDefault;
  CustomerAddress? _resolvedExisting;
  double? _latitude;
  double? _longitude;

  bool get _isEditing =>
      _resolvedExisting != null ||
      (widget.addressId != null && widget.addressId!.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _resolvedExisting = widget.editingAddress;
    if (_resolvedExisting == null && widget.addressId != null) {
      final list = ref.read(addressListProvider).addresses;
      _resolvedExisting =
          list.where((a) => a.id == widget.addressId).firstOrNull;
    }

    final a = _resolvedExisting;
    _nameController = TextEditingController(text: a?.recipientName ?? '');
    _mobileController = TextEditingController(text: a?.mobile ?? '');
    _pincodeController = TextEditingController(text: a?.pincode ?? '');
    _buildingController = TextEditingController(text: a?.building ?? '');
    _streetController = TextEditingController(text: a?.street ?? '');
    _areaController = TextEditingController(text: a?.area ?? '');
    _landmarkController = TextEditingController(text: a?.landmark ?? '');
    _cityController = TextEditingController(text: a?.city ?? '');
    _districtController = TextEditingController(text: a?.district ?? '');
    _stateController = TextEditingController(text: a?.state ?? '');
    _countryController = TextEditingController(text: a?.country ?? 'India');
    _customLabelController = TextEditingController(text: a?.customLabel ?? '');
    _instructionsController =
        TextEditingController(text: a?.deliveryInstructions ?? '');

    _addressType = a?.type ?? DeliveryAddressType.home;
    final hasAnySaved = ref.read(addressListProvider).addresses.isNotEmpty;
    _isDefault = a?.isDefault ?? !hasAnySaved;
    _latitude = a?.latitude;
    _longitude = a?.longitude;

    if (a != null && AppConstants.isValidPincode(a.pincode)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(addressFormProvider.notifier).checkPincode(a.pincode);
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _pincodeController.dispose();
    _buildingController.dispose();
    _streetController.dispose();
    _areaController.dispose();
    _landmarkController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    _customLabelController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _lookupPincode({bool applyIfEmpty = true}) async {
    final info = await ref
        .read(addressFormProvider.notifier)
        .checkPincode(_pincodeController.text);
    if (!mounted || info == null) return;

    // Only fill empty city/district/state so customer-entered details are never silently overwritten.
    if (applyIfEmpty) {
      if (_cityController.text.trim().isEmpty && info.city.isNotEmpty) {
        _cityController.text = info.city;
      }
      if (_districtController.text.trim().isEmpty && info.district.isNotEmpty) {
        _districtController.text = info.district;
      }
      if (_stateController.text.trim().isEmpty && info.state.isNotEmpty) {
        _stateController.text = info.state;
      }
      if (_areaController.text.trim().isEmpty && info.localities.isNotEmpty) {
        _areaController.text = info.localities.first;
      }
    }
  }

  void _applyLookupLocation(PincodeServiceabilityInfo info) {
    setState(() {
      if (info.city.isNotEmpty) _cityController.text = info.city;
      if (info.district.isNotEmpty) _districtController.text = info.district;
      if (info.state.isNotEmpty) _stateController.text = info.state;
      if (info.country.isNotEmpty) _countryController.text = info.country;
    });
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final pin = _pincodeController.text.trim();
    final currentLookup = ref.read(addressFormProvider).pincodeLookup;
    if (currentLookup == null || currentLookup.pincode != pin) {
      await _lookupPincode(applyIfEmpty: true);
      if (!mounted) return;
    }

    final res = await ref.read(addressFormProvider.notifier).submit(
          editingAddressId: _resolvedExisting?.id ?? widget.addressId,
          payload: AddressInputPayload(
            type: _addressType,
            customLabel: _addressType == DeliveryAddressType.other
                ? _customLabelController.text.trim()
                : null,
            recipientName: _nameController.text.trim(),
            mobile: _mobileController.text.trim(),
            building: _buildingController.text.trim(),
            street: _streetController.text.trim(),
            area: _areaController.text.trim(),
            landmark: _landmarkController.text.trim(),
            city: _cityController.text.trim(),
            district: _districtController.text.trim(),
            state: _stateController.text.trim(),
            pincode: pin,
            country: _countryController.text.trim().isNotEmpty
                ? _countryController.text.trim()
                : 'India',
            deliveryInstructions: _instructionsController.text.trim(),
            isDefault: _isDefault,
            latitude: _latitude,
            longitude: _longitude,
          ),
        );
    if (!mounted) return;

    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message ?? 'Address saved.',
        tone: BuildoraFeedbackTone.success,
      );
      if (context.canPop()) {
        context.pop(res.address);
      } else {
        context.go(RouteNames.addresses);
      }
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  String? _requiredField(String? v, String label) {
    if (v == null || v.trim().isEmpty) return '$label is required.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(addressFormProvider);

    return Scaffold(
      key: const Key('address_form_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        title: Text(_isEditing ? 'Edit Address' : 'Add New Address'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: BuildoraSlideIn(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (formState.submitError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: AppRadius.mdAll,
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            formState.submitError!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Contact Details',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_name'),
                              controller: _nameController,
                              label: 'Full Name *',
                              hint: 'e.g. Arjun Verma',
                              validator: (v) {
                                if (v == null || v.trim().length < 2) {
                                  return 'Enter full name (min 2 characters).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_mobile'),
                              controller: _mobileController,
                              label: 'Mobile Number *',
                              hint: '10-digit Indian mobile number',
                              keyboardType: TextInputType.phone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(10),
                              ],
                              validator: (v) {
                                final clean = (v ?? '').trim();
                                if (!AppConstants.indianMobileRegex
                                    .hasMatch(clean)) {
                                  return 'Enter a valid 10-digit mobile number starting with 6-9.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Pincode & Delivery Eligibility',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: BuildoraTextField(
                                    key: const Key('address_field_pincode'),
                                    controller: _pincodeController,
                                    label: 'Pincode *',
                                    hint: '6-digit PIN (e.g. 560038)',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(6),
                                    ],
                                    onChanged: (val) {
                                      if (val.trim().length == 6) {
                                        _lookupPincode(applyIfEmpty: true);
                                      }
                                    },
                                    validator: (v) {
                                      final clean = (v ?? '').trim();
                                      if (!AppConstants.isValidPincode(clean)) {
                                        return 'Enter a valid 6-digit PIN code.';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Padding(
                                  padding: const EdgeInsets.only(top: 22),
                                  child: SizedBox(
                                    height: 46,
                                    child: BuildoraOutlinedButton(
                                      key: const Key(
                                          'address_verify_pincode_btn'),
                                      label: formState.isCheckingPincode
                                          ? 'Checking...'
                                          : 'Verify PIN',
                                      fullWidth: false,
                                      onPressed: formState.isCheckingPincode
                                          ? null
                                          : () => _lookupPincode(
                                              applyIfEmpty: true),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  key: const Key('address_pick_map_pin_btn'),
                                  icon: const Icon(
                                    Icons.pin_drop_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    _latitude != null && _longitude != null
                                        ? 'Update Map Pin'
                                        : 'Pin Site on Map',
                                  ),
                                  onPressed: () async {
                                    final picked =
                                        await OsmLocationPinPickerSheet.show(
                                      context,
                                      initialLatitude: _latitude,
                                      initialLongitude: _longitude,
                                    );
                                    if (!mounted || picked == null) return;
                                    setState(() {
                                      _latitude = picked.latitude;
                                      _longitude = picked.longitude;
                                      if (_pincodeController.text.trim().isEmpty) {
                                        _pincodeController.text =
                                            picked.pincode;
                                      }
                                      if (_areaController.text.trim().isEmpty) {
                                        _areaController.text = picked.locality;
                                      }
                                      if (_cityController.text.trim().isEmpty) {
                                        _cityController.text = picked.city;
                                      }
                                      if (_stateController.text.trim().isEmpty) {
                                        _stateController.text = picked.state;
                                      }
                                    });
                                    if (AppConstants.isValidPincode(
                                        _pincodeController.text)) {
                                      await _lookupPincode(applyIfEmpty: false);
                                    }
                                  },
                                ),
                                if (_latitude != null && _longitude != null)
                                  Text(
                                    'GPS: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}',
                                    key: const Key('address_coordinates_badge'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: AppColors.actionGreen,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                              ],
                            ),
                            if (formState.pincodeLookupError != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                formState.pincodeLookupError!,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ] else if (formState.pincodeLookup != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _PincodeServiceabilityBanner(
                                info: formState.pincodeLookup!,
                                onApplySuggested: () => _applyLookupLocation(
                                    formState.pincodeLookup!),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_building'),
                              controller: _buildingController,
                              label: 'House / Flat / Building / Plot Number *',
                              hint: 'e.g. Plot 42, Green Horizon Enclave',
                              validator: (v) =>
                                  _requiredField(v, 'House / Building number'),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_street'),
                              controller: _streetController,
                              label: 'Street / Road *',
                              hint: 'e.g. 14th Cross, 4th Main Road',
                              validator: (v) =>
                                  _requiredField(v, 'Street / Road'),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_area'),
                              controller: _areaController,
                              label: 'Area / Locality *',
                              hint: 'e.g. Indiranagar',
                              validator: (v) =>
                                  _requiredField(v, 'Area / Locality'),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_landmark'),
                              controller: _landmarkController,
                              label: 'Landmark (Optional)',
                              hint: 'e.g. Near BDA Complex',
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: BuildoraTextField(
                                    key: const Key('address_field_city'),
                                    controller: _cityController,
                                    label: 'City *',
                                    hint: 'e.g. Bengaluru',
                                    validator: (v) => _requiredField(v, 'City'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: BuildoraTextField(
                                    key: const Key('address_field_district'),
                                    controller: _districtController,
                                    label: 'District (Optional)',
                                    hint: 'e.g. Bengaluru Urban',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: BuildoraTextField(
                                    key: const Key('address_field_state'),
                                    controller: _stateController,
                                    label: 'State *',
                                    hint: 'e.g. Karnataka',
                                    validator: (v) =>
                                        _requiredField(v, 'State'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: BuildoraTextField(
                                    key: const Key('address_field_country'),
                                    controller: _countryController,
                                    label: 'Country *',
                                    hint: 'India',
                                    validator: (v) =>
                                        _requiredField(v, 'Country'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Address Type & Delivery Options',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: DeliveryAddressType.values.map((t) {
                                final selected = _addressType == t;
                                return ChoiceChip(
                                  key: Key('address_type_${t.name}'),
                                  label: Text(t.displayLabel),
                                  selected: selected,
                                  onSelected: (_) =>
                                      setState(() => _addressType = t),
                                );
                              }).toList(growable: false),
                            ),
                            if (_addressType == DeliveryAddressType.other) ...[
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                key: const Key('address_field_custom_label'),
                                controller: _customLabelController,
                                label: 'Custom Site Label (Optional)',
                                hint: 'e.g. Warehouse Gate 2',
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            BuildoraTextField(
                              key: const Key('address_field_instructions'),
                              controller: _instructionsController,
                              label: 'Delivery Instructions (Optional)',
                              hint:
                                  'e.g. Inform site security before unloading',
                              maxLines: 2,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Material(
                              color: Colors.transparent,
                              child: CheckboxListTile(
                                key: const Key('address_default_checkbox'),
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                value: _isDefault,
                                onChanged: (v) =>
                                    setState(() => _isDefault = v ?? false),
                                title: const Text('Set as default address'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      BuildoraPrimaryButton(
                        key: const Key('address_save_button'),
                        label: formState.isSubmitting
                            ? 'Saving Address...'
                            : _isEditing
                                ? 'Update Address'
                                : 'Save Address',
                        isLoading: formState.isSubmitting,
                        onPressed: formState.isSubmitting ? null : _handleSave,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PincodeServiceabilityBanner extends StatelessWidget {
  final PincodeServiceabilityInfo info;
  final VoidCallback onApplySuggested;

  const _PincodeServiceabilityBanner({
    required this.info,
    required this.onApplySuggested,
  });

  @override
  Widget build(BuildContext context) {
    final ok = info.isServiceable;
    final tone = ok ? AppColors.success : AppColors.warning;
    final bg = ok ? AppColors.successBg : AppColors.warningBg;

    return Container(
      key: const Key('address_pincode_status_banner'),
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                size: 18,
                color: tone,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ok
                      ? 'Serviceable (${info.etaText.isNotEmpty ? info.etaText : 'Delivery available'})'
                      : (info.message.isNotEmpty
                          ? info.message
                          : 'Currently non-serviceable for quick delivery.'),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: tone,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          if (info.city.isNotEmpty || info.state.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Detected: ${[
                      info.city,
                      info.district,
                      info.state
                    ].where((e) => e.isNotEmpty).join(', ')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: onApplySuggested,
                  child: const Text('Use Detected'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
