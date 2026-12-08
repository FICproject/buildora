import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/cart_remote_datasource.dart';
import '../../data/repositories/cart_repository_impl.dart';
import '../../domain/entities/cart_entities.dart';
import '../../domain/repositories/cart_repository.dart';

final cartRemoteDataSourceProvider = Provider<CartRemoteDataSource>((ref) {
  return CartRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return CartRepositoryImpl(
    remoteDataSource: ref.watch(cartRemoteDataSourceProvider),
    localCache: ref.watch(localCacheProvider),
  );
});

class CartActionResult {
  final bool success;
  final String? message;
  final String? code;
  final int? availableStock;

  const CartActionResult({
    required this.success,
    this.message,
    this.code,
    this.availableStock,
  });
}

class CartUiState {
  final CartSnapshot snapshot;
  final bool isLoading;
  final bool isValidating;
  final Set<String> pendingLineKeys;
  final String? errorMessage;
  final String? validationNotice;
  final bool hasInitialized;

  const CartUiState({
    this.snapshot = const CartSnapshot(),
    this.isLoading = false,
    this.isValidating = false,
    this.pendingLineKeys = const {},
    this.errorMessage,
    this.validationNotice,
    this.hasInitialized = false,
  });

  List<CartItemEntity> get items => snapshot.items;
  List<CartItemEntity> get unavailableItems => snapshot.unavailableItems;
  CartPriceSummary get summary => snapshot.summary;
  List<CartVendorGroup> get vendorGroups => snapshot.vendorGroups;
  int get totalQuantity => snapshot.totalQuantity;
  bool get isEmpty => snapshot.isEmpty;
  bool get hasBlockingIssues => snapshot.hasBlockingIssues;

  bool isLineBusy(String productId, [String? variantId]) {
    final key = '$productId::${variantId ?? ''}';
    return pendingLineKeys.contains(key);
  }

  int quantityFor(String productId, [String? variantId]) {
    for (final item in snapshot.items) {
      if (item.productId == productId &&
          (variantId == null
              ? (item.variantId == null || item.variantId!.isEmpty)
              : item.variantId == variantId)) {
        return item.quantity;
      }
    }
    return 0;
  }

  CartItemEntity? lineFor(String productId, [String? variantId]) {
    for (final item in snapshot.allDisplayItems) {
      if (item.productId == productId &&
          (variantId == null
              ? (item.variantId == null || item.variantId!.isEmpty)
              : item.variantId == variantId)) {
        return item;
      }
    }
    return null;
  }

  int totalQuantityForProduct(String productId) {
    return snapshot.items
        .where((i) => i.productId == productId)
        .fold<int>(0, (sum, i) => sum + i.quantity);
  }

  CartUiState copyWith({
    CartSnapshot? snapshot,
    bool? isLoading,
    bool? isValidating,
    Set<String>? pendingLineKeys,
    String? errorMessage,
    bool clearError = false,
    String? validationNotice,
    bool clearNotice = false,
    bool? hasInitialized,
  }) {
    return CartUiState(
      snapshot: snapshot ?? this.snapshot,
      isLoading: isLoading ?? this.isLoading,
      isValidating: isValidating ?? this.isValidating,
      pendingLineKeys: pendingLineKeys ?? this.pendingLineKeys,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      validationNotice:
          clearNotice ? null : (validationNotice ?? this.validationNotice),
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}

class CartNotifier extends Notifier<CartUiState> {
  String? _activeCustomerId;
  bool _initialized = false;
  String? _pendingMergeIdempotencyKey;
  Future<void>? _mergeInFlight;

  @override
  CartUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      unawaited(_handleAuthTransition(prev, next));
    });
    ref.listen<(String, String)>(
      appShellProvider.select((s) => (s.pincode, s.city)),
      (prev, next) {
        if (prev != next && state.hasInitialized && !state.isEmpty) {
          unawaited(loadCart(forceValidate: true));
        }
      },
    );

