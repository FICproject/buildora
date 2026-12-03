import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/models/notification_models.dart';
import '../providers/notifications_providers.dart';

class VendorNotificationDetailScreen extends ConsumerStatefulWidget {
  const VendorNotificationDetailScreen({
    super.key,
    required this.notificationId,
  });

  final String notificationId;

  @override
  ConsumerState<VendorNotificationDetailScreen> createState() =>
      _VendorNotificationDetailScreenState();
}

class _VendorNotificationDetailScreenState
    extends ConsumerState<VendorNotificationDetailScreen> {
  VendorNotificationItem? _item;
  String? _error;
  bool _isLoading = true;
  bool _isResolvingLink = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadDetail();
    });
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final fetched = await ref
          .read(notificationsRepositoryProvider)
          .fetchNotificationById(widget.notificationId);
      if (!fetched.isRead) {
        try {
          await ref
              .read(notificationsControllerProvider.notifier)
              .markAsRead(fetched.id);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _item = fetched.copyWith(isRead: true);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openReferencedModule(VendorNotificationItem item) async {
    setState(() => _isResolvingLink = true);
    try {
      final target = await ref
          .read(notificationsRepositoryProvider)
          .verifyAndResolveDeepLinkTarget(item);
      if (!mounted) return;
      if (!target.isAvailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              target.unavailableReason ??
                  'Referenced resource is no longer available.',
            ),
          ),
        );
        return;
      }
      if (target.routePath == '${RoutePaths.notifications}/${item.id}') {
        context.go(RoutePaths.dashboard);
        return;
      }
      context.push(target.routePath);
    } finally {
      if (mounted) setState(() => _isResolvingLink = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Notification Details'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadDetail,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: AppSpacing.screenPadding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.danger,
                          size: 44,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: _loadDetail,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : item == null
                  ? const SizedBox.shrink()
                  : ListView(
                      padding: AppSpacing.screenPadding,
                      children: <Widget>[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      item.category.label,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    item.severity.label,
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    _formatDate(item.createdAt),
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                item.title,
                                style: AppTextStyles.titleLarge,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                item.message,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (item.metadata.isNotEmpty) ...<Widget>[
                                const Divider(height: 24),
                                const Text(
                                  'Reference Details',
                                  style: AppTextStyles.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                ...item.metadata.entries
                                    .where((e) => e.key != 'dedupKey')
                                    .map(
                                      (e) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Row(
                                          children: <Widget>[
                                            SizedBox(
                                              width: 130,
                                              child: Text(
                                                e.key,
                                                style: AppTextStyles.caption,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                '${e.value}',
                                                style:
                                                    AppTextStyles.labelMedium,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                              ],
                              const SizedBox(height: AppSpacing.lg),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _isResolvingLink
                                      ? null
                                      : () => _openReferencedModule(item),
                                  icon: _isResolvingLink
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.open_in_new_rounded),
                                  label: const Text('Open Related Module'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }
}
