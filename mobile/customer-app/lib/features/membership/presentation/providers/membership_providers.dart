import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../../payments/presentation/providers/payment_providers.dart';
import '../../../payments/services/razorpay_payment_service.dart';
import '../../data/datasources/membership_remote_datasource.dart';
import '../../data/repositories/membership_repository_impl.dart';
import '../../domain/entities/membership_entities.dart';
import '../../domain/repositories/membership_repository.dart';

final membershipRemoteDataSourceProvider =
    Provider<MembershipRemoteDataSource>((ref) {
  return MembershipRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return MembershipRepositoryImpl(
    remoteDataSource: ref.watch(membershipRemoteDataSourceProvider),
  );
});

class MembershipState {
  final bool isLoading;
  final bool isLoadingHistory;
  final bool isLoadingMoreHistory;
  final String? errorMessage;
  final List<MembershipPlan> plans;
  final List<MembershipBenefitItem> benefits;
  final MembershipStatusSummary status;
  final List<MembershipTransaction> history;
  final int historyPage;
  final int historyTotalPages;
  final bool historyHasMore;

  // Purchase / Renewal / Upgrade gateway flow state
  final MembershipPurchasePhase purchasePhase;
  final MembershipPurchaseOrderSession? activeOrderSession;
  final MembershipVerificationOutcome? purchaseOutcome;
  final String? purchaseErrorMessage;
  final String? selectedPlanCode;
  final String? idempotencyKey;
  final String? reconcilingTxId;

  const MembershipState({
    this.isLoading = false,
    this.isLoadingHistory = false,
    this.isLoadingMoreHistory = false,
    this.errorMessage,
    this.plans = const [],
    this.benefits = const [],
    this.status = const MembershipStatusSummary(),
    this.history = const [],
    this.historyPage = 1,
    this.historyTotalPages = 1,
    this.historyHasMore = false,
    this.purchasePhase = MembershipPurchasePhase.idle,
    this.activeOrderSession,
    this.purchaseOutcome,
    this.purchaseErrorMessage,
    this.selectedPlanCode,
    this.idempotencyKey,
    this.reconcilingTxId,
  });

  bool get isPurchaseBusy =>
      purchasePhase == MembershipPurchasePhase.creatingOrder ||
      purchasePhase == MembershipPurchasePhase.gatewayOpen ||
      purchasePhase == MembershipPurchasePhase.verifying;

  MembershipPlan? planByCode(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final p in plans) {
      if (p.code.toUpperCase() == code.toUpperCase()) return p;
    }
    return null;
  }

  MembershipState copyWith({
    bool? isLoading,
    bool? isLoadingHistory,
    bool? isLoadingMoreHistory,
    String? errorMessage,
    bool clearError = false,
    List<MembershipPlan>? plans,
    List<MembershipBenefitItem>? benefits,
    MembershipStatusSummary? status,
    List<MembershipTransaction>? history,
    int? historyPage,
    int? historyTotalPages,
    bool? historyHasMore,
    MembershipPurchasePhase? purchasePhase,
    MembershipPurchaseOrderSession? activeOrderSession,
    bool clearOrderSession = false,
    MembershipVerificationOutcome? purchaseOutcome,
    bool clearPurchaseOutcome = false,
    String? purchaseErrorMessage,
    bool clearPurchaseError = false,
    String? selectedPlanCode,
    bool clearSelectedPlan = false,
    String? idempotencyKey,
    bool clearIdem = false,
    String? reconcilingTxId,
    bool clearReconcilingId = false,
  }) {
    return MembershipState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      isLoadingMoreHistory: isLoadingMoreHistory ?? this.isLoadingMoreHistory,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      plans: plans ?? this.plans,
      benefits: benefits ?? this.benefits,
      status: status ?? this.status,
      history: history ?? this.history,
      historyPage: historyPage ?? this.historyPage,
      historyTotalPages: historyTotalPages ?? this.historyTotalPages,
      historyHasMore: historyHasMore ?? this.historyHasMore,
      purchasePhase: purchasePhase ?? this.purchasePhase,
      activeOrderSession: clearOrderSession
          ? null
          : (activeOrderSession ?? this.activeOrderSession),
      purchaseOutcome: clearPurchaseOutcome
          ? null
          : (purchaseOutcome ?? this.purchaseOutcome),
      purchaseErrorMessage: clearPurchaseError
          ? null
          : (purchaseErrorMessage ?? this.purchaseErrorMessage),
      selectedPlanCode: clearSelectedPlan
          ? null
          : (selectedPlanCode ?? this.selectedPlanCode),
      idempotencyKey:
          clearIdem ? null : (idempotencyKey ?? this.idempotencyKey),
      reconcilingTxId:
          clearReconcilingId ? null : (reconcilingTxId ?? this.reconcilingTxId),
    );
  }
}

