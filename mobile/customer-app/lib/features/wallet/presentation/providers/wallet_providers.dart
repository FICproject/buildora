import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../../payments/presentation/providers/payment_providers.dart';
import '../../../payments/services/razorpay_payment_service.dart';
import '../../data/datasources/wallet_remote_datasource.dart';
import '../../data/repositories/wallet_repository_impl.dart';
import '../../domain/entities/wallet_entities.dart';
import '../../domain/repositories/wallet_repository.dart';

final walletRemoteDataSourceProvider = Provider<WalletRemoteDataSource>((ref) {
  return WalletRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepositoryImpl(
    remoteDataSource: ref.watch(walletRemoteDataSourceProvider),
  );
});

class WalletUiState {
  final WalletSummaryEntity? summary;
  final List<WalletTransactionEntity> transactions;
  final int totalTransactions;
  final int currentPage;
  final bool hasMore;
  final String filterType; // ALL | CREDIT | DEBIT
  final String filterCategory; // ALL | REFUND | ...
  final String filterStatus; // ALL | COMPLETED | PENDING | FAILED
  final String? fromDateIso;
  final String? toDateIso;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasInitialized;
  final String? errorMessage;

  // Top-up state
  final WalletTopupPhase topupPhase;
  final WalletTopupSessionEntity? activeTopupSession;
  final WalletTopupVerifyOutcome? topupOutcome;
  final String? topupErrorMessage;
  final String? topupIdempotencyKey;
  final String? reconcilingTxId;

  // Detail drawer/screen state
  final WalletTransactionEntity? selectedTransaction;
  final bool isLoadingDetail;

  const WalletUiState({
    this.summary,
    this.transactions = const [],
    this.totalTransactions = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.filterType = 'ALL',
    this.filterCategory = 'ALL',
    this.filterStatus = 'ALL',
    this.fromDateIso,
    this.toDateIso,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasInitialized = false,
    this.errorMessage,
    this.topupPhase = WalletTopupPhase.idle,
    this.activeTopupSession,
    this.topupOutcome,
    this.topupErrorMessage,
    this.topupIdempotencyKey,
    this.reconcilingTxId,
    this.selectedTransaction,
    this.isLoadingDetail = false,
  });

  double get availableBalance => summary?.availableBalance ?? 0;
  double get pendingBalance => summary?.pendingBalance ?? 0;
  double get minTopup => summary?.minTopupAmount ?? 100;
  double get maxTopup => summary?.maxTopupAmount ?? 100000;

  bool get isTopupBusy =>
      topupPhase == WalletTopupPhase.creatingOrder ||
      topupPhase == WalletTopupPhase.gatewayOpen ||
      topupPhase == WalletTopupPhase.verifying;

  WalletUiState copyWith({
    WalletSummaryEntity? summary,
    List<WalletTransactionEntity>? transactions,
    int? totalTransactions,
    int? currentPage,
    bool? hasMore,
    String? filterType,
    String? filterCategory,
    String? filterStatus,
    String? fromDateIso,
    String? toDateIso,
    bool clearDateRange = false,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
    WalletTopupPhase? topupPhase,
    WalletTopupSessionEntity? activeTopupSession,
    bool clearTopupSession = false,
    WalletTopupVerifyOutcome? topupOutcome,
    bool clearTopupOutcome = false,
    String? topupErrorMessage,
    bool clearTopupError = false,
    String? topupIdempotencyKey,
    bool clearTopupIdem = false,
    String? reconcilingTxId,
    bool clearReconcilingId = false,
    WalletTransactionEntity? selectedTransaction,
    bool clearSelectedTx = false,
    bool? isLoadingDetail,
  }) {
    return WalletUiState(
      summary: summary ?? this.summary,
      transactions: transactions ?? this.transactions,
      totalTransactions: totalTransactions ?? this.totalTransactions,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      filterType: filterType ?? this.filterType,
      filterCategory: filterCategory ?? this.filterCategory,
      filterStatus: filterStatus ?? this.filterStatus,
      fromDateIso: clearDateRange ? null : (fromDateIso ?? this.fromDateIso),
      toDateIso: clearDateRange ? null : (toDateIso ?? this.toDateIso),
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      topupPhase: topupPhase ?? this.topupPhase,
      activeTopupSession: clearTopupSession
          ? null
          : (activeTopupSession ?? this.activeTopupSession),
      topupOutcome:
          clearTopupOutcome ? null : (topupOutcome ?? this.topupOutcome),
      topupErrorMessage: clearTopupError
          ? null
          : (topupErrorMessage ?? this.topupErrorMessage),
      topupIdempotencyKey: clearTopupIdem
          ? null
          : (topupIdempotencyKey ?? this.topupIdempotencyKey),
      reconcilingTxId:
          clearReconcilingId ? null : (reconcilingTxId ?? this.reconcilingTxId),
      selectedTransaction: clearSelectedTx
          ? null
          : (selectedTransaction ?? this.selectedTransaction),
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
    );
  }
}

