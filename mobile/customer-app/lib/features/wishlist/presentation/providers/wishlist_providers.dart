import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../data/datasources/wishlist_remote_datasource.dart';
import '../../data/repositories/wishlist_repository_impl.dart';
import '../../domain/entities/wishlist_entities.dart';
import '../../domain/repositories/wishlist_repository.dart';

final wishlistRemoteDataSourceProvider =
    Provider<WishlistRemoteDataSource>((ref) {
  return WishlistRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final wishlistRepositoryProvider = Provider<WishlistRepository>((ref) {
  return WishlistRepositoryImpl(
    remoteDataSource: ref.watch(wishlistRemoteDataSourceProvider),
  );
});

class WishlistActionResult {
  final bool success;
  final bool requiresAuth;
  final bool isWishlisted;
  final String? message;

  const WishlistActionResult({
    required this.success,
    this.requiresAuth = false,
    this.isWishlisted = false,
    this.message,
  });
}

class WishlistUiState {
  final List<WishlistProductItem> items;
  final bool isLoading;
  final String? errorMessage;
  final Set<String> pendingProductIds;
  final Set<String> errorProductIds;
  final bool hasInitialized;

  const WishlistUiState({
    this.items = const [],
    this.isLoading = false,
    this.errorMessage,
    this.pendingProductIds = const {},
    this.errorProductIds = const {},
    this.hasInitialized = false,
  });

  int get count => items.length;
  bool get isEmpty => items.isEmpty;

  bool contains(String productId) => items.any((i) => i.id == productId);
  bool isPending(String productId) => pendingProductIds.contains(productId);
  bool hasError(String productId) => errorProductIds.contains(productId);

  WishlistUiState copyWith({
    List<WishlistProductItem>? items,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    Set<String>? pendingProductIds,
    Set<String>? errorProductIds,
    bool? hasInitialized,
  }) {
    return WishlistUiState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingProductIds: pendingProductIds ?? this.pendingProductIds,
      errorProductIds: errorProductIds ?? this.errorProductIds,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}

class WishlistNotifier extends Notifier<WishlistUiState> {
  bool _initialized = false;

  @override
  WishlistUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      unawaited(_handleAuthChange(prev, next));
    });

    if (!_initialized) {
      _initialized = true;
      if (ref.read(authFoundationProvider).isAuthenticated) {
        Future.microtask(() => loadWishlist());
      }
    }
    return const WishlistUiState();
  }

  bool get _isAuthenticated => ref.read(authFoundationProvider).isAuthenticated;

  Future<void> _handleAuthChange(
    AuthFoundationState? prev,
    AuthFoundationState next,
  ) async {
    final wasAuth = prev?.isAuthenticated ?? false;
    final isAuth = next.isAuthenticated;

    if (!isAuth) {
      // Security & account isolation: clear customer wishlist immediately on logout/expiry.
      state = const WishlistUiState(hasInitialized: true);
      return;
    }

    if (!wasAuth || prev?.customerId != next.customerId) {
      state = const WishlistUiState(isLoading: true);
      await loadWishlist(forceRefresh: true);
    }
  }

  Future<void> loadWishlist({bool forceRefresh = false}) async {
    if (!_isAuthenticated) {
      state = const WishlistUiState(hasInitialized: true);
      return;
    }

    if (!forceRefresh && state.hasInitialized && state.isLoading) return;
    state = state.copyWith(
      isLoading: state.items.isEmpty || forceRefresh,
      clearError: true,
    );

    try {
      final items = await ref.read(wishlistRepositoryProvider).fetchWishlist();
      if (!ref.mounted) return;
      state = state.copyWith(
        items: items,
        isLoading: false,
        hasInitialized: true,
        clearError: true,
      );
    } catch (e) {
      final msg = e is WishlistFailure
          ? e.message
          : 'Unable to load your saved wishlist right now.';
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage: msg,
      );
    }
  }

  Future<WishlistActionResult> toggleWishlist(String productId) async {
    if (!_isAuthenticated) {
      return const WishlistActionResult(
        success: false,
        requiresAuth: true,
        message:
            'Sign in with your mobile number to save materials to your Wishlist.',
      );
    }

    if (state.pendingProductIds.contains(productId)) {
      return WishlistActionResult(
        success: false,
        isWishlisted: state.contains(productId),
        message: 'Wishlist update already in progress.',
      );
    }

    final currentlyInWishlist = state.contains(productId);
    final prevItems = state.items;

    state = state.copyWith(
      pendingProductIds: {...state.pendingProductIds, productId},
      errorProductIds: {...state.errorProductIds}..remove(productId),
    );

    try {
      final repo = ref.read(wishlistRepositoryProvider);
      final updated = currentlyInWishlist
          ? await repo.removeWishlistItem(productId)
          : await repo.addWishlistItem(productId);

      state = state.copyWith(
        items: updated,
        pendingProductIds: {...state.pendingProductIds}..remove(productId),
        errorProductIds: {...state.errorProductIds}..remove(productId),
        hasInitialized: true,
      );
      final nowInWishlist = updated.any((i) => i.id == productId);
      return WishlistActionResult(
        success: true,
        isWishlisted: nowInWishlist,
        message: nowInWishlist
            ? 'Saved to your Wishlist'
            : 'Removed from your Wishlist',
      );
    } catch (e) {
      final msg = e is WishlistFailure
          ? e.message
          : 'Could not update wishlist. Please try again.';
      state = state.copyWith(
        items: prevItems,
        pendingProductIds: {...state.pendingProductIds}..remove(productId),
        errorProductIds: {...state.errorProductIds, productId},
      );
      return WishlistActionResult(
        success: false,
        isWishlisted: currentlyInWishlist,
        message: msg,
      );
    }
  }

  Future<WishlistActionResult> removeItem(String productId) async {
    if (!_isAuthenticated) {
      return const WishlistActionResult(success: false, requiresAuth: true);
    }
    if (!state.contains(productId)) {
      return const WishlistActionResult(success: true, isWishlisted: false);
    }
    return toggleWishlist(productId);
  }

  Future<WishlistActionResult> moveToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async {
    if (!_isAuthenticated) {
      return const WishlistActionResult(
        success: false,
        requiresAuth: true,
        message: 'Sign in to move items to your cart.',
      );
    }

    if (state.pendingProductIds.contains(productId)) {
      return const WishlistActionResult(
        success: false,
        isWishlisted: true,
        message: 'Please wait while we process your request.',
      );
    }

    state = state.copyWith(
      pendingProductIds: {...state.pendingProductIds, productId},
      errorProductIds: {...state.errorProductIds}..remove(productId),
    );

    try {
      final result =
          await ref.read(wishlistRepositoryProvider).moveWishlistItemToCart(
                productId: productId,
                variantId: variantId,
                quantity: quantity,
              );
      // Update shared Cart state immediately from server response before removing wishlist line.
      ref.read(cartProvider.notifier).applyServerSnapshot(result.cart);
      state = state.copyWith(
        items: result.wishlist,
        pendingProductIds: {...state.pendingProductIds}..remove(productId),
        hasInitialized: true,
      );
      return const WishlistActionResult(
        success: true,
        isWishlisted: false,
        message: 'Moved to Cart',
      );
    } catch (e) {
      final msg = e is WishlistFailure
          ? e.message
          : 'Unable to move item to cart right now.';
      state = state.copyWith(
        pendingProductIds: {...state.pendingProductIds}..remove(productId),
        errorProductIds: {...state.errorProductIds, productId},
      );
      return WishlistActionResult(
        success: false,
        isWishlisted: true,
        message: msg,
      );
    }
  }
}

final wishlistProvider =
    NotifierProvider<WishlistNotifier, WishlistUiState>(WishlistNotifier.new);

final wishlistCountProvider = Provider<int>((ref) {
  return ref.watch(wishlistProvider.select((s) => s.count));
});

final isProductWishlistedProvider =
    Provider.family<bool, String>((ref, productId) {
  return ref.watch(wishlistProvider.select((s) => s.contains(productId)));
});
