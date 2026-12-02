import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/customer_user.dart';

/// Responsive brand background scaffold shared by Login, Registration, and OTP screens.
class AuthScreenShell extends StatelessWidget {
  final Widget child;
  final PreferredSizeWidget? appBar;

  const AuthScreenShell({
    super.key,
    required this.child,
    this.appBar,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: appBar,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle consistent architectural brand washes (non-intrusive, matches Splash)
          Positioned(
            top: -90,
            right: -70,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.brandBlue500.withValues(alpha: 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -110,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.brandOrange500.withValues(alpha: 0.10),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: ResponsiveContainer(
                maxWidth: 480,
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand header lockup with gentle scale + fade entrance.
class AuthBrandHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const AuthBrandHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BuildoraScaleIn(
          beginScale: 0.88,
          duration: BuildoraMotion.normal,
          child: BuildoraLogo(markSize: 36, showTagline: true),
        ),
        const SizedBox(height: AppSpacing.xxl),
        BuildoraFadeIn(
          duration: BuildoraMotion.normal,
          child: BuildoraSlideIn(
            beginOffset: const Offset(0, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Country code selector + rounded mobile number input field with animated focus ring.
class AuthPhoneInputField extends StatefulWidget {
  final AuthCountry selectedCountry;
  final ValueChanged<AuthCountry> onCountryChanged;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final bool enabled;
  final String label;
  final bool isRequired;
  final VoidCallback? onSubmitted;

  const AuthPhoneInputField({
    super.key,
    required this.selectedCountry,
    required this.onCountryChanged,
    required this.controller,
    required this.onChanged,
    this.errorText,
    this.enabled = true,
    this.label = 'Mobile Number',
    this.isRequired = true,
    this.onSubmitted,
  });

  @override
  State<AuthPhoneInputField> createState() => _AuthPhoneInputFieldState();
}

class _AuthPhoneInputFieldState extends State<AuthPhoneInputField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _focused = _focusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _openCountryPicker() async {
    if (!widget.enabled) return;
    final picked = await BuildoraFeedback.showBottomSheet<AuthCountry>(
      context: context,
      title: 'Select Country Code',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...AuthCountry.selectableCountries.map(
            (country) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: country.isSupported
                      ? AppColors.brandBlue50
                      : AppColors.surfaceSubtle,
                  borderRadius: AppRadius.smAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  country.isoCode,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: country.isSupported
                        ? AppColors.brandBlue900
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              title: Text(
                '${country.name} (${country.dialCode})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              subtitle: Text(
                country.isSupported
                    ? 'Active delivery & OTP supported'
                    : 'Currently unavailable for OTP delivery',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: country.isSupported
                          ? AppColors.actionGreen
                          : AppColors.textMuted,
                    ),
              ),
              trailing: widget.selectedCountry.isoCode == country.isoCode
                  ? const Icon(Icons.check_circle_rounded,
                      color: AppColors.brandBlue800)
                  : null,
              onTap: () => Navigator.of(context).pop(country),
            ),
          ),
        ],
      ),
    );
    if (picked != null) {
      widget.onCountryChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              widget.label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textBody,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (widget.isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.mdAll,
            border: Border.all(
              color: hasError
                  ? AppColors.error
                  : _focused
                      ? AppColors.brandBlue700
                      : AppColors.border,
              width: _focused || hasError ? 1.6 : 1,
            ),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: AppColors.brandBlue500.withValues(alpha: 0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Semantics(
                button: true,
                label:
                    'Select country code, current ${widget.selectedCountry.name} ${widget.selectedCountry.dialCode}',
                child: InkWell(
                  onTap: _openCountryPicker,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(AppRadius.md),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        right: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.selectedCountry.isoCode,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandBlue900,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.selectedCountry.dialCode,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  key: const Key('auth_phone_input'),
                  controller: widget.controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(
                        widget.selectedCountry.maxLength),
                  ],
                  onChanged: widget.onChanged,
                  onSubmitted: (_) => widget.onSubmitted?.call(),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                  decoration: InputDecoration(
                    hintText: widget.selectedCountry.isSupported
                        ? 'Enter 10-digit mobile number'
                        : 'Example: ${widget.selectedCountry.exampleHint}',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 14, color: AppColors.error),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  widget.errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Shaking error callout banner with optional Retry action for recoverable failures.
class AuthErrorBanner extends StatelessWidget {
  final String message;
  final int shakeKey;
  final VoidCallback? onRetry;

  const AuthErrorBanner({
    super.key,
    required this.message,
    required this.shakeKey,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraErrorShake(
      triggerKey: shakeKey,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                color: AppColors.error, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Interactive Terms & Privacy Policy links opening full legal sheets matching Customer Web.
class TermsAndPrivacyFooter extends StatelessWidget {
  const TermsAndPrivacyFooter({super.key});

  void _showPolicySheet(BuildContext context, {required bool isPrivacy}) {
    BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title:
          isPrivacy ? 'Privacy & Data Protection Policy' : 'Terms of Service',
      child: SingleChildScrollView(
        child: Text(
          isPrivacy
              ? '1. Information Collection\nWe collect customer contact credentials, site delivery coordinates, and GSTIN identifiers solely to fulfill material delivery and generate compliant tax invoices.\n\n'
                  '2. Payment & Session Security\nBUILDORA 60 does not store credit/debit card numbers or UPI MPINs. All sessions are protected by signed tokens and encrypted local storage.'
              : '1. General Agreement\nBy signing in and placing orders on BUILDORA 60, customers agree to our vendor-direct fulfilment guidelines, site offloading rules, and payment terms.\n\n'
                  '2. Commercial Pricing\nAll listed prices include applicable GST rates unless stated otherwise in an itemized GST breakdown.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                height: 1.55,
                color: AppColors.textBody,
              ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text(
          'By continuing, you agree to our',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        InkWell(
          onTap: () => _showPolicySheet(context, isPrivacy: false),
          child: Text(
            'Terms of Service',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue800,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
          ),
        ),
        Text(
          'and',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        InkWell(
          onTap: () => _showPolicySheet(context, isPrivacy: true),
          child: Text(
            'Privacy Policy',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue800,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
          ),
        ),
      ],
    );
  }
}

/// Explicit development-only OTP helper banner (never rendered in Production).
class DevOtpBanner extends StatelessWidget {
  final String devOtp;
  final VoidCallback onFillOtp;

  const DevOtpBanner({
    super.key,
    required this.devOtp,
    required this.onFillOtp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
        border:
            Border.all(color: AppColors.brandBlue500.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.terminal_rounded,
              color: AppColors.brandBlue800, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DEVELOPMENT MODE',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.brandBlue800,
                        letterSpacing: 0.7,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your Development OTP: $devOtp',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.brandBlue900,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
          BuildoraButton(
            label: 'Fill OTP',
            fullWidth: false,
            height: 36,
            onPressed: onFillOtp,
          ),
        ],
      ),
    );
  }
}
