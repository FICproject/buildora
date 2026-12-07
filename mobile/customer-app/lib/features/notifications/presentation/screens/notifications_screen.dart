import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/notifications/customer_push_notification_service.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/notification_entities.dart';
import '../providers/notifications_providers.dart';

/// In-App Notification Centre (`RouteNames.notifications`).
/// Displays backend-persisted notifications newest-first with read/unread state,
/// category filtering, pagination, delete/clear actions, and verified route navigation.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static final DateFormat _dtFmt = DateFormat('dd MMM, hh:mm a');
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(notificationsProvider.notifier).loadInitial();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 220) {
      ref.read(notificationsProvider.notifier).loadMore();
    }
  }

  Future<void> _onTapNotification(CustomerNotificationEntity item) async {
    final isAuthenticated = ref.read(authFoundationProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push(
        '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.notifications)}',
      );
      return;
    }

    if (!item.read) {
      await ref.read(notificationsProvider.notifier).markAsRead(item.id);
    }

    if (!mounted) return;
    final resolvedRoute =
        CustomerPushNotificationService.resolveRouteFromPayload({
      'id': item.id,
      'type': item.type,
      if (item.actionUrl != null) 'actionUrl': item.actionUrl,
      ...item.metadata,
    });

    if (resolvedRoute != null && resolvedRoute != RouteNames.notifications) {
      context.push(resolvedRoute);
      return;
    }

    _showNotificationDetailSheet(item);
  }

  void _showNotificationDetailSheet(CustomerNotificationEntity item) {
    BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: item.categoryLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              StatusBadge(
                label: item.severity,
                tone: _severityTone(item.severity),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            item.message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Received ${_formatTimestamp(item.createdAt)}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
          ),
          const SizedBox(height: AppSpacing.lg),
          BuildoraPrimaryButton(
            label: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);

    return Scaffold(
      key: const Key('notifications_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Notifications'),
            if (state.unreadCount > 0) ...[
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(
                label: '${state.unreadCount} NEW',
                tone: StatusBadgeTone.orange,
              ),
            ],
          ],
        ),
        actions: [
          if (state.unreadCount > 0)
            TextButton(
              key: const Key('notifications_mark_all_read_btn'),
              onPressed: state.isMutating
                  ? null
                  : () async {
                      final ok = await notifier.markAllAsRead();
                      if (!context.mounted) return;
                      if (ok) {
                        BuildoraFeedback.showSnackbar(
                          context,
                          message: 'All notifications marked as read.',
                          tone: BuildoraFeedbackTone.success,
                        );
                      }
                    },
              child: const Text('Mark all read'),
            ),
          PopupMenuButton<String>(
            key: const Key('notifications_menu_btn'),
            onSelected: (value) async {
              if (value == 'preferences') {
                context.push(RouteNames.notificationPreferences);
              } else if (value == 'clear_read') {
                final ok = await notifier.clearRead();
                if (!context.mounted) return;
                BuildoraFeedback.showSnackbar(
                  context,
                  message: ok
                      ? 'Cleared read notifications.'
                      : (ref.read(notificationsProvider).errorMessage ??
                          'Unable to clear read notifications.'),
                  tone: ok
                      ? BuildoraFeedbackTone.info
                      : BuildoraFeedbackTone.error,
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'preferences',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tune_rounded, size: 18),
                  title: Text('Notification Preferences'),
                ),
              ),
              PopupMenuItem(
                value: 'clear_read',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.cleaning_services_outlined, size: 18),
                  title: Text('Clear Read Notifications'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _FilterBar(
              selectedCategory: state.selectedCategory,
              unreadOnly: state.unreadOnly,
              onSelectCategory: notifier.setCategoryFilter,
              onToggleUnreadOnly: notifier.setUnreadOnly,
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.brandOrange500,
                onRefresh: () => notifier.loadInitial(forceRefresh: true),
                child: _buildBody(context, state, notifier),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationsUiState state,
    NotificationsNotifier notifier,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (_, __) =>
            ShimmerBox(height: 92, borderRadius: AppRadius.lgAll),
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.loadInitial(forceRefresh: true),
      );
    }

    if (state.items.isEmpty) {
      return LayoutBuilder(
        builder: (ctx, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: BuildoraEmptyState(
              icon: Icons.notifications_none_rounded,
              title: state.unreadOnly
                  ? 'No Unread Notifications'
                  : 'You’re All Caught Up',
              subtitle: state.unreadOnly
                  ? 'Toggle off "Unread Only" to view previous order, payment, and support alerts.'
                  : 'Order dispatches, payment confirmations, membership updates, and support replies appear here.',
              actionLabel:
                  state.unreadOnly ? 'Show All Notifications' : 'Preferences',
              onAction: () {
                if (state.unreadOnly) {
                  notifier.setUnreadOnly(false);
                } else {
                  context.push(RouteNames.notificationPreferences);
                }
              },
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.separated(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
          itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            if (index >= state.items.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            final item = state.items[index];
            return BuildoraFadeIn(
              duration: BuildoraMotion.fast,
              child: _NotificationCard(
                item: item,
                formattedTime: _formatTimestamp(item.createdAt),
                onTap: () => _onTapNotification(item),
                onMarkRead:
                    item.read ? null : () => notifier.markAsRead(item.id),
                onDelete: () => notifier.deleteNotification(item.id),
              ),
            );
          },
        ),
      ),
    );
  }

  StatusBadgeTone _severityTone(String severity) {
    return switch (severity.toUpperCase()) {
      'SUCCESS' => StatusBadgeTone.success,
      'WARNING' => StatusBadgeTone.warning,
      'CRITICAL' => StatusBadgeTone.error,
      _ => StatusBadgeTone.info,
    };
  }

  String _formatTimestamp(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return _dtFmt.format(dt);
  }
}

class _FilterBar extends StatelessWidget {
  final NotificationCategoryFilter selectedCategory;
  final bool unreadOnly;
  final ValueChanged<NotificationCategoryFilter> onSelectCategory;
  final ValueChanged<bool> onToggleUnreadOnly;

  const _FilterBar({
    required this.selectedCategory,
    required this.unreadOnly,
    required this.onSelectCategory,
    required this.onToggleUnreadOnly,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceWhite,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            FilterChip(
              key: const Key('notifications_unread_only_chip'),
              label: const Text('Unread Only'),
              selected: unreadOnly,
              onSelected: onToggleUnreadOnly,
            ),
            const SizedBox(width: AppSpacing.sm),
            for (final cat in NotificationCategoryFilter.values) ...[
              ChoiceChip(
                key: Key('notif_filter_${cat.apiValue.toLowerCase()}'),
                label: Text(cat.label),
                selected: selectedCategory == cat,
                onSelected: (_) => onSelectCategory(cat),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final CustomerNotificationEntity item;
  final String formattedTime;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;
  final VoidCallback onDelete;

  const _NotificationCard({
    required this.item,
    required this.formattedTime,
    required this.onTap,
    this.onMarkRead,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, iconBg, iconColor) = switch (item.normalizedCategory) {
      'ORDER' => (
          Icons.local_shipping_outlined,
          AppColors.brandBlue50,
          AppColors.brandBlue800,
        ),
      'PAYMENT' => (
          Icons.account_balance_wallet_outlined,
          AppColors.infoBg,
          AppColors.info,
        ),
      'MEMBERSHIP' => (
          Icons.workspace_premium_outlined,
          AppColors.brandOrange50,
          AppColors.brandOrange700,
        ),
      'DEAL' => (
          Icons.local_offer_outlined,
          AppColors.warningBg,
          AppColors.warning,
        ),
      'SUPPORT' => (
          Icons.support_agent_rounded,
          AppColors.brandBlue50,
          AppColors.brandBlue900,
        ),
      _ => (
          Icons.notifications_active_outlined,
          AppColors.surfaceSubtle,
          AppColors.textSecondary,
        ),
    };

    return Dismissible(
      key: Key('notif_dismiss_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: AppRadius.lgAll,
        ),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
      ),
      onDismissed: (_) => onDelete(),
      child: Material(
        color: item.read
            ? AppColors.surfaceWhite
            : AppColors.brandBlue50.withValues(alpha: 0.45),
        borderRadius: AppRadius.lgAll,
        child: InkWell(
          key: Key('notification_card_${item.id}'),
          onTap: onTap,
          borderRadius: AppRadius.lgAll,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: AppRadius.lgAll,
              border: Border.all(
                color: item.read
                    ? AppColors.border
                    : AppColors.brandBlue500.withValues(alpha: 0.45),
                width: item.read ? 1 : 1.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.categoryLabel.toUpperCase(),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: iconColor,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                          ),
                          if (!item.read) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandOrange500,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: const Text(
                                'Unread',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            formattedTime,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                          if (!item.read) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.brandOrange500,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight:
                                  item.read ? FontWeight.w600 : FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.38,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (onMarkRead != null)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 28),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: onMarkRead,
                              child: const Text('Mark read'),
                            ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Delete notification',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: onDelete,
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
    );
  }
}
