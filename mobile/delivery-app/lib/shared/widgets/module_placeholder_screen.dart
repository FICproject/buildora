import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/router/route_paths.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_scaffold.dart';
import '../providers/core_providers.dart';
import 'buildora_delivery_logo.dart';

/// Phase 1 architectural placeholder page used by future module routes before Phases 2–13.
///
/// Clearly separates unimplemented business modules from the working technical foundation
/// (Config, Dio API Client, Secure Storage, Socket.IO, Firebase, Theme, GoRouter).
class ModulePlaceholderScreen extends ConsumerWidget {
  final String title;
  final String subtitle;
  final String phaseLabel;
  final IconData icon;
  final String? backendDependencyNote;
  final bool isPublicEntry;

  const ModulePlaceholderScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.phaseLabel,
    this.icon = Icons.construction_rounded,
    this.backendDependencyNote,
    this.isPublicEntry = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final authState = ref.watch(authSessionProvider);
    final onlineAsync = ref.watch(connectivityStreamProvider);
    final isOnline = onlineAsync.asData?.value ?? true;

    return AppScaffold(
      appBar: AppBar(
        title: const BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: AppStatusBadge(
              label: isOnline ? 'Network OK' : 'Offline',
              tone: isOnline ? AppStatusTone.success : AppStatusTone.warning,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: ResponsivePadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.brandBlue50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            icon,
                            color: AppColors.brandBlue900,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppStatusBadge(
                                label: phaseLabel,
                                tone: AppStatusTone.info,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                title,
                                style:
                                    Theme.of(context).textTheme.headlineSmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                    if (backendDependencyNote != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          backendDependencyNote!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: 'Phase 1 Technical Foundation Status',
                      subtitle: 'Initialized from AppBootstrap',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _InfoRow(label: 'Environment', value: config.env.label),
                    _InfoRow(label: 'API Base URL', value: config.apiBaseUrl),
                    _InfoRow(
                        label: 'Socket Origin',
                        value: config.socketNamespaceUrl),
                    _InfoRow(label: 'Tenant ID', value: config.tenantId),
                    _InfoRow(
                      label: 'Auth State',
                      value: authState.status.name,
                    ),
                    _InfoRow(
                      label: 'Firebase',
                      value: config.firebaseConfigured
                          ? 'Configured'
                          : 'Pending native setup',
                    ),
                  ],
                ),
              ),
              if (isPublicEntry) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Preview Onboarding Route (Phase 2)',
                  variant: AppButtonVariant.primary,
                  leadingIcon: Icons.explore_outlined,
                  onPressed: () => context.go(RoutePaths.onboarding),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Go to Login Destination (Phase 3)',
                  variant: AppButtonVariant.outlined,
                  leadingIcon: Icons.login_rounded,
                  onPressed: () => context.go(RoutePaths.login),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Test Auth Guard (/dashboard -> /login)',
                  variant: AppButtonVariant.text,
                  onPressed: () => context.go(RoutePaths.dashboard),
                ),
              ],
              if (!isPublicEntry && authState.hasActivePartnerSession) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  key: const Key('placeholder_logout_btn'),
                  label: 'Sign Out',
                  variant: AppButtonVariant.outlined,
                  leadingIcon: Icons.logout_rounded,
                  isLoading: authState.isBusy,
                  onPressed: authState.isBusy
                      ? null
                      : () => ref.read(authSessionProvider.notifier).logout(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
