import '../data/models/order_models.dart';

class OrderTimelineStageView {
  const OrderTimelineStageView({
    required this.key,
    required this.label,
    required this.rank,
    required this.completed,
    required this.isCurrent,
    this.timestamp,
    this.subStages = const <({String label, String? timestamp})>[],
  });

  final String key;
  final String label;
  final int rank;
  final bool completed;
  final bool isCurrent;
  final String? timestamp;
  final List<({String label, String? timestamp})> subStages;
}

/// Pure Dart business rule checks matching `FulfilmentLifecycleService`
/// and `apps/vendor-web/src/pages/orders/OrderDetailsDrawer.tsx`.
abstract final class OrderValidators {
  static const List<String> standardRejectionReasons = <String>[
    'Insufficient stock available at dispatch warehouse',
    'Item damaged during pre-dispatch inspection',
    'Unable to meet required delivery SLA',
    'Delivery address outside serviceable heavy-transport reach',
  ];

  static bool isPaymentBlocking(VendorOrderModel order) {
    return order.paymentMethod != 'COD' &&
        (order.paymentStatus == OrderPaymentStatus.pending ||
            order.paymentStatus == OrderPaymentStatus.failed);
  }

  static bool hasStockIssue(VendorOrderModel order) {
    return order.items.any((item) => item.hasStockIssue);
  }

  static String? getAcceptBlockingReason(VendorOrderModel order) {
    if (order.isTerminalNegative) {
      return order.isCancelled
          ? 'Cancelled orders cannot be accepted.'
          : 'Rejected orders cannot be accepted.';
    }
    if (order.statusBucket != OrderStatusBucket.newOrders ||
        order.stockReservationConfirmed) {
      return 'Order is already accepted or beyond acceptance stage.';
    }
    if (isPaymentBlocking(order)) {
      return 'Online payment is ${order.paymentStatus.label}. Acceptance locks until payment is confirmed.';
    }
    if (hasStockIssue(order)) {
      return 'Insufficient live stock for one or more items in this order.';
    }
    return null;
  }

  static bool canAcceptOrder(VendorOrderModel order) {
    if (order.allowedActions != null) {
      return order.allowedActions!.canAccept && !order.isTerminalNegative;
    }
    return getAcceptBlockingReason(order) == null;
  }

  static bool canRejectOrder(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    if (order.allowedActions != null) {
      return order.allowedActions!.canReject;
    }
    return order.statusBucket == OrderStatusBucket.newOrders ||
        order.statusBucket == OrderStatusBucket.accepted ||
        order.statusBucket == OrderStatusBucket.preparing ||
        order.statusBucket == OrderStatusBucket.readyForPickup;
  }

  static bool canStartPreparing(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    if (order.allowedActions != null) {
      return order.allowedActions!.canStartPreparing;
    }
    final upper = order.rawStatus.toUpperCase();
    return upper == 'VENDOR_ACCEPTED' || upper == 'ACCEPTED';
  }

  static bool canConfirmPicking(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    if (order.allowedActions != null) {
      return order.allowedActions!.canConfirmPicking;
    }
    final upper = order.rawStatus.toUpperCase();
    return upper == 'VENDOR_ACCEPTED' ||
        upper == 'ACCEPTED' ||
        upper == 'PREPARING' ||
        upper == 'PICKING_IN_PROGRESS';
  }

  static bool canConfirmPacking(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    if (order.allowedActions != null) {
      return order.allowedActions!.canConfirmPacking;
    }
    final upper = order.rawStatus.toUpperCase();
    return upper == 'VENDOR_ACCEPTED' ||
        upper == 'ACCEPTED' ||
        upper == 'PREPARING' ||
        upper == 'PICKING_IN_PROGRESS' ||
        upper == 'PROCESSING' ||
        upper == 'PACKING_IN_PROGRESS' ||
        upper == 'PACKED';
  }

  static bool canMarkReadyForPickup(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    if (order.allowedActions != null) {
      return order.allowedActions!.canMarkReadyForPickup;
    }
    final upper = order.rawStatus.toUpperCase();
    return upper == 'PREPARING' ||
        upper == 'VENDOR_ACCEPTED' ||
        upper == 'ACCEPTED' ||
        upper == 'PICKING_IN_PROGRESS' ||
        upper == 'PACKING_IN_PROGRESS' ||
        upper == 'PROCESSING' ||
        upper == 'PACKED';
  }

  static bool canMutatePickupWarehouse(VendorOrderModel order) {
    if (order.isTerminalNegative) return false;
    return order.statusBucket == OrderStatusBucket.accepted ||
        order.statusBucket == OrderStatusBucket.preparing;
  }

  static String? validatePackingWeight(double? weightKg) {
    if (weightKg == null || weightKg <= 0) {
      return 'Verified shipment weight (> 0 kg) is required for vehicle suitability.';
    }
    if (weightKg > 50000) {
      return 'Shipment weight exceeds single vehicle freight limit (50,000 kg).';
    }
    return null;
  }

  static String? validatePickingShortage({
    required int orderedQuantity,
    required int pickedQuantity,
    String? shortageReason,
  }) {
    if (pickedQuantity < 0) {
      return 'Picked quantity cannot be negative.';
    }
    if (pickedQuantity > orderedQuantity) {
      return 'Picked quantity ($pickedQuantity) cannot exceed ordered ($orderedQuantity).';
    }
    if (pickedQuantity < orderedQuantity &&
        (shortageReason ?? '').trim().length < 3) {
      return 'Shortage reason (min 3 characters) is required when picked < ordered.';
    }
    return null;
  }

