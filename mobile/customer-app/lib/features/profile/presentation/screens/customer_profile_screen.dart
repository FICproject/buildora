import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/customer_profile.dart';
import '../providers/profile_providers.dart';

/// Synchronized Customer Profile screen (`RouteNames.profile`) displaying
/// profile header with photo, customer ID, account status, verified mobile & email,
/// membership tier/validity/benefits, Saved Addresses & Settings links, and quick editor.
class CustomerProfileScreen extends ConsumerStatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  ConsumerState<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends ConsumerState<CustomerProfileScreen> {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _businessCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  String _hydratedSignature = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(customerProfileProvider.notifier).loadProfile();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _businessCtrl.dispose();
    _gstinCtrl.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(CustomerProfileEntity prof) {
    final sig =
        '${prof.id}|${prof.name}|${prof.email}|${prof.businessName}|${prof.gstin}';
    if (_hydratedSignature == sig) return;
    _nameCtrl.text = prof.name;
    _emailCtrl.text = prof.email;
    _businessCtrl.text = prof.businessName;
    _gstinCtrl.text = prof.gstin;
    _hydratedSignature = sig;
  }

  Future<void> _showPhotoActionsSheet(CustomerProfileEntity prof) async {
    await BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Profile Photo',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('profile_upload_photo_tile'),
            leading: const CircleAvatar(
              backgroundColor: AppColors.brandBlue50,
              child: Icon(Icons.photo_library_outlined,
                  color: AppColors.brandBlue900),
            ),
            title: const Text('Choose Photo (JPG, PNG, WEBP)'),
            subtitle: const Text('Maximum size 5 MB • Securely verified'),
            onTap: () async {
              Navigator.of(context).pop();
              await _pickAndUploadAvatar();
            },
          ),
          if (prof.avatarUrl.isNotEmpty)
            ListTile(
              key: const Key('profile_remove_photo_tile'),
              leading: const CircleAvatar(
                backgroundColor: AppColors.errorBg,
                child:
                    Icon(Icons.delete_outline_rounded, color: AppColors.error),
              ),
              title: const Text('Remove Profile Photo'),
              onTap: () async {
                Navigator.of(context).pop();
                final ok = await ref
                    .read(customerProfileProvider.notifier)
                    .removeProfilePhoto();
                if (!mounted) return;
                BuildoraFeedback.showSnackbar(
                  context,
                  message: ok
                      ? 'Profile photo removed.'
                      : (ref.read(customerProfileProvider).errorMessage ??
                          'Unable to remove profile photo.'),
                  tone: ok
                      ? BuildoraFeedbackTone.info
                      : BuildoraFeedbackTone.error,
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadAvatar() async {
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
          ? 'Profile photo updated successfully.'
          : (ref.read(customerProfileProvider).errorMessage ??
              'Unable to upload profile photo.'),
      tone: ok ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
    );
  }

  String _resolveAvatarUrl(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    return '${ref.read(appConfigProvider).socketOrigin}$clean';
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(customerProfileProvider);
    final prof = profileState.profile;
    if (prof != null) {
      _syncControllersIfNeeded(prof);
    }

    return Scaffold(
      key: const Key('customer_profile_screen_root'),
      appBar: AppBar(
        title: const Text('Customer Profile'),
        actions: [
          IconButton(
            key: const Key('profile_open_settings_btn'),
            tooltip: 'Settings & Privacy',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(RouteNames.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(customerProfileProvider.notifier)
              .loadProfile(forceRefresh: true),
          child: _buildBody(context, profileState),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, CustomerProfileState profileState) {
    if (profileState.isLoading && profileState.profile == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: const [
          ShimmerBox(height: 164),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 140),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 240),
        ],
      );
    }

    if (profileState.errorMessage != null && profileState.profile == null) {
      return BuildoraErrorState(
        message: profileState.errorMessage!,
        onRetry: () => ref
            .read(customerProfileProvider.notifier)
            .loadProfile(forceRefresh: true),
      );
    }

    final prof = profileState.profile;
    if (prof == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final mem = prof.membership;
    final resolvedAvatar = _resolveAvatarUrl(prof.avatarUrl);
    final formattedJoined = prof.createdAt != null && prof.createdAt!.isNotEmpty
        ? DateTime.tryParse(prof.createdAt!)?.toLocal()
        : null;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ResponsiveContainer(
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Modern Branded Profile Header Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.brandBlue950,
                    AppColors.brandBlue900,
                    AppColors.brandBlue700,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: AppRadius.xlAll,
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: AppColors.brandOrange500,
                            backgroundImage: resolvedAvatar.isNotEmpty
                                ? CachedNetworkImageProvider(resolvedAvatar)
                                : null,
                            child: resolvedAvatar.isEmpty
                                ? Text(
                                    prof.initials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 22,
                                    ),
                                  )
                                : null,
                          ),
                          if (profileState.isUploadingAvatar)
                            const Positioned.fill(
                              child: CircleAvatar(
                                backgroundColor: Colors.black45,
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: InkWell(
                              key: const Key('profile_avatar_edit_btn'),
                              onTap: profileState.isUploadingAvatar
                                  ? null
                                  : () => _showPhotoActionsSheet(prof),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.brandBlue900,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 14,
                                  color: AppColors.brandBlue900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  prof.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(color: Colors.white),
                                ),
                                StatusBadge.fromStatus(prof.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '+91 ${prof.phone}${prof.email.isNotEmpty ? ' • ${prof.email}' : ''}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'ID: ${prof.id}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: Colors.white
                                            .withValues(alpha: 0.78),
                                      ),
                                ),
                                if (formattedJoined != null)
                                  Text(
                                    'Joined ${_dateFmt.format(formattedJoined)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                        ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('profile_edit_full_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35)),
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                        ),
                        onPressed: () => context.push(RouteNames.editProfile),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit Profile'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('profile_change_phone_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35)),
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                        ),
                        onPressed: () => context.push(RouteNames.changePhone),
                        icon:
                            const Icon(Icons.phonelink_lock_rounded, size: 16),
                        label: const Text('Change Mobile'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 2. Buildora Cash & My Orders Quick Strip
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: AppRadius.lgAll,
                    child: InkWell(
                      onTap: () => context.push(RouteNames.wallet),
                      borderRadius: AppRadius.lgAll,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(
                              color: Theme.of(context).colorScheme.outline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Buildora Cash',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '₹${prof.walletBalance.toStringAsFixed(0)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: AppRadius.lgAll,
                    child: InkWell(
                      onTap: () => context.push(RouteNames.orders),
                      borderRadius: AppRadius.lgAll,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(
                              color: Theme.of(context).colorScheme.outline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'My Orders',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Orders & Rewards',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: AppColors.brandBlue800,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // 3. Membership Integration Card (Phase 13)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.brandBlue50,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: AppColors.brandBlue100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'BUILDORA 60 Membership',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      StatusBadge.fromStatus(mem.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mem.isActive
                        ? '${mem.planName ?? mem.planCode ?? 'Member'} • ${mem.expiresAt != null ? 'Expires ${_dateFmt.format(mem.expiresAt!.toLocal())}' : 'Active'}'
                        : mem.isExpired
                            ? '${mem.planName ?? 'Membership'} expired'
                            : 'No active membership plan yet.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (mem.startedAt != null || mem.daysRemaining > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (mem.startedAt != null)
                          'Started ${_dateFmt.format(mem.startedAt!.toLocal())}',
                        if (mem.daysRemaining > 0)
                          '${mem.daysRemaining} days remaining',
                      ].join(' • '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandBlue800,
                          ),
                    ),
                  ],
                  if (mem.activeBenefits.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: mem.activeBenefits.take(3).map((b) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: AppRadius.smAll,
                            border: Border.all(color: AppColors.brandBlue100),
                          ),
                          child: Text(
                            b,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.brandBlue900),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonal(
                        key: const Key('profile_membership_btn'),
                        onPressed: () => context.push(RouteNames.membership),
                        child:
                            Text(mem.isActive ? 'Manage Plan' : 'View Plans'),
                      ),
                      TextButton(
                        onPressed: () =>
                            context.push(RouteNames.membershipBenefits),
                        child: const Text('Benefits'),
                      ),
                      TextButton(
                        onPressed: () =>
                            context.push(RouteNames.membershipHistory),
                        child: const Text('Membership History'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 4. Saved Addresses, Settings & Support Navigation Card
            Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: AppRadius.xlAll,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: AppRadius.xlAll,
                  border:
                      Border.all(color: Theme.of(context).colorScheme.outline),
                ),
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('profile_addresses_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandOrange50,
                        child: Icon(Icons.location_on_outlined,
                            color: AppColors.brandOrange700, size: 20),
                      ),
                      title: const Text('Saved Delivery Addresses'),
                      subtitle: const Text(
                          'Manage Home, Work & Construction Site addresses'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.addresses),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('profile_settings_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandBlue50,
                        child: Icon(Icons.tune_rounded,
                            color: AppColors.brandBlue900, size: 20),
                      ),
                      title: const Text('Account Settings & Security'),
                      subtitle: const Text(
                          'Appearance, alert rules, phone security, policies & sign out'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.settings),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('profile_support_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.surfaceSubtle,
                        child: Icon(Icons.support_agent_rounded,
                            color: AppColors.brandBlue800, size: 20),
                      ),
                      title: const Text('Help Centre & Support Tickets'),
                      subtitle:
                          const Text('FAQs, ticket history & direct help'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.support),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 5. Personal & Business GST Quick Editor Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: AppRadius.xlAll,
                border:
                    Border.all(color: Theme.of(context).colorScheme.outline),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Account & GST Information',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(RouteNames.editProfile),
                        child: const Text('Full Editor'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Verified Mobile: +91 ${prof.phone} (change requires Dual-OTP)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    label: 'Full Name',
                    controller: _nameCtrl,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    label: 'Email Address',
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    label: 'Business / Contractor Name',
                    controller: _businessCtrl,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    label: 'GSTIN (Optional)',
                    controller: _gstinCtrl,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  BuildoraPrimaryButton(
                    key: const Key('profile_save_btn'),
                    label: 'Save Profile',
                    isLoading: profileState.isSaving,
                    onPressed: () async {
                      final ok = await ref
                          .read(customerProfileProvider.notifier)
                          .saveProfile(
                            name: _nameCtrl.text,
                            email: _emailCtrl.text,
                            gstin: _gstinCtrl.text,
                            businessName: _businessCtrl.text,
                          );
                      if (!context.mounted) return;
                      BuildoraFeedback.showSnackbar(
                        context,
                        message: ok
                            ? 'Profile saved successfully.'
                            : (ref.read(customerProfileProvider).errorMessage ??
                                'Unable to save profile.'),
                        tone: ok
                            ? BuildoraFeedbackTone.success
                            : BuildoraFeedbackTone.error,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
