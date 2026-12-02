import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

enum BuildoraButtonVariant {
  brandOrange,
  actionGreen,
  navy,
  secondary,
  outline
}

/// Primary BUILDORA action button supporting brand accents, loading state, and subtle press feedback.
class BuildoraButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final BuildoraButtonVariant variant;
  final bool isLoading;
  final bool fullWidth;
  final IconData? leadingIcon;
  final double height;

  const BuildoraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BuildoraButtonVariant.brandOrange,
    this.isLoading = false,
    this.fullWidth = true,
    this.leadingIcon,
    this.height = 48,
  });

  @override
  State<BuildoraButton> createState() => _BuildoraButtonState();
}

class _BuildoraButtonState extends State<BuildoraButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDisabled = widget.onPressed == null || widget.isLoading;

    final (Color bg, Color fg, Color? border) = switch (widget.variant) {
      BuildoraButtonVariant.brandOrange => (
          AppColors.brandOrange500,
          Colors.white,
          null
        ),
      BuildoraButtonVariant.actionGreen => (
          AppColors.actionGreen,
          Colors.white,
          null
        ),
      BuildoraButtonVariant.navy => (
          AppColors.brandBlue900,
          Colors.white,
          null
        ),
      BuildoraButtonVariant.secondary => (
          AppColors.brandBlue50,
          AppColors.brandBlue900,
          AppColors.brandBlue100
        ),
      BuildoraButtonVariant.outline => (
          AppColors.surfaceWhite,
          AppColors.brandBlue900,
          AppColors.borderStrong
        ),
    };

    final child = AnimatedScale(
      scale: (_pressed && !isDisabled && !reduceMotion) ? 0.98 : 1.0,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 100),
      child: Material(
        color: isDisabled &&
                widget.variant != BuildoraButtonVariant.outline &&
                widget.variant != BuildoraButtonVariant.secondary
            ? AppColors.surfaceSubtle
            : bg,
        borderRadius: AppRadius.mdAll,
        child: InkWell(
          onTap: isDisabled ? null : widget.onPressed,
          onHighlightChanged: (v) {
            if (mounted) setState(() => _pressed = v);
          },
          borderRadius: AppRadius.mdAll,
          child: Container(
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: AppRadius.mdAll,
              border: border != null ? Border.all(color: border) : null,
            ),
            alignment: Alignment.center,
            child: widget.isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: (widget.variant == BuildoraButtonVariant.outline ||
                              widget.variant == BuildoraButtonVariant.secondary)
                          ? AppColors.brandBlue900
                          : Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize:
                        widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.leadingIcon != null) ...[
                        Icon(
                          widget.leadingIcon,
                          size: 18,
                          color: isDisabled ? AppColors.textMuted : fg,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDisabled ? AppColors.textMuted : fg,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    return widget.fullWidth
        ? SizedBox(width: double.infinity, child: child)
        : child;
  }
}

class BuildoraPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool fullWidth;
  final IconData? leadingIcon;

  const BuildoraPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.fullWidth = true,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraButton(
      label: label,
      onPressed: onPressed,
      variant: BuildoraButtonVariant.brandOrange,
      isLoading: isLoading,
      fullWidth: fullWidth,
      leadingIcon: leadingIcon,
    );
  }
}

class BuildoraSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool fullWidth;
  final IconData? leadingIcon;

  const BuildoraSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.fullWidth = true,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraButton(
      label: label,
      onPressed: onPressed,
      variant: BuildoraButtonVariant.secondary,
      isLoading: isLoading,
      fullWidth: fullWidth,
      leadingIcon: leadingIcon,
    );
  }
}

class BuildoraOutlinedButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool fullWidth;
  final IconData? leadingIcon;

  const BuildoraOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fullWidth = true,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraButton(
      label: label,
      onPressed: onPressed,
      variant: BuildoraButtonVariant.outline,
      fullWidth: fullWidth,
      leadingIcon: leadingIcon,
    );
  }
}

class BuildoraTextButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  const BuildoraTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color ?? AppColors.brandBlue700,
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
