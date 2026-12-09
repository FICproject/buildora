import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../navigation/presentation/providers/navigation_providers.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../../profile/domain/entities/customer_profile.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';

/// Customer Account Overview screen (`RouteNames.accountOverview`).
/// Displays authenticated header, 4 KPI cards, Recent Material Orders, and shortcuts.
/// Opened when the user selects "Overview" on the My Account menu tab.
class CustomerAccountOverviewScreen extends ConsumerStatefulWidget {
  const CustomerAccountOverviewScreen({super.key});

  @override
  ConsumerState<CustomerAccountOverviewScreen> createState() =>
      _CustomerAccountOverviewScreenState();
}

class _CustomerAccountOverviewScreenState
    extends ConsumerState<CustomerAccountOverviewScreen> {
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

  bool _isOrderLiveDispatch(CustomerOrderEntity order) {
    final upper = order.status.trim().toUpperCase();
    const enRouteStatuses = {
      'ASSIGNED',
      'PARTIALLY_DISPATCHED',
      'PICKED_UP',
      'DISPATCHED',
      'IN_TRANSIT',
      'OUT_FOR_DELIVERY',
    };
    if (enRouteStatuses.contains(upper)) return true;
    return order.shipments.any(
      (s) =>
          enRouteStatuses.contains(s.status.trim().toUpperCase()) ||
          (s.driverFirstName?.trim().isNotEmpty == true &&
              !isTerminalOrderStatus(order.status) &&
              ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].contains(upper)),
    );
  }

  String _formatIndianPhone(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('+')) return clean;
    if (clean.length == 10) return '+91 $clean';
    return clean;
  }

  String _sanitizedName(CustomerProfileEntity? profile, String? authName) {
    String cleanCandidate(String raw) {
      final t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (t.isEmpty) return '';
      final low = t.toLowerCase();
      if (low == 'buildora customer') return '';
      return t;
    }

    final fromProfile = cleanCandidate(profile?.name ?? '');
    if (fromProfile.isNotEmpty) return fromProfile;
    return cleanCandidate(authName ?? '');
  }

  void _openAllOrders() {
    ref.read(customerOrdersProvider.notifier).setTab(OrdersListTab.all);
    context.go(RouteNames.orders);
  }

  void _openActiveDispatches() {
    ref.read(customerOrdersProvider.notifier).setTab(OrdersListTab.active);
    context.go(RouteNames.orders);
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

    final profileState = ref.watch(customerProfileProvider);
    final walletState = ref.watch(walletProvider);
    final ordersState = ref.watch(customerOrdersProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final wishlistCount = ref.watch(wishlistCountProvider);
    final membershipState = ref.watch(membershipStatusProvider);

    final profile = profileState.profile;
    final rawName = _sanitizedName(profile, auth.displayName);
    final phone = (profile?.phone ?? '').trim();
    final email = (profile?.email ?? '').trim();
    final businessName = (profile?.businessName ?? '').trim();
    final gstin = (profile?.gstin ?? '').trim();

    final displayName = rawName.isNotEmpty ? rawName : 'BUILDORA Customer';
    final formattedPhone = _formatIndianPhone(phone);
    final avatarInitial = profile != null && rawName.isNotEmpty
        ? profile.initials
        : (rawName.isNotEmpty ? rawName[0].toUpperCase() : '');

    final isWalletLoading =
        walletState.isLoading && walletState.summary == null && profile == null;
    final hasWalletError =
        walletState.errorMessage != null &&
        walletState.summary == null &&
        profile == null;
    final walletBalance = walletState.summary != null
        ? walletState.availableBalance
        : (profile?.walletBalance ?? 0);
    final isInstantWallet = walletState.summary?.razorpayConfigured == true;

    final orders = ordersState.orders;
    final totalOrdersCount =
        ordersState.total > orders.length ? ordersState.total : orders.length;
    final activeOrders = orders
        .where(
          (o) =>
              !isTerminalOrderStatus(o.status) &&
              o.status.trim().toUpperCase() != 'FAILED',
        )
        .toList();
    final liveDispatchCount =
        activeOrders.where(_isOrderLiveDispatch).length;
    final deliveredOrdersCount = orders
        .where((o) => o.status.trim().toUpperCase() == 'DELIVERED')
        .length;
    final recentOrders = orders.take(3).toList();

    final ordersStatusBadge = !ordersState.hasInitialized
        ? null
        : (activeOrders.isNotEmpty
            ? '${activeOrders.length} active'
            : (deliveredOrdersCount > 0 ? '$deliveredOrdersCount delivered' : null));

    return Scaffold(
      key: const Key('account_overview_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Account Overview'),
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
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xxl,
            ),
            child: ResponsiveContainer(
              maxWidth: 1080,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Account Header Banner
                  if (profileState.isLoading && profile == null)
                    ShimmerBox(height: 172, borderRadius: AppRadius.xlAll)
                  else ...[
                    _OverviewHeaderCard(
                      displayName: displayName,
                      avatarInitial: avatarInitial,
                      avatarUrl: profile?.avatarUrl ?? '',
                      formattedPhone: formattedPhone,
                      isPhoneVerified: profile?.isPhoneVerified ?? false,
                      email: email,
                      businessName: businessName,
                      gstin: gstin,
                      isVerifiedContractor:
                          profile?.hasVerifiedContractorStatus ?? false,
                      membershipPlan: membershipState.isActive
                          ? membershipState.planName
                          : null,
                      onEditProfile: () => context.push(RouteNames.editProfile),
                      onOrderMaterials: () =>
                          context.push(RouteNames.productListing),
                      onSignOut: () => _handleSignOut(context),
                    ),
                    if (profileState.errorMessage != null && profile == null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: _InlineRetryNotice(
                          key: const Key('account_profile_error_banner'),
                          message: profileState.errorMessage!,
                          onRetry: () => ref
                              .read(customerProfileProvider.notifier)
                              .loadProfile(forceRefresh: true),
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.lg),

                  // 2. Four Responsive KPI Dashboard Cards (2x2 on mobile, 4-across on tablet)
                  LayoutBuilder(
                    builder: (ctx, constraints) {
                      final cols = constraints.maxWidth >= 720
                          ? 4
                          : (constraints.maxWidth >= 280 ? 2 : 1);
                      final gap = constraints.maxWidth >= 720
                          ? AppSpacing.md
                          : AppSpacing.sm + 2;
                      final cards = <Widget>[
                        _KpiStatCard(
                          key: const Key('account_kpi_wallet'),
                          label: 'Buildora Wallet',
                          value: isWalletLoading
                              ? 'Loading...'
                              : (hasWalletError
                                  ? 'Unavailable'
                                  : AppConstants.formatInr(walletBalance)),
                          icon: Icons.account_balance_wallet_rounded,
                          iconBg: AppColors.successBg,
                          iconColor: AppColors.actionGreen,
                          badgeLabel: isInstantWallet ? 'Instant' : null,
                          badgeBg: AppColors.successBg,
                          badgeColor: AppColors.actionGreen,
                          ctaLabel: 'Top Up & Ledger',
                          onTap: () => context.push(RouteNames.wallet),
                        ),
                        _KpiStatCard(
                          key: const Key('account_kpi_orders'),
                          label: 'Site Orders',
                          value: ordersState.isLoading &&
                                  !ordersState.hasInitialized
                              ? 'Loading...'
                              : (ordersState.errorMessage != null &&
                                      orders.isEmpty &&
                                      totalOrdersCount == 0
                                  ? 'Unavailable'
                                  : '$totalOrdersCount ${totalOrdersCount == 1 ? 'order' : 'orders'}'),
                          icon: Icons.inventory_2_outlined,
                          iconBg: AppColors.brandBlue50,
                          iconColor: AppColors.brandBlue800,
                          badgeLabel: ordersStatusBadge,
                          badgeBg: AppColors.brandBlue50,
                          badgeColor: AppColors.brandBlue800,
                          ctaLabel: 'Orders & Rewards',
                          onTap: _openAllOrders,
                        ),
                        _KpiStatCard(
                          key: const Key('account_kpi_dispatches'),
                          label: 'Active Dispatches',
                          value: ordersState.isLoading &&
                                  !ordersState.hasInitialized
                              ? 'Loading...'
                              : '${activeOrders.length} on road',
                          icon: Icons.local_shipping_outlined,
                          iconBg: AppColors.brandOrange50,
                          iconColor: AppColors.brandOrange600,
                          badgeLabel: liveDispatchCount > 0 ? 'Live' : null,
                          badgeBg: AppColors.brandOrange50,
                          badgeColor: AppColors.brandOrange700,
                          ctaLabel: 'View Dispatches',
                          onTap: _openActiveDispatches,
                        ),
                        _KpiStatCard(
                          key: const Key('account_kpi_wishlist'),
                          label: 'Saved Materials',
                          value: wishlistState.isLoading &&
                                  !wishlistState.hasInitialized
                              ? 'Loading...'
                              : '$wishlistCount ${wishlistCount == 1 ? 'item' : 'items'}',
                          icon: Icons.favorite_border_rounded,
                          iconBg: AppColors.errorBg,
                          iconColor: AppColors.error,
                          ctaLabel: 'View Wishlist',
                          onTap: () => context.go(RouteNames.wishlist),
                        ),
                      ];

                      if (cols == 4) {
                        return IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < cards.length; i++) ...[
                                if (i > 0) SizedBox(width: gap),
                                Expanded(child: cards[i]),
                              ],
                            ],
                          ),
                        );
                      }

                      if (cols == 1) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              if (i > 0) SizedBox(height: gap),
                              cards[i],
                            ],
                          ],
                        );
                      }

                      return Column(
                        children: [
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: cards[0]),
                                SizedBox(width: gap),
                                Expanded(child: cards[1]),
                              ],
                            ),
                          ),
                          SizedBox(height: gap),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: cards[2]),
                                SizedBox(width: gap),
                                Expanded(child: cards[3]),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  // 3. Recent Material Orders
                  const SizedBox(height: AppSpacing.lg),
                  _RecentOrdersCard(
                    orders: recentOrders,
                    totalCount: totalOrdersCount,
                    isLoading:
                        ordersState.isLoading && !ordersState.hasInitialized,
                    errorMessage: ordersState.errorMessage,
                    onRetry: () => ref
                        .read(customerOrdersProvider.notifier)
                        .loadOrders(forceRefresh: true),
                    onViewAll: _openAllOrders,
                    onExploreProducts: () =>
                        context.push(RouteNames.productListing),
                    onTapOrder: (ord) {
                      final slug = Uri.encodeComponent(
                        ord.orderNumber.isNotEmpty ? ord.orderNumber : ord.id,
                      );
                      context.push('/orders/$slug');
                    },
                  ),

                  // 4. Membership & Support Shortcuts
                  const SizedBox(height: AppSpacing.lg),
                  LayoutBuilder(
                    builder: (ctx, constraints) {
                      final cols = constraints.maxWidth >= 520 ? 2 : 1;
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
                        ],
                      );
                    },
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
    ref.read(selectedNavTabProvider.notifier).setTab(4);
    context.go(RouteNames.account);
  }
}