class WalletNotifier extends Notifier<WalletUiState> {
  static const int _pageSize = 20;
  bool _topupLock = false;
  bool _handlingTopupCallback = false;
  int _filterRequestSeq = 0;

  @override
  WalletUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        _topupLock = false;
        _handlingTopupCallback = false;
        state = const WalletUiState();
      }
    });
    return const WalletUiState();
  }

  String _ensureTopupIdemKey() {
    if (state.topupIdempotencyKey != null &&
        state.topupIdempotencyKey!.isNotEmpty) {
      return state.topupIdempotencyKey!;
    }
    final custId = ref.read(authFoundationProvider).customerId ?? 'cust';
    final next = 'wtop_${custId}_${DateTime.now().microsecondsSinceEpoch}';
    state = state.copyWith(topupIdempotencyKey: next);
    return next;
  }

  WalletTransactionsQuery _buildQuery({int page = 1}) {
    return WalletTransactionsQuery(
      type: (state.filterType == 'CREDIT' || state.filterType == 'DEBIT')
          ? state.filterType
          : null,
      category: state.filterCategory != 'ALL' ? state.filterCategory : null,
      status: state.filterStatus != 'ALL' ? state.filterStatus : null,
      fromDate: state.fromDateIso,
      toDate: state.toDateIso,
      page: page,
      limit: _pageSize,
    );
  }

  Future<void> loadWallet({bool forceRefresh = false}) async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) return;
    if (state.isLoading && !forceRefresh) return;

    state = state.copyWith(
      isLoading: !state.hasInitialized,
      isRefreshing: state.hasInitialized || forceRefresh,
      clearError: true,
    );

    try {
      final repo = ref.read(walletRepositoryProvider);
      final results = await Future.wait<dynamic>([
        repo.fetchWalletSummary(),
        repo.fetchTransactions(_buildQuery(page: 1)),
      ]);
      final summary = results[0] as WalletSummaryEntity;
      final page = results[1] as WalletTransactionsPage;

      state = state.copyWith(
        summary: summary,
        transactions: page.items,
        totalTransactions: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        errorMessage: e is WalletFailure
            ? e.message
            : 'Unable to load Buildora Cash Wallet right now.',
      );
    }
  }

  Future<void> applyFilters({
    String? type,
    String? category,
    String? status,
    String? fromDateIso,
    String? toDateIso,
    bool clearDateRange = false,
  }) async {
    final reqId = ++_filterRequestSeq;
    state = state.copyWith(
      filterType: type ?? state.filterType,
      filterCategory: category ?? state.filterCategory,
      filterStatus: status ?? state.filterStatus,
      fromDateIso: fromDateIso,
      toDateIso: toDateIso,
      clearDateRange: clearDateRange,
      isRefreshing: true,
      clearError: true,
    );

    try {
      final page = await ref
          .read(walletRepositoryProvider)
          .fetchTransactions(_buildQuery(page: 1));
      if (reqId != _filterRequestSeq) return;
      state = state.copyWith(
        transactions: page.items,
        totalTransactions: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
        isRefreshing: false,
      );
    } catch (e) {
      if (reqId != _filterRequestSeq) return;
      state = state.copyWith(
        isRefreshing: false,
        errorMessage:
            e is WalletFailure ? e.message : 'Unable to filter transactions.',
      );
    }
  }

  Future<void> loadMoreTransactions() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final nextPage = state.currentPage + 1;
      final page = await ref
          .read(walletRepositoryProvider)
          .fetchTransactions(_buildQuery(page: nextPage));

      final seenIds = state.transactions.map((t) => t.id).toSet();
      final merged = <WalletTransactionEntity>[
        ...state.transactions,
        ...page.items.where((t) => !seenIds.contains(t.id)),
      ];

      state = state.copyWith(
        transactions: merged,
        totalTransactions: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: e is WalletFailure
            ? e.message
            : 'Failed loading more transactions.',
      );
    }
  }

  Future<void> loadTransactionDetail(String transactionId) async {
    state = state.copyWith(isLoadingDetail: true, clearError: true);
    try {
      final detail = await ref
          .read(walletRepositoryProvider)
          .fetchTransactionById(transactionId);
      state = state.copyWith(
        selectedTransaction: detail,
        isLoadingDetail: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingDetail: false,
        errorMessage: e is WalletFailure
            ? e.message
            : 'Unable to load transaction details.',
      );
    }
  }

  void resetTopupState() {
    _topupLock = false;
    _handlingTopupCallback = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();
    state = state.copyWith(
      topupPhase: WalletTopupPhase.idle,
      clearTopupSession: true,
      clearTopupOutcome: true,
      clearTopupError: true,
      clearTopupIdem: true,
    );
  }

  Future<void> initiateTopup(double amount) async {
    if (_topupLock || state.isTopupBusy) return;
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        topupPhase: WalletTopupPhase.failed,
        topupErrorMessage:
            'Please sign in to top up your Buildora Cash Wallet.',
      );
      return;
    }

    if (amount <= 0) {
      state = state.copyWith(
        topupPhase: WalletTopupPhase.failed,
        topupErrorMessage: 'Enter a valid positive top-up amount.',
      );
      return;
    }
    if (amount < state.minTopup || amount > state.maxTopup) {
      state = state.copyWith(
        topupPhase: WalletTopupPhase.failed,
        topupErrorMessage:
            'Top-up amount must be between ₹${state.minTopup.round()} and ₹${state.maxTopup.round()}.',
      );
      return;
    }

    _topupLock = true;
    _handlingTopupCallback = false;
    state = state.copyWith(
      topupPhase: WalletTopupPhase.creatingOrder,
      clearTopupError: true,
      clearTopupOutcome: true,
    );

    try {
      final idemKey = _ensureTopupIdemKey();
      final session = await ref.read(walletRepositoryProvider).createTopupOrder(
            amount: amount,
            idempotencyKey: idemKey,
          );

      state = state.copyWith(
        topupPhase: WalletTopupPhase.gatewayOpen,
        activeTopupSession: session,
      );

      final sdk = ref.read(razorpayPaymentServiceProvider);
      sdk.attachListeners(
        onSuccess: _handleTopupSdkSuccess,
        onError: _handleTopupSdkError,
        onExternalWallet: (_) {},
      );

      final options = <String, dynamic>{
        'key': session.keyId,
        'amount': session.amountInPaise,
        'currency': session.currency,
        'name': 'BUILDORA 60',
        'description': 'Buildora Cash Top-Up (${session.referenceNumber})',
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
          'purpose': 'WALLET_TOPUP',
          'walletTransactionId': session.transactionId,
        },
      };

      sdk.openCheckout(options);
    } catch (e) {
      _topupLock = false;
      final isCfg = e is WalletFailure && e.isConfigError;
      state = state.copyWith(
        topupPhase:
            isCfg ? WalletTopupPhase.configError : WalletTopupPhase.failed,
        topupErrorMessage: e is WalletFailure
            ? e.message
            : 'Unable to initiate wallet top-up. Please retry.',
      );
    }
  }

  Future<void> _handleTopupSdkSuccess(RazorpaySdkSuccess resp) async {
    if (_handlingTopupCallback ||
        state.topupPhase == WalletTopupPhase.success) {
      return;
    }
    _handlingTopupCallback = true;
    _topupLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    final session = state.activeTopupSession;
    if (session == null ||
        resp.razorpayPaymentId.isEmpty ||
        resp.razorpaySignature.isEmpty) {
      _handlingTopupCallback = false;
      state = state.copyWith(
        topupPhase: WalletTopupPhase.failed,
        topupErrorMessage: 'Incomplete payment callback received.',
      );
      return;
    }

    state = state.copyWith(
      topupPhase: WalletTopupPhase.verifying,
      clearTopupError: true,
    );

    try {
      final outcome =
          await ref.read(walletRepositoryProvider).verifyTopupPayment(
                transactionId: session.transactionId,
                razorpayOrderId: resp.razorpayOrderId.isNotEmpty
                    ? resp.razorpayOrderId
                    : session.razorpayOrderId,
                razorpayPaymentId: resp.razorpayPaymentId,
                razorpaySignature: resp.razorpaySignature,
              );

      if (outcome.verified) {
        state = state.copyWith(
          topupPhase: WalletTopupPhase.success,
          topupOutcome: outcome,
          clearTopupError: true,
          clearTopupIdem: true,
        );
        await loadWallet(forceRefresh: true);
      } else if (outcome.pending) {
        state = state.copyWith(
          topupPhase: WalletTopupPhase.pending,
          topupOutcome: outcome,
          topupErrorMessage: outcome.message.isNotEmpty
              ? outcome.message
              : 'Top-up payment confirmation is pending.',
        );
        await loadWallet(forceRefresh: true);
      } else {
        state = state.copyWith(
          topupPhase: WalletTopupPhase.failed,
          topupErrorMessage: outcome.message.isNotEmpty
              ? outcome.message
              : 'Top-up payment could not be verified.',
        );
      }
    } catch (e) {
      final isPending = e is WalletFailure && (e.isPending || e.isTimeout);
      state = state.copyWith(
        topupPhase:
            isPending ? WalletTopupPhase.pending : WalletTopupPhase.failed,
        topupErrorMessage: e is WalletFailure
            ? e.message
            : 'Unable to verify top-up right now. Tap Refresh Status to reconcile.',
      );
      await loadWallet(forceRefresh: true);
    } finally {
      _handlingTopupCallback = false;
    }
  }

  Future<void> _handleTopupSdkError(RazorpaySdkFailure failure) async {
    if (_handlingTopupCallback ||
        state.topupPhase == WalletTopupPhase.success) {
      return;
    }
    _handlingTopupCallback = true;
    _topupLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    final session = state.activeTopupSession;
    try {
      if (session != null) {
        // Reconcile first so already-captured payments never mark failed falsely
        try {
          final rec = await ref
              .read(walletRepositoryProvider)
              .reconcileTopup(session.transactionId);
          if (rec.verified) {
            state = state.copyWith(
              topupPhase: WalletTopupPhase.success,
              topupOutcome: rec,
              clearTopupError: true,
              clearTopupIdem: true,
            );
            await loadWallet(forceRefresh: true);
            return;
          }
        } catch (_) {}

        await ref.read(walletRepositoryProvider).failOrCancelTopup(
              transactionId: session.transactionId,
              razorpayOrderId: session.razorpayOrderId,
              cancelled: failure.isCancelled,
              reason: failure.message,
            );
      }

      state = state.copyWith(
        topupPhase: failure.isCancelled
            ? WalletTopupPhase.cancelled
            : WalletTopupPhase.failed,
        topupErrorMessage: failure.message,
        clearTopupIdem: true,
      );
      await loadWallet(forceRefresh: true);
    } finally {
      _handlingTopupCallback = false;
    }
  }

  Future<WalletTopupVerifyOutcome?> reconcilePendingTopup(
    String transactionId,
  ) async {
    if (state.reconcilingTxId != null) return null;
    state = state.copyWith(reconcilingTxId: transactionId, clearError: true);
    try {
      final outcome = await ref
          .read(walletRepositoryProvider)
          .reconcileTopup(transactionId);
      state = state.copyWith(
        clearReconcilingId: true,
        topupPhase: outcome.verified
            ? WalletTopupPhase.success
            : outcome.pending
                ? WalletTopupPhase.pending
                : state.topupPhase,
        topupOutcome: outcome.verified ? outcome : state.topupOutcome,
      );
      await loadWallet(forceRefresh: true);
      return outcome;
    } catch (e) {
      state = state.copyWith(
        clearReconcilingId: true,
        errorMessage: e is WalletFailure
            ? e.message
            : 'Unable to reconcile wallet transaction status.',
      );
      return null;
    }
  }

  Future<void> onAppResumed() async {
    final activeTx = state.activeTopupSession?.transactionId;
    if (activeTx != null &&
        (state.topupPhase == WalletTopupPhase.gatewayOpen ||
            state.topupPhase == WalletTopupPhase.pending ||
            state.topupPhase == WalletTopupPhase.verifying)) {
      await reconcilePendingTopup(activeTx);
    }
  }
}

