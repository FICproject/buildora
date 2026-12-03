import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_view.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../history/presentation/widgets/history_summary_card.dart';
import '../../domain/entities/notification_entities.dart';
import '../providers/notifications_providers.dart';

/// Phase 12 In-App Notifications Centre (`RoutePaths.notifications`).
class NotificationsCentreScreen extends ConsumerStatefulWidget {
  const NotificationsCentreScreen({super.key});

  @override
  ConsumerState<NotificationsCentreScreen> createState() =>
      _NotificationsCentreScreenState();
}

class _NotificationsCentreScreenState
    extends ConsumerState<NotificationsCentreScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  static const _readTabs = ['ALL', 'UNREAD', 'READ'];
  static const _categories = [
    ('ALL', 'All Types'),
    ('ORDER', 'Delivery'),
    ('SETTLEMENT', 'Earnings'),
    ('SUPPORT', 'Support'),
    ('VENDOR_ONBOARDING', 'KYC'),
    ('ACCOUNT', 'Account'),
    ('SYSTEM', 'System'),
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(notificationsControllerProvider.notifier).initialize();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels > 0 && pos.pixels >= pos.maxScrollExtent - 140) {
      ref.read(notificationsControllerProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onTapNotification(
    BuildContext context,
    AppNotificationEntity item,
    NotificationsController controller,
  ) async {
    if (!item.read) {
      await controller.markAsRead(item.id);
    }
    if (!context.mounted) return;
    final route = NotificationsController.resolveValidatedRoute(
      type: item.type,
      actionUrl: item.actionUrl,
      metadata: item.metadata,
    );
    if (route != null) {
      context.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);

    return AppScaffold(
      appBar: AppHeader(
        title: state.unreadCount > 0
            ? 'Notifications (${state.unreadCount})'
            : 'Notifications',
        actions: [
          IconButton(
            key: const Key('notifications_support_nav_btn'),
            tooltip: 'Support & Help',
            onPressed: () => context.push(RoutePaths.support),
            icon: const Icon(Icons.support_agent_outlined),
          ),
          IconButton(
            key: const Key('notifications_prefs_nav_btn'),
            tooltip: 'Notification Preferences',
            onPressed: () => context.push(RoutePaths.notificationPreferences),
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(
            key: const Key('notifications_refresh_btn'),
            tooltip: 'Refresh',
            onPressed: state.isRefreshing ? null : () => controller.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (!auth.isAuthenticated) {
            return const AppLoadingIndicator(
              message: 'Verifying partner session...',
            );
          }

          return Column(
            children: [
              _FilterPanel(
                searchController: _searchController,
                readStatusFilter: state.readStatusFilter,
                typeFilter: state.typeFilter,
                unreadCount: state.unreadCount,
                readCount: state.readCount,
                onSearchChanged: controller.setSearchQuery,
                onSearchSubmitted: controller.applySearchImmediately,
                onClearSearch: () {
                  _searchController.clear();
                  controller.applySearchImmediately('');
                },
                onReadFilterSelected: controller.setReadStatusFilter,
                onTypeSelected: controller.setTypeFilter,
                onMarkAllRead:
                    state.unreadCount > 0 ? controller.markAllAsRead : null,
                onClearRead: state.readCount > 0 ? controller.clearRead : null,
              ),
              Expanded(child: _buildListBody(context, state, controller)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildListBody(
    BuildContext context,
    NotificationsState state,
    NotificationsController controller,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading notifications...');
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorView(
        title: 'Unable to Load Notifications',
        message: state.errorMessage!,
        retryLabel: 'Retry',
        onRetry: () => controller.initialize(),
      );
    }

    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => controller.refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppEmptyView(
              icon: Icons.notifications_none_rounded,
              title: 'No Notifications',
              message:
                  'Delivery assignments, pickup updates, KYC decisions, and support replies will appear here.',
              actionLabel: 'Refresh',
              onAction: () => controller.refresh(),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => controller.refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount:
            state.items.length + (state.hasMore || state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Center(
              child: OutlinedButton(
                key: const Key('notifications_load_more_btn'),
                onPressed: controller.loadMore,
                child: const Text('Load More'),
              ),
            );
          }

          final item = state.items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _NotificationTile(
              item: item,
              onTap: () => _onTapNotification(context, item, controller),
              onMarkRead:
                  item.read ? null : () => controller.markAsRead(item.id),
              onDismiss: () => controller.clearSingle(item.id),
            ),
          );
        },
      ),
    );
  }
}

class _FilterPanel extends StatelessWidget {
  final TextEditingController searchController;
  final String readStatusFilter;
  final String typeFilter;
  final int unreadCount;
  final int readCount;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onReadFilterSelected;
  final ValueChanged<String> onTypeSelected;
  final VoidCallback? onMarkAllRead;
  final VoidCallback? onClearRead;

  const _FilterPanel({
    required this.searchController,
    required this.readStatusFilter,
    required this.typeFilter,
    required this.unreadCount,
    required this.readCount,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onClearSearch,
    required this.onReadFilterSelected,
    required this.onTypeSelected,
    this.onMarkAllRead,
    this.onClearRead,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('notifications_search_field'),
            controller: searchController,
            onChanged: onSearchChanged,
            onSubmitted: onSearchSubmitted,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search alerts by title, Order #, Ticket #...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: onClearSearch,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _NotificationsCentreScreenState._readTabs.map((st) {
                final selected = readStatusFilter == st;
                final label = st == 'UNREAD'
                    ? 'Unread ($unreadCount)'
                    : (st == 'READ' ? 'Read ($readCount)' : 'All');
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('notif_read_${st.toLowerCase()}'),
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => onReadFilterSelected(st),
                    selectedColor: AppColors.brandBlue900,
                    backgroundColor: AppColors.surfaceSubtle,
                    labelStyle:
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? AppColors.surfaceWhite
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _NotificationsCentreScreenState._categories.map((cat) {
                final selected = typeFilter == cat.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('notif_type_${cat.$1.toLowerCase()}'),
                    label: Text(cat.$2),
                    selected: selected,
                    onSelected: (_) => onTypeSelected(cat.$1),
                    visualDensity: VisualDensity.compact,
                    selectedColor: AppColors.brandOrange500,
                    backgroundColor: AppColors.surfaceSubtle,
                    labelStyle:
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? AppColors.surfaceWhite
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (onMarkAllRead != null || onClearRead != null) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              children: [
                if (onMarkAllRead != null)
                  TextButton.icon(
                    key: const Key('notif_mark_all_read_btn'),
                    onPressed: onMarkAllRead,
                    icon: const Icon(Icons.done_all_rounded, size: 17),
                    label: const Text('Mark All Read'),
                  ),
                if (onClearRead != null)
                  TextButton.icon(
                    key: const Key('notif_clear_read_btn'),
                    onPressed: onClearRead,
                    icon:
                        const Icon(Icons.cleaning_services_outlined, size: 16),
                    label: const Text('Clear Read'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotificationEntity item;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;
  final VoidCallback onDismiss;

  const _NotificationTile({
    required this.item,
    required this.onTap,
    this.onMarkRead,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ref = item.referenceLabel;

    return AppCard(
      key: Key('notif_card_${item.id}'),
      onTap: onTap,
      backgroundColor:
          item.read ? AppColors.surfaceWhite : AppColors.brandBlue50,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _iconForType(item.type),
                size: 20,
                color: item.read
                    ? AppColors.textSecondary
                    : AppColors.brandBlue900,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight:
                            item.read ? FontWeight.w600 : FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.message,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!item.read)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 5, left: 6),
                  decoration: const BoxDecoration(
                    color: AppColors.brandOrange500,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppStatusBadge(
                label: item.type.replaceAll('_', ' '),
                tone: item.severity.toUpperCase() == 'CRITICAL' ||
                        item.severity.toUpperCase() == 'WARNING'
                    ? AppStatusTone.warning
                    : AppStatusTone.info,
              ),
              if (ref != null)
                AppStatusBadge(label: ref, tone: AppStatusTone.neutral),
              Text(
                formatHistoryTimestamp(item.createdAt),
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          if (onMarkRead != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    key: Key('notif_mark_read_${item.id}'),
                    onPressed: onMarkRead,
                    child: const Text('Mark Read'),
                  ),
                  TextButton(
                    onPressed: onDismiss,
                    child: const Text('Archive'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData _iconForType(String type) {
    return switch (type.toUpperCase()) {
      'ORDER' => Icons.local_shipping_outlined,
      'SETTLEMENT' || 'PAYMENT' => Icons.account_balance_wallet_outlined,
      'SUPPORT' => Icons.support_agent_outlined,
      'VENDOR_ONBOARDING' || 'ACCOUNT' => Icons.verified_user_outlined,
      _ => Icons.notifications_outlined,
    };
  }
}
