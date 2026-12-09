import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../navigation/presentation/providers/navigation_providers.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';

/// Account Tab (`RouteNames.account`).
/// Clean vertical My Account menu list synchronized with the Customer Website Account Menu.
class CustomerAccountDashboardScreen extends ConsumerStatefulWidget {
  const CustomerAccountDashboardScreen({super.key});

  @override
  ConsumerState<CustomerAccountDashboardScreen> createState() =>
      _CustomerAccountDashboardScreenState();
}

class _CustomerAccountDashboardScreenState
    extends ConsumerState<CustomerAccountDashboardScreen> {
  String? _bootstrappedCustomerId;

  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrapIfAuthenticated);
  }

  Future<void> _bootstrapIfAuthenticated() async {
    if (!mounted) return;
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      _bootstrappedCustomerId = null;
      return;
    }
    final activeId = auth.customerId ?? 'authenticated';
    if (_bootstrappedCustomerId == activeId) return;
    _bootstrappedCustomerId = activeId;
    await ref
        .read(customerProfileProvider.notifier)
        .loadProfile(forceRefresh: false);
  }

  String _formatIndianPhone(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('+')) return clean;
    if (clean.length == 10) return '+91 $clean';
    return clean;
  }

  bool _isSigningOut = false;

  Future<void> _handleSignOut(BuildContext context) async {
    if (_isSigningOut) return;
    _isSigningOut = true;
    try {
      final confirmed = await BuildoraFeedback.showConfirmDialog(
        context: context,
        title: 'Sign Out',
        message: 'Are you sure you want to sign out of BUILDORA 60?',
        confirmLabel: 'Sign Out',
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
      await ref.read(authFoundationProvider.notifier).logout();
      ref.read(authDraftProvider.notifier).resetAll();
      if (!context.mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Signed out successfully.',
        tone: BuildoraFeedbackTone.info,
      );
      ref.read(selectedNavTabProvider.notifier).setTab(4);
      context.go(RouteNames.account);
    } finally {
      _isSigningOut = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authFoundationProvider);
    ref.listen<String?>(
      authFoundationProvider.select(
        (s) => s.isAuthenticated ? (s.customerId ?? 'authenticated') : null,
      ),
      (_, nextCustomerKey) {
        if (nextCustomerKey != null) {
          _bootstrappedCustomerId = null;
          unawaited(_bootstrapIfAuthenticated());
        } else {
          _bootstrappedCustomerId = null;
        }
      },
    );

    if (!auth.isAuthenticated) {
      return const _GuestAccountHub();
    }

    final profileState = ref.watch(customerProfileProvider);
    final profile = profileState.profile;
    final formattedPhone = _formatIndianPhone(profile?.phone ?? '');

    return Scaffold(
      key: const Key('account_dashboard_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const BuildoraLogo(),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => context.push(RouteNames.notifications),
          ),
          IconButton(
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
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xxl,
            ),
            child: ResponsiveContainer(
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Clean "My Account" Header + Registered Mobile Number
                  Padding(
                    key: const Key('account_my_account_header'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Account',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                        ),
                        const SizedBox(height: 4),
                        if (profileState.isLoading && profile == null)
                          ShimmerBox(
                            width: 148,
                            height: 16,
                            borderRadius: AppRadius.smAll,
                          )
                        else if (formattedPhone.isNotEmpty)
                          Text(
                            formattedPhone,
                            key: const Key('account_header_phone'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          )
                        else if (profileState.errorMessage != null &&
                            profile == null)
                          Row(
                            key: const Key('account_profile_error_banner'),
                            children: [
                              const Expanded(
                                child: Text(
                                  'Unable to load registered mobile number',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(customerProfileProvider.notifier)
                                    .loadProfile(forceRefresh: true),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(0, 32),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        else
                          const Text(
                            'Registered mobile verified',
                            key: Key('account_header_phone'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // 2. Clean Vertical 8-Item Account Menu Card
                  Container(
                    key: const Key('account_navigation_menu_card'),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AccountMenuTile(
                          key: const Key('account_nav_overview'),
                          icon: Icons.dashboard_outlined,
                          label: 'Overview',
                          isActive: true,
                          onTap: () =>
                              context.push(RouteNames.accountOverview),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_profile'),
                          icon: Icons.person_outline_rounded,
                          label: 'Profile',
                          onTap: () => context.push(RouteNames.profile),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_orders'),
                          icon: Icons.inventory_2_outlined,
                          label: 'My Orders',
                          onTap: () {
                            ref
                                .read(customerOrdersProvider.notifier)
                                .setTab(OrdersListTab.all);
                            context.go(RouteNames.orders);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_addresses'),
                          icon: Icons.location_on_outlined,
                          label: 'Site Addresses',
                          onTap: () => context.push(RouteNames.addresses),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_material_estimator'),
                          icon: Icons.calculate_outlined,
                          label: 'Material Estimator',
                          onTap: () =>
                              context.push(RouteNames.materialEstimator),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key(
                              'account_nav_construction_calculator'),
                          icon: Icons.home_work_outlined,
                          label: 'Home Construction Calculator',
                          onTap: () => context
                              .push(RouteNames.homeConstructionCalculator),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_wallet'),
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Buildora Wallet',
                          onTap: () => context.push(RouteNames.wallet),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_projects'),
                          icon: Icons.folder_copy_outlined,
                          label: 'Shopping Lists',
                          onTap: () => context.push(RouteNames.projects),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _AccountMenuTile(
                          key: const Key('account_nav_support'),
                          icon: Icons.support_agent_rounded,
                          label: 'Support Desk',
                          onTap: () => context.push(RouteNames.support),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        _AccountMenuTile(
                          key: const Key('account_nav_sign_out'),
                          icon: Icons.logout_rounded,
                          label: 'Sign Out',
                          isDestructive: true,
                          onTap: () => _handleSignOut(context),
                        ),
                      ],
                    ),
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

class _AccountMenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final bool isDestructive;
  final VoidCallback onTap;

  const _AccountMenuTile({
    super.key,
    required this.icon,
    required this.label,
    this.isActive = false,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive
        ? AppColors.brandBlue900
        : (isDestructive
            ? const Color(0xFFFEF2F2)
            : AppColors.surfaceSubtle);
    final fgColor = isActive
        ? Colors.white
        : (isDestructive ? AppColors.error : AppColors.textPrimary);
    final borderColor = isActive
        ? AppColors.brandBlue900
        : (isDestructive
            ? AppColors.error.withValues(alpha: 0.22)
            : AppColors.border);

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(icon, size: 19, color: fgColor),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
                ),
                if (!isDestructive)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.9)
                        : AppColors.textMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestAccountHub extends StatelessWidget {
  const _GuestAccountHub();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('account_guest_screen_root'),
      appBar: AppBar(title: const BuildoraLogo()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ResponsiveContainer(
            maxWidth: 480,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.surfaceSubtle,
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 30,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Sign in to Your Account',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Access your orders, wallet, saved addresses and more.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  BuildoraButton(
                    key: const Key('guest_account_login_btn'),
                    label: 'Login / Sign Up with OTP',
                    variant: BuildoraButtonVariant.brandOrange,
                    leadingIcon: Icons.smartphone_rounded,
                    onPressed: () => context.push(RouteNames.login),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        key: const Key('guest_material_estimator_shortcut'),
                        avatar: const Icon(
                          Icons.calculate_outlined,
                          size: 16,
                          color: AppColors.brandBlue900,
                        ),
                        label: const Text('Material Estimator'),
                        onPressed: () =>
                            context.push(RouteNames.materialEstimator),
                      ),
                      ActionChip(
                        key: const Key(
                            'guest_construction_calculator_shortcut'),
                        avatar: const Icon(
                          Icons.home_work_outlined,
                          size: 16,
                          color: AppColors.brandOrange600,
                        ),
                        label: const Text('Construction Calculator'),
                        onPressed: () =>
                            context.push(RouteNames.homeConstructionCalculator),
                      ),
                      ActionChip(
                        key: const Key('guest_support_shortcut'),
                        avatar: const Icon(
                          Icons.support_agent_rounded,
                          size: 16,
                          color: AppColors.brandOrange600,
                        ),
                        label: const Text('Support & FAQs'),
                        onPressed: () => context.push(RouteNames.support),
                      ),
                      ActionChip(
                        key: const Key('guest_knowledge_shortcut'),
                        avatar: const Icon(
                          Icons.menu_book_outlined,
                          size: 16,
                          color: AppColors.brandBlue800,
                        ),
                        label: const Text('Knowledge Hub'),
                        onPressed: () =>
                            context.push(RouteNames.knowledgeHub),
                      ),
                    ],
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
