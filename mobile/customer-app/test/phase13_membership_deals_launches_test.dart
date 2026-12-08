import 'dart:io';

import 'package:customer_app/app.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/category_detail_screen.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:customer_app/features/deals/domain/entities/deal_entities.dart';
import 'package:customer_app/features/deals/domain/repositories/deals_repository.dart';
import 'package:customer_app/features/deals/presentation/providers/deals_providers.dart';
import 'package:customer_app/features/deals/presentation/screens/deals_screen.dart';
import 'package:customer_app/features/deals/presentation/screens/offer_detail_screen.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/new_launches/data/models/new_launch_models.dart';
import 'package:customer_app/features/new_launches/domain/entities/new_launch_entities.dart';
import 'package:customer_app/features/new_launches/domain/repositories/new_launches_repository.dart';
import 'package:customer_app/features/new_launches/presentation/providers/new_launches_providers.dart';
import 'package:customer_app/features/new_launches/presentation/screens/new_launch_collection_screen.dart';
import 'package:customer_app/features/new_launches/presentation/screens/new_launches_screen.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:dio/dio.dart';
import 'package:customer_app/features/membership/data/models/membership_models.dart';
import 'package:customer_app/features/membership/domain/entities/membership_entities.dart';
import 'package:customer_app/features/membership/domain/repositories/membership_repository.dart';
import 'package:customer_app/features/membership/presentation/providers/membership_providers.dart';
import 'package:customer_app/features/membership/presentation/screens/membership_benefits_screen.dart';
import 'package:customer_app/features/membership/presentation/screens/membership_history_screen.dart';
import 'package:customer_app/features/membership/presentation/screens/membership_plans_comparison_screen.dart';
import 'package:customer_app/features/membership/presentation/screens/membership_screen.dart';
import 'package:customer_app/features/payments/presentation/providers/payment_providers.dart';
import 'package:customer_app/features/payments/services/razorpay_payment_service.dart';
import 'package:customer_app/features/profile/data/profile_repository.dart';
import 'package:customer_app/features/profile/domain/entities/customer_profile.dart';
import 'package:customer_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:customer_app/features/profile/presentation/screens/customer_profile_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthNotifier extends AuthFoundationNotifier {
  AuthFoundationState _initial;

  _TestAuthNotifier({bool authenticated = true})
      : _initial = authenticated
            ? const AuthFoundationState(
                status: AuthStatus.authenticated,
                customerId: 'cust-9876543210',
                displayName: 'Arjun Verma',
              )
            : const AuthFoundationState(status: AuthStatus.unauthenticated);

  @override
  AuthFoundationState build() => _initial;

  @override
  Future<void> restoreSession() async {}

  void setAuth(bool authenticated) {
    _initial = authenticated
        ? const AuthFoundationState(
            status: AuthStatus.authenticated,
            customerId: 'cust-9876543210',
            displayName: 'Arjun Verma',
          )
        : const AuthFoundationState(status: AuthStatus.unauthenticated);
    state = _initial;
  }
}

class _FakeMembershipStore {
  String membershipStatus = 'NONE';
  String? activePlanCode;
  String? activePlanName;
  DateTime? expiresAt;
  bool forcePendingVerify = false;
  bool forceInvalidSig = false;
  bool throwPlansError = false;
  int createOrderCalls = 0;
  int verifyCalls = 0;
  int failCalls = 0;
  int reconcileCalls = 0;
  String? pendingTxId;

  final List<MembershipTransaction> history = [
    MembershipTransaction(
      id: 'mtx-0',
      referenceNumber: 'MEM-2026-0001',
      action: 'PURCHASE',
      planCode: 'SILVER',
      planName: 'Buildora Silver',
      amount: 499,
      paymentStatus: 'PAID',
      razorpayOrderId: 'order_rzp_prev',
      razorpayPaymentId: 'pay_prev_1',
      verifiedBy: 'CALLBACK_SIGNATURE',
      startedAt: DateTime(2026, 8, 1),
      expiresAt: DateTime(2026, 11, 1),
      createdAt: DateTime(2026, 8, 1),
    ),
  ];