final walletProvider =
    NotifierProvider<WalletNotifier, WalletUiState>(WalletNotifier.new);

final walletBalanceProvider = Provider<
    ({
      double availableBalance,
      double pendingBalance,
      String currency,
      String lastUpdated,
      bool isLoading,
    })>((ref) {
  final s = ref.watch(walletProvider);
  return (
    availableBalance: s.availableBalance,
    pendingBalance: s.pendingBalance,
    currency: s.summary?.currency ?? 'INR',
    lastUpdated: s.summary?.lastUpdated ?? '',
    isLoading: s.isLoading,
  );
});

final walletTransactionProvider = Provider<
    ({
      List<WalletTransactionEntity> items,
      bool isLoading,
      bool isLoadingMore,
      bool hasMore,
      String filterType,
      String filterCategory,
      String filterStatus,
    })>((ref) {
  final s = ref.watch(walletProvider);
  return (
    items: s.transactions,
    isLoading: s.isLoading,
    isLoadingMore: s.isLoadingMore,
    hasMore: s.hasMore,
    filterType: s.filterType,
    filterCategory: s.filterCategory,
    filterStatus: s.filterStatus,
  );
});

final walletTopUpProvider = Provider<
    ({
      WalletTopupPhase phase,
      WalletTopupVerifyOutcome? outcome,
      String? errorMessage,
      bool isBusy,
      double minTopup,
      double maxTopup,
    })>((ref) {
  final s = ref.watch(walletProvider);
  return (
    phase: s.topupPhase,
    outcome: s.topupOutcome,
    errorMessage: s.topupErrorMessage,
    isBusy: s.isTopupBusy,
    minTopup: s.minTopup,
    maxTopup: s.maxTopup,
  );
});

