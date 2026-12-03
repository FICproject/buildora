import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/notification_models.dart';
import '../providers/notifications_controller.dart';
import '../providers/notifications_providers.dart';

class VendorNotificationsScreen extends ConsumerStatefulWidget {
  const VendorNotificationsScreen({super.key});

  @override
  ConsumerState<VendorNotificationsScreen> createState() =>
      _VendorNotificationsScreenState();
}

class _VendorNotificationsScreenState
    extends ConsumerState<VendorNotificationsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(notificationsControllerProvider.notifier).initialize();
    });
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(notificationsControllerProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await onConfirm();
    }
  }

  Future<void> _onTapItem(VendorNotificationItem item) async {
    final target = await ref
        .read(notificationsControllerProvider.notifier)
        .handleNotificationTap(item);
    if (!mounted) return;
    if (!target.isAvailable) {
      return;
    }
    if (target.routePath == '${RoutePaths.notifications}/${item.id}') {
      await context.pushNamed(
        RouteNames.notificationDetail,
        pathParameters: <String, String>{'notificationId': item.id},
      );
      return;
    }
    context.push(target.routePath);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final ctrl = ref.read(notificationsControllerProvider.notifier);

    ref.listen<String?>(
      notificationsControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(next)));
          ctrl.clearFeedback();
        }
      },
    );

    final grouped = <String, List<VendorNotificationItem>>{};
    for (final item in state.items) {
      grouped
          .putIfAbsent(item.dateGroupLabel, () => <VendorNotificationItem>[])
          .add(item);
    }

    return VendorShellScaffold(
      currentRoute: RoutePaths.notifications,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Row(
          children: <Widget>[
            const Text('Notifications'),
            if (state.unreadCount > 0) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${state.unreadCount}',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notification Preferences',
            onPressed: () =>
                context.pushNamed(RouteNames.notificationPreferences),
            icon: const Icon(Icons.tune_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Inbox Actions',
            onSelected: (value) {
              if (value == 'mark_all') {
                ctrl.markAllAsRead();
              } else if (value == 'clear_read') {
                _confirmAction(
                  title: 'Clear Read Notifications',
                  message:
                      'Clear ${state.readCount} read notification(s)? Unread alerts stay in your inbox.',
                  confirmLabel: 'Clear Read',
                  onConfirm: ctrl.clearRead,
                );
              } else if (value == 'clear_all') {
                _confirmAction(
                  title: 'Clear All Notifications',
                  message:
                      'Clear all ${state.totalCount} active notifications from your inbox? Records remain safely archived.',
                  confirmLabel: 'Clear All',
                  destructive: true,
                  onConfirm: ctrl.clearAll,
                );
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'mark_all',
                enabled: state.unreadCount > 0,
                child: Text('Mark All as Read (${state.unreadCount})'),
              ),
              PopupMenuItem<String>(
                value: 'clear_read',
                enabled: state.readCount > 0,
                child: const Text('Clear Read Notifications'),
              ),
              PopupMenuItem<String>(
                value: 'clear_all',
                enabled: state.totalCount > 0,
                child: const Text('Clear All Notifications'),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ctrl.refreshFeed(),
        child: ListView(
          controller: _scrollCtrl,
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            _buildToolbar(state, ctrl),
            const SizedBox(height: AppSpacing.md),
            if (state.errorMessage != null)
              _buildErrorCard(state.errorMessage!, () => ctrl.refreshFeed()),
            if (state.isLoading && state.items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.items.isEmpty)
              _buildEmptyState(state, ctrl)
            else ...<Widget>[
              for (final entry in grouped.entries) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Text(
                    entry.key,
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                ...entry.value.map(
                  (item) => _NotificationRowCard(
                    item: item,
                    isBusy: state.busyNotificationId == item.id,
                    onTap: () => _onTapItem(item),
                    onMarkRead:
                        item.isRead ? null : () => ctrl.markAsRead(item.id),
                    onClear: () => _confirmAction(
                      title: 'Clear Notification',
                      message:
                          'Archive "${item.title}" from your active inbox?',
                      confirmLabel: 'Clear',
                      onConfirm: () => ctrl.clearOne(item.id),
                    ),
                    onViewDetails: () => context.pushNamed(
                      RouteNames.notificationDetail,
                      pathParameters: <String, String>{
                        'notificationId': item.id,
                      },
                    ),
                  ),
                ),
              ],
              if (state.isLoadingMore)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: OutlinedButton(
                      onPressed: ctrl.loadMore,
                      child: const Text('Load Older Notifications'),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(
    NotificationsState state,
    NotificationsController ctrl,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _searchCtrl,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search orders, SKUs, warehouses, or alerts...',
              isDense: true,
            ),
            onChanged: ctrl.setSearchQuery,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              for (final rf in NotificationReadFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      rf == NotificationReadFilter.unread &&
                              state.unreadCount > 0
                          ? 'Unread (${state.unreadCount})'
                          : rf == NotificationReadFilter.read &&
                                  state.readCount > 0
                              ? 'Read (${state.readCount})'
                              : rf.label,
                    ),
                    selected: state.readFilter == rf,
                    onSelected: (_) => ctrl.setReadFilter(rf),
                  ),
                ),
              const Spacer(),
              if (state.unreadCount > 0)
                TextButton(
                  onPressed: ctrl.markAllAsRead,
                  child: const Text('Mark All Read'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: NotificationCategoryFilter.values.map((cat) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(cat.label),
                    selected: state.categoryFilter == cat,
                    onSelected: (_) => ctrl.setCategoryFilter(cat),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String message, VoidCallback onRetry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.error_outline_rounded, color: AppColors.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    NotificationsState state,
    NotificationsController ctrl,
  ) {
    final filtered = state.categoryFilter != NotificationCategoryFilter.all ||
        state.readFilter != NotificationReadFilter.all ||
        state.searchQuery.trim().isNotEmpty;
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.notifications_none_rounded,
              size: 42,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              filtered ? 'No matching notifications' : 'Inbox is clear',
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              filtered
                  ? 'Try switching category or read status filters.'
                  : 'Order alerts, product approvals, stock warnings, and settlement updates appear here in real time.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (filtered) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  _searchCtrl.clear();
                  ctrl
                    ..setCategoryFilter(NotificationCategoryFilter.all)
                    ..setReadFilter(NotificationReadFilter.all)
                    ..setSearchQuery('');
                },
                child: const Text('Reset Filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationRowCard extends StatelessWidget {
  const _NotificationRowCard({
    required this.item,
    required this.isBusy,
    required this.onTap,
    required this.onClear,
    required this.onViewDetails,
    this.onMarkRead,
  });

  final VendorNotificationItem item;
  final bool isBusy;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final VoidCallback onViewDetails;
  final VoidCallback? onMarkRead;

  @override
  Widget build(BuildContext context) {
    final iconData = switch (item.category) {
      NotificationCategoryFilter.order => Icons.shopping_bag_outlined,
      NotificationCategoryFilter.product => Icons.inventory_2_outlined,
      NotificationCategoryFilter.stock => Icons.warning_amber_rounded,
      NotificationCategoryFilter.warehouse => Icons.warehouse_outlined,
      NotificationCategoryFilter.settlement =>
        Icons.account_balance_wallet_outlined,
      NotificationCategoryFilter.support => Icons.support_agent_outlined,
      NotificationCategoryFilter.announcement ||
      NotificationCategoryFilter.all =>
        Icons.campaign_outlined,
    };

    final iconColor = switch (item.severity) {
      NotificationSeverity.critical => AppColors.danger,
      NotificationSeverity.warning => AppColors.warning,
      NotificationSeverity.success => AppColors.success,
      NotificationSeverity.info => AppColors.primary,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: isBusy ? null : onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: item.isRead
                ? AppColors.surface
                : AppColors.primarySoft.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: item.isRead
                  ? AppColors.border
                  : AppColors.primary.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconData, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.category.label,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _formatTime(item.createdAt),
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textMuted,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.title,
                      style: AppTextStyles.labelLarge.copyWith(
                        fontWeight:
                            item.isRead ? FontWeight.w600 : FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: onViewDetails,
                          child: const Text('Details'),
                        ),
                        const SizedBox(width: 12),
                        if (onMarkRead != null)
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 28),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: isBusy ? null : onMarkRead,
                            child: const Text('Mark Read'),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Clear Notification',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                          onPressed: isBusy ? null : onClear,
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
    );
  }

  String _formatTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }
}