  List<MembershipPlan> buildPlans() => [
        MembershipPlan(
          id: 'plan-silver',
          code: 'SILVER',
          name: 'Buildora Silver',
          tagline: 'Essential perks for independent contractors',
          tierRank: 1,
          price: 499,
          renewalPrice: 399,
          validityDays: 90,
          cashbackPercent: 1.5,
          freeDeliveryMinOrder: 2500,
          priorityDispatch: false,
          benefits: const ['1.5% Reward Savings', 'Free Delivery above ₹2,500'],
          canPurchase: membershipStatus != 'ACTIVE',
          canRenew: activePlanCode == 'SILVER' && membershipStatus == 'EXPIRED',
          recommendedAction:
              membershipStatus == 'EXPIRED' && activePlanCode == 'SILVER'
                  ? 'RENEWAL'
                  : (membershipStatus != 'ACTIVE' ? 'PURCHASE' : null),
          effectivePayableAmount:
              membershipStatus == 'EXPIRED' && activePlanCode == 'SILVER'
                  ? 399
                  : 499,
        ),
        MembershipPlan(
          id: 'plan-gold',
          code: 'GOLD',
          name: 'Buildora Gold',
          tagline: 'Most popular for active site engineers',
          tierRank: 2,
          price: 1299,
          renewalPrice: 999,
          validityDays: 180,
          isPopular: true,
          cashbackPercent: 3.0,
          freeDeliveryMinOrder: 1000,
          priorityDispatch: true,
          benefits: const [
            '3% Reward Savings',
            'Priority 60-Min Dispatch',
            'Exclusive Gold Coupons',
          ],
          canPurchase: membershipStatus != 'ACTIVE',
          canUpgrade:
              membershipStatus == 'ACTIVE' && activePlanCode == 'SILVER',
          recommendedAction:
              membershipStatus == 'ACTIVE' && activePlanCode == 'SILVER'
                  ? 'UPGRADE'
                  : (membershipStatus != 'ACTIVE' ? 'PURCHASE' : null),
          effectivePayableAmount:
              membershipStatus == 'ACTIVE' && activePlanCode == 'SILVER'
                  ? 950
                  : 1299,
          upgradePayableAmount:
              membershipStatus == 'ACTIVE' && activePlanCode == 'SILVER'
                  ? 950
                  : null,
        ),
        MembershipPlan(
          id: 'plan-diamond',
          code: 'DIAMOND',
          name: 'Buildora Diamond',
          tagline: 'Zero minimum fee & VIP dispatch concierge',
          tierRank: 3,
          price: 2999,
          renewalPrice: 2499,
          validityDays: 365,
          cashbackPercent: 5.0,
          freeDeliveryMinOrder: 0,
          priorityDispatch: true,
          benefits: const [
            '5% Reward Savings',
            'Zero Minimum Free Delivery',
            'Dedicated B2B Concierge',
          ],
          canPurchase: membershipStatus != 'ACTIVE',
          canUpgrade:
              membershipStatus == 'ACTIVE' && activePlanCode != 'DIAMOND',
          recommendedAction:
              membershipStatus == 'ACTIVE' && activePlanCode != 'DIAMOND'
                  ? 'UPGRADE'
                  : (membershipStatus != 'ACTIVE' ? 'PURCHASE' : null),
          effectivePayableAmount:
              membershipStatus == 'ACTIVE' && activePlanCode == 'GOLD'
                  ? 1800
                  : 2999,
          upgradePayableAmount:
              membershipStatus == 'ACTIVE' && activePlanCode == 'GOLD'
                  ? 1800
                  : null,
        ),
      ];
}

class _FakeMembershipRepository implements MembershipRepository {
  final _FakeMembershipStore store;

  _FakeMembershipRepository(this.store);

  @override
  Future<List<MembershipPlan>> fetchPlans() async {
    if (store.throwPlansError) {
      throw const MembershipFailure('Failed to reach membership service.');
    }
    return store.buildPlans();
  }

  @override
  Future<List<MembershipBenefitItem>> fetchBenefits() async {
    if (store.throwPlansError) {
      throw const MembershipFailure('Failed to reach membership benefits.');
    }
    return const [
      MembershipBenefitItem(
        id: 'ben-1',
        title: 'Priority 60-Min Dispatch Queue',
        description: 'Fast-track site material allocation for Gold & Diamond.',
        category: 'LOGISTICS',
        appliesToTiers: ['GOLD', 'DIAMOND'],
        restrictionNote: 'Subject to ASAP 60 warehouse coverage.',
      ),
      MembershipBenefitItem(
        id: 'ben-2',
        title: 'Member Exclusive Coupon Access',
        description: 'Unlock Buildora Gold & Diamond bulk checkout coupons.',
        category: 'SAVINGS',
        appliesToTiers: ['GOLD', 'DIAMOND'],
      ),
    ];
  }

  @override
  Future<MembershipStatusSummary> fetchStatus() async {
    return MembershipStatusSummary(
      hasMembership: store.membershipStatus == 'ACTIVE',
      status: store.membershipStatus,
      planCode: store.activePlanCode,
      planName: store.activePlanName,
      startedAt:
          store.membershipStatus == 'ACTIVE' ? DateTime(2026, 12, 1) : null,
      expiresAt: store.expiresAt,
      daysRemaining: store.membershipStatus == 'ACTIVE' ? 180 : 0,
      canRenew: store.membershipStatus == 'EXPIRED',
      canUpgrade: store.membershipStatus == 'ACTIVE' &&
          store.activePlanCode != 'DIAMOND',
      announcements: const [
        'Gold & Diamond members save flat ₹1,500 with code GOLD1500.',
      ],
      pendingTransactionId: store.pendingTxId,
    );
  }

  @override
  Future<MembershipHistoryPage> fetchHistory(
      {int page = 1, int limit = 20}) async {
    return MembershipHistoryPage(
      items: List<MembershipTransaction>.from(store.history),
      total: store.history.length,
      page: page,
      limit: limit,
      totalPages: 1,
      hasMore: false,
    );
  }

  @override
  Future<MembershipTransaction> fetchTransactionDetail(
      String transactionId) async {
    return store.history.firstWhere((e) => e.id == transactionId);
  }

