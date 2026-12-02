import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'basic_animations.dart';

/// Tactile press-scale feedback wrapper for cards and interactive tiles.
class BuildoraTapFeedback extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius? borderRadius;

  const BuildoraTapFeedback({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
    this.borderRadius,
  });

  @override
  State<BuildoraTapFeedback> createState() => _BuildoraTapFeedbackState();
}

class _BuildoraTapFeedbackState extends State<BuildoraTapFeedback> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final inner = AnimatedScale(
      scale: (_pressed && !reduceMotion) ? widget.pressedScale : 1.0,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 100),
      curve: BuildoraMotion.defaultCurve,
      child: widget.onTap == null
          ? widget.child
          : Material(
              color: Colors.transparent,
              borderRadius: widget.borderRadius ?? AppRadius.lgAll,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: widget.borderRadius ?? AppRadius.lgAll,
                child: widget.child,
              ),
            ),
    );

    return Listener(
      onPointerDown: (_) {
        if (mounted) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (mounted) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (mounted) setState(() => _pressed = false);
      },
      child: inner,
    );
  }
}

/// Animated wishlist heart icon with pop scale transition.
class BuildoraHeartAnimation extends StatelessWidget {
  final bool isLiked;
  final VoidCallback? onTap;
  final double size;

  const BuildoraHeartAnimation({
    super.key,
    required this.isLiked,
    this.onTap,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return IconButton(
      onPressed: onTap,
      tooltip: isLiked ? 'Remove from wishlist' : 'Add to wishlist',
      icon: AnimatedSwitcher(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
          child: child,
        ),
        child: Icon(
          isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey<bool>(isLiked),
          size: size,
          color: isLiked ? AppColors.error : AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// Add-to-cart visual pulse wrapper ready for Phase 7/8 cart actions.
class BuildoraAddToCartFoundation extends StatelessWidget {
  final bool added;
  final Widget child;

  const BuildoraAddToCartFoundation({
    super.key,
    required this.added,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: (added && !reduceMotion) ? 1.03 : 1.0,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      curve: BuildoraMotion.defaultCurve,
      child: child,
    );
  }
}

/// Smooth animated numeric counter for quantities, totals, and badges.
class BuildoraAnimatedCounter extends StatelessWidget {
  final int value;
  final TextStyle? style;

  const BuildoraAnimatedCounter({
    super.key,
    required this.value,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.25),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: Text(
        '$value',
        key: ValueKey<int>(value),
        style: style ?? Theme.of(context).textTheme.labelLarge,
      ),
    );
  }
}

/// Animated icon switcher for toggleable state indicators (expand/bookmark/check).
class BuildoraAnimatedIcon extends StatelessWidget {
  final IconData activeIcon;
  final IconData inactiveIcon;
  final bool isActive;
  final Color? activeColor;
  final Color? inactiveColor;
  final double size;

  const BuildoraAnimatedIcon({
    super.key,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.isActive,
    this.activeColor,
    this.inactiveColor,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
      transitionBuilder: (child, anim) =>
          ScaleTransition(scale: anim, child: child),
      child: Icon(
        isActive ? activeIcon : inactiveIcon,
        key: ValueKey<bool>(isActive),
        size: size,
        color: isActive
            ? (activeColor ?? AppColors.brandBlue900)
            : (inactiveColor ?? AppColors.textSecondary),
      ),
    );
  }
}

/// Reusable animated segmented tab strip with smooth pill highlight.
class BuildoraAnimatedTabStrip extends StatelessWidget {
  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const BuildoraAnimatedTabStrip({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final selected = idx == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(idx),
              child: AnimatedContainer(
                duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                curve: BuildoraMotion.defaultCurve,
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.brandBlue900 : Colors.transparent,
                  borderRadius: AppRadius.smAll,
                ),
                alignment: Alignment.center,
                child: Text(
                  tabs[idx],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
