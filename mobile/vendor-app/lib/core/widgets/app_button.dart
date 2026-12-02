import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum AppButtonVariant {
  primary,
  secondary,
  outline,
  danger,
}

/// Standardized accessible action button with loading state, press feedback,
/// and 48dp minimum touch target matching `apps/vendor-web`.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.fullWidth = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool fullWidth;
  final IconData? icon;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed != pressed) {
      setState(() => _isPressed = pressed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectivePressed = widget.isLoading ? null : widget.onPressed;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.isLoading) ...<Widget>[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(_foregroundColor),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ] else if (widget.icon != null) ...<Widget>[
          Icon(widget.icon, size: 18),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final Widget button = switch (widget.variant) {
      AppButtonVariant.primary => ElevatedButton(
          onPressed: effectivePressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: content,
        ),
      AppButtonVariant.secondary => ElevatedButton(
          onPressed: effectivePressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.textPrimary,
          ),
          child: content,
        ),
      AppButtonVariant.outline => OutlinedButton(
          onPressed: effectivePressed,
          child: content,
        ),
      AppButtonVariant.danger => ElevatedButton(
          onPressed: effectivePressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          child: content,
        ),
    };

    final animated = Listener(
      onPointerDown: effectivePressed != null ? (_) => _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _isPressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: button,
      ),
    );

    if (!widget.fullWidth) {
      return animated;
    }

    return SizedBox(
      width: double.infinity,
      child: animated,
    );
  }

  Color get _foregroundColor => switch (widget.variant) {
        AppButtonVariant.secondary => AppColors.textPrimary,
        AppButtonVariant.outline => AppColors.primary,
        AppButtonVariant.primary || AppButtonVariant.danger => Colors.white,
      };
}
