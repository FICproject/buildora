import 'package:customer_app/features/cart/data/models/cart_models.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/presentation/widgets/cart_price_summary_card.dart';
import 'package:customer_app/features/checkout/data/models/checkout_models.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/products/data/models/product_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 4 Customer Reward Points Models & UI', () {
    test('ProductDetailModel parses product and variant rewardPointsPerUnit cleanly',
        () {
      final prod = ProductDetailModel.tryFromJson(<String, dynamic>{
        'id': 'prod-cem-1',
        'name': 'UltraTech Cement 50kg',
        'slug': 'ultratech-cement-50kg',
        'price': 390,
        'mrp': 430,
        'rewardPointsPerUnit': 10,
        'variants': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'v-single',
            'name': '1 Bag',
            'price': 390,
            'mrp': 430,
          },
          <String, dynamic>{
            'id': 'v-pallet',
            'name': '10 Bag Bundle',
            'price': 3800,
            'mrp': 4300,
            'rewardPointsPerUnit': 120,
          },
        ],
      });

      expect(prod, isNotNull);
      expect(prod!.rewardPointsPerUnit, 10);
      expect(prod.variants[0].rewardPointsPerUnit, isNull);
      expect(prod.variants[1].rewardPointsPerUnit, 120);
    });

    test('CartSummaryModel and CheckoutModels aggregate reward points correctly',
        () {
      final item = CartItemModel.tryFromJson(<String, dynamic>{
        'productId': 'prod-cem-1',
        'name': 'UltraTech Cement 50kg',
        'slug': 'ultratech-cement-50kg',
        'price': 390,
        'effectiveUnitPrice': 390,
        'quantity': 5,
        'rewardPointsPerUnit': 10,
        'maxStock': 100,
      });

      expect(item, isNotNull);
      expect(item!.rewardPointsPerUnit, 10);
      expect(item.totalEstimatedRewardPoints, 50);

      final summary = CartSummaryModel.computeFallbackSummary([item]);
      expect(summary.estimatedRewardPoints, 50);

      final checkout = CheckoutModels.fromValidateEnvelope(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'estimatedRewardPoints': 50,
          'summary': <String, dynamic>{
            'subtotal': 1950,
            'discountedSubtotal': 1950,
            'grandTotal': 1950,
            'payableAmount': 1950,
            'itemCount': 5,
            'estimatedRewardPoints': 50,
          },
          'validatedItems': <Map<String, dynamic>>[
            <String, dynamic>{
              'productId': 'prod-cem-1',
              'name': 'UltraTech Cement 50kg',
              'quantity': 5,
              'effectiveUnitPrice': 390,
              'totalAmount': 1950,
              'vendorId': 'vnd-1',
              'rewardPointsPerUnit': 10,
              'totalEstimatedRewardPoints': 50,
            },
          ],
        },
      }, CheckoutDeliverySpeed.asap60);

      expect(checkout.estimatedRewardPoints, 50);
      expect(checkout.validatedItems.single.rewardPointsPerUnit, 10);
      expect(checkout.validatedItems.single.totalEstimatedRewardPoints, 50);
    });

    testWidgets(
        'CartPriceSummaryCard hides reward points when 0 and shows banner when > 0',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CartPriceSummaryCard(
                summary: CartPriceSummary(
                  subtotal: 500,
                  discountedSubtotal: 500,
                  estimatedTotal: 500,
                  itemCount: 1,
                  estimatedRewardPoints: 0,
                ),
                hasBlockingIssues: false,
                isGuest: false,
              ),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const Key('cart_estimated_reward_points_banner')),
        findsNothing,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CartPriceSummaryCard(
                summary: CartPriceSummary(
                  subtotal: 1950,
                  discountedSubtotal: 1950,
                  estimatedTotal: 1950,
                  itemCount: 5,
                  estimatedRewardPoints: 50,
                ),
                hasBlockingIssues: false,
                isGuest: false,
              ),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const Key('cart_estimated_reward_points_banner')),
        findsOneWidget,
      );
      expect(
        find.text('Estimated Reward Points: +50 pts'),
        findsOneWidget,
      );
    });
  });
}
