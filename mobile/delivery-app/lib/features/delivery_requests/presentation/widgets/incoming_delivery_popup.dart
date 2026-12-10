import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../domain/entities/delivery_request_entities.dart';
import '../providers/delivery_requests_providers.dart';
import 'reject_request_dialog.dart';
import 'request_countdown_badge.dart';

/// Listens globally inside the authenticated Delivery Partner shell for
/// incoming pending delivery requests (from Socket.IO or feed sync) and
/// presents an immediate actionable alert popup so the partner never misses a request.
class IncomingDeliveryPopupListener extends ConsumerStatefulWidget {
  final Widget child;

  const IncomingDeliveryPopupListener({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<IncomingDeliveryPopupListener> createState() =>
      _IncomingDeliveryPopupListenerState();
}

class _IncomingDeliveryPopupListenerState
    extends ConsumerState<IncomingDeliveryPopupListener> {
  final Set<String> _shownVendorOrderIds = <String>{};
  bool _isDialogOpen = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _initialized) return;
      _initialized = true;
      ref.read(deliveryRequestsControllerProvider.notifier).initialize();
    });
  }

  void _maybeShowNextPopup(DeliveryRequestsState next) {
    if (!mounted || _isDialogOpen) return;
    final pending = next.feed?.pendingRequests ?? const <DeliveryRequestEntity>[];
    if (pending.isEmpty) return;

    final now = DateTime.now();
    DeliveryRequestEntity? candidate;
    for (final item in pending) {
      if (_shownVendorOrderIds.contains(item.vendorOrderId)) continue;
      if (item.isEffectivelyExpired(now)) continue;
      candidate = item;
      break;
    }
    if (candidate == null) return;

    final selectedItem = candidate;
    _shownVendorOrderIds.add(selectedItem.vendorOrderId);
    _isDialogOpen = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _isDialogOpen = false;
        return;
      }
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dlgCtx) => _IncomingDeliveryAlertDialog(
          item: selectedItem,
          onAccept: () async {
            final ok = await ref
                .read(deliveryRequestsControllerProvider.notifier)
                .acceptRequest(selectedItem);
            if (dlgCtx.mounted) {
              Navigator.of(dlgCtx).pop();
            }
            if (ok && mounted) {
              context.goNamed(RouteNames.deliveryRequests);
            }
          },
          onReject: () async {
            final res = await RejectRequestDialog.show(
              dlgCtx,
              orderNumber: selectedItem.orderNumber,
            );
            if (!res.$1) return;
            await ref
                .read(deliveryRequestsControllerProvider.notifier)
                .rejectRequest(selectedItem, reason: res.$2);
            if (dlgCtx.mounted) {
              Navigator.of(dlgCtx).pop();
            }
          },
          onViewDetails: () {
            Navigator.of(dlgCtx).pop();
            if (mounted) {
              context.goNamed(RouteNames.deliveryRequests);
            }
          },
        ),
      );
      _isDialogOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<DeliveryRequestsState>(
      deliveryRequestsControllerProvider,
      (prev, next) => _maybeShowNextPopup(next),
    );
    return widget.child;
  }
}

class _IncomingDeliveryAlertDialog extends ConsumerWidget {
  final DeliveryRequestEntity item;
  final Future<void> Function() onAccept;
  final Future<void> Function() onReject;
  final VoidCallback onViewDetails;

  const _IncomingDeliveryAlertDialog({
    required this.item,
    required this.onAccept,
    required this.onReject,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reqState = ref.watch(deliveryRequestsControllerProvider);
    final isSubmitting = reqState.isSubmitting(item.vendorOrderId);
    final weightKg = item.packing.totalWeightKg;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: AppRadius.smAll,
            ),
            child: Icon(
              Icons.notifications_active_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'New Delivery Request',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Order #${item.orderNumber}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (item.timing.expiresAt != null)
            RequestCountdownBadge(
              expiresAtIso: item.timing.expiresAt,
              onExpired: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
                ref
                    .read(deliveryRequestsControllerProvider.notifier)
                    .refreshRequests(silent: true);
              },
            ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoLine(
            icon: Icons.storefront_rounded,
            label: 'Pickup',
            value:
                '${item.pickup.warehouseName}${item.pickup.area.isNotEmpty ? ' • ${item.pickup.area}' : ''}',
          ),
          const SizedBox(height: 8),
          _InfoLine(
            icon: Icons.location_on_rounded,
            label: 'Drop',
            value: item.delivery.area.isNotEmpty
                ? item.delivery.area
                : item.delivery.address,
          ),
          const SizedBox(height: 8),
          _InfoLine(
            icon: Icons.local_shipping_rounded,
            label: 'Load & Vehicle',
            value:
                '${weightKg != null ? '${weightKg.toStringAsFixed(1)} kg' : 'Weight TBD'} • ${item.vehicle.requiredVehicleType}',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: isSubmitting ? null : onViewDetails,
          child: const Text('Details'),
        ),
        OutlinedButton(
          onPressed: isSubmitting ? null : () { onReject(); },
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
          ),
          child: const Text('Reject'),
        ),
        FilledButton(
          onPressed: isSubmitting ? null : () { onAccept(); },
          child: isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Accept'),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style.copyWith(fontSize: 13),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
