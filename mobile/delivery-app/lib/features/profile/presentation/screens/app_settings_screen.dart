import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../widgets/legal_policy_sheet.dart';

/// Phase 13 App Settings Screen (`RoutePaths.settings`).
class AppSettingsScreen extends ConsumerStatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  ConsumerState<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends ConsumerState<AppSettingsScreen> {
  PermissionStatus? _osNotifPermission;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkOsPermission();
    });
  }

  Future<void> _checkOsPermission() async {
    try {
      final status = await Permission.notification.status;
      if (mounted) {
        setState(() => _osNotifPermission = status);
      }
    } catch (_) {
      // Unsupported on desktop/test platforms without platform channel mocks.
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final localeCode = ref.watch(localeCodeProvider);
    final versionAsync = ref.watch(packageVersionInfoProvider);
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      appBar: const AppHeader(title: 'App Settings'),
      body: SingleChildScrollView(
        child: ResponsivePadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: 'Appearance & Theme',
                      subtitle:
                          'Persisted on this device and applied immediately across all screens',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          key: const Key('settings_theme_light'),
                          label: const Text('Light (Daylight)'),
                          selected: themeMode == ThemeMode.light,
                          onSelected: (_) => ref
                              .read(themeModeProvider.notifier)
                              .setMode(ThemeMode.light),
                        ),
                        ChoiceChip(
                          key: const Key('settings_theme_dark'),
                          label: const Text('Dark (Night Cab)'),
                          selected: themeMode == ThemeMode.dark,
                          onSelected: (_) => ref
                              .read(themeModeProvider.notifier)
                              .setMode(ThemeMode.dark),
                        ),
                        ChoiceChip(
                          key: const Key('settings_theme_system'),
                          label: const Text('System Default'),
                          selected: themeMode == ThemeMode.system,
                          onSelected: (_) => ref
                              .read(themeModeProvider.notifier)
                              .setMode(ThemeMode.system),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: 'Language Preference',
                      subtitle:
                          'Only verified full app translations are offered',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.translate_rounded,
                          color: AppColors.brandBlue900),
                      title: Text(
                        localeCode == 'en'
                            ? 'English (Default · Active)'
                            : localeCode,
                        style: textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Additional regional language packs are not yet bundled.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Notifications & Permissions'),
                    const SizedBox(height: AppSpacing.sm),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.notifications_outlined,
                        color: AppColors.brandBlue900,
                      ),
                      title: const Text('Notification Preferences'),
                      subtitle: Text(
                        _osNotifPermission == PermissionStatus.denied ||
                                _osNotifPermission ==
                                    PermissionStatus.permanentlyDenied
                            ? 'OS notification permission is currently disabled. Enable it in device settings for lock-screen dispatch alerts.'
                            : 'Manage alert channels & mandatory delivery updates',
                        style: textTheme.bodySmall,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => GoRouter.maybeOf(context)
                          ?.push(RoutePaths.notificationPreferences),
                    ),
                    if (_osNotifPermission == PermissionStatus.denied ||
                        _osNotifPermission ==
                            PermissionStatus.permanentlyDenied)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const Key('settings_open_os_notif_btn'),
                          onPressed: () => openAppSettings(),
                          icon: const Icon(Icons.settings_outlined, size: 18),
                          label: const Text('Open OS App Settings'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('settings_privacy_tile'),
                      leading: const Icon(Icons.privacy_tip_outlined,
                          color: AppColors.brandBlue900),
                      title: const Text('Privacy Policy'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showPartnerLegalSheet(
                        context,
                        title: 'BUILDORA 60 Privacy Policy',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_terms_tile'),
                      leading: const Icon(Icons.description_outlined,
                          color: AppColors.brandBlue900),
                      title: const Text('Terms & Conditions'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showPartnerLegalSheet(
                        context,
                        title: 'Delivery Partner Terms & Conditions',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_licenses_tile'),
                      leading: const Icon(Icons.code_rounded,
                          color: AppColors.brandBlue900),
                      title: const Text('Open-Source Licences'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        final ver = versionAsync.asData?.value;
                        showLicensePage(
                          context: context,
                          applicationName: 'BUILDORA 60 Delivery Partner',
                          applicationVersion: ver != null
                              ? '${ver.version} (${ver.buildNumber})'
                              : null,
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_version_tile'),
                      leading: const Icon(Icons.info_outline_rounded,
                          color: AppColors.brandBlue900),
                      title: const Text('App Version'),
                      subtitle: versionAsync.when(
                        data: (v) => Text(
                            'Version ${v.version} · Build ${v.buildNumber}'),
                        loading: () => const Text('Checking build info...'),
                        error: (_, __) => Text(ref.read(appVersionProvider)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