    final auth = ref.read(authFoundationProvider);
    _activeCustomerId = auth.customerId;
    if (!_initialized) {
      _initialized = true;
      Future.microtask(() => loadCart(forceValidate: true));
    }
    return const CartUiState();
  }

  bool get _isAuthenticated => ref.read(authFoundationProvider).isAuthenticated;

  void _syncBadgeCount(CartSnapshot snapshot) {
    ref.read(appShellProvider.notifier).setCartCount(snapshot.totalQuantity);
  }

  Future<void> _handleAuthTransition(
    AuthFoundationState? prev,
    AuthFoundationState next,
  ) async {
    final wasAuth = prev?.isAuthenticated ?? false;
    final isNowAuth = next.isAuthenticated;

    if (!wasAuth && isNowAuth) {
      _activeCustomerId = next.customerId;
      await _mergeGuestCartAndLoadServerCart();
      return;
    }

    if (wasAuth && isNowAuth && prev?.customerId != next.customerId) {
      _activeCustomerId = next.customerId;
      _pendingMergeIdempotencyKey = null;
      state = const CartUiState(isLoading: true);
      _syncBadgeCount(const CartSnapshot());
      await loadCart(forceValidate: true);
      return;
    }

    if (wasAuth && !isNowAuth) {
      _activeCustomerId = null;
      _pendingMergeIdempotencyKey = null;
      state = const CartUiState(hasInitialized: true);
      _syncBadgeCount(const CartSnapshot());
    }
  }

  Future<void> loadCart({bool forceValidate = false}) async {
    final repo = ref.read(cartRepositoryProvider);
    state = state.copyWith(
      isLoading: state.items.isEmpty,
      isValidating: forceValidate && state.items.isNotEmpty,
      clearError: true,
    );

    try {
      if (_isAuthenticated) {
        final serverSnapshot = await repo.fetchServerCart();
        if (!ref.mounted) return;
        final notice = serverSnapshot.adjustments.isNotEmpty
            ? serverSnapshot.adjustments.first
            : null;
        state = state.copyWith(
          snapshot: serverSnapshot,
          isLoading: false,
          isValidating: false,
          hasInitialized: true,
          validationNotice: notice,
          clearNotice: notice == null,
        );
        _syncBadgeCount(serverSnapshot);
      } else {
        final cached = repo.loadLocalGuestCart();
        if (cached.isEmpty) {
          const empty = CartSnapshot(isGuest: true);
          state = state.copyWith(
            snapshot: empty,
            isLoading: false,
            isValidating: false,
            hasInitialized: true,
          );
          _syncBadgeCount(empty);
          return;
        }
        final validated = await repo.validateGuestItems(guestItems: cached);
        if (!ref.mounted) return;
        await repo.saveLocalGuestCart(validated.allDisplayItems);
        if (!ref.mounted) return;
        final notice = validated.adjustments.isNotEmpty
            ? validated.adjustments.first
            : null;
        state = state.copyWith(
          snapshot: validated,
          isLoading: false,
          isValidating: false,
          hasInitialized: true,
          validationNotice: notice,
          clearNotice: notice == null,
        );
        _syncBadgeCount(validated);
      }
    } catch (e) {
      if (!ref.mounted) return;
      final msg = e is CartFailure
          ? e.message
          : 'Unable to validate cart right now. Please try again.';
      state = state.copyWith(
        isLoading: false,
        isValidating: false,
        hasInitialized: true,
        errorMessage: msg,
      );
    }
  }

  Future<void> _mergeGuestCartAndLoadServerCart() async {
    if (_mergeInFlight != null) {
      await _mergeInFlight;
      return;
    }

    final completer = Completer<void>();
    _mergeInFlight = completer.future;

    try {
      final repo = ref.read(cartRepositoryProvider);
      final guestItems = repo.loadLocalGuestCart();
      if (guestItems.isEmpty) {
        await loadCart(forceValidate: true);
        return;
      }

      _pendingMergeIdempotencyKey ??=
          '${_activeCustomerId ?? 'cust'}-${DateTime.now().microsecondsSinceEpoch}';

      state = state.copyWith(isLoading: true, clearError: true);
      final merged = await repo.mergeGuestCart(
        guestItems: guestItems,
        idempotencyKey: _pendingMergeIdempotencyKey!,
      );
      await repo.clearLocalGuestCart();
      _pendingMergeIdempotencyKey = null;

      final notice =
          merged.adjustments.isNotEmpty ? merged.adjustments.join(' • ') : null;
      state = state.copyWith(
        snapshot: merged,
        isLoading: false,
        isValidating: false,
        hasInitialized: true,
        validationNotice: notice,
      );
      _syncBadgeCount(merged);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage: e is CartFailure
            ? e.message
            : 'Could not merge guest cart items. Your items remain saved locally.',
      );
    } finally {
      _mergeInFlight = null;
      if (!completer.isCompleted) completer.complete();
    }
  }

  Future<void> retryGuestMerge() => _mergeGuestCartAndLoadServerCart();

  void applyServerSnapshot(CartSnapshot snapshot) {
    final notice =
        snapshot.adjustments.isNotEmpty ? snapshot.adjustments.first : null;
    state = state.copyWith(
      snapshot: snapshot,
      isLoading: false,
      isValidating: false,
      hasInitialized: true,
      clearError: true,
      validationNotice: notice,
      clearNotice: notice == null,
    );
    _syncBadgeCount(snapshot);
  }

  void dismissNotice() {
    state = state.copyWith(clearNotice: true, clearError: true);
  }

  Future<CartActionResult> addItem(CartAddRequest req) async {
    final lineKey = '${req.productId}::${req.variantId ?? ''}';
    if (state.pendingLineKeys.contains(lineKey)) {
      return const CartActionResult(
        success: false,
        message: 'Update already in progress.',
        code: 'REQUEST_IN_FLIGHT',
      );
    }

    state = state.copyWith(
      pendingLineKeys: {...state.pendingLineKeys, lineKey},
      clearError: true,
    );

    try {
      final repo = ref.read(cartRepositoryProvider);
      if (_isAuthenticated) {
        final nextSnapshot = await repo.addServerCartItem(
          productId: req.productId,
          variantId: req.variantId,
          quantity: req.quantity,
          expectedUnitPrice: req.expectedUnitPrice ?? req.price,
        );
        state = state.copyWith(
          snapshot: nextSnapshot,
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          hasInitialized: true,
          validationNotice: nextSnapshot.adjustments.isNotEmpty
              ? nextSnapshot.adjustments.first
              : null,
        );
        _syncBadgeCount(nextSnapshot);
        return const CartActionResult(
          success: true,
          message: 'Added to cart',
        );
      }

      // Guest cart: construct candidate line and validate with backend BEFORE updating UI state.
      final current = List<CartItemEntity>.from(state.snapshot.allDisplayItems);
      final idx = current.indexWhere((i) => i.lineKey == lineKey);
      final requestedAdd = req.quantity ?? (idx >= 0 ? 1 : req.moq);
      final cap = req.maxOrderQuantity != null && req.maxOrderQuantity! > 0
          ? math.min(req.maxStock, req.maxOrderQuantity!)
          : req.maxStock;

      if (cap <= 0) {
        state = state.copyWith(
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        );
        return CartActionResult(
          success: false,
          message: '${req.name} is currently out of stock.',
          code: 'OUT_OF_STOCK',
          availableStock: 0,
        );
      }

      if (idx >= 0) {
        final existing = current[idx];
        final nextQty = existing.quantity + requestedAdd;
        if (nextQty > cap) {
          state = state.copyWith(
            pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          );
          return CartActionResult(
            success: false,
            message: 'Only $cap units available for ${req.name}.',
            code: 'INSUFFICIENT_STOCK',
            availableStock: cap,
          );
        }
        current[idx] = existing.copyWith(quantity: nextQty);
      } else {
        final initialQty = math.max(requestedAdd, math.min(req.moq, cap));
        current.add(
          CartItemEntity(
            productId: req.productId,
            variantId: req.variantId,
            variantName: req.variantName,
            name: req.name,
            slug: req.slug,
            brand: req.brand,
            vendorId: req.vendorId,
            vendorName: req.vendorName,
            imageUrl: req.imageUrl,
            unit: req.unit,
            price: req.price,
            effectiveUnitPrice: req.price,
            mrp: req.mrp > 0 ? req.mrp : req.price,
            gstRate: req.gstRate,
            quantity: initialQty,
            moq: req.moq,
            maxOrderQuantity: req.maxOrderQuantity,
            maxStock: req.maxStock,
            totalPrice: req.price * initialQty,
            rewardPointsPerUnit: req.rewardPointsPerUnit,
            isAsap60: req.isAsap60,
            selectedOptions: req.selectedOptions,
          ),
        );
      }

      final validated = await repo.validateGuestItems(guestItems: current);
      final targetAfter = validated.allDisplayItems
          .where((i) => i.lineKey == lineKey)
          .firstOrNull;
      if (targetAfter == null ||
          !targetAfter.isAvailable ||
          !targetAfter.inStock) {
        state = state.copyWith(
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        );
        return CartActionResult(
          success: false,
          message: targetAfter?.issueMessage ??
              '${req.name} is currently unavailable.',
          code: 'PRODUCT_UNAVAILABLE',
        );
      }

      await repo.saveLocalGuestCart(validated.allDisplayItems);
      state = state.copyWith(
        snapshot: validated,
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        hasInitialized: true,
        validationNotice: validated.adjustments.isNotEmpty
            ? validated.adjustments.first
            : null,
      );
      _syncBadgeCount(validated);
      return const CartActionResult(success: true, message: 'Added to cart');
    } catch (e) {
      final failure = e is CartFailure
          ? e
          : const CartFailure('Failed to add item to cart. Please try again.');
      state = state.copyWith(
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        errorMessage: failure.message,
      );
      return CartActionResult(
        success: false,
        message: failure.message,
        code: failure.code,
        availableStock: failure.availableStock,
      );
    }
  }

  Future<CartActionResult> updateQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async {
    final lineKey = '$productId::${variantId ?? ''}';
    if (state.pendingLineKeys.contains(lineKey)) {
      return const CartActionResult(
        success: false,
        message: 'Update already in progress.',
        code: 'REQUEST_IN_FLIGHT',
      );
    }

    final existingLine = state.lineFor(productId, variantId);
    final effectiveQty = (existingLine != null &&
            quantity > 0 &&
            quantity < existingLine.quantity &&
            quantity < existingLine.minDecreaseFloor)
        ? 0
        : quantity;

    state = state.copyWith(
      pendingLineKeys: {...state.pendingLineKeys, lineKey},
      clearError: true,
    );

    try {
      final repo = ref.read(cartRepositoryProvider);
      if (_isAuthenticated) {
        final nextSnapshot = await repo.updateServerCartItemQuantity(
          productId: productId,
          variantId: variantId,
          quantity: effectiveQty,
        );
        state = state.copyWith(
          snapshot: nextSnapshot,
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          validationNotice: nextSnapshot.adjustments.isNotEmpty
              ? nextSnapshot.adjustments.first
              : null,
        );
        _syncBadgeCount(nextSnapshot);
        return CartActionResult(
          success: true,
          message: effectiveQty <= 0 ? 'Item removed from cart' : null,
        );
      }

      final current = List<CartItemEntity>.from(state.snapshot.allDisplayItems);
      if (effectiveQty <= 0) {
        current.removeWhere((i) => i.lineKey == lineKey);
      } else {
        final idx = current.indexWhere((i) => i.lineKey == lineKey);
        if (idx == -1) {
          state = state.copyWith(
            pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          );
          return const CartActionResult(
            success: false,
            message: 'Cart item not found.',
            code: 'CART_ITEM_NOT_FOUND',
          );
        }
        final item = current[idx];
        final cap = item.effectiveMaxCap;
        if (cap > 0 && effectiveQty > cap) {
          state = state.copyWith(
            pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          );
          return CartActionResult(
            success: false,
            message: 'Maximum available quantity is $cap.',
            code: 'INSUFFICIENT_STOCK',
            availableStock: cap,
          );
        }
        current[idx] = item.copyWith(quantity: effectiveQty);
      }

      final validated = current.isEmpty
          ? const CartSnapshot(isGuest: true)
          : await repo.validateGuestItems(guestItems: current);

      final stockIssue = validated.issues
          .where((i) =>
              i.lineKey == lineKey &&
              i.code == CartValidationIssueCode.insufficientStock)
          .firstOrNull;
      if (stockIssue != null && effectiveQty > 0) {
        state = state.copyWith(
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
          errorMessage: stockIssue.message,
        );
        return CartActionResult(
          success: false,
          message: stockIssue.message,
          code: 'INSUFFICIENT_STOCK',
          availableStock: stockIssue.availableStock,
        );
      }

      await repo.saveLocalGuestCart(validated.allDisplayItems);
      state = state.copyWith(
        snapshot: validated,
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        validationNotice: validated.adjustments.isNotEmpty
            ? validated.adjustments.first
            : null,
      );
      _syncBadgeCount(validated);
      return CartActionResult(
        success: true,
        message: effectiveQty <= 0 ? 'Item removed from cart' : null,
      );
    } catch (e) {
      final failure = e is CartFailure
          ? e
          : const CartFailure('Unable to update quantity right now.');
      state = state.copyWith(
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        errorMessage: failure.message,
      );
      return CartActionResult(
        success: false,
        message: failure.message,
        code: failure.code,
        availableStock: failure.availableStock,
      );
    }
  }

  Future<CartActionResult> removeItem({
    required String productId,
    String? variantId,
  }) async {
    final lineKey = '$productId::${variantId ?? ''}';
    if (state.pendingLineKeys.contains(lineKey)) {
      return const CartActionResult(
        success: false,
        message: 'Removal in progress.',
        code: 'REQUEST_IN_FLIGHT',
      );
    }

    state = state.copyWith(
      pendingLineKeys: {...state.pendingLineKeys, lineKey},
      clearError: true,
    );

    try {
      final repo = ref.read(cartRepositoryProvider);
      if (_isAuthenticated) {
        final nextSnapshot = await repo.removeServerCartItem(
          productId: productId,
          variantId: variantId,
        );
        state = state.copyWith(
          snapshot: nextSnapshot,
          pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        );
        _syncBadgeCount(nextSnapshot);
        return const CartActionResult(
          success: true,
          message: 'Removed from cart',
        );
      }

      final remaining = state.snapshot.allDisplayItems
          .where((i) => i.lineKey != lineKey)
          .toList(growable: false);
      final validated = remaining.isEmpty
          ? const CartSnapshot(isGuest: true)
          : await repo.validateGuestItems(guestItems: remaining);
      await repo.saveLocalGuestCart(validated.allDisplayItems);
      state = state.copyWith(
        snapshot: validated,
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
      );
      _syncBadgeCount(validated);
      return const CartActionResult(
        success: true,
        message: 'Removed from cart',
      );
    } catch (e) {
      final failure = e is CartFailure
          ? e
          : const CartFailure('Failed to remove item from cart.');
      state = state.copyWith(
        pendingLineKeys: {...state.pendingLineKeys}..remove(lineKey),
        errorMessage: failure.message,
      );
      return CartActionResult(success: false, message: failure.message);
    }
  }

  Future<CartActionResult> clearCart() async {
    if (state.isLoading) {
      return const CartActionResult(success: false, code: 'REQUEST_IN_FLIGHT');
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(cartRepositoryProvider);
      if (_isAuthenticated) {
        final cleared = await repo.clearServerCart();
        state = state.copyWith(
          snapshot: cleared,
          isLoading: false,
          clearNotice: true,
        );
        _syncBadgeCount(cleared);
      } else {
        await repo.clearLocalGuestCart();
        const empty = CartSnapshot(isGuest: true);
        state = state.copyWith(
          snapshot: empty,
          isLoading: false,
          clearNotice: true,
        );
        _syncBadgeCount(empty);
      }
      return const CartActionResult(success: true, message: 'Cart cleared');
    } catch (e) {
      final msg = e is CartFailure ? e.message : 'Unable to clear cart.';
      if (!ref.mounted) {
        return CartActionResult(success: false, message: msg);
      }
      state = state.copyWith(isLoading: false, errorMessage: msg);
      return CartActionResult(success: false, message: msg);
    }
  }
}

