import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/profile_providers.dart';

/// Phase 13 Edit Personal Profile & Photo Management (`RoutePaths.profileEdit`).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  bool _hydrated = false;
  Uint8List? _pendingPhotoBytes;
  String? _pendingPhotoName;
  String? _pendingPhotoMime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(profileControllerProvider.notifier);
      if (ref.read(profileControllerProvider).snapshot == null) {
        ctrl.initialize();
      }
      ctrl.clearActionFeedback();
    });
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
  }

  void _hydrateFromSnapshot() {
    final snap = ref.read(profileControllerProvider).snapshot;
    if (snap == null || _hydrated) return;
    _hydrated = true;
    final p = snap.personalInfo;
    _fullNameCtrl.text = p.fullName;
    _phoneCtrl.text = '+91 ${p.phone}';
    _emailCtrl.text = p.email ?? '';
    _addressCtrl.text = p.residentialAddress ?? '';
    _districtCtrl.text = p.district ?? '';
    _cityCtrl.text = p.city;
    _stateCtrl.text = p.state;
    _pincodeCtrl.text = p.pincode;
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    final name = picked.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    setState(() {
      _pendingPhotoBytes = bytes;
      _pendingPhotoName = picked.name;
      _pendingPhotoMime = mime;
    });
  }

  Future<void> _uploadPendingPhoto() async {
    final bytes = _pendingPhotoBytes;
    final name = _pendingPhotoName;
    final mime = _pendingPhotoMime;
    if (bytes == null || name == null || mime == null) return;

    final ok = await ref
        .read(profileControllerProvider.notifier)
        .uploadProfilePhoto(fileName: name, bytes: bytes, mimeType: mime);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _pendingPhotoBytes = null;
        _pendingPhotoName = null;
        _pendingPhotoMime = null;
      });
    }
  }

  Future<void> _removePhoto() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Remove Draft Photo',
      message: 'Remove your profile photo from your draft KYC profile?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(profileControllerProvider.notifier).removeProfilePhoto();
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final snap = ref.read(profileControllerProvider).snapshot;
    if (snap == null) return;

    await ref.read(profileControllerProvider.notifier).updatePersonalProfile(
          fullName:
              snap.capabilities.canEditFullName ? _fullNameCtrl.text : null,
          email: _emailCtrl.text,
          residentialAddress: _addressCtrl.text.trim().isEmpty
              ? null
              : _addressCtrl.text.trim(),
          district: _districtCtrl.text,
          city: _cityCtrl.text,
          stateName: _stateCtrl.text,
          pincode: _pincodeCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final snap = state.snapshot;
    _hydrateFromSnapshot();

    return AppScaffold(
      appBar: const AppHeader(title: 'Edit Personal Details'),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading editable fields...',
            );
          }
          if (snap == null) {
            return const Center(child: Text('Profile could not be loaded.'));
          }

          final canEditProfile = snap.capabilities.canEditProfile;
          final canEditName = snap.capabilities.canEditFullName;
          final displayPhoto = _pendingPhotoBytes ?? state.photoBytes;

          return SingleChildScrollView(
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.actionErrorMessage != null) ...[
                    AppCard(
                      backgroundColor: AppColors.errorBg,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        state.actionErrorMessage!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (state.actionSuccessMessage != null) ...[
                    AppCard(
                      backgroundColor: AppColors.successBg,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        state.actionSuccessMessage!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.safetyGreenDark),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                          title: 'Profile Photo',
                          subtitle:
                              'Stored privately in secure object storage (JPG/PNG/WEBP, max 5 MB)',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Center(
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: AppColors.brandBlue100,
                            backgroundImage: displayPhoto != null
                                ? MemoryImage(displayPhoto)
                                : null,
                            child: displayPhoto == null
                                ? const Icon(
                                    Icons.person_outline_rounded,
                                    size: 36,
                                    color: AppColors.brandBlue900,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('photo_pick_btn'),
                              onPressed: snap.capabilities
                                          .profilePhotoReplaceSupported &&
                                      !state.isUploadingPhoto
                                  ? _pickPhoto
                                  : null,
                              icon: const Icon(Icons.photo_library_outlined,
                                  size: 18),
                              label: Text(_pendingPhotoBytes == null
                                  ? 'Select Photo'
                                  : 'Change Selection'),
                            ),
                            if (_pendingPhotoBytes != null)
                              FilledButton.icon(
                                key: const Key('photo_upload_confirm_btn'),
                                onPressed: state.isUploadingPhoto
                                    ? null
                                    : _uploadPendingPhoto,
                                icon: state.isUploadingPhoto
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.cloud_upload_outlined,
                                        size: 18),
                                label: const Text('Upload Photo'),
                              ),
                            if (snap.capabilities.profilePhotoRemoveSupported)
                              TextButton.icon(
                                key: const Key('photo_remove_btn'),
                                onPressed: state.isUploadingPhoto
                                    ? null
                                    : _removePhoto,
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: AppColors.error),
                                label: const Text(
                                  'Remove',
                                  style: TextStyle(color: AppColors.error),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionHeader(
                            title: 'Personal Details',
                            subtitle: canEditName
                                ? 'Draft mode: full name & contact fields editable.'
                                : 'Verified identity fields remain locked; contact & address updates sync immediately.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_fullname_field'),
                            controller: _fullNameCtrl,
                            label: 'Full Name',
                            enabled: canEditProfile && canEditName,
                            helperText: canEditName
                                ? null
                                : 'Locked after KYC submission/approval',
                            validator: (v) {
                              if (!canEditName) return null;
                              if ((v ?? '').trim().length < 2) {
                                return 'Enter your full name (min 2 chars)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_phone_readonly'),
                            controller: _phoneCtrl,
                            label: 'Registered Mobile Number',
                            enabled: false,
                            helperText:
                                'Locked OTP login number. Changing mobile requires OTP verification.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_email_field'),
                            controller: _emailCtrl,
                            label: 'Email Address',
                            keyboardType: TextInputType.emailAddress,
                            enabled: canEditProfile,
                            validator: (v) =>
                                Validators.emailAddress(v, required: false),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_address_field'),
                            controller: _addressCtrl,
                            label: 'Residential Address',
                            enabled: canEditProfile,
                            maxLines: 2,
                            validator: (v) {
                              final t = (v ?? '').trim();
                              if (t.isNotEmpty && t.length < 5) {
                                return 'Enter at least 5 characters';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_district_field'),
                            controller: _districtCtrl,
                            label: 'District',
                            enabled: canEditProfile,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_city_field'),
                            controller: _cityCtrl,
                            label: 'City',
                            enabled: canEditProfile,
                            validator: (v) => (v ?? '').trim().length < 2
                                ? 'City is required'
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_state_field'),
                            controller: _stateCtrl,
                            label: 'State',
                            enabled: canEditProfile,
                            validator: (v) => (v ?? '').trim().length < 2
                                ? 'State is required'
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('edit_profile_pincode_field'),
                            controller: _pincodeCtrl,
                            label: 'PIN Code',
                            keyboardType: TextInputType.number,
                            enabled: canEditProfile,
                            validator: Validators.indianPincode,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(
                            key: const Key('edit_profile_save_btn'),
                            label: 'Save Changes',
                            isLoading: state.isSavingProfile,
                            onPressed: canEditProfile && !state.isSavingProfile
                                ? _saveProfile
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
