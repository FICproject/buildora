import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_radius.dart';

enum AppButtonVariant {
  primary,
  secondary,
  outlined,
  text,
  safety,
}

/// Standardized button enforcing >= 48dp touch targets, loading spinner, and
/// accessible disabled state across all Delivery Partner flows.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool expand;
  final IconData? leadingIcon;
  final String? semanticLabel;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.expand = true,
    this.leadingIcon,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;

    final content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == AppButtonVariant.outlined ||
                        variant == AppButtonVariant.text
                    ? AppColors.brandBlue900
                    : Colors.white,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 19),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    Widget btn;
    switch (variant) {
      case AppButtonVariant.primary:
        btn = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.brandOrange500,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.borderStrong,
            disabledForegroundColor: AppColors.textMuted,
            minimumSize: const Size(
              AppDimensions.minTouchTarget,
              AppDimensions.primaryButtonHeight,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
          ),
          child: content,
        );
      case AppButtonVariant.secondary:
        btn = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.brandBlue900,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.borderStrong,
            disabledForegroundColor: AppColors.textMuted,
            minimumSize: const Size(
              AppDimensions.minTouchTarget,
              AppDimensions.primaryButtonHeight,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
          ),
          child: content,
        );
      case AppButtonVariant.safety:
        btn = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.safetyGreen,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.borderStrong,
            disabledForegroundColor: AppColors.textMuted,
            minimumSize: const Size(
              AppDimensions.minTouchTarget,
              AppDimensions.primaryButtonHeight,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
          ),
          child: content,
        );
      case AppButtonVariant.outlined:
        btn = OutlinedButton(
          onPressed: effectiveOnPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.brandBlue900,
            side: const BorderSide(color: AppColors.borderStrong, width: 1.4),
            minimumSize: const Size(
              AppDimensions.minTouchTarget,
              AppDimensions.primaryButtonHeight,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
          ),
          child: content,
        );
      case AppButtonVariant.text:
        btn = TextButton(
          onPressed: effectiveOnPressed,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.brandBlue900,
            minimumSize: const Size(
              AppDimensions.minTouchTarget,
              AppDimensions.compactButtonHeight,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
          ),
          child: content,
        );
    }

    return Semantics(
      button: true,
      enabled: effectiveOnPressed != null,
      label: semanticLabel ?? label,
      child: expand ? SizedBox(width: double.infinity, child: btn) : btn,
    );
  }
}
