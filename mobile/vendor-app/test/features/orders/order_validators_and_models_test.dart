import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/features/orders/data/models/order_models.dart';
import 'package:vendor_app/features/orders/domain/order_validators.dart';

void main() {
  group('Order models & multi-vendor parsing', () {
    test('parses multi-vendor split pricing separately from parentOrderTotal',
        () {
      final order = VendorOrderModel.fromJson(const <String, dynamic>{
        'id': 'vord-split-a',
        'orderNumber': 'BLD-9001',
        'vendorId': 'vnd-a',
        'status': 'ORDER_PLACED',
        'statusBucket': 'NEW',
        'paymentMethod': 'RAZORPAY',
        'paymentStatus': 'PAID',
        'subtotal': 5000,
        'gstAmount': 900,
        'discountAmount': 200,
        'totalAmount': 5700,
        'parentOrderTotal': 14200,
        'isMultiVendorOrder': true,
        'pickupLocation': <String, dynamic>{
          'warehouseId': 'vwh-a',
          'warehouseName': 'Peenya Hub',
          'address': 'Plot 12, Peenya',
          'pincode': '560058',
        },
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'productId': 'vp-wire',
            'name': 'FR Copper Wire',
            'sku': 'SKU-BLR-6166',
            'quantity': 3,
            'unit': 'Coil',
            'unitPrice': 1900,
            'gstRate': 18,
            'totalAmount': 5700,
            'stockCount': 50,
            'reservedStock': 3,
            'availableStock': 47,
            'stockReservationStatus': 'RESERVED',
          },
        ],
      });

      expect(order.statusBucket, OrderStatusBucket.newOrders);
      expect(order.paymentStatus, OrderPaymentStatus.paid);
      expect(order.totalAmount, 5700);
      expect(order.parentOrderTotal, 14200);
      expect(order.isMultiVendorOrder, isTrue);
      expect(order.pickupLocation.warehouseName, 'Peenya Hub');
    });
  });

  group('OrderValidators business & payment rules', () {
    test(
        'enforces payment confirmation, live stock checks, and rejection rules',
        () {
      final pendingOnlineOrder =
          VendorOrderModel.fromJson(const <String, dynamic>{
        'id': 'vo-online-pending',
        'orderNumber': 'BLD-101',
        'status': 'NEW',
        'paymentMethod': 'RAZORPAY',
        'paymentStatus': 'PENDING',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'productId': 'p1',
            'name': 'Cement',
            'quantity': 5,
            'unitPrice': 400,
            'totalAmount': 2000,
            'stockReservationStatus': 'RESERVED',
          },
        ],
      });
      expect(OrderValidators.canAcceptOrder(pendingOnlineOrder), isFalse);
      expect(
        OrderValidators.getAcceptBlockingReason(pendingOnlineOrder),
        contains('payment is Pending'),
      );

      final stockShortageOrder =
          VendorOrderModel.fromJson(const <String, dynamic>{
        'id': 'vo-short',
        'orderNumber': 'BLD-102',
        'status': 'NEW',
        'paymentMethod': 'COD',
        'paymentStatus': 'PENDING',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'productId': 'p1',
            'name': 'Cement',
            'quantity': 50,
            'unitPrice': 400,
            'totalAmount': 20000,
            'stockReservationStatus': 'INSUFFICIENT',
          },
        ],
      });
      expect(OrderValidators.canAcceptOrder(stockShortageOrder), isFalse);
      expect(
        OrderValidators.getAcceptBlockingReason(stockShortageOrder),
        contains('Insufficient live stock'),
      );

      final cancelledOrder = VendorOrderModel.fromJson(const <String, dynamic>{
        'id': 'vo-cancel',
        'orderNumber': 'BLD-103',
        'status': 'CANCELLED',
      });
      expect(OrderValidators.canAcceptOrder(cancelledOrder), isFalse);
      expect(OrderValidators.canRejectOrder(cancelledOrder), isFalse);

      expect(
          OrderValidators.validateRejectionReason('no'), contains('minimum 3'));
      expect(
        OrderValidators.validateRejectionReason('Insufficient dispatch stock'),
        isNull,
      );
    });

    test('builds timeline with only real backend timestamps', () {
      final accepted = VendorOrderModel.fromJson(const <String, dynamic>{
        'id': 'vo-acc',
        'orderNumber': 'BLD-104',
        'status': 'VENDOR_ACCEPTED',
        'createdAt': '2026-12-03T08:00:00Z',
        'acceptedAt': '2026-12-03T08:15:00Z',
      });

      final stages = OrderValidators.buildTimelineStages(accepted);
      expect(stages, hasLength(8));
      expect(stages[0].completed, isTrue);
      expect(stages[1].completed, isTrue);
      expect(stages[1].isCurrent, isTrue);
      expect(stages[1].timestamp, '2026-12-03T08:15:00Z');
      expect(stages[2].completed, isFalse);
      expect(stages[2].timestamp, isNull);
    });
  });
}