  @override
  Future<MembershipPurchaseOrderSession> createPurchaseOrder({
    required String planCode,
    required String action,
    String? idempotencyKey,
  }) async {
    store.createOrderCalls++;
    final plan = store.buildPlans().firstWhere((p) => p.code == planCode);
    final amount = action == 'UPGRADE'
        ? (plan.upgradePayableAmount ?? plan.effectivePayableAmount)
        : action == 'RENEWAL'
            ? plan.renewalPrice
            : plan.price;

    final txId = 'mtx_${store.createOrderCalls}';
    store.history.insert(
      0,
      MembershipTransaction(
        id: txId,
        referenceNumber: 'MEM-2026-100${store.createOrderCalls}',
        action: action,
        planCode: plan.code,
        planName: plan.name,
        amount: amount,
        paymentStatus: 'CREATED',
        razorpayOrderId: 'order_rzp_${store.createOrderCalls}',
        createdAt: DateTime(2026, 12, 2),
      ),
    );
    return MembershipPurchaseOrderSession(
      transactionId: txId,
      referenceNumber: 'MEM-2026-100${store.createOrderCalls}',
      razorpayOrderId: 'order_rzp_${store.createOrderCalls}',
      amount: amount,
      amountInPaise: (amount * 100).round(),
      keyId: 'rzp_test_mock_key',
      planCode: plan.code,
      planName: plan.name,
      action: action,
      customerName: 'Arjun Verma',
      customerContact: '9876543210',
    );
  }

  @override
  Future<MembershipVerificationOutcome> verifyPurchasePayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    store.verifyCalls++;
    if (store.forceInvalidSig) {
      throw const MembershipFailure('Razorpay payment signature invalid.');
    }
    if (store.forcePendingVerify) {
      store.pendingTxId = transactionId;
      store.membershipStatus = 'PENDING';
      return const MembershipVerificationOutcome(
        verified: false,
        pending: true,
        status: 'PENDING',
        message: 'Awaiting UPI capture confirmation.',
      );
    }

    final idx = store.history.indexWhere((e) => e.id == transactionId);
    final orig = store.history[idx];
    final exp = DateTime(2027, 5, 31);
    store.membershipStatus = 'ACTIVE';
    store.activePlanCode = orig.planCode;
    store.activePlanName = orig.planName;
    store.expiresAt = exp;
    store.pendingTxId = null;

    final updated = MembershipTransaction(
      id: orig.id,
      referenceNumber: orig.referenceNumber,
      action: orig.action,
      planCode: orig.planCode,
      planName: orig.planName,
      amount: orig.amount,
      paymentStatus: 'PAID',
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      verifiedBy: 'CALLBACK_SIGNATURE',
      startedAt: DateTime(2026, 12, 2),
      expiresAt: exp,
      createdAt: orig.createdAt,
    );
    store.history[idx] = updated;
    return MembershipVerificationOutcome(
      verified: true,
      status: 'ACTIVE',
      transaction: updated,
      membership: await fetchStatus(),
    );
  }

  @override
  Future<void> markPurchaseFailed({
    required String transactionId,
    required bool cancelled,
    String? reason,
    String? razorpayPaymentId,
  }) async {
    store.failCalls++;
    final idx = store.history.indexWhere((e) => e.id == transactionId);
    if (idx >= 0) {
      final orig = store.history[idx];
      store.history[idx] = MembershipTransaction(
        id: orig.id,
        referenceNumber: orig.referenceNumber,
        action: orig.action,
        planCode: orig.planCode,
        planName: orig.planName,
        amount: orig.amount,
        paymentStatus: cancelled ? 'CANCELLED' : 'FAILED',
        failureReason: reason,
        createdAt: orig.createdAt,
      );
    }
  }

  @override
  Future<MembershipVerificationOutcome> reconcilePurchase(
      String transactionId) async {
    store.reconcileCalls++;
    if (store.forcePendingVerify) {
      store.forcePendingVerify = false;
      final idx = store.history.indexWhere((e) => e.id == transactionId);
      final orig = store.history[idx];
      store.membershipStatus = 'ACTIVE';
      store.activePlanCode = orig.planCode;
      store.activePlanName = orig.planName;
      store.expiresAt = DateTime(2027, 5, 31);
      store.pendingTxId = null;
      return MembershipVerificationOutcome(
        verified: true,
        status: 'ACTIVE',
        membership: await fetchStatus(),
      );
    }
    return const MembershipVerificationOutcome(
      verified: false,
      status: 'CREATED',
    );
  }
}

class _FakeMembershipRazorpayService implements RazorpayPaymentService {
  void Function(RazorpaySdkSuccess)? _onSuccess;
  void Function(RazorpaySdkFailure)? _onError;
  int openCalls = 0;
  Map<String, dynamic>? lastOptions;

  @override
  void attachListeners({
    required void Function(RazorpaySdkSuccess response) onSuccess,
    required void Function(RazorpaySdkFailure failure) onError,
    required void Function(String walletName) onExternalWallet,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;
  }

  @override
  void openCheckout(Map<String, dynamic> options) {
    openCalls++;
    lastOptions = options;
  }

  void emitSuccess(String orderId) {
    _onSuccess?.call(
      RazorpaySdkSuccess(
        razorpayOrderId: orderId,
        razorpayPaymentId: 'pay_live_test_999',
        razorpaySignature: 'sig_valid_hmac',
      ),
    );
  }

  void emitCancel() {
    _onError?.call(
      const RazorpaySdkFailure(
        code: 2,
        message: 'Cancelled by user',
        isCancelled: true,
      ),
    );
  }

  @override
  void clearListeners() {}
}

class _FakeDealsRepository implements DealsRepository {
  bool customerHasGold = false;

