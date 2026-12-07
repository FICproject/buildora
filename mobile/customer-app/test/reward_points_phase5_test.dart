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
        'createdAt': '2026-12-07T10:00:00.000Z',
        'balanceAfter': 1550,
      });

      expect(tx.category, WalletTransactionCategory.reward);
      expect(tx.category.displayLabel, 'Reward Points Credit');
      expect(tx.isCredit, isTrue);
      expect(tx.amount, 50);
    });

    testWidgets('WalletTransactionTile renders REWARD transaction cleanly',
        (tester) async {
      final tx = WalletModels.parseTransaction(<String, dynamic>{
        'id': 'wtx_rew_ui_1',
        'referenceNumber': 'WREW-778899',
        'type': 'CREDIT',
        'amount': 80,
        'currency': 'INR',
        'category': 'REWARD',
        'status': 'COMPLETED',
        'description': 'Reward Points Credited (+80 pts) for Order #BLD-2026-2222',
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

      expect(find.text('Reward Points Credit'), findsOneWidget);
      expect(find.byIcon(Icons.stars_rounded), findsOneWidget);
    });
  });
}
