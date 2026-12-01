import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'basic_animations.dart';

/// Smoothly swaps between loading, empty/error, and content widgets.
class BuildoraLoadingSwitcher extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const BuildoraLoadingSwitcher({
    super.key,
    required this.child,
    this.duration = BuildoraMotion.fast,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDuration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
    return AnimatedSwitcher(
      duration: effectiveDuration,
      switchInCurve: BuildoraMotion.defaultCurve,
      child: child,
    );
  }
}

/// Subtle branded arc/dots loading indicator without fake percentage text.
class BuildoraAnimatedLoader extends StatefulWidget {
  final Color color;
  final double size;

  const BuildoraAnimatedLoader({
    super.key,
    this.color = AppColors.brandOrange500,
    this.size = 28,
  });

  @override
  State<BuildoraAnimatedLoader> createState() => _BuildoraAnimatedLoaderState();
}

class _BuildoraAnimatedLoaderState extends State<BuildoraAnimatedLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: CircularProgressIndicator(
          strokeWidth: 2.6,
          color: widget.color,
        ),
      );
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => CustomPaint(
          painter: _ArcLoaderPainter(
            progress: _controller.value,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _ArcLoaderPainter extends CustomPainter {
  final double progress;
  final Color color;

  _ArcLoaderPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - 4) / 2;

    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2;

    final startAngle = progress * 2 * math.pi - math.pi / 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 0.85,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Animated drawn success checkmark using Flutter [CustomPainter].
class BuildoraSuccessCheckmark extends StatefulWidget {
  final double size;
  final Color color;
  final Duration duration;

  const BuildoraSuccessCheckmark({
    super.key,
    this.size = 64,
    this.color = AppColors.actionGreen,
    this.duration = const Duration(milliseconds: 650),
  });

  @override
  State<BuildoraSuccessCheckmark> createState() =>
      _BuildoraSuccessCheckmarkState();
}

class _BuildoraSuccessCheckmarkState extends State<BuildoraSuccessCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => CustomPaint(
          painter: _CheckmarkPainter(
            progress: reduceMotion ? 1.0 : _controller.value,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  final double progress;
  final Color color;

  _CheckmarkPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;

    final fillPaint = Paint()..color = color.withValues(alpha: 0.12);
    canvas.drawCircle(center, radius, fillPaint);

    final circlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final circleProgress = (progress / 0.55).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * circleProgress,
      false,
      circlePaint,
    );

    if (progress > 0.45) {
      final checkProgress = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
      final p1 = Offset(size.width * 0.28, size.height * 0.52);
      final p2 = Offset(size.width * 0.44, size.height * 0.67);
      final p3 = Offset(size.width * 0.73, size.height * 0.36);

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (checkProgress <= 0.45) {
        final t = checkProgress / 0.45;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * t,
          p1.dy + (p2.dy - p1.dy) * t,
        );
      } else {
        final t = (checkProgress - 0.45) / 0.55;
        path.lineTo(p2.dx, p2.dy);
        path.lineTo(
          p2.dx + (p3.dx - p2.dx) * t,
          p2.dy + (p3.dy - p2.dy) * t,
        );
      }

      final checkPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, checkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Horizontal shake feedback triggered whenever [triggerKey] increments.
class BuildoraErrorShake extends StatefulWidget {
  final Widget child;
  final int triggerKey;

  const BuildoraErrorShake({
    super.key,
    required this.child,
    this.triggerKey = 0,
  });

  @override
  State<BuildoraErrorShake> createState() => _BuildoraErrorShakeState();
}

class _BuildoraErrorShakeState extends State<BuildoraErrorShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didUpdateWidget(covariant BuildoraErrorShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerKey != oldWidget.triggerKey && widget.triggerKey > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (_, childWidget) {
        final dx = math.sin(_controller.value * math.pi * 4) *
            8 *
            (1 - _controller.value);
        return Transform.translate(offset: Offset(dx, 0), child: childWidget);
      },
    );
  }
}

/// Gentle amber pulse wrapper for warning alerts.
class BuildoraWarningPulse extends StatefulWidget {
  final Widget child;

  const BuildoraWarningPulse({super.key, required this.child});

  @override
  State<BuildoraWarningPulse> createState() => _BuildoraWarningPulseState();
}

class _BuildoraWarningPulseState extends State<BuildoraWarningPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.72, end: 1.0).animate(_controller),
      child: widget.child,
    );
  }
}

/// UI animation foundation for Phase 10 Razorpay Payment Success screen/sheet.
class BuildoraPaymentSuccessFoundation extends StatelessWidget {
  final String title;
  final String subtitle;

  const BuildoraPaymentSuccessFoundation({
    super.key,
    this.title = 'Payment Verified',
    this.subtitle = 'Your transaction is confirmed.',
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraScaleIn(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BuildoraSuccessCheckmark(size: 72),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// UI animation foundation for Phase 12 Order Confirmation view.
class BuildoraOrderConfirmationFoundation extends StatelessWidget {
  final String orderLabel;
  final String subtitle;

  const BuildoraOrderConfirmationFoundation({
    super.key,
    this.orderLabel = 'Order Confirmed',
    this.subtitle = 'Your order has been forwarded to the vendor.',
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraSlideIn(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BuildoraSuccessCheckmark(
            size: 76,
            color: AppColors.brandBlue700,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(orderLabel, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
