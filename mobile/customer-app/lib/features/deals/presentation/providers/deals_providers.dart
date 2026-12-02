import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/deals_remote_datasource.dart';
import '../../data/repositories/deals_repository_impl.dart';
import '../../domain/entities/deal_entities.dart';
import '../../domain/repositories/deals_repository.dart';

final dealsRemoteDataSourceProvider = Provider<DealsRemoteDataSource>((ref) {
  return DealsRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final dealsRepositoryProvider = Provider<DealsRepository>((ref) {
  return DealsRepositoryImpl(
    remoteDataSource: ref.watch(dealsRemoteDataSourceProvider),
  );
});

class DealsState {
  final bool isLoading;
  final String? errorMessage;
  final DealsCatalogData catalog;
  final DealOfferValidationResult? lastValidation;
  final bool isValidatingOffer;

  const DealsState({
    this.isLoading = false,
    this.errorMessage,
    this.catalog = const DealsCatalogData(),
    this.lastValidation,
    this.isValidatingOffer = false,
  });

  DealsState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    DealsCatalogData? catalog,
    DealOfferValidationResult? lastValidation,
    bool clearValidation = false,
    bool? isValidatingOffer,
  }) {
    return DealsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      catalog: catalog ?? this.catalog,
      lastValidation:
          clearValidation ? null : (lastValidation ?? this.lastValidation),
      isValidatingOffer: isValidatingOffer ?? this.isValidatingOffer,
    );
  }
}

class DealsNotifier extends Notifier<DealsState> {
  bool _hasLoadedOnce = false;

  @override
  DealsState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if ((prev?.customerId != next.customerId ||
              prev?.isAuthenticated != next.isAuthenticated) &&
          _hasLoadedOnce) {
        Future.microtask(() => loadDeals(forceRefresh: true));
      }
    });
    return const DealsState();
  }

  Future<void> loadDeals({bool forceRefresh = false}) async {
    if (state.isLoading && !forceRefresh) return;
    _hasLoadedOnce = true;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final data = await ref.read(dealsRepositoryProvider).fetchDeals();
      state = state.copyWith(
        isLoading: false,
        catalog: data,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  }) async {
    state = state.copyWith(isValidatingOffer: true, clearValidation: true);
    try {
      final res = await ref.read(dealsRepositoryProvider).validateOffer(
            code: code,
            promotionId: promotionId,
            subtotal: subtotal,
          );
      state = state.copyWith(isValidatingOffer: false, lastValidation: res);
      return res;
    } catch (e) {
      final fail = DealOfferValidationResult(
        valid: false,
        offerType: code != null ? 'COUPON' : 'PROMOTION',
        code: code,
        promotionId: promotionId,
        reason: e.toString().replaceFirst('Exception: ', ''),
      );
      state = state.copyWith(isValidatingOffer: false, lastValidation: fail);
      return fail;
    }
  }
}

final dealsProvider = NotifierProvider<DealsNotifier, DealsState>(
  DealsNotifier.new,
);

/// Scoped provider fetching `/api/v1/deals/:idOrCode` for Offer Details screen.
final dealOfferDetailProvider =
    FutureProvider.autoDispose.family<DealOfferDetail, String>((ref, idOrCode) {
  return ref.watch(dealsRepositoryProvider).fetchOfferDetail(idOrCode);
});
