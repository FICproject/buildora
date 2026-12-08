import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/repositories/cart_repository.dart';
import '../widgets/quick_variant_picker_sheet.dart';
import 'cart_providers.dart';

/// Shared Cart & Wishlist UI action coordinator reused by Home, SearchResults,
/// and PDP Related Products cards so no section duplicates business logic.
class ProductCardCoordinator {
  ProductCardCoordinator._();

  /// Checks authentication before performing protected actions (Add to Cart,
  /// Wishlist, Checkout). If running in Guest Mode, displays a friendly
  /// Sign In Required prompt with `Continue Browsing` and `Sign In`.
  static Future<bool> ensureAuthenticated(
    BuildContext context,
    WidgetRef ref, {
    required String redirectFrom,
  }) async {
    if (ref.read(authFoundationProvider).isAuthenticated) return true;
    final wantsSignIn = await BuildoraFeedback.showSignInRequiredDialog(context);
    if (!context.mounted) return false;
    if (wantsSignIn) {
      final encoded = Uri.encodeComponent(redirectFrom);
      context.push('${RouteNames.login}?from=$encoded');
    }
    return false;
  }

  static Future<void> handleWishlistToggle({
    required BuildContext context,
    required WidgetRef ref,
    required String productId,
    String fallbackRoute = RouteNames.home,
  }) async {
    if (!await ensureAuthenticated(
      context,
      ref,
      redirectFrom: fallbackRoute,
    )) {
      return;
    }

    final res =
        await ref.read(wishlistProvider.notifier).toggleWishlist(productId);
    if (!context.mounted) return;
    if (res.requiresAuth) {
      final wantsSignIn =
          await BuildoraFeedback.showSignInRequiredDialog(context);
      if (wantsSignIn && context.mounted) {
        final encoded = Uri.encodeComponent(fallbackRoute);
        context.push('${RouteNames.login}?from=$encoded');
      }
      return;
    }
    if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: res.success
            ? BuildoraFeedbackTone.success
            : BuildoraFeedbackTone.error,
      );
    }
  }

  static Future<void> handleAddToCart({
    required BuildContext context,
    required WidgetRef ref,
    required CartAddRequest request,
    required bool hasMultipleVariants,
    String fallbackRoute = RouteNames.home,
  }) async {
    if (!await ensureAuthenticated(
      context,
      ref,
      redirectFrom: fallbackRoute,
    )) {
      return;
    }
    if (!context.mounted) return;

    if (hasMultipleVariants) {
      await QuickVariantPickerSheet.show(
        context,
        productSlug: request.slug,
        productName: request.name,
      );
      return;
    }

    final res = await ref.read(cartProvider.notifier).addItem(request);
    if (!context.mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: '${request.name} added to cart.',
        tone: BuildoraFeedbackTone.success,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  static Future<void> handleStepQuantity({
    required BuildContext context,
    required WidgetRef ref,
    required String productId,
    String? variantId,
    required int nextQuantity,
  }) async {
    final res = await ref.read(cartProvider.notifier).updateQuantity(
          productId: productId,
          variantId: variantId,
          quantity: nextQuantity,
        );
    if (!context.mounted) return;
    if (!res.success && res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    } else if (res.success && res.message != null && nextQuantity <= 0) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.info,
      );
    }
  }
}
