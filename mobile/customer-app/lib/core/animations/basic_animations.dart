import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shared timing & easing tokens for BUILDORA 60 animations.
class BuildoraMotion {
  BuildoraMotion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration emphasis = Duration(milliseconds: 420);
  static const Duration splashDuration = Duration(milliseconds: 550);
  static const Curve defaultCurve = Curves.easeOutCubic;
  static const Curve springCurve = Curves.easeOutBack;
}

/// Fades a widget in smoothly on mount, or shows/hides via [visible].
class BuildoraFadeIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;

  const BuildoraFadeIn({
    super.key,
    required this.child,
    this.duration = BuildoraMotion.normal,
    this.curve = BuildoraMotion.defaultCurve,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: curve,
      builder: (_, value, childWidget) => value >= 0.999
          ? childWidget!
          : Opacity(opacity: value, child: childWidget),
      child: child,
    );
  }
}

/// Smoothly fades a widget out or transitions opacity cleanly based on [visible].
class BuildoraFadeOut extends StatelessWidget {
  final Widget child;
  final bool visible;
  final Duration duration;

  const BuildoraFadeOut({
    super.key,
    required this.child,
    this.visible = false,
    this.duration = BuildoraMotion.fast,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDuration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: effectiveDuration,
      curve: BuildoraMotion.defaultCurve,
      child: child,
    );
  }
}

/// Fades and slides a child into its resting offset.
class BuildoraSlideIn extends StatelessWidget {
  final Widget child;
  final Offset beginOffset;
  final Duration duration;

  const BuildoraSlideIn({
    super.key,
    required this.child,
    this.beginOffset = const Offset(0, 16),
    this.duration = BuildoraMotion.normal,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: BuildoraMotion.defaultCurve,
      builder: (_, t, childWidget) => t >= 0.999
          ? childWidget!
          : Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(
                  beginOffset.dx * (1 - t),
                  beginOffset.dy * (1 - t),
                ),
                child: childWidget,
              ),
            ),
      child: child,
    );
  }
}

/// Slides & fades a child out when [dismissed] becomes true.
class BuildoraSlideOut extends StatelessWidget {
  final Widget child;
  final bool dismissed;
  final Offset exitOffset;
  final Duration duration;

  const BuildoraSlideOut({
    super.key,
    required this.child,
    this.dismissed = true,
    this.exitOffset = const Offset(0.15, 0),
    this.duration = BuildoraMotion.fast,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDuration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
    return AnimatedSlide(
      offset: dismissed ? exitOffset : Offset.zero,
      duration: effectiveDuration,
      curve: BuildoraMotion.defaultCurve,
      child: AnimatedOpacity(
        opacity: dismissed ? 0 : 1,
        duration: effectiveDuration,
        child: child,
      ),
    );
  }
}

/// Subtle entrance scale transition without excessive bouncing.
class BuildoraScaleIn extends StatelessWidget {
  final Widget child;
  final double beginScale;
  final Duration duration;
  final Curve curve;

  const BuildoraScaleIn({
    super.key,
    required this.child,
    this.beginScale = 0.92,
    this.duration = BuildoraMotion.fast,
    this.curve = BuildoraMotion.defaultCurve,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: beginScale, end: 1),
      duration: duration,
      curve: curve,
      builder: (_, scale, childWidget) => Transform.scale(
        scale: scale,
        child: childWidget,
      ),
      child: child,
    );
  }
}

/// Smooth scale-down fade-out widget driven by [collapsed].
class BuildoraScaleOut extends StatelessWidget {
  final Widget child;
  final bool collapsed;
  final Duration duration;

  const BuildoraScaleOut({
    super.key,
    required this.child,
    this.collapsed = true,
    this.duration = BuildoraMotion.fast,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDuration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
    return AnimatedScale(
      scale: collapsed ? 0.85 : 1.0,
      duration: effectiveDuration,
      curve: BuildoraMotion.defaultCurve,
      child: AnimatedOpacity(
        opacity: collapsed ? 0.0 : 1.0,
        duration: effectiveDuration,
        child: child,
      ),
    );
  }
}

/// Continuous or toggled rotation animation cleanly disposing its controller.
class BuildoraRotation extends StatefulWidget {
  final Widget child;
  final bool continuous;
  final double turns;
  final Duration duration;

  const BuildoraRotation({
    super.key,
    required this.child,
    this.continuous = false,
    this.turns = 0,
    this.duration = const Duration(milliseconds: 1400),
  });

  @override
  State<BuildoraRotation> createState() => _BuildoraRotationState();
}

class _BuildoraRotationState extends State<BuildoraRotation>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.continuous) {
      _controller = AnimationController(vsync: this, duration: widget.duration)
        ..repeat();
    }
  }

  @override
  void didUpdateWidget(covariant BuildoraRotation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.continuous != oldWidget.continuous) {
      if (widget.continuous) {
        _controller ??=
            AnimationController(vsync: this, duration: widget.duration);
        _controller!.repeat();
      } else {
        _controller?.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return widget.child;

    if (widget.continuous && _controller != null) {
      return RotationTransition(turns: _controller!, child: widget.child);
    }

    return AnimatedRotation(
      turns: widget.turns,
      duration: BuildoraMotion.fast,
      curve: BuildoraMotion.defaultCurve,
      child: widget.child,
    );
  }
}

class BuildoraHero extends StatelessWidget {
  final Object tag;
  final Widget child;

  const BuildoraHero({
    super.key,
    required this.tag,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(tag: tag, child: child);
  }
}

class BuildoraPageTransitions {
  BuildoraPageTransitions._();

  static CustomTransitionPage<T> fadeSlidePage<T>({
    required LocalKey key,
    required Widget child,
    String? name,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      name: name,
      child: child,
      transitionDuration: BuildoraMotion.normal,
      reverseTransitionDuration: BuildoraMotion.fast,
      transitionsBuilder:
          (context, animation, secondaryAnimation, childWidget) {
        if (MediaQuery.disableAnimationsOf(context)) return childWidget;
        final curved = CurvedAnimation(
          parent: animation,
          curve: BuildoraMotion.defaultCurve,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.03, 0),
              end: Offset.zero,
            ).animate(curved),
            child: childWidget,
          ),
        );
      },
    );
  }

  static CustomTransitionPage<T> smoothFadePage<T>({
    required LocalKey key,
    required Widget child,
    String? name,
    Duration duration = const Duration(milliseconds: 350),
  }) {
    return CustomTransitionPage<T>(
      key: key,
      name: name,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: BuildoraMotion.fast,
      transitionsBuilder:
          (context, animation, secondaryAnimation, childWidget) {
        if (MediaQuery.disableAnimationsOf(context)) return childWidget;
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOut,
          ),
          child: childWidget,
        );
      },
    );
  }
}
