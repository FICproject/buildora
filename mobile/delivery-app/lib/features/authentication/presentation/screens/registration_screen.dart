import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/config/environment.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/indian_location_picker.dart';
import '../../../kyc/data/services/document_picker_service.dart';
import '../../../kyc/domain/repositories/kyc_repository.dart';
import '../../../kyc/presentation/providers/kyc_providers.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

class _VehicleTypeOption {
  final String code;
  final String label;
  final int maxWeightKg;
  final String suitability;
  final bool requiresCapacity;
  final bool requiresFitnessPermit;
  final String defaultLicenceCategory;

  const _VehicleTypeOption({
    required this.code,
    required this.label,
    required this.maxWeightKg,
    required this.suitability,
    required this.requiresCapacity,
    required this.requiresFitnessPermit,
    required this.defaultLicenceCategory,
  });
}

const List<_VehicleTypeOption> _kVehicleOptions = [
  _VehicleTypeOption(
    code: 'TWO_WHEELER',
    label: 'Two Wheeler',
    maxWeightKg: 25,
    suitability: 'Small hardware, adhesives & switches (up to 25 kg)',
    requiresCapacity: false,
    requiresFitnessPermit: false,
    defaultLicenceCategory: 'MCWG',
  ),
  _VehicleTypeOption(
    code: 'MINI_TRUCK',
    label: 'Three Wheeler / Cargo Auto',
    maxWeightKg: 800,
    suitability: 'Cement bags, paint buckets & fittings (up to 800 kg)',
    requiresCapacity: true,
    requiresFitnessPermit: true,
    defaultLicenceCategory: 'LMV-TR',
  ),
  _VehicleTypeOption(
    code: 'TATA_ACE',
    label: 'Tata Ace / Mini Truck',
    maxWeightKg: 1000,
    suitability: 'Tiles, CPVC pipes & medium site loads (up to 1,000 kg)',
    requiresCapacity: true,
    requiresFitnessPermit: true,
    defaultLicenceCategory: 'LMV-TR',
  ),
  _VehicleTypeOption(
    code: 'PICKUP_VEHICLE',
    label: 'Pickup Truck',
    maxWeightKg: 1500,
    suitability: 'Multi-pallet hardware & waterproofing (up to 1,500 kg)',
    requiresCapacity: true,
    requiresFitnessPermit: true,
    defaultLicenceCategory: 'LMV-TR',
  ),
  _VehicleTypeOption(
    code: 'LIGHT_COMMERCIAL_VEHICLE',
    label: 'Light Commercial Vehicle',
    maxWeightKg: 3500,
    suitability: 'Plywood, sanitaryware & bulk supply (up to 3,500 kg)',
    requiresCapacity: true,
    requiresFitnessPermit: true,
    defaultLicenceCategory: 'TRANS',
  ),
  _VehicleTypeOption(
    code: 'HEAVY_GOODS_VEHICLE',
    label: 'Heavy Commercial Vehicle',
    maxWeightKg: 12000,
    suitability: 'Bulk cement, TMT steel & project freight (up to 12,000 kg)',
    requiresCapacity: true,
    requiresFitnessPermit: true,
    defaultLicenceCategory: 'HGV',
  ),
];

