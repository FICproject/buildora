import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_spacing.dart';

/// Standard elevated/outlined operational card surface.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: AppRadius.lgAll,
      side: BorderSide(color: borderColor ?? AppColors.borderLight),
    );

    final card = Material(
      color: backgroundColor ?? Theme.of(context).cardTheme.color,
      shape: shape,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              customBorder: shape,
              child: Padding(padding: padding, child: child),
            )
          : Padding(padding: padding, child: child),
    );

    return card;
  }
}

/// Consistent section heading row with optional action CTA.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

enum AppStatusTone { info, success, warning, error, neutral }

/// High-contrast pill indicator for delivery/KYC/connection statuses.
class AppStatusBadge extends StatelessWidget {
  final String label;
  final AppStatusTone tone;

  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AppStatusTone.success => (AppColors.successBg, AppColors.safetyGreenDark),
      AppStatusTone.warning => (AppColors.warningBg, AppColors.warning),
      AppStatusTone.error => (AppColors.errorBg, AppColors.error),
      AppStatusTone.info => (AppColors.infoBg, AppColors.brandBlue900),
      AppStatusTone.neutral => (
          AppColors.surfaceSubtle,
          AppColors.textSecondary
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pillAll,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