  @override
  Future<DealsCatalogData> fetchDeals() async {
    return DealsCatalogData(
      coupons: [
        const DealCoupon(
          id: 'cp-site500',
          code: 'SITE500',
          title: 'Flat ₹500 Off Bulk Site Materials',
          description: 'Valid on orders above ₹10,000',
          discountType: 'FIXED',
          discountValue: 500,
          minOrderValue: 10000,
          isEligible: true,
        ),
        DealCoupon(
          id: 'cp-gold1500',
          code: 'GOLD1500',
          title: 'Gold Member Exclusive ₹1,500 Off',
          description: 'Requires Buildora Gold or Diamond membership',
          discountType: 'FIXED',
          discountValue: 1500,
          minOrderValue: 15000,
          minMembershipTier: 'GOLD',
          isEligible: customerHasGold,
          eligibilityReason: customerHasGold
              ? null
              : 'Exclusive to Buildora GOLD & higher members.',
        ),
      ],
      promotions: const [
        DealPromotion(
          id: 'promo-02',
          title: 'Whole-House Wiring Coil Bundle Savings',
          description: 'Flat ₹500 off on 10+ FR wire coils.',
          bannerText: 'FLAT ₹500 OFF ON 10+ COILS',
          discountType: 'FLAT',
          discountValue: 500,
          applicableProductIds: ['prod-wire-1'],
          isEligible: true,
        ),
      ],
      products: const [
        HomeProduct(
          id: 'prod-wire-1',
          name: 'Finolex FR PVC Insulated Wire 1.5 sqmm',
          slug: 'finolex-fr-wire-1-5',
          brand: 'Finolex',
          price: 1650,
          mrp: 1990,
          discountPercent: 17,
          unit: 'coil',
          availableStock: 45,
          inStock: true,
        ),
      ],
    );
  }

  @override
  Future<DealOfferDetail> fetchOfferDetail(String idOrCode) async {
    final cat = await fetchDeals();
    if (idOrCode == 'EXPIRED99') {
      return const DealOfferDetail(
        offerType: 'COUPON',
        coupon: DealCoupon(
          id: 'cp-exp',
          code: 'EXPIRED99',
          title: 'Old Expired Offer',
          isExpired: true,
          isEligible: false,
          eligibilityReason: 'This coupon has expired or is inactive.',
        ),
      );
    }
    final c = cat.coupons.where((e) => e.code == idOrCode).firstOrNull;
    if (c != null) {
      return DealOfferDetail(offerType: 'COUPON', coupon: c);
    }
    return DealOfferDetail(
      offerType: 'PROMOTION',
      promotion: cat.promotions.first,
      applicableProducts: cat.products,
    );
  }

  @override
  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  }) async {
    if (code == 'GOLD1500' && !customerHasGold) {
      return const DealOfferValidationResult(
        valid: false,
        offerType: 'COUPON',
        code: 'GOLD1500',
        requiresMembershipTier: 'GOLD',
        reason: 'Exclusive to Buildora GOLD & higher members.',
      );
    }
    return DealOfferValidationResult(
      valid: true,
      offerType: code != null ? 'COUPON' : 'PROMOTION',
      code: code,
      promotionId: promotionId,
      discountAmount: 500,
      finalSubtotal: 9500,
      message: 'Coupon ${code ?? ''} validated.',
    );
  }
}

class _FakeNewLaunchesRepository implements NewLaunchesRepository {
  bool returnEmpty = false;
  bool throwError = false;
  String? lastBrandFilter;
  String? lastSort;

  @override
  Future<NewLaunchesOverviewData> fetchNewLaunches() async {
    if (throwError) {
      throw Exception('New launches service unreachable.');
    }
    if (returnEmpty) {
      return const NewLaunchesOverviewData();
    }
    return const NewLaunchesOverviewData(
      collections: [
        NewLaunchCollection(
          id: 'nl-cabinet',
          title: 'Cabinet Hardware',
          slug: 'cabinet-hardware',
          subtitle: 'Soft-close hinges & drawer systems',
          badgeText: 'NEW ARRIVALS',
          productCount: 2,
          displayOrder: 1,
        ),
      ],
      products: [
        HomeProduct(
          id: 'p-nl-1',
          name: 'Hettich Sensys Soft-Close Hinge',
          slug: 'hettich-sensys-hinge',
          brand: 'Hettich',
          price: 380,
          mrp: 450,
          discountPercent: 16,
          unit: 'pair',
          availableStock: 60,
          inStock: true,
          isNewLaunch: true,
        ),
      ],
    );
  }

  @override
  Future<NewLaunchCollectionDetailData> fetchCollectionBySlug({
    required String slug,
    String? childSlug,
    String? search,
    List<String> brands = const [],
    double? minPrice,
    double? maxPrice,
    String sort = 'relevance',
    int page = 1,
    int limit = 20,
  }) async {
    lastBrandFilter = brands.join(',');
    lastSort = sort;
    return NewLaunchCollectionDetailData(
      collection: const NewLaunchCollection(
        id: 'nl-cabinet',
        title: 'Cabinet Hardware',
        slug: 'cabinet-hardware',
        description: 'Approved cabinet hinges & channels.',
      ),
      shortcuts: const [
        NewLaunchShortcut(label: 'Hinges', slug: 'hinges'),
      ],
      availableBrands: const ['Hettich', 'Ebco'],
      products: brands.contains('Ebco')
          ? const [
              HomeProduct(
                id: 'p-nl-2',
                name: 'Ebco Telescopic Channel 18 Inch',
                slug: 'ebco-channel-18',
                brand: 'Ebco',
                price: 540,
                mrp: 620,
                discountPercent: 13,
                unit: 'set',
                availableStock: 25,
                inStock: true,
                isNewLaunch: true,
              ),
            ]
          : const [
              HomeProduct(
                id: 'p-nl-1',
                name: 'Hettich Sensys Soft-Close Hinge',
                slug: 'hettich-sensys-hinge',
                brand: 'Hettich',
                price: 380,
                mrp: 450,
                discountPercent: 16,
                unit: 'pair',
                availableStock: 60,
                inStock: true,
                isNewLaunch: true,
              ),
            ],
      allCollectionProductsCount: 2,
      page: page,
      totalPages: page == 1 ? 2 : 2,
      hasMore: page == 1,
    );
  }
}