final walletRedemptionProvider = Provider<
    ({
      bool applyWallet,
      double availableBalance,
      double eligibleAmount,
      double appliedAmount,
      double remainingPayable,
      bool fullWalletCovered,
    })>((ref) {
  final chk = ref.watch(checkoutProvider);
  final wc = chk.validation?.walletConfig;
  final bal =
      ref.watch(walletBalanceProvider.select((b) => b.availableBalance));
  return (
    applyWallet: chk.applyWallet,
    availableBalance: wc?.availableBalance ?? bal,
    eligibleAmount: wc?.eligibleAmount ?? 0,
    appliedAmount:
        wc?.appliedAmount ?? (chk.validation?.summary?.walletUsed ?? 0),
    remainingPayable:
        wc?.remainingPayable ?? (chk.validation?.payableAmount ?? 0),
    fullWalletCovered: wc?.fullWalletCovered ?? false,
  );
});

final walletEligibilityProvider = Provider<WalletEligibilityEntity?>((ref) {
  final wc =
      ref.watch(checkoutProvider.select((c) => c.validation?.walletConfig));
  if (wc == null) return null;
  final grandTotal = ref.watch(
    checkoutProvider.select((c) => c.validation?.summary?.grandTotal ?? 0),
  );
  return WalletEligibilityEntity(
    eligible: wc.availableBalance > 0 && wc.eligibleAmount > 0,
    availableBalance: wc.availableBalance,
    eligibleAmount: wc.eligibleAmount,
    grandTotal: grandTotal,
    remainingPayable: wc.remainingPayable,
    fullWalletCovered: wc.fullWalletCovered,
    currency: wc.currency,
  );
});

final walletTransactionDetailsProvider =
    Provider<({WalletTransactionEntity? transaction, bool isLoading})>((ref) {
  final s = ref.watch(walletProvider);
  return (
    transaction: s.selectedTransaction,
    isLoading: s.isLoadingDetail,
  );
});
