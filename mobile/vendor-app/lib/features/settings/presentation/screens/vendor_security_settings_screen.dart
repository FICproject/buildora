import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/domain/vendor_validators.dart';
import '../../../auth/presentation/widgets/password_strength_checklist.dart';
import '../../../profile/data/models/vendor_profile_models.dart';
import '../../../profile/presentation/providers/profile_controller.dart';
import '../widgets/vendor_help_support_sheet.dart';

class VendorSecuritySettingsScreen extends ConsumerStatefulWidget {
  const VendorSecuritySettingsScreen({super.key});

  @override
  ConsumerState<VendorSecuritySettingsScreen> createState() =>
      _VendorSecuritySettingsScreenState();
}

class _VendorSecuritySettingsScreenState
    extends ConsumerState<VendorSecuritySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  DateTime? _tokenExpiry;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _loadTokenMeta();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(profileControllerProvider).settings == null) {
        ref.read(profileControllerProvider.notifier).loadAll();
      }
    });
  }

  Future<void> _loadTokenMeta() async {
    try {
      final token =
          await ref.read(secureStorageServiceProvider).readAccessToken();
      if (mounted && token != null && token.isNotEmpty) {
        setState(() {
          _tokenExpiry = VendorJwtInspector.tryReadExpiry(token);
        });
      }
    } catch (_) {
      // Optional expiry metadata cleanly omitted if storage unavailable in test.
    }
  }

  @override
  void dispose() {
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleTwoFactor(bool enable) async {
    await ref.read(profileControllerProvider.notifier).updateSecuritySettings(
          VendorSecurityUpdatePayload(enable2FA: enable),
        );
  }

  Future<void> _changePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final current = _currentPasswordCtrl.text;
    final next = _newPasswordCtrl.text;
    final confirm = _confirmPasswordCtrl.text;

    final ok = await ref
        .read(profileControllerProvider.notifier)
        .updateSecuritySettings(
          VendorSecurityUpdatePayload(
            currentPassword: current,
            newPassword: next,
            confirmPassword: confirm,
            enable2FA:
                ref.read(profileControllerProvider).settings?.twoFactorEnabled,
          ),
        );
    if (ok && mounted) {
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(profileControllerProvider);
    final session = ref.watch(authSessionProvider).vendor;
    final isRestricted = state.profile?.isRestricted ?? false;
    final twoFactorEnabled = state.settings?.twoFactorEnabled ?? false;

    ref.listen<String?>(
      profileControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(next)));
          ref.read(profileControllerProvider.notifier).clearMessages();
        }
      },
    );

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
          ref.read(profileControllerProvider.notifier).clearMessages();
        }
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: <Widget>[
          AppCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Two-Factor Authentication (SMS OTP)',
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                'Require SMS OTP verification when authenticating on new devices.',
                style: theme.textTheme.bodySmall,
              ),
              value: twoFactorEnabled,
              onChanged: (isRestricted || state.isSavingSecurity)
                  ? null
                  : _toggleTwoFactor,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Change Account Password',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Verify your existing password before setting a new credential.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _currentPasswordCtrl,
                    label: 'Current Password *',
                    obscureText: _obscureCurrent,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureCurrent = !_obscureCurrent),
                      icon: Icon(
                        _obscureCurrent
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Current password is required.'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _newPasswordCtrl,
                    label: 'New Password *',
                    obscureText: _obscureNew,
                    onChanged: (_) => setState(() {}),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureNew = !_obscureNew),
                      icon: Icon(
                        _obscureNew
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                    validator: (v) =>
                        VendorValidators.validatePassword(v ?? '').error,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  PasswordStrengthChecklist(password: _newPasswordCtrl.text),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: _confirmPasswordCtrl,
                    label: 'Confirm New Password *',
                    obscureText: _obscureConfirm,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                    validator: (v) => VendorValidators.validateConfirmPassword(
                      _newPasswordCtrl.text,
                      v ?? '',
                    ).error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Update Password',
                    isLoading: state.isSavingSecurity,
                    onPressed: isRestricted ? null : _changePassword,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Session & Storage Protection',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  '• Auth tokens are encrypted inside device Secure Storage (Keychain / Keystore).\n'
                  '• Signing out clears device tokens, stops real-time Socket.IO, deregisters push tokens, and revokes the server refresh token.\n'
                  '${session != null ? '• Signed in as ${session.email ?? session.vendorId}\n' : ''}'
                  '${_tokenExpiry != null ? '• Current access token expires: ${_tokenExpiry!.toLocal()}' : ''}',
                  style: theme.textTheme.bodySmall,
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
                  'Account Deactivation & Closure',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Self-serve account deletion is disabled to protect active orders, inventory reconciliation, and pending settlement payouts. Contact BUILDORA 60 Compliance Support to request formal account closure.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => VendorHelpSupportSheet.show(context),
                  icon: const Icon(Icons.support_agent_outlined, size: 18),
                  label: const Text('Contact Partner Support'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