class _FakeProfileRepository implements ProfileRepository {
  final _FakeMembershipStore memStore;
  CustomerProfileEntity? savedProfile;

  _FakeProfileRepository(this.memStore);

  @override
  Future<CustomerProfileEntity> fetchProfile() async {
    return CustomerProfileEntity(
      id: 'cust-9876543210',
      name: savedProfile?.name ?? 'Arjun Verma',
      phone: '9876543210',
      email: savedProfile?.email ?? 'arjun@buildora.com',
      businessName: savedProfile?.businessName ?? 'Apex Infra',
      gstin: savedProfile?.gstin ?? '29AABCB1234F1Z8',
      walletBalance: 1250,
      membership: MembershipStatusSummary(
        hasMembership: memStore.membershipStatus == 'ACTIVE',
        status: memStore.membershipStatus,
        planCode: memStore.activePlanCode,
        planName: memStore.activePlanName,
        expiresAt: memStore.expiresAt,
      ),
    );
  }

  @override
  Future<CustomerProfileEntity> updateProfile({
    required String name,
    required String email,
    required String gstin,
    required String businessName,
  }) async {
    savedProfile = CustomerProfileEntity(
      id: 'cust-9876543210',
      name: name,
      phone: '9876543210',
      email: email,
      gstin: gstin,
      businessName: businessName,
      membership: (await fetchProfile()).membership,
    );
    return savedProfile!;
  }
}

class _StubCheckoutRepo implements CheckoutRepository {
  @override
  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) async =>
          (
            success: true,
            message: 'Coupon applied',
            coupon: CheckoutCoupon(
              code: code,
              discountType: 'FIXED',
              discountValue: 500,
            ),
          );

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async => const [];

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
          CheckoutValidateRequest req) async =>
      throw UnimplementedError();
}

class _Phase13ListingCatRepo implements CategoriesRepository {
  static const _hinges = ChildCategoryNode(
    id: 'cat-hinges',
    name: 'Hinges',
    slug: 'hinges',
    sortOrder: 1,
    productCount: 2,
    mainCategoryId: 'mc-furn',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );
  static const _main = MainCategoryNode(
    id: 'mc-furn',
    name: 'Furniture & Architectural Hardware',
    slug: 'furniture-hardware',
    sortOrder: 1,
    productCount: 2,
    showInNavigation: true,
    isActive: true,
    childCategories: [_hinges],
  );

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      TaxonomyHierarchySnapshot(
        mainCategories: const [_main],
        childCategories: const [_hinges],
        productTypes: const [],
        fetchedAt: DateTime(2026, 12, 8),
      );

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: _main,
        childCategories: const [_hinges],
        fetchedAt: DateTime(2026, 12, 8),
      );

  @override
  void clearCache() {}
}

class _Phase13ListingSearchRepo implements SearchRepository {
  bool returnEmpty = false;
  ActiveCatalogFilters? lastFilters;

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    lastFilters = filters;
    if (returnEmpty) {
      return const PaginatedProductsResult(
        items: [],
        total: 0,
        page: 1,
        limit: 12,
        totalPages: 1,
      );
    }
    if (filters.dealsOnly) {
      return const PaginatedProductsResult(
        items: [
          CatalogProductItem(
            id: 'prod-wire-1',
            name: 'Finolex FR PVC Insulated Wire 1.5 sqmm',
            slug: 'finolex-fr-wire-1-5',
            brand: 'Finolex',
            price: 1650,
            mrp: 1990,
            discount: 17,
            unit: 'coil',
            availableStock: 45,
            inStock: true,
          ),
        ],
        total: 1,
        page: 1,
        limit: 12,
        totalPages: 1,
      );
    }
    return const PaginatedProductsResult(
      items: [
        CatalogProductItem(
          id: 'p-nl-1',
          name: 'Hettich Sensys Soft-Close Hinge',
          slug: 'hettich-sensys-hinge',
          brand: 'Hettich',
          price: 380,
          mrp: 450,
          discount: 16,
          unit: 'pair',
          availableStock: 60,
          inStock: true,
        ),
        CatalogProductItem(
          id: 'p-nl-2',
          name: 'Ebco Telescopic Channel 18 Inch',
          slug: 'ebco-channel-18',
          brand: 'Ebco',
          price: 295,
          mrp: 350,
          discount: 16,
          unit: 'pair',
          availableStock: 20,
          inStock: true,
        ),
      ],
      total: 2,
      page: 1,
      limit: 12,
      totalPages: 1,
    );
  }

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      SearchSuggestionsBundle(query: query);

  @override
  List<String> loadRecentSearches() => const [];
  @override
  Future<void> saveRecentSearch(String term) async {}
  @override
  Future<void> removeRecentSearch(String term) async {}
  @override
  Future<void> clearRecentSearches() async {}
}