final cartProvider =
    NotifierProvider<CartNotifier, CartUiState>(CartNotifier.new);

final cartBadgeProvider = Provider<int>((ref) {
  return ref.watch(cartProvider.select((s) => s.totalQuantity));
});

final cartSummaryProvider = Provider<CartPriceSummary>((ref) {
  return ref.watch(cartProvider.select((s) => s.summary));
});

final cartVendorGroupsProvider = Provider<List<CartVendorGroup>>((ref) {
  return ref.watch(cartProvider.select((s) => s.vendorGroups));
});

final cartItemQuantityProvider =
    Provider.family<int, ({String productId, String? variantId})>(
  (ref, key) {
    return ref.watch(
      cartProvider.select((s) => s.quantityFor(key.productId, key.variantId)),
    );
  },
);

final cartProductTotalQuantityProvider = Provider.family<int, String>(
  (ref, productId) {
    return ref.watch(
      cartProvider.select((s) => s.totalQuantityForProduct(productId)),
    );
  },
);

final cartValidationProvider = Provider<
    ({
      bool isValidating,
      bool hasBlockingIssues,
      List<CartValidationIssue> issues,
      List<String> adjustments,
    })>((ref) {
  final state = ref.watch(cartProvider);
  return (
    isValidating: state.isValidating,
    hasBlockingIssues: state.hasBlockingIssues,
    issues: state.snapshot.issues,
    adjustments: state.snapshot.adjustments,
  );
});
