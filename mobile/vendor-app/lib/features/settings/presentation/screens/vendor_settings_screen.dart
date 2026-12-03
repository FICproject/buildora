import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/notifications/firebase_push_service.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/widgets/legal_policy_sheet.dart';
import '../../../profile/presentation/providers/profile_controller.dart';
import '../widgets/vendor_help_support_sheet.dart';

class VendorSettingsScreen extends ConsumerStatefulWidget {
  const VendorSettingsScreen({
    super.key,
    this.packageInfoLoader,
  });

  final Future<PackageInfo> Function()? packageInfoLoader;

  @override
  ConsumerState<VendorSettingsScreen> createState() =>
      _VendorSettingsScreenState();
}

class _VendorSettingsScreenState extends ConsumerState<VendorSettingsScreen> {
  PackageInfo? _packageInfo;
  PushServiceStatus _pushStatus = PushServiceStatus.unconfigured;

  final TextEditingController _cutoffCtrl = TextEditingController();
  final TextEditingController _prepMinsCtrl = TextEditingController();
  bool _deliveryHydrated = false;

  @override
  void initState() {
    super.initState();
    _loadDeviceMetadata();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(profileControllerProvider.notifier).loadAll();
      final delivery = ref.read(profileControllerProvider).deliverySettings;
      if (mounted && delivery != null && !_deliveryHydrated) {
        _hydrateDelivery(delivery.dispatchCutoff, delivery.preparationTimeMins);
      }
    });
  }

  void _hydrateDelivery(String cutoff, int mins) {
    _deliveryHydrated = true;
    _cutoffCtrl.text = cutoff;
    _prepMinsCtrl.text = '$mins';
  }

  Future<void> _loadDeviceMetadata() async {
    try {
      final info =
          await (widget.packageInfoLoader ?? PackageInfo.fromPlatform)();
      final push = ref.read(pushNotificationServiceProvider);
      if (mounted) {
        setState(() {
          _packageInfo = info;
          _pushStatus = push.status;
        });
      }
    } catch (_) {
      // Optional platform metadata fallback cleanly handled in UI.
    }
  }

  @override
  void dispose() {
    _cutoffCtrl.dispose();
    _prepMinsCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveDeliverySla() async {
    final cutoff = _cutoffCtrl.text.trim();
    final mins = int.tryParse(_prepMinsCtrl.text.trim());
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(cutoff)) {
      _showSnack('Dispatch cutoff must use HH:mm format (e.g. 18:00).');
      return;
    }
    if (mins == null || mins < 5 || mins > 1440) {
      _showSnack('Preparation lead time must be between 5 and 1440 minutes.');
      return;
    }
    await ref.read(profileControllerProvider.notifier).updateDeliverySettings(
          dispatchCutoff: cutoff,
          preparationTimeMins: mins,
        );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(profileControllerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(authSessionProvider).vendor;
    final isRestricted = state.profile?.isRestricted ?? false;

    ref.listen<String?>(
      profileControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          _showSnack(next);
          ref.read(profileControllerProvider.notifier).clearMessages();
        }
      },
    );

    ref.listen<String?>(
      profileControllerProvider.select((s) => s.errorMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          _showSnack(next);
          ref.read(profileControllerProvider.notifier).clearMessages();
        }
      },
    );

    final delivery = state.deliverySettings;
    if (delivery != null && !_deliveryHydrated) {
      _hydrateDelivery(delivery.dispatchCutoff, delivery.preparationTimeMins);
    }

    final twoFactorEnabled = state.settings?.twoFactorEnabled ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Preferences')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: <Widget>[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Appearance', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Choose how BUILDORA 60 Vendor renders across light and dark environments.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<ThemeMode>(
                  segments: const <ButtonSegment<ThemeMode>>[
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined, size: 16),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined, size: 16),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto_outlined, size: 16),
                    ),
                  ],
                  selected: <ThemeMode>{themeMode},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(selection.first);
                    }
                  },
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
                  'Account, Security & Notifications',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: colors.primary,
                  ),
                  title: const Text('Notification Preferences'),
                  subtitle: Text(
                    switch (_pushStatus) {
                      PushServiceStatus.ready =>
                        'Push alerts ready · manage SMS, email & alert channels',
                      PushServiceStatus.permissionDenied =>
                        'OS push permission denied · manage in-app & SMS channels',
                      PushServiceStatus.unconfigured =>
                        'Manage SMS, email, low-stock & settlement channels',
                    },
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(RoutePaths.notificationPreferences),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.security_rounded, color: colors.primary),
                  title: const Text('Privacy & Security'),
                  subtitle: const Text(
                    'Password, two-factor authentication & session security',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      StatusBadge(
                        label: twoFactorEnabled ? '2FA On' : '2FA Off',
                        tone: twoFactorEnabled
                            ? StatusTone.success
                            : StatusTone.neutral,
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => context.push(RoutePaths.securitySettings),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.store_outlined, color: colors.primary),
                  title: const Text('Business Profile & KYC'),
                  subtitle: const Text(
                    'Store details, logo, tax IDs & compliance vault',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(RoutePaths.businessProfile),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Operating Hours & Dispatch SLA',
                      style: theme.textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () => context.push(RoutePaths.warehouses),
                      child: const Text('Warehouses'),
                    ),
                  ],
                ),
                Text(
                  'Standard hours: Mon–Sat 07:00 AM–09:00 PM · Sun 08:00 AM–06:00 PM',
                  style: theme.textTheme.bodySmall,
                ),
                if (delivery?.assignedWarehouseName.isNotEmpty ??
                    false) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Assigned Hub: ${delivery!.assignedWarehouseName} (${delivery.assignedDarkStoreId})',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _cutoffCtrl,
                        enabled: !isRestricted,
                        decoration: const InputDecoration(
                          labelText: 'Dispatch Cutoff (HH:mm)',
                          hintText: '18:00',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextField(
                        controller: _prepMinsCtrl,
                        enabled: !isRestricted,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Prep Lead Time (mins)',
                          hintText: '25',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: (isRestricted || state.isSavingDelivery)
                        ? null
                        : _saveDeliverySla,
                    child: Text(
                      state.isSavingDelivery
                          ? 'Saving...'
                          : 'Save Dispatch Settings',
                    ),
                  ),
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
                  'Support, Legal & App Info',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.support_agent_rounded, color: colors.primary),
                  title: const Text('Help & Support'),
                  subtitle: const Text(
                    'Partner support helpline, FAQs & account closure policy',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => VendorHelpSupportSheet.show(context),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.description_outlined, color: colors.primary),
                  title: const Text('Terms of Partnership'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => LegalPolicySheet.show(
                    context,
                    type: LegalDocumentType.terms,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.privacy_tip_outlined, color: colors.primary),
                  title: const Text('Privacy & Data Policy'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => LegalPolicySheet.show(
                    context,
                    type: LegalDocumentType.privacy,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.info_outline_rounded, color: colors.primary),
                  title: const Text('Application Version'),
                  subtitle: Text(
                    _packageInfo != null
                        ? 'v${_packageInfo!.version} (${_packageInfo!.buildNumber}) · ${config.environment.name.toUpperCase()} · Region India (INR)'
                        : '${config.appName} · ${config.environment.name.toUpperCase()} · Region India (INR)',
                  ),
                  trailing: TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: _packageInfo?.appName ?? config.appName,
                      applicationVersion: _packageInfo?.version ?? '1.0.0',
                    ),
                    child: const Text('Licenses'),
                  ),
                ),
                if (session != null) ...<Widget>[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Vendor ID: ${session.vendorId} · Tenant: ${session.tenantId}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
            label: const Text(
              'Sign Out',
              style: TextStyle(color: AppColors.danger),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.danger),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text(
          'Sign out securely? Real-time updates, push notifications, and stored credentials on this device will be cleared.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authSessionProvider.notifier).signOut();
    }
  }
}