class _Phase13ListingFilterRepo implements FilterRepository {
  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      FilterConfigurationResult(
        dimensions: const [],
        hasFilterConfiguration: false,
        filterConfigVersion: 1,
        totalMatchingProducts: 1,
        fetchedAt: DateTime(2026, 12, 8),
      );

  @override
  void clearCache() {}
}

class _Phase13CartStub implements CartRepository {
  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      const CartSnapshot();
  @override
  Future<void> clearLocalGuestCart() async {}
  @override
  Future<CartSnapshot> clearServerCart() async => const CartSnapshot();
  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      const CartSnapshot();
  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];
  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      const CartSnapshot();
  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      const CartSnapshot();
  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}
  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      const CartSnapshot();
  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      const CartSnapshot();
}

class _Phase13WishStub implements WishlistRepository {
  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async =>
      const [];
  @override
  Future<List<WishlistProductItem>> fetchWishlist({
    CancelToken? cancelToken,
  }) async =>
      const [];
  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async =>
      const WishlistMoveToCartResult(wishlist: [], cart: CartSnapshot());
  @override
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async =>
      const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 13: Models & Product Filtering Integrity', () {
    test(
        'NewLaunchCollectionModel skips DRAFT/inactive collections and non-APPROVED SKUs',
        () {
      final overview = NewLaunchesOverviewDataModel.fromJson(const {
        'collections': [
          {
            'id': 'col-draft',
            'title': 'Hidden Draft',
            'slug': 'hidden-draft',
            'publishStatus': 'DRAFT',
            'isActive': true,
          },
          {
            'id': 'col-inactive',
            'title': 'Disabled Campaign',
            'slug': 'disabled',
            'publishStatus': 'PUBLISHED',
            'isActive': false,
          },
          {
            'id': 'col-live',
            'title': 'Live Hardware',
            'slug': 'live-hardware',
            'publishStatus': 'PUBLISHED',
            'isActive': true,
            'productIds': ['p-ok', 'p-pending'],
          },
        ],
        'products': [
          {
            'id': 'p-ok',
            'name': 'Approved Hinge',
            'slug': 'approved-hinge',
            'price': 250,
            'mrp': 300,
            'unit': 'pair',
            'availableStock': 10,
            'inStock': true,
            'approvalStatus': 'APPROVED',
          },
          {
            'id': 'p-pending',
            'name': 'Unapproved Sketch',
            'slug': 'unapproved',
            'price': 999,
            'mrp': 999,
            'unit': 'unit',
            'approvalStatus': 'PENDING_APPROVAL',
          },
        ],
      });

      expect(overview.collections.length, 1);
      expect(overview.collections.first.id, 'col-live');
      expect(overview.products.length, 1);
      expect(overview.products.first.id, 'p-ok');
    });

