import 'package:flutter/material.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';

/// Reusable animated wishlist heart toggle button representing all 4 required
/// states: Not in Wishlist, In Wishlist, Loading, and Error.
class AnimatedWishlistButton extends StatelessWidget {
  final bool isWishlisted;
  final bool isLoading;
  final bool hasError;
  final double size;
  final bool outlinedBorder;
  final VoidCallback? onPressed;

  const AnimatedWishlistButton({
    super.key,
    required this.isWishlisted,
    this.isLoading = false,
    this.hasError = false,
    this.size = 34,
    this.outlinedBorder = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bgColor = hasError
        ? AppColors.errorBg
        : isWishlisted
            ? const Color(0xFFFFF1F2)
            : Colors.white.withValues(alpha: 0.94);
    final fgColor = hasError
        ? AppColors.error
        : isWishlisted
            ? const Color(0xFFE11D48)
            : AppColors.textSecondary;

    return Semantics(
      label: isLoading
          ? 'Updating wishlist'
          : hasError
              ? 'Retry wishlist action'
              : isWishlisted
                  ? 'Remove from wishlist'
                  : 'Save to wishlist',
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(size),
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: outlinedBorder
                  ? Border.all(
                      color: hasError
                          ? AppColors.error.withValues(alpha: 0.4)
                          : isWishlisted
                              ? const Color(0xFFFDA4AF)
                              : AppColors.border,
                    )
                  : null,
              boxShadow: outlinedBorder
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: isLoading
                ? SizedBox(
                    width: size * 0.44,
                    height: size * 0.44,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(fgColor),
                    ),
                  )
                : AnimatedSwitcher(
                    duration:
                        reduceMotion ? Duration.zero : BuildoraMotion.fast,
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: Tween<double>(begin: 0.72, end: 1.0).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Icon(
                      hasError
                          ? Icons.error_outline_rounded
                          : isWishlisted
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                      key: ValueKey<String>(
                        hasError ? 'err' : (isWishlisted ? 'on' : 'off'),
                      ),
                      size: size * 0.56,
                      color: fgColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