/// Complete 4-step Delivery Partner Registration + Final Review Screen.
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  static const List<String> _stepLabels = [
    'Personal',
    'Address',
    'Vehicle',
    'KYC & Bank',
  ];

  final _stepFormKeys = List.generate(4, (_) => GlobalKey<FormState>());

  // 0..3 = 4 steps, 4 = Final Review Details
  int _currentStep = 0;
  String? _stepError;

  // Step 1: Personal
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  String _gender = 'MALE';

  // Step 1 Inline Mobile OTP state
  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;
  String? _challengeToken;
  String? _devOtpHint;
  String? _otpError;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  // Step 2: Address
  final _stateCtrl = TextEditingController(text: 'Karnataka');
  final _districtCtrl = TextEditingController(text: 'Bengaluru');
  final _cityCtrl = TextEditingController(text: 'Bengaluru');
  final _pincodeCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _referralCtrl = TextEditingController();

  // Step 3: Vehicle
  String _vehicleType = 'TWO_WHEELER';
  final _vehicleRegCtrl = TextEditingController();
  final _vehicleBrandCtrl = TextEditingController();
  final _vehicleModelCtrl = TextEditingController();
  final _vehicleCapacityCtrl = TextEditingController(text: '25');
  final _dlNumberCtrl = TextEditingController();
  final _dlValidityCtrl = TextEditingController();
  PickedDocumentFile? _vehiclePhotoDoc;
  PickedDocumentFile? _rcDoc;
  PickedDocumentFile? _insuranceDoc;
  PickedDocumentFile? _fitnessPermitDoc;
  PickedDocumentFile? _dlDoc;

  // Step 4: KYC & Bank
  final _aadhaarCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _bankHolderCtrl = TextEditingController();
  final _bankAccCtrl = TextEditingController();
  final _bankConfirmAccCtrl = TextEditingController();
  final _bankIfscCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  PickedDocumentFile? _profilePhotoDoc;
  PickedDocumentFile? _aadhaarFrontDoc;
  PickedDocumentFile? _aadhaarBackDoc;
  PickedDocumentFile? _panCardDoc;
  PickedDocumentFile? _bankProofDoc;

  _VehicleTypeOption get _selectedVehicle => _kVehicleOptions.firstWhere(
        (v) => v.code == _vehicleType,
        orElse: () => _kVehicleOptions.first,
      );

  @override
  void initState() {
    super.initState();
    _restoreDraftFromStorage();
  }

  void _restoreDraftFromStorage() {
    try {
      final raw = ref.read(localStorageProvider).registrationDraftJson;
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _fullNameCtrl.text = (map['fullName'] as String?) ?? '';
      _phoneCtrl.text = (map['phone'] as String?) ?? '';
      _emailCtrl.text = (map['email'] as String?) ?? '';
      _dobCtrl.text = (map['dob'] as String?) ?? '';
      _gender = (map['gender'] as String?) ?? 'MALE';
      _stateCtrl.text = (map['state'] as String?) ?? 'Karnataka';
      _districtCtrl.text = (map['district'] as String?) ?? 'Bengaluru';
      _cityCtrl.text = (map['city'] as String?) ?? 'Bengaluru';
      _pincodeCtrl.text = (map['pincode'] as String?) ?? '';
      _addressCtrl.text = (map['address'] as String?) ?? '';
      _landmarkCtrl.text = (map['landmark'] as String?) ?? '';
      _referralCtrl.text = (map['referralCode'] as String?) ?? '';
      _vehicleType = (map['vehicleType'] as String?) ?? 'TWO_WHEELER';
      _vehicleRegCtrl.text = (map['vehicleReg'] as String?) ?? '';
      _vehicleBrandCtrl.text = (map['vehicleBrand'] as String?) ?? '';
      _vehicleModelCtrl.text = (map['vehicleModel'] as String?) ?? '';
      _vehicleCapacityCtrl.text = (map['vehicleCapacity'] as String?) ??
          _selectedVehicle.maxWeightKg.toString();
      _dlNumberCtrl.text = (map['dlNumber'] as String?) ?? '';
      _dlValidityCtrl.text = (map['dlValidity'] as String?) ?? '';
      _bankHolderCtrl.text = (map['bankHolder'] as String?) ?? '';
      _bankIfscCtrl.text = (map['bankIfsc'] as String?) ?? '';
      _bankNameCtrl.text = (map['bankName'] as String?) ?? '';
      final savedStep = (map['step'] as int?) ?? 0;
      _currentStep = savedStep.clamp(0, 3);
    } catch (_) {
      // Ignore malformed draft cache
    }
  }

  void _saveDraftToStorage() {
    final payload = <String, dynamic>{
      'step': _currentStep,
      'fullName': _fullNameCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'dob': _dobCtrl.text.trim(),
      'gender': _gender,
      'state': _stateCtrl.text.trim(),
      'district': _districtCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'pincode': _pincodeCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'landmark': _landmarkCtrl.text.trim(),
      'referralCode': _referralCtrl.text.trim(),
      'vehicleType': _vehicleType,
      'vehicleReg': _vehicleRegCtrl.text.trim(),
      'vehicleBrand': _vehicleBrandCtrl.text.trim(),
      'vehicleModel': _vehicleModelCtrl.text.trim(),
      'vehicleCapacity': _vehicleCapacityCtrl.text.trim(),
      'dlNumber': _dlNumberCtrl.text.trim(),
      'dlValidity': _dlValidityCtrl.text.trim(),
      'bankHolder': _bankHolderCtrl.text.trim(),
      'bankIfsc': _bankIfscCtrl.text.trim(),
      'bankName': _bankNameCtrl.text.trim(),
    };
    ref
        .read(localStorageProvider)
        .saveRegistrationDraftJson(jsonEncode(payload));
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _otpCtrl.dispose();
    _stateCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _referralCtrl.dispose();
    _vehicleRegCtrl.dispose();
    _vehicleBrandCtrl.dispose();
    _vehicleModelCtrl.dispose();
    _vehicleCapacityCtrl.dispose();
    _dlNumberCtrl.dispose();
    _dlValidityCtrl.dispose();
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();
    _bankHolderCtrl.dispose();
    _bankAccCtrl.dispose();
    _bankConfirmAccCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 75),
      lastDate: DateTime(now.year - 18, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() {
        _dobCtrl.text =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _pickLicenceValidity() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year + 5, now.month, now.day),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null && mounted) {
      setState(() {
        _dlValidityCtrl.text =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _pickDocument({
    required String title,
    required ValueChanged<PickedDocumentFile> onPicked,
  }) async {
    final source = await showModalBottomSheet<KycDocumentSource>(
      context: context,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Upload $title',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: const Text('Take Photo'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('Select File (JPG, PNG, PDF)'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.file),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final picker = ref.read(documentPickerServiceProvider);
      final file = await picker.pickDocument(source);
      if (file == null || !mounted) return;
      if (file.bytes.length > 5 * 1024 * 1024) {
        setState(() {
          _stepError = '$title exceeds the 5 MB file size limit.';
        });
        return;
      }
      setState(() {
        _stepError = null;
        onPicked(file);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _stepError = 'Unable to pick $title. Please try again.';
        });
      }
    }
  }

  void _startResendCooldown(int seconds) {
    _resendTimer?.cancel();
    final safe = seconds > 0 ? seconds : 30;
    setState(() => _resendSeconds = safe);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  void _onPhoneChanged(String value) {
    final normalized = Validators.normalizeIndianMobile(value);
    final regState = ref.read(registrationControllerProvider);
    if (regState.isMobileVerified || _otpSent) {
      if (regState.verifiedPhone != normalized || normalized.length < 10) {
        _resendTimer?.cancel();
        ref.read(registrationControllerProvider.notifier).resetMobileVerification();
        setState(() {
          _challengeToken = null;
          _otpSent = false;
          _devOtpHint = null;
          _otpError = null;
          _resendSeconds = 0;
          _otpCtrl.clear();
        });
      }
    } else {
      setState(() {});
    }
  }

  bool get _isDevDummyOtpEnabled =>
      !kReleaseMode &&
      ref.read(appConfigProvider).env != AppEnvironment.production;

  Future<void> _sendStep1Otp() async {
    FocusScope.of(context).unfocus();
    final phoneErr = Validators.indianMobile(_phoneCtrl.text);
    if (phoneErr != null) {
      setState(() => _otpError = phoneErr);
      return;
    }
    final cleanPhone = Validators.normalizeIndianMobile(_phoneCtrl.text);

    if (_isDevDummyOtpEnabled) {
      setState(() {
        _isSendingOtp = false;
        _otpSent = true;
        _challengeToken = 'dev-otp-$cleanPhone';
        _devOtpHint = '123456';
        _otpError = null;
        _stepError = null;
        _otpCtrl.clear();
      });
      _startResendCooldown(30);
      return;
    }

    setState(() {
      _isSendingOtp = true;
      _otpError = null;
      _stepError = null;
    });
    try {
      final res = await ref.read(authRepositoryProvider).requestOtp(
            phone: cleanPhone,
            purpose: 'REGISTER',
          );
      if (!mounted) return;
      setState(() {
        _isSendingOtp = false;
        _otpSent = true;
        _challengeToken = res.challengeToken;
        _devOtpHint = res.devMode ? res.devOtp : null;
        _otpCtrl.clear();
      });
      _startResendCooldown(res.resendAfterSeconds);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSendingOtp = false;
        _otpError = ErrorMapper.toSafeUserMessage(e);
      });
    }
  }

  Future<void> _verifyStep1Otp() async {
    FocusScope.of(context).unfocus();
    if (!_otpSent || (_challengeToken?.isEmpty ?? true)) {
      setState(() => _otpError = 'Please request an OTP first.');
      return;
    }
    final otpErr = Validators.otpCode(_otpCtrl.text, length: 6);
    if (otpErr != null) {
      setState(() => _otpError = otpErr);
      return;
    }
    final cleanPhone = Validators.normalizeIndianMobile(_phoneCtrl.text);
    final enteredOtp = _otpCtrl.text.trim();

    if (_isDevDummyOtpEnabled) {
      if (enteredOtp != '123456') {
        setState(() {
          _otpError = 'Invalid OTP. Please enter 123456.';
        });
        return;
      }
      setState(() {
        _isVerifyingOtp = true;
        _otpError = null;
        _stepError = null;
      });
      String token = 'dev-dummy-verified-token';
      try {
        final reqRes = await ref.read(authRepositoryProvider).requestOtp(
              phone: cleanPhone,
              purpose: 'REGISTER',
            );
        final verRes = await ref.read(authRepositoryProvider).verifyOtp(
              phone: cleanPhone,
              otp: enteredOtp,
              purpose: 'REGISTER',
              challengeToken: reqRes.challengeToken,
            );
        if (verRes.registrationToken != null &&
            verRes.registrationToken!.isNotEmpty) {
          token = verRes.registrationToken!;
        }
      } catch (_) {
        // Local/staging SMS API may be disabled in dev; keep dummy verification active.
      }
      if (!mounted) return;
      _resendTimer?.cancel();
      ref.read(registrationControllerProvider.notifier).setMobileVerified(
            phone: cleanPhone,
            registrationToken: token,
          );
      setState(() {
        _isVerifyingOtp = false;
        _otpError = null;
      });
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
      _otpError = null;
      _stepError = null;
    });
    try {
      final res = await ref.read(authRepositoryProvider).verifyOtp(
            phone: cleanPhone,
            otp: enteredOtp,
            purpose: 'REGISTER',
            challengeToken: _challengeToken,
          );
      if (!mounted) return;
      if (res.phoneVerified &&
          res.registrationToken != null &&
          res.registrationToken!.isNotEmpty) {
        _resendTimer?.cancel();
        ref.read(registrationControllerProvider.notifier).setMobileVerified(
              phone: cleanPhone,
              registrationToken: res.registrationToken!,
            );
        setState(() {
          _isVerifyingOtp = false;
          _otpError = null;
        });
      } else {
        setState(() {
          _isVerifyingOtp = false;
          _otpError = 'OTP verification failed. Please try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifyingOtp = false;
        _otpError = ErrorMapper.toSafeUserMessage(e);
      });
    }
  }

  bool _validateCurrentStep() {
    setState(() => _stepError = null);
    if (_currentStep < 4) {
      final formValid =
          _stepFormKeys[_currentStep].currentState?.validate() ?? false;
      if (!formValid) return false;
    }

    if (_currentStep == 0) {
      final currentPhone = Validators.normalizeIndianMobile(_phoneCtrl.text);
      final regState = ref.read(registrationControllerProvider);
      if (!regState.isMobileVerified ||
          regState.verifiedPhone != currentPhone ||
          (regState.registrationToken?.isEmpty ?? true)) {
        setState(() {
          _stepError =
              'Please verify your mobile number via OTP before continuing.';
        });
        return false;
      }
    }

    if (_currentStep == 2) {
      final veh = _selectedVehicle;
      if (_vehiclePhotoDoc == null ||
          _rcDoc == null ||
          _insuranceDoc == null ||
          _dlDoc == null ||
          (veh.requiresFitnessPermit && _fitnessPermitDoc == null)) {
        setState(() {
          _stepError =
              'Please upload all required vehicle and driving licence documents.';
        });
        return false;
      }
    }

    if (_currentStep == 3) {
      if (_profilePhotoDoc == null ||
          _aadhaarFrontDoc == null ||
          _aadhaarBackDoc == null ||
          _panCardDoc == null ||
          _bankProofDoc == null) {
        setState(() {
          _stepError =
              'Please upload your selfie, Aadhaar (front & back), PAN, and bank proof.';
        });
        return false;
      }
    }

    return true;
  }

  void _goNext() {
    FocusScope.of(context).unfocus();
    if (!_validateCurrentStep()) return;
    if (_currentStep < 4) {
      setState(() {
        _currentStep += 1;
        _stepError = null;
      });
      _saveDraftToStorage();
    }
  }

  void _goBack() {
    FocusScope.of(context).unfocus();
    ref.read(registrationControllerProvider.notifier).clearError();
    if (_currentStep > 0) {
      setState(() {
        _currentStep -= 1;
        _stepError = null;
      });
      _saveDraftToStorage();
    } else {
      _saveDraftToStorage();
      context.pop();
    }
  }

  Future<void> _submitRegistration() async {
    FocusScope.of(context).unfocus();
    setState(() => _stepError = null);

    final veh = _selectedVehicle;
    final bundle = FullRegistrationBundle(
      fullName: _fullNameCtrl.text.trim(),
      phoneDigits: Validators.normalizeIndianMobile(_phoneCtrl.text),
      email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      dateOfBirth: _dobCtrl.text.trim(),
      gender: _gender,
      stateName: _stateCtrl.text.trim(),
      district: _districtCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      pincode: _pincodeCtrl.text.trim(),
      fullAddress: _addressCtrl.text.trim(),
      landmark:
          _landmarkCtrl.text.trim().isEmpty ? null : _landmarkCtrl.text.trim(),
      referralCode:
          _referralCtrl.text.trim().isEmpty ? null : _referralCtrl.text.trim(),
      vehicleType: veh.code,
      vehicleRegistrationNumber: _vehicleRegCtrl.text.trim().toUpperCase(),
      vehicleBrand: _vehicleBrandCtrl.text.trim(),
      vehicleModel: _vehicleModelCtrl.text.trim(),
      vehicleCapacityKg:
          veh.requiresCapacity ? _vehicleCapacityCtrl.text.trim() : null,
      drivingLicenceNumber: _dlNumberCtrl.text.trim().toUpperCase(),
      drivingLicenceCategory: veh.defaultLicenceCategory,
      drivingLicenceExpiry: _dlValidityCtrl.text.trim(),
      aadhaarNumber: _aadhaarCtrl.text.trim(),
      panNumber: _panCtrl.text.trim().toUpperCase(),
      bankAccountHolderName: _bankHolderCtrl.text.trim(),
      bankAccountNumber: _bankAccCtrl.text.trim(),
      bankIfsc: _bankIfscCtrl.text.trim().toUpperCase(),
      bankName: _bankNameCtrl.text.trim(),
      profilePhotoDoc: _profilePhotoDoc,
      aadhaarFrontDoc: _aadhaarFrontDoc,
      aadhaarBackDoc: _aadhaarBackDoc,
      panCardDoc: _panCardDoc,
      drivingLicenceDoc: _dlDoc,
      vehiclePhotoDoc: _vehiclePhotoDoc,
      rcDoc: _rcDoc,
      insuranceDoc: _insuranceDoc,
      fitnessPermitDoc: veh.requiresFitnessPermit ? _fitnessPermitDoc : null,
      bankProofDoc: _bankProofDoc,
    );

    final currentPhone = Validators.normalizeIndianMobile(_phoneCtrl.text);
    final regState = ref.read(registrationControllerProvider);
    if (!regState.isMobileVerified ||
        regState.verifiedPhone != currentPhone ||
        (regState.registrationToken?.isEmpty ?? true)) {
      setState(() {
        _currentStep = 0;
        _stepError =
            'Please verify your mobile number via OTP before completing registration.';
      });
      return;
    }

    await ref
        .read(registrationControllerProvider.notifier)
        .completeVerifiedRegistration(
          bundle: bundle,
          registrationToken: regState.registrationToken!,
        );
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
                    '1. Partner Onboarding: Account activation requires KYC, vehicle, and bank verification by BUILDORA 60 Admin before dispatch access.\n\n'
                    '2. Location Privacy: GPS telemetry runs only while Online on active duty to share arrival ETA with vendors and customers.\n\n'
                    '3. Delivery Integrity: Material deliveries require warehouse pickup verification and customer OTP proof-of-delivery.\n\n'
                    '4. Data Security: Aadhaar, PAN, licence, and bank details are encrypted and never exposed in logs or public APIs.',
                    style: TextStyle(height: 1.5, color: AppColors.textSecondary),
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
    final headerTitle = _currentStep == 4
        ? 'Review & Submit'
        : 'Step ${_currentStep + 1} of 4 • ${_stepLabels[_currentStep]}';

    return AuthScaffold(
      title: 'Delivery Partner Registration',
      subtitle: headerTitle,
      showBackButton: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StepProgressBar(
            currentStep: _currentStep,
            labels: _stepLabels,
            onTapStep: (step) {
              if (step < _currentStep) {
                setState(() {
                  _currentStep = step;
                  _stepError = null;
                });
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),
          if (_stepError != null) ...[
            AuthErrorBanner(message: _stepError!),
            const SizedBox(height: AppSpacing.md),
          ],
          if (regState.errorMessage != null) ...[
            AuthErrorBanner(message: regState.errorMessage!),
            const SizedBox(height: AppSpacing.md),
          ],
          if (_currentStep == 0) _buildStep1Personal(),
          if (_currentStep == 1) _buildStep2Address(),
          if (_currentStep == 2) _buildStep3Vehicle(),
          if (_currentStep == 3) _buildStep4KycAndBank(),
          if (_currentStep == 4) _buildReviewStep(regState),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('reg_back_btn'),
                    onPressed: regState.isSubmitting ? null : _goBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _currentStep == 0 ? 'Cancel' : 'Back',
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: _currentStep < 4
                      ? AppButton(
                          key: const Key('reg_next_btn'),
                          label: _currentStep == 3 ? 'Review Details' : 'Next',
                          leadingIcon: Icons.arrow_forward_rounded,
                          onPressed: (_currentStep == 0 &&
                                  !regState.isMobileVerified)
                              ? null
                              : _goNext,
                        )
                      : AppButton(
                          key: const Key('reg_submit_btn'),
                          label: 'Submit Registration',
                          isLoading: regState.isSubmitting,
                          leadingIcon: Icons.verified_user_outlined,
                          onPressed: regState.isSubmitting
                              ? null
                              : _submitRegistration,
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Personal() {
    final regState = ref.watch(registrationControllerProvider);
    final isVerified = regState.isMobileVerified &&
        regState.verifiedPhone ==
            Validators.normalizeIndianMobile(_phoneCtrl.text);
    return Form(
      key: _stepFormKeys[0],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            key: const Key('reg_fullname_field'),
            label: 'Full Name *',
            hint: 'As per Aadhaar / Driving Licence',
            controller: _fullNameCtrl,
            textInputAction: TextInputAction.next,
            prefixIcon: const Icon(Icons.person_outline_rounded),
            validator: (v) => Validators.personName(v),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Mobile Number (+91) *',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  key: const Key('reg_phone_field'),
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: _onPhoneChanged,
                  validator: Validators.indianMobile,
                  decoration: const InputDecoration(
                    hintText: '10-digit mobile',
                    prefixText: '+91  ',
                    prefixStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  key: const Key('reg_send_otp_btn'),
                  onPressed: (Validators.indianMobile(_phoneCtrl.text) ==
                              null &&
                          !_isSendingOtp &&
                          !isVerified)
                      ? _sendStep1Otp
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandBlue900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSendingOtp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isVerified
                              ? 'Verified'
                              : (_otpSent ? 'Sent' : 'Send OTP'),
                          maxLines: 1,
                          softWrap: false,
                        ),
                ),
              ),
            ],
          ),
          if (isVerified) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              key: const Key('reg_otp_verified_badge'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.safetyGreenBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.safetyGreen),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.verified_rounded,
                    color: AppColors.safetyGreen,
                    size: 18,
                  ),
                  SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Mobile Number Verified',
                      style: TextStyle(
                        color: AppColors.safetyGreenDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_otpSent) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_devOtpHint != null && _devOtpHint!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandOrange50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.brandOrange500.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Demo OTP: $_devOtpHint',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.brandOrange600,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (_otpError != null) ...[
                    AuthErrorBanner(message: _otpError!),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const Key('reg_otp_field'),
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: const InputDecoration(
                            hintText: 'Enter 6-digit OTP',
                            prefixIcon: Icon(Icons.lock_outline_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          key: const Key('reg_verify_otp_btn'),
                          onPressed: _isVerifyingOtp ? null : _verifyStep1Otp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandOrange500,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isVerifyingOtp
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Verify OTP',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _resendSeconds > 0
                        ? Text(
                            'Resend OTP in 00:${_resendSeconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : TextButton(
                            key: const Key('reg_resend_otp_btn'),
                            onPressed: _isSendingOtp ? null : _sendStep1Otp,
                            child: const Text('Resend OTP'),
                          ),
                  ),
                ],
              ),
            ),
          ] else if (_otpError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AuthErrorBanner(message: _otpError!),
          ],
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_email_field'),
            label: 'Email Address (Optional)',
            hint: 'partner@example.com',
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            prefixIcon: const Icon(Icons.email_outlined),
            validator: (v) => Validators.emailAddress(v, required: false),
          ),
          const SizedBox(height: AppSpacing.md),
          GestureDetector(
            key: const Key('reg_dob_field'),
            onTap: _pickDob,
            child: AbsorbPointer(
              child: AppTextField(
                label: 'Date of Birth *',
                hint: 'YYYY-MM-DD (18+ years)',
                controller: _dobCtrl,
                readOnly: true,
                prefixIcon: const Icon(Icons.cake_outlined),
                suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                validator: (v) =>
                    Validators.requiredField(v, label: 'Date of Birth'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Gender *',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          DropdownButtonFormField<String>(
            key: const Key('reg_gender_dropdown'),
            initialValue: _gender,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.wc_rounded),
            ),
            items: const [
              DropdownMenuItem(value: 'MALE', child: Text('Male')),
              DropdownMenuItem(value: 'FEMALE', child: Text('Female')),
              DropdownMenuItem(value: 'OTHER', child: Text('Other')),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _gender = val);
              }
            },
            validator: (v) => Validators.requiredField(v, label: 'Gender'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Address() {
    final stateDistricts = kIndianStatesAndDistricts[_stateCtrl.text.trim()] ??
        kIndianStatesAndDistricts.values.expand((e) => e).toList();

    return Form(
      key: _stepFormKeys[1],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            key: const Key('reg_state_field'),
            label: 'State *',
            hint: 'Select State / UT',
            controller: _stateCtrl,
            readOnly: true,
            suffixIconConstraints: const BoxConstraints(
              minWidth: 32,
              maxWidth: 34,
              minHeight: 32,
              maxHeight: 34,
            ),
            suffixIcon: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.arrow_drop_down_rounded, size: 22),
              onPressed: () async {
                final picked = await showSearchableLocationPicker(
                  context: context,
                  title: 'Select State / UT',
                  options: kIndianStatesAndDistricts.keys.toList(),
                  currentValue: _stateCtrl.text.trim(),
                );
                if (picked != null) {
                  setState(() {
                    _stateCtrl.text = picked;
                    final districts = kIndianStatesAndDistricts[picked] ?? [];
                    if (districts.isNotEmpty) {
                      _districtCtrl.text = districts.first;
                      _cityCtrl.text = districts.first;
                    }
                  });
                }
              },
            ),
            validator: (v) => Validators.requiredField(v, label: 'State'),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  key: const Key('reg_district_field'),
                  label: 'District *',
                  hint: 'District',
                  controller: _districtCtrl,
                  textInputAction: TextInputAction.next,
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    maxWidth: 34,
                    minHeight: 32,
                    maxHeight: 34,
                  ),
                  suffixIcon: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.arrow_drop_down_rounded, size: 20),
                    onPressed: () async {
                      final picked = await showSearchableLocationPicker(
                        context: context,
                        title: 'Select District',
                        options: stateDistricts,
                        currentValue: _districtCtrl.text.trim(),
                      );
                      if (picked != null) {
                        setState(() {
                          _districtCtrl.text = picked;
                          if (_cityCtrl.text.trim().isEmpty) {
                            _cityCtrl.text = picked;
                          }
                        });
                      }
                    },
                  ),
                  validator: (v) =>
                      Validators.requiredField(v, label: 'District'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  key: const Key('reg_city_field'),
                  label: 'City *',
                  hint: 'City / Town',
                  controller: _cityCtrl,
                  textInputAction: TextInputAction.next,
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    maxWidth: 34,
                    minHeight: 32,
                    maxHeight: 34,
                  ),
                  suffixIcon: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.arrow_drop_down_rounded, size: 20),
                    onPressed: () async {
                      final picked = await showSearchableLocationPicker(
                        context: context,
                        title: 'Select City',
                        options: stateDistricts,
                        currentValue: _cityCtrl.text.trim(),
                      );
                      if (picked != null) {
                        setState(() => _cityCtrl.text = picked);
                      }
                    },
                  ),
                  validator: (v) => Validators.requiredField(v, label: 'City'),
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
                  controller: _pincodeCtrl,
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
                  hint: 'Optional',
                  controller: _referralCtrl,
                  textInputAction: TextInputAction.next,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_address_field'),
            label: 'Full Address *',
            hint: 'House / Flat No., Street, Area',
            controller: _addressCtrl,
            maxLines: 2,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final text = (v ?? '').trim();
              if (text.length < 8) {
                return 'Please enter your complete residential address.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_landmark_field'),
            label: 'Landmark (Optional)',
            hint: 'Nearby junction or building',
            controller: _landmarkCtrl,
            textInputAction: TextInputAction.done,
          ),
        ],
      ),
    );
  }

  Widget _buildStep3Vehicle() {
    final veh = _selectedVehicle;
    return Form(
      key: _stepFormKeys[2],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vehicle Type *',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          DropdownButtonFormField<String>(
            key: const Key('reg_vehicle_dropdown'),
            initialValue: _vehicleType,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.local_shipping_outlined),
            ),
            items: _kVehicleOptions
                .map(
                  (opt) => DropdownMenuItem<String>(
                    value: opt.code,
                    child: Text(opt.label),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              final opt = _kVehicleOptions.firstWhere(
                (v) => v.code == val,
                orElse: () => _kVehicleOptions.first,
              );
              setState(() {
                _vehicleType = opt.code;
                _vehicleCapacityCtrl.text = opt.maxWeightKg.toString();
                if (!opt.requiresFitnessPermit) {
                  _fitnessPermitDoc = null;
                }
              });
            },
            validator: (v) =>
                Validators.requiredField(v, label: 'Vehicle Type'),
          ),
          const SizedBox(height: 6),
          Text(
            veh.suitability,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_vehicle_reg_field'),
            label: 'Vehicle Registration Number *',
            hint: 'e.g. KA01AB1234',
            controller: _vehicleRegCtrl,
            textInputAction: TextInputAction.next,
            validator: Validators.vehicleRegistration,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  key: const Key('reg_vehicle_brand_field'),
                  label: 'Vehicle Brand *',
                  hint: 'e.g. Tata / Honda',
                  controller: _vehicleBrandCtrl,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Vehicle Brand'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  key: const Key('reg_vehicle_model_field'),
                  label: 'Vehicle Model *',
                  hint: 'e.g. Ace Gold / Activa',
                  controller: _vehicleModelCtrl,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Vehicle Model'),
                ),
              ),
            ],
          ),
          if (veh.requiresCapacity) ...[
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('reg_vehicle_capacity_field'),
              label: 'Vehicle Capacity (kg) *',
              hint: '${veh.maxWeightKg}',
              controller: _vehicleCapacityCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) {
                final n = int.tryParse((v ?? '').trim()) ?? 0;
                if (n <= 0) return 'Enter valid capacity in kg.';
                return null;
              },
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_vehicle_photo'),
            label: 'Vehicle Photo *',
            file: _vehiclePhotoDoc,
            onPick: () => _pickDocument(
              title: 'Vehicle Photo',
              onPicked: (f) => _vehiclePhotoDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_rc'),
            label: 'RC Document *',
            file: _rcDoc,
            onPick: () => _pickDocument(
              title: 'RC Document',
              onPicked: (f) => _rcDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_insurance'),
            label: 'Insurance Document *',
            file: _insuranceDoc,
            onPick: () => _pickDocument(
              title: 'Insurance Document',
              onPicked: (f) => _insuranceDoc = f,
            ),
          ),
          if (veh.requiresFitnessPermit) ...[
            const SizedBox(height: AppSpacing.sm),
            _DocUploadRow(
              fieldKey: const Key('reg_doc_fitness'),
              label: 'Fitness Certificate / Permit *',
              file: _fitnessPermitDoc,
              onPick: () => _pickDocument(
                title: 'Fitness Certificate / Permit',
                onPicked: (f) => _fitnessPermitDoc = f,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_dl_number_field'),
            label: 'Driving Licence Number *',
            hint: 'e.g. KA0120180012345',
            controller: _dlNumberCtrl,
            textInputAction: TextInputAction.next,
            validator: Validators.drivingLicenceNumber,
          ),
          const SizedBox(height: AppSpacing.md),
          GestureDetector(
            key: const Key('reg_dl_validity_field'),
            onTap: _pickLicenceValidity,
            child: AbsorbPointer(
              child: AppTextField(
                label: 'Licence Validity *',
                hint: 'YYYY-MM-DD',
                controller: _dlValidityCtrl,
                readOnly: true,
                suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                validator: (v) =>
                    Validators.requiredField(v, label: 'Licence Validity'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_dl'),
            label: 'Driving Licence Document *',
            file: _dlDoc,
            onPick: () => _pickDocument(
              title: 'Driving Licence Document',
              onPicked: (f) => _dlDoc = f,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep4KycAndBank() {
    return Form(
      key: _stepFormKeys[3],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            key: const Key('reg_aadhaar_field'),
            label: 'Aadhaar Number (12 Digits) *',
            hint: 'Enter 12-digit Aadhaar number',
            controller: _aadhaarCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            validator: Validators.aadhaarNumber,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_aadhaar_front'),
            label: 'Aadhaar Front *',
            file: _aadhaarFrontDoc,
            onPick: () => _pickDocument(
              title: 'Aadhaar Front',
              onPicked: (f) => _aadhaarFrontDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_aadhaar_back'),
            label: 'Aadhaar Back *',
            file: _aadhaarBackDoc,
            onPick: () => _pickDocument(
              title: 'Aadhaar Back',
              onPicked: (f) => _aadhaarBackDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_pan_field'),
            label: 'PAN Number *',
            hint: 'e.g. ABCPD1234F',
            controller: _panCtrl,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(10)],
            validator: Validators.panNumber,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_pan'),
            label: 'PAN Card *',
            file: _panCardDoc,
            onPick: () => _pickDocument(
              title: 'PAN Card',
              onPicked: (f) => _panCardDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_selfie'),
            label: 'Identity Photo / Selfie *',
            file: _profilePhotoDoc,
            onPick: () => _pickDocument(
              title: 'Identity Photo / Selfie',
              onPicked: (f) => _profilePhotoDoc = f,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Bank Details',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            key: const Key('reg_bank_holder_field'),
            label: 'Account Holder Name *',
            controller: _bankHolderCtrl,
            textInputAction: TextInputAction.next,
            validator: (v) =>
                Validators.personName(v, label: 'Account Holder Name'),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_bank_acc_field'),
            label: 'Account Number *',
            controller: _bankAccCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: Validators.bankAccountNumber,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const Key('reg_bank_confirm_acc_field'),
            label: 'Confirm Account Number *',
            controller: _bankConfirmAccCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              if ((v ?? '').trim() != _bankAccCtrl.text.trim()) {
                return 'Account numbers do not match.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  key: const Key('reg_bank_ifsc_field'),
                  label: 'IFSC Code *',
                  hint: 'HDFC0001234',
                  controller: _bankIfscCtrl,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(11)],
                  validator: Validators.ifscCode,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  key: const Key('reg_bank_name_field'),
                  label: 'Bank Name *',
                  hint: 'HDFC Bank',
                  controller: _bankNameCtrl,
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Bank Name'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _DocUploadRow(
            fieldKey: const Key('reg_doc_bank_proof'),
            label: 'Bank Proof (Cheque / Passbook) *',
            file: _bankProofDoc,
            onPick: () => _pickDocument(
              title: 'Bank Proof',
              onPicked: (f) => _bankProofDoc = f,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewStep(RegistrationFormState regState) {
    final controller = ref.read(registrationControllerProvider.notifier);
    final veh = _selectedVehicle;
    final maskedAadhaar = _aadhaarCtrl.text.trim().length >= 4
        ? 'XXXX-XXXX-${_aadhaarCtrl.text.trim().substring(_aadhaarCtrl.text.trim().length - 4)}'
        : '';
    final maskedAcc = _bankAccCtrl.text.trim().length >= 4
        ? 'XXXXXX${_bankAccCtrl.text.trim().substring(_bankAccCtrl.text.trim().length - 4)}'
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReviewSectionCard(
          title: '1. Personal Details',
          onEdit: () => setState(() => _currentStep = 0),
          rows: [
            ('Full Name', _fullNameCtrl.text.trim()),
            ('Mobile', '+91 ${_phoneCtrl.text.trim()}'),
            if (_emailCtrl.text.trim().isNotEmpty)
              ('Email', _emailCtrl.text.trim()),
            ('DOB & Gender', '${_dobCtrl.text.trim()} • $_gender'),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _ReviewSectionCard(
          title: '2. Address Details',
          onEdit: () => setState(() => _currentStep = 1),
          rows: [
            (
              'Location',
              '${_cityCtrl.text.trim()}, ${_districtCtrl.text.trim()}, ${_stateCtrl.text.trim()} - ${_pincodeCtrl.text.trim()}'
            ),
            ('Address', _addressCtrl.text.trim()),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _ReviewSectionCard(
          title: '3. Vehicle Details',
          onEdit: () => setState(() => _currentStep = 2),
          rows: [
            ('Vehicle Type', veh.label),
            (
              'Vehicle',
              '${_vehicleBrandCtrl.text.trim()} ${_vehicleModelCtrl.text.trim()} (${_vehicleRegCtrl.text.trim().toUpperCase()})'
            ),
            (
              'Driving Licence',
              '${_dlNumberCtrl.text.trim().toUpperCase()} • Exp ${_dlValidityCtrl.text.trim()}'
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _ReviewSectionCard(
          title: '4. KYC & Bank Details',
          onEdit: () => setState(() => _currentStep = 3),
          rows: [
            ('Aadhaar & PAN', '$maskedAadhaar • ${_panCtrl.text.trim().toUpperCase()}'),
            (
              'Bank Account',
              '${_bankNameCtrl.text.trim()} ($maskedAcc) • ${_bankIfscCtrl.text.trim().toUpperCase()}'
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
                        'Terms & Conditions and Privacy Policy',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
      ],
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  final int currentStep;
  final List<String> labels;
  final ValueChanged<int> onTapStep;

  const _StepProgressBar({
    required this.currentStep,
    required this.labels,
    required this.onTapStep,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(labels.length, (i) {
        final done = i < currentStep;
        final active = i == currentStep;
        return Expanded(
          child: InkWell(
            onTap: done ? () => onTapStep(i) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                children: [
                  Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: done
                          ? AppColors.safetyGreen
                          : active
                              ? AppColors.brandOrange500
                              : AppColors.borderLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${i + 1}. ${labels[i]}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active || done
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: active
                          ? AppColors.brandBlue900
                          : done
                              ? AppColors.safetyGreenDark
                              : AppColors.textMuted,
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

class _DocUploadRow extends StatelessWidget {
  final Key? fieldKey;
  final String label;
  final PickedDocumentFile? file;
  final VoidCallback onPick;

  const _DocUploadRow({
    this.fieldKey,
    required this.label,
    required this.file,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final uploaded = file != null;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: uploaded ? AppColors.safetyGreenBg : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: uploaded ? AppColors.safetyGreen : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Icon(
            uploaded
                ? Icons.check_circle_rounded
                : Icons.cloud_upload_outlined,
            color: uploaded ? AppColors.safetyGreen : AppColors.brandBlue900,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (uploaded)
                  Text(
                    file!.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.safetyGreenDark,
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            key: fieldKey,
            onPressed: onPick,
            child: Text(uploaded ? 'Change' : 'Upload'),
          ),
        ],
      ),
    );
  }
}

class _ReviewSectionCard extends StatelessWidget {
  final String title;
  final VoidCallback onEdit;
  final List<(String, String)> rows;

  const _ReviewSectionCard({
    required this.title,
    required this.onEdit,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue900,
                ),
              ),
              InkWell(
                onTap: onEdit,
                child: const Text(
                  'Edit',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandOrange600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${r.$1}: ${r.$2}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