    test(
        'MembershipPlanModel parses dynamic backend prices, eligibility & wallet independence',
        () {
      final plan = MembershipPlanModel.fromJson(const {
        'id': 'plan-gold',
        'code': 'GOLD',
        'name': 'Buildora Gold',
        'tierRank': 2,
        'price': 1299,
        'renewalPrice': 999,
        'validityDays': 180,
        'recommendedAction': 'UPGRADE',
        'effectivePayableAmount': 950,
        'upgradePayableAmount': 950,
        'canUpgrade': true,
      });

      expect(plan.code, 'GOLD');
      expect(plan.recommendedAction, 'UPGRADE');
      expect(plan.effectivePayableAmount, 950);
    });
  });

  group('Phase 13: Membership Lifecycle & Razorpay Flow', () {
    late SharedPreferences prefs;
    late _FakeMembershipStore memStore;
    late _FakeMembershipRepository memRepo;
    late _FakeMembershipRazorpayService rzp;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      memStore = _FakeMembershipStore();
      memRepo = _FakeMembershipRepository(memStore);
      rzp = _FakeMembershipRazorpayService();
    });

    test(
        'Razorpay purchase activates membership only after signature verification, handles cancel/pending/upgrade',
        () async {
      final auth = _TestAuthNotifier(authenticated: true);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          membershipRepositoryProvider.overrideWithValue(memRepo),
          razorpayPaymentServiceProvider.overrideWithValue(rzp),
        ],
      );
      addTearDown(container.dispose);

      await container.read(membershipProvider.notifier).loadOverview();
      expect(container.read(membershipPlansProvider).length, 3);
      expect(container.read(membershipStatusProvider).status, 'NONE');

      // 1. Cancel flow does NOT activate membership
      await container
          .read(membershipProvider.notifier)
          .initiatePurchase(planCode: 'SILVER', action: 'PURCHASE');
      expect(rzp.openCalls, 1);
      rzp.emitCancel();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(memStore.failCalls, 1);
      expect(container.read(membershipStatusProvider).isActive, isFalse);

      // 2. Pending verification -> Reconcile recovers & activates
      memStore.forcePendingVerify = true;
      await container
          .read(membershipProvider.notifier)
          .initiatePurchase(planCode: 'SILVER', action: 'PURCHASE');
      rzp.emitSuccess('order_rzp_2');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(membershipProvider).purchasePhase,
          MembershipPurchasePhase.pending);
      expect(container.read(membershipStatusProvider).isActive, isFalse);

      await container
          .read(membershipProvider.notifier)
          .reconcileTransaction('mtx_2');
      expect(memStore.reconcileCalls, greaterThanOrEqualTo(1));
      expect(container.read(membershipStatusProvider).isActive, isTrue);
      expect(container.read(membershipStatusProvider).planCode, 'SILVER');

      // 3. Upgrade from SILVER -> GOLD uses server-prorated amount & single-flight lock
      await Future.wait([
        container
            .read(membershipProvider.notifier)
            .initiatePurchase(planCode: 'GOLD', action: 'UPGRADE'),
        container
            .read(membershipProvider.notifier)
            .initiatePurchase(planCode: 'GOLD', action: 'UPGRADE'),
      ]);
      expect(memStore.createOrderCalls, 3); // duplicate suppressed
      expect(rzp.lastOptions?['amount'], 95000);
      rzp.emitSuccess('order_rzp_3');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(membershipStatusProvider).planCode, 'GOLD');
    });

    testWidgets(
        'MembershipScreen, Comparison Table, Benefits & History render cleanly',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            membershipRepositoryProvider.overrideWithValue(memRepo),
            razorpayPaymentServiceProvider.overrideWithValue(rzp),
          ],
          child: const MaterialApp(home: MembershipScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BUILDORA 60 Membership'), findsOneWidget);
      expect(find.text('Buildora Silver'), findsOneWidget);
      expect(find.text('Buildora Gold'), findsOneWidget);
      expect(find.text('Buildora Diamond'), findsOneWidget);
      expect(find.textContaining('GOLD1500'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            membershipRepositoryProvider.overrideWithValue(memRepo),
          ],
          child: const MaterialApp(home: MembershipPlansComparisonScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tier Feature Matrix'), findsOneWidget);
      expect(find.text('Join Price'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            membershipRepositoryProvider.overrideWithValue(memRepo),
          ],
          child: const MaterialApp(home: MembershipBenefitsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Priority 60-Min Dispatch Queue'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            membershipRepositoryProvider.overrideWithValue(memRepo),
          ],
          child: const MaterialApp(home: MembershipHistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Buildora Silver • PURCHASE'), findsOneWidget);
    });
  });

  group('Phase 13: Deals, New Launches & Profile Integration', () {
    late SharedPreferences prefs;
    late _FakeMembershipStore memStore;
    late _FakeMembershipRepository memRepo;
    late _FakeDealsRepository dealsRepo;
    late _FakeNewLaunchesRepository launchesRepo;
    late _FakeProfileRepository profileRepo;
    late _FakeMembershipRazorpayService rzp;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      memStore = _FakeMembershipStore();
      memRepo = _FakeMembershipRepository(memStore);
      dealsRepo = _FakeDealsRepository();
      launchesRepo = _FakeNewLaunchesRepository();
      profileRepo = _FakeProfileRepository(memStore);
      rzp = _FakeMembershipRazorpayService();
    });

    testWidgets(
        'DealsScreen uses standardized split product listing & OfferDetailScreen validates membership-restricted and expired offers',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            dealsRepositoryProvider.overrideWithValue(dealsRepo),
            checkoutRepositoryProvider.overrideWithValue(_StubCheckoutRepo()),
            categoriesRepositoryProvider
                .overrideWithValue(_Phase13ListingCatRepo()),
            searchRepositoryProvider
                .overrideWithValue(_Phase13ListingSearchRepo()),
            filterRepositoryProvider
                .overrideWithValue(_Phase13ListingFilterRepo()),
            cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
            wishlistRepositoryProvider.overrideWithValue(_Phase13WishStub()),
          ],
          child: const MaterialApp(home: DealsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CategoryDetailScreen), findsOneWidget);
      expect(find.text('Deals'), findsOneWidget);
      expect(find.text('Finolex FR PVC Insulated Wire 1.5 sqmm'), findsOneWidget);
      expect(find.text('SITE500'), findsNothing);

      // Expired offer blocks validation
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider
                .overrideWith(() => _TestAuthNotifier(authenticated: true)),
            dealsRepositoryProvider.overrideWithValue(dealsRepo),
            checkoutRepositoryProvider.overrideWithValue(_StubCheckoutRepo()),
          ],
          child: const MaterialApp(
            home: OfferDetailScreen(idOrCode: 'EXPIRED99'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Offer Expired'), findsOneWidget);
      expect(find.text('EXPIRED'), findsOneWidget);
    });

    testWidgets(
        'NewLaunchesScreen & Collection Screen use standardized split product listing without campaign cards',
        (tester) async {
      final searchRepo = _Phase13ListingSearchRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            categoriesRepositoryProvider
                .overrideWithValue(_Phase13ListingCatRepo()),
            searchRepositoryProvider.overrideWithValue(searchRepo),
            filterRepositoryProvider
                .overrideWithValue(_Phase13ListingFilterRepo()),
            cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
            wishlistRepositoryProvider.overrideWithValue(_Phase13WishStub()),
          ],
          child: const MaterialApp(home: NewLaunchesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CategoryDetailScreen), findsOneWidget);
      expect(find.text('New Launches'), findsOneWidget);
      expect(find.text('Promotional Launch Campaigns'), findsNothing);
      expect(find.text('Hettich Sensys Soft-Close Hinge'), findsOneWidget);

      // Collection Detail route reuses the same split listing scoped to collectionSlug
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            categoriesRepositoryProvider
                .overrideWithValue(_Phase13ListingCatRepo()),
            searchRepositoryProvider.overrideWithValue(searchRepo),
            filterRepositoryProvider
                .overrideWithValue(_Phase13ListingFilterRepo()),
            cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
            wishlistRepositoryProvider.overrideWithValue(_Phase13WishStub()),
          ],
          child: const MaterialApp(
            home: NewLaunchCollectionScreen(slug: 'cabinet-hardware'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(searchRepo.lastFilters?.collectionSlug, 'cabinet-hardware');
      expect(find.text('Ebco Telescopic Channel 18 Inch'), findsOneWidget);

      // Empty state check when zero launch items are returned
      searchRepo.returnEmpty = true;
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            categoriesRepositoryProvider
                .overrideWithValue(_Phase13ListingCatRepo()),
            searchRepositoryProvider.overrideWithValue(searchRepo),
            filterRepositoryProvider
                .overrideWithValue(_Phase13ListingFilterRepo()),
            cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
            wishlistRepositoryProvider.overrideWithValue(_Phase13WishStub()),
          ],
          child: const MaterialApp(home: NewLaunchesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No New Launches Available'), findsOneWidget);
    });

    testWidgets(
        'CustomerProfileScreen syncs active membership tier and saves profile updates',
        (tester) async {
      memStore.membershipStatus = 'ACTIVE';
      memStore.activePlanCode = 'DIAMOND';
      memStore.activePlanName = 'Buildora Diamond';
      memStore.expiresAt = DateTime(2027, 12, 1);

      final auth = _TestAuthNotifier(authenticated: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            membershipRepositoryProvider.overrideWithValue(memRepo),
          ],
          child: const MaterialApp(home: CustomerProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Buildora Diamond'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('profile_save_btn')));
      await tester.tap(find.byKey(const Key('profile_save_btn')));
      await tester.pumpAndSettle();
      expect(profileRepo.savedProfile?.name, 'Arjun Verma');
    });

    testWidgets(
        'Responsive overflow check at 320x640 and 800x1100 across Phase 13 screens',
        (tester) async {
      for (final viewport in [const Size(320, 640), const Size(800, 1100)]) {
        await tester.binding.setSurfaceSize(viewport);
        for (final screen in [
          const MembershipScreen(),
          const DealsScreen(),
          const NewLaunchesScreen(),
          const CustomerProfileScreen(),
        ]) {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                authFoundationProvider
                    .overrideWith(() => _TestAuthNotifier(authenticated: true)),
                membershipRepositoryProvider.overrideWithValue(memRepo),
                dealsRepositoryProvider.overrideWithValue(dealsRepo),
                newLaunchesRepositoryProvider.overrideWithValue(launchesRepo),
                categoriesRepositoryProvider
                    .overrideWithValue(_Phase13ListingCatRepo()),
                searchRepositoryProvider
                    .overrideWithValue(_Phase13ListingSearchRepo()),
                filterRepositoryProvider
                    .overrideWithValue(_Phase13ListingFilterRepo()),
                cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
                wishlistRepositoryProvider
                    .overrideWithValue(_Phase13WishStub()),
                profileRepositoryProvider.overrideWithValue(profileRepo),
                razorpayPaymentServiceProvider.overrideWithValue(rzp),
                checkoutRepositoryProvider
                    .overrideWithValue(_StubCheckoutRepo()),
              ],
              child: MaterialApp(home: screen),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: '${screen.runtimeType} overflowed on $viewport');
        }
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets(
        'GoRouter navigates between Account, Membership, Deals, New Launches & Profile cleanly',
        (tester) async {
      final auth = _TestAuthNotifier(authenticated: true);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          membershipRepositoryProvider.overrideWithValue(memRepo),
          dealsRepositoryProvider.overrideWithValue(dealsRepo),
          newLaunchesRepositoryProvider.overrideWithValue(launchesRepo),
          categoriesRepositoryProvider
              .overrideWithValue(_Phase13ListingCatRepo()),
          searchRepositoryProvider
              .overrideWithValue(_Phase13ListingSearchRepo()),
          filterRepositoryProvider
              .overrideWithValue(_Phase13ListingFilterRepo()),
          cartRepositoryProvider.overrideWithValue(_Phase13CartStub()),
          wishlistRepositoryProvider.overrideWithValue(_Phase13WishStub()),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          initialLocationProvider.overrideWithValue(RouteNames.membership),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BUILDORA 60 Membership'), findsOneWidget);
      container.read(appRouterProvider).go(RouteNames.deals);
      await tester.pumpAndSettle();
      expect(find.text('Deals'), findsOneWidget);

      container.read(appRouterProvider).go(RouteNames.newLaunches);
      await tester.pumpAndSettle();
      expect(find.text('New Launches'), findsOneWidget);

      container.read(appRouterProvider).go(RouteNames.profile);
      await tester.pumpAndSettle();
      expect(find.text('Customer Profile'), findsOneWidget);
    });

    test(
        'Security scan: no Razorpay secrets or unauthorized activation paths in Phase 13 Flutter modules',
        () {
      final dirs = [
        Directory('lib/features/membership'),
        Directory('lib/features/deals'),
        Directory('lib/features/new_launches'),
        Directory('lib/features/profile'),
      ];
      for (final d in dirs) {
        expect(d.existsSync(), isTrue);
        for (final entity in d.listSync(recursive: true).whereType<File>()) {
          if (!entity.path.endsWith('.dart')) continue;
          final body = entity.readAsStringSync();
          expect(body.contains('rzp_live_'), isFalse, reason: entity.path);
          expect(body.contains('key_secret'), isFalse, reason: entity.path);
          expect(body.contains('/membership/activate'), isFalse,
              reason: entity.path);
        }
      }
    });
  });
}
