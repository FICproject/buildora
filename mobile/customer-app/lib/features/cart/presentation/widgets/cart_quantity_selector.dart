import 'package:flutter/material.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';

/// Shared BUILDORA 60 quantity stepper (`- qty +`) used across product cards,
/// Product Details sticky bars, and Cart vendor item rows.
class CartQuantitySelector extends StatelessWidget {
  final int quantity;
  final int minQuantity;
  final int maxQuantity;
  final bool isLoading;
  final bool compact;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  const CartQuantitySelector({
    super.key,
    required this.quantity,
    this.minQuantity = 1,
    this.maxQuantity = 9999,
    this.isLoading = false,
    this.compact = false,
    this.onIncrement,
    this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final height = compact ? 36.0 : 38.0;
    final btnWidth = compact ? 32.0 : 36.0;
    final canIncrement =
        !isLoading && (maxQuantity <= 0 || quantity < maxQuantity);
    final canDecrement = !isLoading && quantity > 0;
    final atRemoveFloor = quantity <= minQuantity;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.actionGreen,
        borderRadius: AppRadius.smAll,
        boxShadow: const [
          BoxShadow(
            color: Color(0x161E7E34),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Semantics(
            label: atRemoveFloor ? 'Remove item' : 'Decrease quantity',
            button: true,
            child: InkWell(
              onTap: canDecrement ? onDecrement : null,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(AppRadius.sm),
              ),
              child: SizedBox(
                width: btnWidth,
                height: height,
                child: Icon(
                  atRemoveFloor
                      ? Icons.delete_outline_rounded
                      : Icons.remove_rounded,
                  size: compact ? 16 : 17,
                  color: canDecrement
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
          Container(
            constraints: BoxConstraints(minWidth: compact ? 28 : 34),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: isLoading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : AnimatedSwitcher(
                    duration:
                        reduceMotion ? Duration.zero : BuildoraMotion.fast,
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: anim,
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Text(
                      '$quantity',
                      key: ValueKey<int>(quantity),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 12.5 : 13.5,
                      ),
                    ),
                  ),
          ),
          Semantics(
            label: 'Increase quantity',
            button: true,
            child: InkWell(
              onTap: canIncrement ? onIncrement : null,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(AppRadius.sm),
              ),
              child: SizedBox(
                width: btnWidth,
                height: height,
                child: Icon(
                  Icons.add_rounded,
                  size: compact ? 16 : 17,
                  color: canIncrement
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
