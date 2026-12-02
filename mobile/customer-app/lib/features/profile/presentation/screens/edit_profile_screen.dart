import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/customer_profile.dart';
import '../providers/profile_providers.dart';

/// Dedicated Edit Profile Screen (`RouteNames.editProfile`) mirroring Customer Web
/// First Name / Last Name, Email, GST & Business fields, and secure profile photo upload.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _businessCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  String _hydratedSig = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(customerProfileProvider).profile == null) {
        ref.read(customerProfileProvider.notifier).loadProfile();
      }
    });
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _businessCtrl.dispose();
    _gstinCtrl.dispose();
    super.dispose();
  }

  void _hydrate(CustomerProfileEntity prof) {
    final sig =
        '${prof.id}|${prof.name}|${prof.email}|${prof.businessName}|${prof.gstin}';
    if (_hydratedSig == sig) return;
    _firstNameCtrl.text = prof.firstName;
    _lastNameCtrl.text = prof.lastName;
    _emailCtrl.text = prof.email;
    _businessCtrl.text = prof.businessName;
    _gstinCtrl.text = prof.gstin;
    _hydratedSig = sig;
  }

  Future<void> _pickAvatar() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final picked = files.first;
    final bytes = await picked.readAsBytes();
    final ok =
        await ref.read(customerProfileProvider.notifier).uploadProfilePhoto(
              fileName: picked.name,
              fileSizeBytes: bytes.length,
              bytes: bytes,
              filePath: picked.path,
            );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: ok
          ? 'Profile photo uploaded and saved.'
          : (ref.read(customerProfileProvider).errorMessage ??
              'Unable to upload profile photo.'),
      tone: ok ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final fullName =
        '${_firstNameCtrl.text.trim()} ${_lastNameCtrl.text.trim()}'.trim();

    final ok = await ref.read(customerProfileProvider.notifier).saveProfile(
          name: fullName,
          email: _emailCtrl.text.trim(),
          gstin: _gstinCtrl.text.trim().toUpperCase(),
          businessName: _businessCtrl.text.trim(),
        );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: ok
          ? 'Personal and business details updated.'
          : (ref.read(customerProfileProvider).errorMessage ??
              'Unable to update profile.'),
      tone: ok ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
    );
    if (ok && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customerProfileProvider);
    final prof = state.profile;
    if (prof != null) _hydrate(prof);

    final avatarRaw = prof?.avatarUrl ?? '';
    final resolvedAvatar = avatarRaw.isEmpty
        ? ''
        : (avatarRaw.startsWith('http')
            ? avatarRaw
            : '${ref.read(appConfigProvider).socketOrigin}$avatarRaw');

    return Scaffold(
      key: const Key('edit_profile_screen_root'),
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SafeArea(
        child: prof == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: ResponsiveContainer(
                  maxWidth: 620,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Avatar Picker Card
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: AppRadius.xlAll,
                            border: Border.all(
                                color: Theme.of(context).colorScheme.outline),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 32,
                                backgroundColor: AppColors.brandBlue900,
                                backgroundImage: resolvedAvatar.isNotEmpty
                                    ? CachedNetworkImageProvider(resolvedAvatar)
                                    : null,
                                child: resolvedAvatar.isEmpty
                                    ? Text(
                                        prof.initials,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Profile Photo',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'JPG, PNG or WEBP up to 5 MB',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        OutlinedButton.icon(
                                          key: const Key(
                                              'edit_profile_upload_photo_btn'),
                                          onPressed: state.isUploadingAvatar
                                              ? null
                                              : _pickAvatar,
                                          icon: const Icon(
                                              Icons.upload_outlined,
                                              size: 16),
                                          label: Text(state.isUploadingAvatar
                                              ? 'Uploading...'
                                              : 'Upload Photo'),
                                        ),
                                        if (prof.avatarUrl.isNotEmpty)
                                          TextButton(
                                            key: const Key(
                                                'edit_profile_remove_photo_btn'),
                                            onPressed: state.isUploadingAvatar
                                                ? null
                                                : () => ref
                                                    .read(
                                                        customerProfileProvider
                                                            .notifier)
                                                    .removeProfilePhoto(),
                                            child: const Text('Remove'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Editable Personal Details Card
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: AppRadius.xlAll,
                            border: Border.all(
                                color: Theme.of(context).colorScheme.outline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Personal Information',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                fieldKey: const Key('edit_first_name_field'),
                                label: 'First Name *',
                                controller: _firstNameCtrl,
                                validator: (val) {
                                  if (val == null || val.trim().length < 2) {
                                    return 'First Name is required (minimum 2 characters).';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                fieldKey: const Key('edit_last_name_field'),
                                label: 'Last Name',
                                controller: _lastNameCtrl,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                fieldKey: const Key('edit_email_field'),
                                label: 'Email Address',
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                validator: (val) {
                                  final v = val?.trim() ?? '';
                                  if (v.isNotEmpty &&
                                      !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                          .hasMatch(v)) {
                                    return 'Please enter a valid email address.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.4),
                                  borderRadius: AppRadius.mdAll,
                                  border: Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .outline),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Registered Mobile Number',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '+91 ${prof.phone}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      key: const Key(
                                          'edit_profile_change_phone_link'),
                                      onPressed: () =>
                                          context.push(RouteNames.changePhone),
                                      child: const Text('Change'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Editable Business / GSTIN Card
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: AppRadius.xlAll,
                            border: Border.all(
                                color: Theme.of(context).colorScheme.outline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Business & GST Details',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  const StatusBadge(
                                    label: 'B2B ITC',
                                    tone: StatusBadgeTone.orange,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                fieldKey: const Key('edit_business_name_field'),
                                label: 'Company / Contractor Name',
                                controller: _businessCtrl,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              BuildoraTextField(
                                fieldKey: const Key('edit_gstin_field'),
                                label: '15-Digit GSTIN Number (Optional)',
                                hint: 'e.g. 29AABCB1234F1Z8',
                                controller: _gstinCtrl,
                                validator: (val) {
                                  final v = (val ?? '').trim().toUpperCase();
                                  if (v.isEmpty) return null;
                                  final regex = RegExp(
                                      r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
                                  if (!regex.hasMatch(v)) {
                                    return 'GSTIN must be a valid 15-character format.';
                                  }
                                  if (_businessCtrl.text.trim().length < 2) {
                                    return 'Company / Firm Name is required with GSTIN.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'System-managed ID (${prof.id}) and Account Status (${prof.status}) cannot be edited directly.',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        BuildoraPrimaryButton(
                          key: const Key('edit_profile_save_btn'),
                          label: 'Save Changes',
                          isLoading: state.isSaving,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