  static String? validateRejectionReason(String? rawReason) {
    final trimmed = (rawReason ?? '').trim();
    if (trimmed.isEmpty) return 'Rejection reason is required.';
    if (trimmed.length < 3) {
      return 'Provide a rejection reason (minimum 3 characters).';
    }
    if (trimmed.length > 240) {
      return 'Rejection reason must be 240 characters or fewer.';
    }
    return null;
  }

  static List<OrderTimelineStageView> buildTimelineStages(
    VendorOrderModel order,
  ) {
    final currentRank = _rankForOrder(order);

    String? findTs(List<String> statuses, String? direct) {
      if (direct != null && direct.trim().isNotEmpty) return direct;
      final upper = statuses.map((s) => s.toUpperCase()).toSet();
      for (final hist in order.statusHistory) {
        if (upper.contains(hist.newStatus.toUpperCase()) &&
            (hist.timestamp ?? '').isNotEmpty) {
          return hist.timestamp;
        }
      }
      for (final tl in order.timeline) {
        if (upper.contains(tl.status.toUpperCase()) &&
            (tl.timestamp ?? '').isNotEmpty) {
          return tl.timestamp;
        }
      }
      return null;
    }

    final rawDefs = <({String key, String label, int rank, String? ts})>[
      (
        key: 'PLACED',
        label: 'Order Placed',
        rank: 1,
        ts: findTs(
          const <String>['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED'],
          order.createdAt.isNotEmpty ? order.createdAt : null,
        ),
      ),
      (
        key: 'ACCEPTED',
        label: 'Vendor Accepted',
        rank: 2,
        ts: findTs(
          const <String>['VENDOR_ACCEPTED', 'ACCEPTED', 'CONFIRMED'],
          order.acceptedAt,
        ),
      ),
      (
        key: 'PREPARING',
        label: 'Preparing / Processing',
        rank: 3,
        ts: findTs(
          const <String>[
            'PREPARING',
            'PICKING_IN_PROGRESS',
            'PACKING_IN_PROGRESS',
            'PROCESSING',
            'PACKED',
          ],
          order.preparingAt ??
              order.pickingStartedAt ??
              order.pickingCompletedAt ??
              order.packedAt,
        ),
      ),
      (
        key: 'READY',
        label: 'Ready for Pickup',
        rank: 4,
        ts: findTs(
          const <String>['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'],
          order.readyForPickupAt,
        ),
      ),
      (
        key: 'ASSIGNED',
        label: 'Delivery Partner Assigned',
        rank: 5,
        ts: order.deliveryPartner?.assignedAt,
      ),
      (
        key: 'PICKED_UP',
        label: 'Picked Up',
        rank: 6,
        ts: findTs(
          const <String>['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT'],
          order.pickedUpAt ?? order.deliveryPartner?.pickedUpAt,
        ),
      ),
      (
        key: 'OUT_FOR_DELIVERY',
        label: 'Out for Delivery',
        rank: 7,
        ts: findTs(const <String>['OUT_FOR_DELIVERY'], null),
      ),
      (
        key: 'DELIVERED',
        label: 'Delivered',
        rank: 8,
        ts: findTs(
          const <String>['DELIVERED', 'COMPLETED'],
          order.deliveredAt ?? order.deliveryPartner?.deliveredAt,
        ),
      ),
    ];

    return rawDefs.map((def) {
      final completed = !order.isTerminalNegative &&
          (def.ts != null || def.rank <= currentRank);
      final isCurrent = !order.isTerminalNegative && def.rank == currentRank;
      final subStages = def.key == 'PREPARING'
          ? <({String label, String? timestamp})>[
              if ((order.preparingAt ?? '').isNotEmpty)
                (label: 'Preparation Started', timestamp: order.preparingAt),
              if ((order.pickingCompletedAt ?? order.pickingStartedAt ?? '')
                  .isNotEmpty)
                (
                  label: 'Picking Verified',
                  timestamp: order.pickingCompletedAt ?? order.pickingStartedAt,
                ),
              if ((order.packedAt ?? '').isNotEmpty)
                (
                  label: 'Preparation Complete (Packed)',
                  timestamp: order.packedAt
                ),
            ]
          : const <({String label, String? timestamp})>[];
      return OrderTimelineStageView(
        key: def.key,
        label: def.label,
        rank: def.rank,
        completed: completed,
        isCurrent: isCurrent,
        timestamp: def.ts,
        subStages: subStages,
      );
    }).toList();
  }

  static int _rankForOrder(VendorOrderModel order) {
    if (order.statusBucket == OrderStatusBucket.readyForPickup &&
        order.deliveryPartner != null) {
      return 5;
    }
    return switch (order.statusBucket) {
      OrderStatusBucket.newOrders => 1,
      OrderStatusBucket.accepted => 2,
      OrderStatusBucket.preparing => 3,
      OrderStatusBucket.readyForPickup => 4,
      OrderStatusBucket.pickedUp => 6,
      OrderStatusBucket.outForDelivery => 7,
      OrderStatusBucket.delivered => 8,
      _ => 0,
    };
  }
}