class MembershipNotifier extends Notifier<MembershipState> {
  bool _purchaseLock = false;
  bool _handlingCallback = false;
  bool _hasLoadedOnce = false;

  @override
  MembershipState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (prev?.customerId != next.customerId ||
          prev?.isAuthenticated != next.isAuthenticated) {
        _purchaseLock = false;
        _handlingCallback = false;
        if (!next.isAuthenticated) {
          state = state.copyWith(
            status: const MembershipStatusSummary(),
            history: const [],
            historyPage: 1,
            historyTotalPages: 1,
            historyHasMore: false,
            purchasePhase: MembershipPurchasePhase.idle,
            clearOrderSession: true,
            clearPurchaseOutcome: true,
            clearPurchaseError: true,
          );
          return;
        }
        if (_hasLoadedOnce) {
          Future.microtask(() => loadOverview(forceRefresh: true));
        }
      }
    });
    ref.listen<int>(
      orderSocketProvider.select((s) => s.eventSequence),
      (_, __) {
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt != null &&
            evt.eventName == 'membership.updated' &&
            ref.read(authFoundationProvider).isAuthenticated) {
          Future.microtask(() => loadOverview(forceRefresh: true));
        }
      },
    );
    return const MembershipState();
  }

  Future<void> loadOverview({bool forceRefresh = false}) async {
    if (state.isLoading && !forceRefresh) return;
    _hasLoadedOnce = true;
    state = state.copyWith(isLoading: true, clearError: true);

    final repo = ref.read(membershipRepositoryProvider);
    final isAuthenticated = ref.read(authFoundationProvider).isAuthenticated;

    try {
      final results = await Future.wait<dynamic>([
        repo.fetchPlans(),
        repo.fetchBenefits(),
        isAuthenticated
            ? repo.fetchStatus()
            : Future.value(const MembershipStatusSummary()),
      ]);

      final plans = results[0] as List<MembershipPlan>;
      final benefits = results[1] as List<MembershipBenefitItem>;
      final status = results[2] as MembershipStatusSummary;

      state = state.copyWith(
        isLoading: false,
        plans: plans,
        benefits: benefits,
        status: status,
        clearError: true,
      );

      if (isAuthenticated && (forceRefresh || state.history.isEmpty)) {
        await loadHistory(forceRefresh: true);
      } else if (!isAuthenticated && state.history.isNotEmpty) {
        state = state.copyWith(
          history: const [],
          historyPage: 1,
          historyTotalPages: 1,
          historyHasMore: false,
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is MembershipFailure
            ? e.message
            : 'Unable to load membership plans right now.',
      );
    }
  }

  Future<void> loadHistory({bool forceRefresh = false}) async {
    if (!ref.read(authFoundationProvider).isAuthenticated) return;
    if (state.isLoadingHistory && !forceRefresh) return;

    state = state.copyWith(isLoadingHistory: true, clearError: true);
    try {
      final res =
          await ref.read(membershipRepositoryProvider).fetchHistory(page: 1);
      state = state.copyWith(
        isLoadingHistory: false,
        history: res.items,
        historyPage: res.page,
        historyTotalPages: res.totalPages,
        historyHasMore: res.hasMore,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingHistory: false,
        errorMessage: e is MembershipFailure
            ? e.message
            : 'Unable to load membership payment history.',
      );
    }
  }

  Future<void> loadMoreHistory() async {
    if (state.isLoadingMoreHistory || !state.historyHasMore) return;
    state = state.copyWith(isLoadingMoreHistory: true);
    try {
      final nextPage = state.historyPage + 1;
      final res = await ref
          .read(membershipRepositoryProvider)
          .fetchHistory(page: nextPage);
      final existingIds = state.history.map((e) => e.id).toSet();
      final merged = [
        ...state.history,
        ...res.items.where((e) => !existingIds.contains(e.id)),
      ];
      state = state.copyWith(
        isLoadingMoreHistory: false,
        history: merged,
        historyPage: res.page,
        historyTotalPages: res.totalPages,
        historyHasMore: res.hasMore,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMoreHistory: false);
    }
  }

  String _ensureIdempotencyKey(String planCode, String action) {
    if (state.idempotencyKey != null &&
        state.idempotencyKey!.startsWith('${planCode}_$action')) {
      return state.idempotencyKey!;
    }
    final key =
        '${planCode}_${action}_${DateTime.now().microsecondsSinceEpoch}';
    state = state.copyWith(idempotencyKey: key);
    return key;
  }

  Future<void> initiatePurchase({
    required String planCode,
    required String action,
  }) async {
    if (_purchaseLock || state.isPurchaseBusy) return;
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        purchasePhase: MembershipPurchasePhase.failed,
        purchaseErrorMessage: 'Please sign in to purchase or renew membership.',
      );
      return;
    }

    _purchaseLock = true;
    _handlingCallback = false;
    state = state.copyWith(
      selectedPlanCode: planCode,
      purchasePhase: MembershipPurchasePhase.creatingOrder,
      clearPurchaseError: true,
      clearPurchaseOutcome: true,
    );

    try {
      final idemKey = _ensureIdempotencyKey(planCode, action);
      final session =
          await ref.read(membershipRepositoryProvider).createPurchaseOrder(
                planCode: planCode,
                action: action,
                idempotencyKey: idemKey,
              );

      state = state.copyWith(
        purchasePhase: MembershipPurchasePhase.gatewayOpen,
        activeOrderSession: session,
      );

      final sdk = ref.read(razorpayPaymentServiceProvider);
      sdk.attachListeners(
        onSuccess: _handleSdkSuccess,
        onError: _handleSdkError,
        onExternalWallet: (_) {},
      );

      final options = <String, dynamic>{
        'key': session.keyId,
        'amount': session.amountInPaise,
        'currency': session.currency,
        'name': 'BUILDORA 60',
        'description':
            '${session.planName} (${session.action}) - ${session.referenceNumber}',
        'order_id': session.razorpayOrderId,
        'retry': <String, dynamic>{'enabled': false},
        'theme': <String, dynamic>{'color': '#1E3A8A'},
        'prefill': <String, dynamic>{
          if (session.customerName.isNotEmpty) 'name': session.customerName,
          if (session.customerContact.isNotEmpty)
            'contact': session.customerContact,
          if (session.customerEmail.isNotEmpty) 'email': session.customerEmail,
        },
        'notes': <String, dynamic>{
          'purpose': 'MEMBERSHIP_PURCHASE',
          'membershipTransactionId': session.transactionId,
          'planCode': session.planCode,
          'action': session.action,
        },
      };

      sdk.openCheckout(options);
    } catch (e) {
      _purchaseLock = false;
      final isCfg = e is MembershipFailure && e.isConfigError;
      state = state.copyWith(
        purchasePhase: isCfg
            ? MembershipPurchasePhase.configError
            : MembershipPurchasePhase.failed,
        purchaseErrorMessage: e is MembershipFailure
            ? e.message
            : 'Unable to initiate Razorpay payment for membership.',
      );
    }
  }

  Future<void> _handleSdkSuccess(RazorpaySdkSuccess resp) async {
    if (_handlingCallback ||
        state.purchasePhase == MembershipPurchasePhase.success) {
      return;
    }
    _handlingCallback = true;
    _purchaseLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    final session = state.activeOrderSession;
    if (session == null ||
        resp.razorpayPaymentId.isEmpty ||
        resp.razorpaySignature.isEmpty) {
      _handlingCallback = false;
      state = state.copyWith(
        purchasePhase: MembershipPurchasePhase.failed,
        purchaseErrorMessage: 'Incomplete Razorpay payment response.',
      );
      return;
    }

    state = state.copyWith(
      purchasePhase: MembershipPurchasePhase.verifying,
      clearPurchaseError: true,
    );

    try {
      final outcome =
          await ref.read(membershipRepositoryProvider).verifyPurchasePayment(
                transactionId: session.transactionId,
                razorpayOrderId: resp.razorpayOrderId.isNotEmpty
                    ? resp.razorpayOrderId
                    : session.razorpayOrderId,
                razorpayPaymentId: resp.razorpayPaymentId,
                razorpaySignature: resp.razorpaySignature,
              );

      if (outcome.verified) {
        state = state.copyWith(
          purchasePhase: MembershipPurchasePhase.success,
          purchaseOutcome: outcome,
          status: outcome.membership ?? state.status,
          clearPurchaseError: true,
          clearIdem: true,
        );
        await loadOverview(forceRefresh: true);
      } else if (outcome.pending) {
        state = state.copyWith(
          purchasePhase: MembershipPurchasePhase.pending,
          purchaseOutcome: outcome,
          status: outcome.membership ?? state.status,
          purchaseErrorMessage: outcome.message.isNotEmpty
              ? outcome.message
              : 'Payment authorized and awaiting gateway confirmation.',
        );
        await loadOverview(forceRefresh: true);
      } else {
        state = state.copyWith(
          purchasePhase: MembershipPurchasePhase.failed,
          purchaseErrorMessage: outcome.message.isNotEmpty
              ? outcome.message
              : 'Membership payment verification failed.',
        );
      }
    } catch (e) {
      final isPending = e is MembershipFailure && (e.isPending || e.isTimeout);
      state = state.copyWith(
        purchasePhase: isPending
            ? MembershipPurchasePhase.pending
            : MembershipPurchasePhase.failed,
        purchaseErrorMessage: e is MembershipFailure
            ? e.message
            : 'Verification delayed. Tap Refresh Status to reconcile payment.',
      );
      await loadOverview(forceRefresh: true);
    } finally {
      _handlingCallback = false;
    }
  }

  Future<void> _handleSdkError(RazorpaySdkFailure failure) async {
    if (_handlingCallback ||
        state.purchasePhase == MembershipPurchasePhase.success) {
      return;
    }
    _handlingCallback = true;
    _purchaseLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    final session = state.activeOrderSession;
    try {
      if (session != null) {
        try {
          final rec = await ref
              .read(membershipRepositoryProvider)
              .reconcilePurchase(session.transactionId);
          if (rec.verified) {
            state = state.copyWith(
              purchasePhase: MembershipPurchasePhase.success,
              purchaseOutcome: rec,
              status: rec.membership ?? state.status,
              clearPurchaseError: true,
              clearIdem: true,
            );
            await loadOverview(forceRefresh: true);
            return;
          }
        } catch (_) {}

        await ref.read(membershipRepositoryProvider).markPurchaseFailed(
              transactionId: session.transactionId,
              cancelled: failure.isCancelled,
              reason: failure.message,
            );
      }

      state = state.copyWith(
        purchasePhase: MembershipPurchasePhase.failed,
        purchaseErrorMessage: failure.isCancelled
            ? 'Payment cancelled before completion.'
            : failure.message,
        clearIdem: true,
      );
      await loadOverview(forceRefresh: true);
    } finally {
      _handlingCallback = false;
    }
  }

  Future<MembershipVerificationOutcome?> reconcileTransaction(
    String transactionId,
  ) async {
    if (state.reconcilingTxId != null) return null;
    state = state.copyWith(reconcilingTxId: transactionId, clearError: true);
    try {
      final outcome = await ref
          .read(membershipRepositoryProvider)
          .reconcilePurchase(transactionId);
      state = state.copyWith(
        clearReconcilingId: true,
        purchasePhase: outcome.verified
            ? MembershipPurchasePhase.success
            : outcome.pending
                ? MembershipPurchasePhase.pending
                : state.purchasePhase,
        purchaseOutcome: outcome,
        status: outcome.membership ?? state.status,
        clearIdem: outcome.verified,
      );
      await loadOverview(forceRefresh: true);
      return outcome;
    } catch (e) {
      state = state.copyWith(
        clearReconcilingId: true,
        errorMessage: e is MembershipFailure
            ? e.message
            : 'Unable to reconcile membership payment.',
      );
      return null;
    }
  }

  void resetPurchaseFlow() {
    _purchaseLock = false;
    _handlingCallback = false;
    state = state.copyWith(
      purchasePhase: MembershipPurchasePhase.idle,
      clearOrderSession: true,
      clearPurchaseOutcome: true,
      clearPurchaseError: true,
      clearSelectedPlan: true,
      clearIdem: true,
    );
  }
}

final membershipProvider =
    NotifierProvider<MembershipNotifier, MembershipState>(
  MembershipNotifier.new,
);

/// Dedicated scoped provider for current Membership Plans list.
final membershipPlansProvider = Provider<List<MembershipPlan>>((ref) {
  return ref.watch(membershipProvider.select((s) => s.plans));
});

/// Dedicated scoped provider for active Membership Status summary.
final membershipStatusProvider = Provider<MembershipStatusSummary>((ref) {
  return ref.watch(membershipProvider.select((s) => s.status));
});

/// Dedicated scoped provider for Membership Benefits catalog.
final membershipBenefitsProvider = Provider<List<MembershipBenefitItem>>((ref) {
  return ref.watch(membershipProvider.select((s) => s.benefits));
});
