import 'package:customer_app/features/orders/data/models/order_models.dart';
import 'package:customer_app/features/orders/presentation/widgets/order_reward_summary_card.dart';
import 'package:customer_app/features/orders/presentation/widgets/order_summary_card.dart';
import 'package:customer_app/features/wallet/data/models/wallet_models.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/presentation/widgets/wallet_transaction_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 5 Mobile Wallet Reward Integration', () {
    test('parses pending and credited reward counts and REWARD transaction category',
        () {
      final summary = WalletModels.parseSummary(<String, dynamic>{
        'currentBalance': 1500,
        'availableBalance': 1500,
        'pendingBalance': 0,
        'pendingRewardPoints': 120,
        'blockedRewardPoints': 30,
        'totalCreditedRewardPoints': 250,
        'currency': 'INR',
      });

      expect(summary.availableBalance, 1500);
      expect(summary.pendingRewardPoints, 120);
      expect(summary.blockedRewardPoints, 30);
      expect(summary.totalCreditedRewardPoints, 250);

      final tx = WalletModels.parseTransaction(<String, dynamic>{
        'id': 'wtx_rew_1',
        'referenceNumber': 'WREW-123456',
        'type': 'CREDIT',
        'amount': 50,
        'currency': 'INR',
        'category': 'REWARD',
        'status': 'COMPLETED',
        'description':
            'Reward Points Credited (+50 pts) for Order #BLD-2026-1001 after 3-day verification',
        'orderId': 'BLD-2026-1001',
        'rewardPoints': 50,
        'createdAt': '2026-12-07T10:00:00.000Z',
        'balanceAfter': 1550,
      });

      expect(tx.category, WalletTransactionCategory.reward);
      expect(tx.category.displayLabel, 'Product Purchase Reward');
      expect(tx.rewardPoints, 50);
      expect(tx.orderId, 'BLD-2026-1001');
      expect(tx.isCredit, isTrue);
      expect(tx.amount, 50);
    });

    testWidgets('WalletTransactionTile renders Product Purchase Reward transaction cleanly',
        (tester) async {
      final tx = WalletModels.parseTransaction(<String, dynamic>{
        'id': 'wtx_rew_ui_1',
        'referenceNumber': 'WREW-778899',
        'type': 'CREDIT',
        'amount': 80,
        'currency': 'INR',
        'category': 'REWARD',
        'status': 'COMPLETED',
        'orderId': 'BLD-2026-2222',
        'rewardPoints': 80,
        'description': 'Reward points credited for successfully delivered products (+80 pts, Order #BLD-2026-2222).',
        'createdAt': '2026-12-07T10:00:00.000Z',
        'balanceAfter': 1580,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WalletTransactionTile(
              transaction: tx,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Product Purchase Reward'), findsOneWidget);
      expect(find.text('#BLD-2026-2222'), findsOneWidget);
      expect(find.text('+80 pts'), findsOneWidget);
      expect(find.text('CREDITED'), findsOneWidget);
      expect(find.byIcon(Icons.stars_rounded), findsOneWidget);
    });

    testWidgets('OrderSummaryCard & OrderRewardSummaryCard render 5-state order reward status cleanly',
        (tester) async {
      final orderPendingDelivery = OrderModels.parseOrder(<String, dynamic>{
        'id': 'ord-1',
        'orderNumber': 'BLD-2026-3001',
        'status': 'ORDER_PLACED',
        'paymentStatus': 'PAID',
        'paymentMethod': 'UPI',
        'createdAt': '2026-12-07T09:00:00.000Z',
        'grandTotal': 2400,
        'items': [
          {
            'productId': 'p-1',
            'name': 'UltraTech Cement 50kg',
            'quantity': 2,
            'unitPrice': 400,
            'totalAmount': 800,
            'rewardPointsPerUnit': 10,
            'totalEstimatedRewardPoints': 20,
          },
          {
            'productId': 'p-2',
            'name': 'TMT Steel Bar',
            'quantity': 1,
            'unitPrice': 1600,
            'totalAmount': 1600,
            'rewardPointsPerUnit': 5,
            'totalEstimatedRewardPoints': 5,
          },
        ],
      });

      expect(orderPendingDelivery.rewardSummary.hasRewards, isTrue);
      expect(orderPendingDelivery.rewardSummary.totalRewardPoints, 25);
      expect(orderPendingDelivery.rewardSummary.status, 'PENDING');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OrderSummaryCard(
                order: orderPendingDelivery,
                onViewDetails: () {},
                onTrackOrder: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Reward Points: 25 pts'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(
        find.text('Reward points will be credited after successful delivery.'),
        findsOneWidget,
      );
      expect(find.text('10 pts × 2 = 20 pts'), findsOneWidget);
      expect(find.text('5 pts × 1 = 5 pts'), findsOneWidget);

      final verifiedCredited = OrderModels.parseRewardSummary(<String, dynamic>{
        'hasRewards': true,
        'status': 'CREDITED',
        'statusLabel': 'Credited',
        'statusMessage': 'Your reward points have been credited to your Buildora Wallet.',
        'totalRewardPoints': 25,
        'creditedRewardPoints': 25,
        'walletCreditAmountInr': 25,
        'items': [],
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderRewardSummaryCard(
              orderNumber: 'BLD-2026-3002',
              summary: verifiedCredited,
            ),
          ),
        ),
      );
      expect(find.text('Credited'), findsOneWidget);
      expect(
        find.text('Your reward points have been credited to your Buildora Wallet.'),
        findsOneWidget,
      );
    });
  });
}