class _OverviewHeaderCard extends StatelessWidget {
  final String displayName;
  final String avatarInitial;
  final String avatarUrl;
  final String formattedPhone;
  final bool isPhoneVerified;
  final String email;
  final String businessName;
  final String gstin;
  final bool isVerifiedContractor;
  final String? membershipPlan;
  final VoidCallback onEditProfile;
  final VoidCallback onOrderMaterials;
  final VoidCallback onSignOut;

  const _OverviewHeaderCard({
    required this.displayName,
    required this.avatarInitial,
    required this.avatarUrl,
    required this.formattedPhone,
    required this.isPhoneVerified,
    required this.email,
    required this.businessName,
    required this.gstin,
    required this.isVerifiedContractor,
    this.membershipPlan,
    required this.onEditProfile,
    required this.onOrderMaterials,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final hasAvatar = BuildoraNetworkImage.isValidRemoteUrl(avatarUrl);
    final subtitleParts = <String>[
      if (formattedPhone.isNotEmpty)
        formattedPhone
      else if (isPhoneVerified)
        'Mobile verified',
      if (email.isNotEmpty) email,
    ];

    return Container(
      key: const Key('account_header_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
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
                width: 52,
                height: 52,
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
                        child: avatarInitial.isNotEmpty
                            ? Text(
                                avatarInitial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              )
                            : const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 26,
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
                          key: const Key('account_header_name'),
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 19,
                                  ),
                        ),
                        if (isVerifiedContractor)
                          const StatusBadge(
                            key: Key('account_verified_contractor_badge'),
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
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitleParts.join(' • '),
                        key: const Key('account_header_contact'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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
                              maxLines: 2,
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
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                key: const Key('account_edit_profile_btn'),
                onPressed: onEditProfile,
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text(
                  'Edit Profile',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
              ElevatedButton.icon(
                key: const Key('account_order_materials_btn'),
                onPressed: onOrderMaterials,
                icon: const Icon(Icons.shopping_bag_outlined, size: 15),
                label: const Text(
                  'Order Materials',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandOrange500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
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
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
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

class _InlineRetryNotice extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineRetryNotice({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 18, color: AppColors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.35,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Icon(icon, size: 15, color: iconColor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                  ),
                ),
                if (badgeLabel != null) ...[
                  const SizedBox(width: 6),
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
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: badgeColor ?? AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    ctaLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandBlue800,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 13,
                  color: AppColors.brandBlue800,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentOrdersCard extends StatelessWidget {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  final List<CustomerOrderEntity> orders;
  final int totalCount;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onViewAll;
  final VoidCallback onExploreProducts;
  final ValueChanged<CustomerOrderEntity> onTapOrder;

  const _RecentOrdersCard({
    required this.orders,
    required this.totalCount,
    required this.isLoading,
    this.errorMessage,
    required this.onRetry,
    required this.onViewAll,
    required this.onExploreProducts,
    required this.onTapOrder,
  });

  StatusBadgeTone _toneForStatus(String status) {
    final upper = status.toUpperCase();
    if (upper == 'DELIVERED') return StatusBadgeTone.success;
    if (upper == 'CANCELLED' || upper == 'FAILED' || upper == 'REJECTED') {
      return StatusBadgeTone.error;
    }
    return StatusBadgeTone.orange;
  }

  String _formatOrderDate(String rawIso) {
    final parsed = DateTime.tryParse(rawIso.trim());
    if (parsed == null) return '';
    return _dateFmt.format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('account_recent_orders_section'),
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('View All ($totalCount)'),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_rounded, size: 14),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          if (isLoading && orders.isEmpty)
            const Column(
              children: [
                ShimmerBox(height: 54),
                SizedBox(height: AppSpacing.sm),
                ShimmerBox(height: 54),
              ],
            )
          else if (errorMessage != null && orders.isEmpty)
            Container(
              key: const Key('account_recent_orders_error'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry Orders'),
                  ),
                ],
              ),
            )
          else if (orders.isEmpty)
            Padding(
              key: const Key('account_recent_orders_empty'),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Column(
                children: [
                  Text(
                    'No orders placed yet. Explore verified material categories to place your first site order.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: onExploreProducts,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Browse Materials'),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded, size: 14),
                      ],
                    ),
                  ),
                ],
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
                final itemLabel =
                    '${ord.items.length} ${ord.items.length == 1 ? 'item' : 'items'}';
                final dateLabel = _formatOrderDate(ord.createdAt);
                final metaLine = [
                  itemLabel,
                  AppConstants.formatInr(ord.grandTotal),
                  if (dateLabel.isNotEmpty) dateLabel,
                ].join(' • ');

                return InkWell(
                  key: Key('account_recent_order_${ord.orderNumber}'),
                  onTap: () => onTapOrder(ord),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm + 2,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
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
                                metaLine,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusBadge(
                                    label: ord.status.replaceAll('_', ' '),
                                    tone: _toneForStatus(ord.status),
                                  ),
                                  const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Details',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.brandBlue800,
                                        ),
                                      ),
                                      SizedBox(width: 2),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 12,
                                        color: AppColors.brandBlue800,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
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
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ctaLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue800,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 13,
                  color: AppColors.brandBlue800,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
