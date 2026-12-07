import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';

/// Authenticated Customer Account Dashboard & Guest Session Hub (`RouteNames.account`).
/// Synchronized with Customer Website `AccountDashboardPage.tsx`.
class CustomerAccountDashboardScreen extends ConsumerStatefulWidget {
  const CustomerAccountDashboardScreen({super.key});

  @override
  ConsumerState<CustomerAccountDashboardScreen> createState() =>
      _CustomerAccountDashboardScreenState();
}

class _CustomerAccountDashboardScreenState
    extends ConsumerState<CustomerAccountDashboardScreen> {
  bool _bootstrappedForAuth = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrapIfAuthenticated);
  }

  Future<void> _bootstrapIfAuthenticated() async {
    if (!mounted) return;
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated || _bootstrappedForAuth) return;
    _bootstrappedForAuth = true;
    await _refreshDashboardData(forceRefresh: false);
  }

  Future<void> _refreshDashboardData({bool forceRefresh = true}) async {
    if (!mounted) return;
    if (!ref.read(authFoundationProvider).isAuthenticated) return;
    await Future.wait<void>([
      ref
          .read(customerProfileProvider.notifier)
          .loadProfile(forceRefresh: forceRefresh),
      ref
          .read(walletProvider.notifier)
          .loadWallet(forceRefresh: forceRefresh),
      ref
          .read(customerOrdersProvider.notifier)
          .loadOrders(forceRefresh: forceRefresh),
      ref
          .read(wishlistProvider.notifier)
          .loadWishlist(forceRefresh: forceRefresh),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authFoundationProvider);
    ref.listen<bool>(
      authFoundationProvider.select((s) => s.isAuthenticated),
      (_, isAuth) {
        if (isAuth) {
          _bootstrappedForAuth = false;
          unawaited(_bootstrapIfAuthenticated());
        } else {
          _bootstrappedForAuth = false;
        }
      },
    );

    if (!auth.isAuthenticated) {
      return const _GuestAccountHub();
    }

    final profileState = ref.watch(customerProfileProvider);
    final walletState = ref.watch(walletProvider);
    final ordersState = ref.watch(customerOrdersProvider);
    final wishlistCount = ref.watch(wishlistCountProvider);
    final membershipState = ref.watch(membershipStatusProvider);

    final profile = profileState.profile;
    final rawName = profile?.name.trim() ?? auth.displayName?.trim() ?? '';
    final phone = (profile?.phone ?? '').trim();
    final email = (profile?.email ?? '').trim();
    final businessName = (profile?.businessName ?? '').trim();
    final gstin = (profile?.gstin ?? '').trim();
    final displayName = rawName.isNotEmpty
        ? rawName
        : (phone.isNotEmpty ? '+91 $phone' : 'Verified BUILDORA Customer');
    final avatarInitial = rawName.isNotEmpty
        ? rawName[0].toUpperCase()
        : (phone.isNotEmpty ? phone[0].toUpperCase() : 'B');

    final walletBalance = walletState.summary != null
        ? walletState.availableBalance
        : (profile?.walletBalance ?? 0);
    final orders = ordersState.orders;
    final totalOrdersCount =
        ordersState.total > orders.length ? ordersState.total : orders.length;
    final activeOrders = orders
        .where(
          (o) =>
              o.status.toUpperCase() != 'DELIVERED' &&
              o.status.toUpperCase() != 'CANCELLED',
        )
        .toList();
    final recentOrders = orders.take(3).toList();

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
          onRefresh: () => _refreshDashboardData(forceRefresh: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: ResponsiveContainer(
              maxWidth: 1080,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Welcome Header Banner
                  _WelcomeHeaderCard(
                    displayName: displayName,
                    avatarInitial: avatarInitial,
                    avatarUrl: profile?.avatarUrl ?? '',
                    phone: phone,
                    email: email,
                    businessName: businessName,
                    gstin: gstin,
                    membershipPlan: membershipState.isActive
                        ? membershipState.planName
                        : null,
                    onEditProfile: () => context.push(RouteNames.editProfile),
                    onOrderMaterials: () =>
                        context.push(RouteNames.orderMaterials),
                    onSignOut: () => _handleSignOut(context),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // 2. 4 Key Stats Grid
                  LayoutBuilder(
                    builder: (ctx, constraints) {
                      final cols = constraints.maxWidth >= 720 ? 4 : 2;
                      const gap = AppSpacing.md;
                      final cardWidth =
                          (constraints.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: _KpiStatCard(
                              key: const Key('account_kpi_wallet'),
                              label: 'Buildora Wallet',
                              value: AppConstants.formatInr(walletBalance),
                              icon: Icons.account_balance_wallet_rounded,
                              iconBg: AppColors.successBg,
                              iconColor: AppColors.actionGreen,
                              badgeLabel: 'Instant',
                              badgeBg: AppColors.successBg,
                              badgeColor: AppColors.actionGreen,
                              ctaLabel: 'Top Up & Ledger',
                              onTap: () => context.push(RouteNames.wallet),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _KpiStatCard(
                              key: const Key('account_kpi_orders'),
                              label: 'Site Orders',
                              value: '$totalOrdersCount orders',
                              icon: Icons.inventory_2_outlined,
                              iconBg: AppColors.brandBlue50,
                              iconColor: AppColors.brandBlue800,
                              badgeLabel: 'Verified',
                              badgeBg: AppColors.brandBlue50,
                              badgeColor: AppColors.brandBlue800,
                              ctaLabel: 'Orders & Rewards',
                              onTap: () => context.go(RouteNames.orders),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _KpiStatCard(
                              key: const Key('account_kpi_dispatches'),
                              label: 'Active Dispatches',
                              value: '${activeOrders.length} on road',
                              icon: Icons.local_shipping_outlined,
                              iconBg: AppColors.brandOrange50,
                              iconColor: AppColors.brandOrange600,
                              badgeLabel: activeOrders.isNotEmpty ? 'Live' : null,
                              badgeBg: AppColors.brandOrange50,
                              badgeColor: AppColors.brandOrange700,
                              ctaLabel: 'View Dispatches',
                              onTap: () => context.go(RouteNames.orders),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _KpiStatCard(
                              key: const Key('account_kpi_wishlist'),
                              label: 'Saved Materials',
                              value: '$wishlistCount items',
                              icon: Icons.favorite_border_rounded,
                              iconBg: AppColors.errorBg,
                              iconColor: AppColors.error,
                              ctaLabel: 'View Wishlist',
                              onTap: () => context.push(RouteNames.wishlist),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  // 3. Active Site Dispatch Alert Banner
                  if (activeOrders.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _ActiveDispatchBanner(
                      order: activeOrders.first,
                      onTrack: () {
                        final ord = activeOrders.first;
                        final slug = Uri.encodeComponent(
                          ord.orderNumber.isNotEmpty ? ord.orderNumber : ord.id,
                        );
                        context.push('/orders/$slug/track');
                      },
                    ),
                  ],

                  // 4. Recent Material Orders
                  const SizedBox(height: AppSpacing.lg),
                  _RecentOrdersCard(
                    orders: recentOrders,
                    totalCount: totalOrdersCount,
                    isLoading: ordersState.isLoading && !ordersState.hasInitialized,
                    onViewAll: () => context.go(RouteNames.orders),
                    onTapOrder: (ord) {
                      final slug = Uri.encodeComponent(
                        ord.orderNumber.isNotEmpty ? ord.orderNumber : ord.id,
                      );
                      context.push('/orders/$slug');
                    },
                  ),

                  // 5. Account Shortcuts Grid
                  const SizedBox(height: AppSpacing.lg),
                  LayoutBuilder(
                    builder: (ctx, constraints) {
                      final cols = constraints.maxWidth >= 720
                          ? 3
                          : (constraints.maxWidth >= 460 ? 2 : 1);
                      const gap = AppSpacing.md;
                      final cardWidth =
                          (constraints.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: _ShortcutCard(
                              key: const Key('account_card_addresses'),
                              icon: Icons.location_on_outlined,
                              iconBg: AppColors.brandOrange50,
                              iconColor: AppColors.brandOrange600,
                              title: 'Site Addresses',
                              description:
                                  'Manage delivery gates & site engineer contacts.',
                              ctaLabel: 'Manage Addresses',
                              onTap: () => context.push(RouteNames.addresses),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ShortcutCard(
                              key: const Key('account_card_support'),
                              icon: Icons.support_agent_rounded,
                              iconBg: AppColors.successBg,
                              iconColor: AppColors.actionGreen,
                              title: 'Dedicated Site Support',
                              description:
                                  'Material replacements, crane assistance & FAQs.',
                              ctaLabel: 'Open Helpdesk',
                              onTap: () => context.push(RouteNames.support),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ShortcutCard(
                              key: const Key('account_card_membership'),
                              icon: Icons.workspace_premium_outlined,
                              iconBg: AppColors.brandBlue50,
                              iconColor: AppColors.brandBlue800,
                              title: membershipState.isActive &&
                                      membershipState.planName != null
                                  ? membershipState.planName!
                                  : 'Contractor Membership',
                              description:
                                  'Priority dispatch benefits & pro trade savings.',
                              ctaLabel: 'View Membership',
                              onTap: () => context.push(RouteNames.membership),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  // 6. Quick Account Actions Row (matching Website sidebar parity)
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account & Preferences',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            ActionChip(
                              key: const Key('account_profile_link'),
                              avatar: const Icon(
                                Icons.badge_outlined,
                                size: 16,
                                color: AppColors.brandBlue900,
                              ),
                              label: const Text('My Profile'),
                              onPressed: () => context.push(RouteNames.profile),
                            ),
                            ActionChip(
                              key: const Key('account_brands_link'),
                              avatar: const Icon(
                                Icons.verified_outlined,
                                size: 16,
                                color: AppColors.brandBlue800,
                              ),
                              label: const Text('Authorized Brands'),
                              onPressed: () => context.push(RouteNames.brands),
                            ),
                            ActionChip(
                              key: const Key('account_deals_link'),
                              avatar: const Icon(
                                Icons.local_offer_outlined,
                                size: 16,
                                color: AppColors.actionGreen,
                              ),
                              label: const Text('Deals & Offers'),
                              onPressed: () => context.push(RouteNames.deals),
                            ),
                            ActionChip(
                              key: const Key('account_knowledge_hub_link'),
                              avatar: const Icon(
                                Icons.menu_book_outlined,
                                size: 16,
                                color: AppColors.brandBlue800,
                              ),
                              label: const Text('Knowledge Hub'),
                              onPressed: () =>
                                  context.push(RouteNames.knowledgeHub),
                            ),
                            ActionChip(
                              key: const Key('account_projects_link'),
                              avatar: const Icon(
                                Icons.apartment_outlined,
                                size: 16,
                                color: AppColors.brandBlue800,
                              ),
                              label: const Text('Site Projects'),
                              onPressed: () =>
                                  context.push(RouteNames.projects),
                            ),
                            ActionChip(
                              key: const Key('account_estimator_link'),
                              avatar: const Icon(
                                Icons.calculate_outlined,
                                size: 16,
                                color: AppColors.brandOrange600,
                              ),
                              label: const Text('Material Estimator'),
                              onPressed: () =>
                                  context.push(RouteNames.materialEstimator),
                            ),
                            ActionChip(
                              key: const Key('account_cost_calculator_link'),
                              avatar: const Icon(
                                Icons.architecture_outlined,
                                size: 16,
                                color: AppColors.brandOrange700,
                              ),
                              label: const Text('Cost Calculator'),
                              onPressed: () => context.push(
                                RouteNames.homeConstructionCalculator,
                              ),
                            ),
                            ActionChip(
                              key: const Key('account_about_link'),
                              avatar: const Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: AppColors.brandBlue900,
                              ),
                              label: const Text('About Buildora'),
                              onPressed: () => context.push(RouteNames.about),
                            ),
                            ActionChip(
                              key: const Key('account_notifications_link'),
                              avatar: const Icon(
                                Icons.notifications_none_rounded,
                                size: 16,
                                color: AppColors.brandBlue900,
                              ),
                              label: const Text('Notifications'),
                              onPressed: () =>
                                  context.push(RouteNames.notifications),
                            ),
                            ActionChip(
                              key: const Key('account_alert_prefs_link'),
                              avatar: const Icon(
                                Icons.tune_rounded,
                                size: 16,
                                color: AppColors.brandBlue900,
                              ),
                              label: const Text('Alert Preferences'),
                              onPressed: () => context
                                  .push(RouteNames.notificationPreferences),
                            ),
                            ActionChip(
                              key: const Key('account_settings_link'),
                              avatar: const Icon(
                                Icons.settings_outlined,
                                size: 16,
                                color: AppColors.brandBlue900,
                              ),
                              label: const Text('Settings & Privacy'),
                              onPressed: () =>
                                  context.push(RouteNames.settings),
                            ),
                          ],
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

  Future<void> _handleSignOut(BuildContext context) async {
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
    context.go(RouteNames.home);
  }
}

class _WelcomeHeaderCard extends StatelessWidget {
  final String displayName;
  final String avatarInitial;
  final String avatarUrl;
  final String phone;
  final String email;
  final String businessName;
  final String gstin;
  final String? membershipPlan;
  final VoidCallback onEditProfile;
  final VoidCallback onOrderMaterials;
  final VoidCallback onSignOut;

  const _WelcomeHeaderCard({
    required this.displayName,
    required this.avatarInitial,
    required this.avatarUrl,
    required this.phone,
    required this.email,
    required this.businessName,
    required this.gstin,
    this.membershipPlan,
    required this.onEditProfile,
    required this.onOrderMaterials,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final hasAvatar = BuildoraNetworkImage.isValidRemoteUrl(avatarUrl);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.brandBlue950,
            AppColors.brandBlue900,
            Color(0xFF0F172A),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.brandOrange500,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                    width: 2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: hasAvatar
                    ? BuildoraNetworkImage(
                        imageUrl: avatarUrl,
                        fit: BoxFit.cover,
                      )
                    : Center(
                        child: Text(
                          avatarInitial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          displayName,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                        ),
                        const StatusBadge(
                          label: 'Verified Contractor',
                          tone: StatusBadgeTone.success,
                        ),
                        if (membershipPlan != null &&
                            membershipPlan!.trim().isNotEmpty)
                          StatusBadge(
                            label: membershipPlan!,
                            tone: StatusBadgeTone.orange,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (phone.isNotEmpty) '+91 $phone' else 'Mobile verified',
                        if (email.isNotEmpty) email,
                      ].join(' • '),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12,
                      ),
                    ),
                    if (businessName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.business_outlined,
                            size: 14,
                            color: Color(0xFFFCD34D),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              gstin.isNotEmpty
                                  ? '$businessName (GSTIN: $gstin)'
                                  : businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFCD34D),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton(
                key: const Key('account_edit_profile_btn'),
                onPressed: onEditProfile,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                child: const Text(
                  'Edit Profile',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              ElevatedButton(
                key: const Key('account_order_materials_btn'),
                onPressed: onOrderMaterials,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandOrange500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                child: const Text(
                  'Order Materials',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('account_sign_out_btn'),
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded, size: 15),
                label: const Text(
                  'Sign Out',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFCA5A5),
                  side: BorderSide(
                    color: const Color(0xFFFCA5A5).withValues(alpha: 0.4),
                  ),
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String? badgeLabel;
  final Color? badgeBg;
  final Color? badgeColor;
  final String ctaLabel;
  final VoidCallback onTap;

  const _KpiStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.badgeLabel,
    this.badgeBg,
    this.badgeColor,
    required this.ctaLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.xlAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$ctaLabel →',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue800,
                    ),
                  ),
                ),
                if (badgeLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg ?? AppColors.surfaceSubtle,
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Text(
                      badgeLabel!,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: badgeColor ?? AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveDispatchBanner extends StatelessWidget {
  final CustomerOrderEntity order;
  final VoidCallback onTrack;

  const _ActiveDispatchBanner({
    required this.order,
    required this.onTrack,
  });

  @override
  Widget build(BuildContext context) {
    final driver = order.deliveryPartner?.name;
    final vehicle = order.deliveryPartner?.vehicleNumber;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.brandOrange50,
        borderRadius: AppRadius.xlAll,
        border: Border.all(
          color: AppColors.brandOrange500.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.brandOrange500,
              borderRadius: AppRadius.lgAll,
            ),
            child: const Icon(
              Icons.local_shipping_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ACTIVE SITE DISPATCH EN ROUTE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  order.estimatedDeliveryTime?.isNotEmpty == true
                      ? 'Order #${order.orderNumber} • ETA: ${order.estimatedDeliveryTime}'
                      : 'Order #${order.orderNumber} • ${order.status.replaceAll('_', ' ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textBody,
                  ),
                ),
                if ((vehicle != null && vehicle.isNotEmpty) ||
                    (driver != null && driver.isNotEmpty))
                  Text(
                    [
                      if (vehicle != null && vehicle.isNotEmpty)
                        'Vehicle: $vehicle',
                      if (driver != null && driver.isNotEmpty) 'Driver: $driver',
                    ].join(' • '),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ElevatedButton.icon(
            key: const Key('account_live_tracking_btn'),
            onPressed: onTrack,
            icon: const Icon(Icons.my_location_rounded, size: 15),
            label: const Text(
              'Track',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue900,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentOrdersCard extends StatelessWidget {
  final List<CustomerOrderEntity> orders;
  final int totalCount;
  final bool isLoading;
  final VoidCallback onViewAll;
  final ValueChanged<CustomerOrderEntity> onTapOrder;

  const _RecentOrdersCard({
    required this.orders,
    required this.totalCount,
    required this.isLoading,
    required this.onViewAll,
    required this.onTapOrder,
  });

  StatusBadgeTone _toneForStatus(String status) {
    final upper = status.toUpperCase();
    if (upper == 'DELIVERED') return StatusBadgeTone.success;
    if (upper == 'CANCELLED' || upper == 'FAILED') return StatusBadgeTone.error;
    return StatusBadgeTone.orange;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent Material Orders',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Your latest site deliveries and status.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('account_recent_orders_view_all'),
                onPressed: onViewAll,
                child: Text('View All ($totalCount) →'),
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          if (isLoading && orders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text(
                'No orders placed yet. Explore verified material categories to place your first site order.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final ord = orders[i];
                return InkWell(
                  onTap: () => onTapOrder(ord),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: AppRadius.mdAll,
                          ),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: AppColors.textBody,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order #${ord.orderNumber}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${ord.items.length} items • ${AppConstants.formatInr(ord.grandTotal)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        StatusBadge(
                          label: ord.status.replaceAll('_', ' '),
                          tone: _toneForStatus(ord.status),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.brandBlue800,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String description;
  final String ctaLabel;
  final VoidCallback onTap;

  const _ShortcutCard({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.ctaLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.xlAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: AppRadius.mdAll,
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '$ctaLabel →',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.brandBlue800,
              ),
            ),
          ],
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
                    'Sign In to Your Account',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Browse freely as a guest or sign in to manage orders, wallet & addresses.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  BuildoraPrimaryButton(
                    label: 'Login with Mobile OTP',
                    leadingIcon: Icons.smartphone_rounded,
                    onPressed: () => context.push(RouteNames.login),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraOutlinedButton(
                    label: 'Create Account',
                    onPressed: () => context.push(RouteNames.register),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    alignment: WrapAlignment.center,
                    children: [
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
