import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../providers/cart_providers.dart';

/// Shared AppBar Cart icon button displaying an animated item count badge
/// only when items exist in the shared Cart state.
class CartBadgeActionButton extends ConsumerWidget {
  final Key? buttonKey;
  final Color iconColor;

  const CartBadgeActionButton({
    super.key,
    this.buttonKey,
    this.iconColor = AppColors.brandBlue900,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartBadgeProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return IconButton(
      key: buttonKey,
      tooltip: 'My Cart',
      onPressed: () => context.push(RouteNames.cart),
      icon: AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
          child: child,
        ),
        child: Badge(
          key: ValueKey<int>(count),
          isLabelVisible: count > 0,
          label: Text(count > 99 ? '99+' : '$count'),
          backgroundColor: AppColors.brandOrange500,
          textColor: Colors.white,
          child: Icon(
            Icons.shopping_bag_outlined,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
