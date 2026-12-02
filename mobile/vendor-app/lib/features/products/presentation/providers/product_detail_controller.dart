import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/product_models.dart';
import 'product_providers.dart';

class ProductDetailState extends Equatable {
  const ProductDetailState({
    this.product,
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final VendorProductModel? product;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  ProductDetailState copyWith({
    VendorProductModel? product,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return ProductDetailState(
      product: product ?? this.product,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        product,
        isLoading,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

class ProductDetailController extends Notifier<ProductDetailState> {
  ProductDetailController(this.productId);

  final String productId;
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  ProductDetailState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const ProductDetailState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name.startsWith('product.') ||
            name == SocketEvents.inventoryUpdated) {
          final prodPayload = event.payload['product'];
          final eventProdId = prodPayload is Map
              ? prodPayload['id']?.toString()
              : event.payload['productId']?.toString();
          if (eventProdId == null || eventProdId == productId) {
            load(forceRefresh: true);
          }
        }
      });
    } catch (_) {
      // Safe no-op in unit tests without live Socket.IO channel.
    }
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (!forceRefresh && state.product != null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final item =
          await ref.read(productRepositoryProvider).fetchProductById(productId);
      state = state.copyWith(
        product: item,
        isLoading: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load product details.',
      );
    }
  }

  Future<void> toggleActive() async {
    final current = state.product;
    if (current == null || !current.canToggleActive || state.isMutating) {
      return;
    }
    final nextActive = !current.isActive;
    state =
        state.copyWith(isMutating: true, clearError: true, clearFeedback: true);
    try {
      final result =
          await ref.read(productRepositoryProvider).toggleProductActive(
                id: current.id,
                isActive: nextActive,
              );
      state = state.copyWith(
        product: result.product,
        isMutating: false,
        feedbackMessage: nextActive
            ? 'Product marked Active and live on storefront.'
            : 'Product marked Inactive and hidden from storefront.',
      );
      ref.read(productListControllerProvider.notifier).refresh();
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: 'Unable to toggle product visibility.',
      );
    }
  }

  Future<bool> deleteProduct() async {
    final current = state.product;
    if (current == null || state.isMutating) return false;
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await ref.read(productRepositoryProvider).deleteProduct(current.id);
      state = state.copyWith(isMutating: false);
      await ref.read(productListControllerProvider.notifier).refresh();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: 'Unable to delete product.',
      );
      return false;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }
}
