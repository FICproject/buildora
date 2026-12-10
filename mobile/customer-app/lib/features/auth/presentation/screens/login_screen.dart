import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_widgets.dart';

/// Customer Sign In screen implementing the BUILDORA 60 OTP authentication flow.
/// Reuses `/api/v1/auth/request-otp` and `/api/v1/auth/verify-otp` for both
/// existing customer sign-in and seamless new customer creation.
class LoginScreen extends ConsumerStatefulWidget {
  final String? redirectFrom;

  const LoginScreen({
    super.key,
    this.redirectFrom,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    final initialState = ref.read(loginProvider);
    _nameController = TextEditingController(text: initialState.fullNameInput);
    _phoneController = TextEditingController(text: initialState.phoneInput);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmitOtp() async {
    FocusScope.of(context).unfocus();
    final ok = await ref
        .read(loginProvider.notifier)
        .submit(redirectTo: widget.redirectFrom);
    if (ok && mounted) {
      context.push(RouteNames.otp);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginProvider);
    final authState = ref.watch(authFoundationProvider);
    final notifier = ref.read(loginProvider.notifier);

    final canReturnToGuest = authState.isGuest || context.canPop();

    return Scaffold(
      key: const Key('login_screen_root'),
      backgroundColor: const Color(0xFFFDFDFE),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Top-right soft peach wave + bottom architectural skyline & warm wave
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SignInBackdropPainter(),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: AppSpacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 32)
                          .clamp(0.0, double.infinity),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (canReturnToGuest)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IconButton(
                                  key: const Key('login_back_btn'),
                                  tooltip: 'Back to browsing',
                                  onPressed: loginState.isLoading
                                      ? null
                                      : () {
                                          if (context.canPop()) {
                                            context.pop();
                                          } else {
                                            context.go(RouteNames.home);
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              )
                            else
                              const SizedBox(height: AppSpacing.lg),

                            // Centered BUILDORA 60 Logo
                            const Center(
                              child: BuildoraLogo(
                                markSize: 48,
                                showTagline: false,
                                stackWordmarkBelow: true,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),

                            // Main Heading
                            Text(
                              'Welcome to BUILDORA 60',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                    letterSpacing: -0.3,
                                  ),
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            // Subtitle
                            Text(
                              'Sign in to access your Buildora account, orders, and saved details.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: const Color(0xFF64748B),
                                    height: 1.45,
                                  ),
                            ),

                            if (authState.isSessionExpired) ...[
                              const SizedBox(height: AppSpacing.lg),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.brandOrange50,
                                  borderRadius: AppRadius.mdAll,
                                  border: Border.all(
                                    color: AppColors.brandOrange500
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  'Your session expired. Sign in again to continue securely.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.brandBlue900,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],

                            const SizedBox(height: AppSpacing.xxl),

                            // Full Name Label
                            Text(
                              'Full Name',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            TextField(
                              key: const Key('auth_name_input'),
                              controller: _nameController,
                              enabled: !loginState.isLoading,
                              keyboardType: TextInputType.name,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              onChanged: notifier.updateFullName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Enter your full name',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontWeight: FontWeight.w400,
                                ),
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 20,
                                  color: Color(0xFF64748B),
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 15,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: loginState.fullNameError != null
                                        ? AppColors.error
                                        : const Color(0xFFE2E8F0),
                                    width: 1.2,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: loginState.fullNameError != null
                                        ? AppColors.error
                                        : AppColors.brandBlue800,
                                    width: 1.6,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                ),
                              ),
                            ),

                            if (loginState.fullNameError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                loginState.fullNameError!,
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],

                            const SizedBox(height: AppSpacing.md),

                            // Mobile Number Label
                            Text(
                              'Mobile Number',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            // Mobile Number Input with +91 prefix
                            TextField(
                              key: const Key('auth_phone_input'),
                              controller: _phoneController,
                              enabled: !loginState.isLoading,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.done,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d+\s-]'),
                                ),
                                LengthLimitingTextInputFormatter(15),
                              ],
                              onChanged: notifier.updatePhone,
                              onSubmitted: (_) {
                                if (loginState.isFormValid) {
                                  _handleSubmitOtp();
                                }
                              },
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Enter 10-digit mobile number',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontWeight: FontWeight.w400,
                                ),
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.only(
                                    left: 14,
                                    right: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '+91',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 0,
                                  minHeight: 0,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 15,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: loginState.phoneError != null
                                        ? AppColors.error
                                        : const Color(0xFFE2E8F0),
                                    width: 1.2,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: loginState.phoneError != null
                                        ? AppColors.error
                                        : AppColors.brandBlue800,
                                    width: 1.6,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                ),
                              ),
                            ),

                            if (loginState.phoneError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                loginState.phoneError!,
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],

                            if (loginState.serverError != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              AuthErrorBanner(
                                message: loginState.serverError!,
                                shakeKey: loginState.shakeKey,
                                onRetry: loginState.isLoading
                                    ? null
                                    : _handleSubmitOtp,
                              ),
                            ],

                            const SizedBox(height: AppSpacing.lg),

                            // Primary CTA
                            SizedBox(
                              height: 52,
                              child: ElevatedButton(
                                key: const Key('login_submit_otp_btn'),
                                onPressed:
                                    loginState.isLoading || !loginState.isFormValid
                                        ? null
                                        : _handleSubmitOtp,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandOrange500,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: AppColors
                                      .brandOrange500
                                      .withValues(alpha: 0.45),
                                  disabledForegroundColor:
                                      Colors.white.withValues(alpha: 0.85),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                child: loginState.isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          valueColor: AlwaysStoppedAnimation(
                                            Colors.white,
                                          ),
                                        ),
                                      )
                                    : const Text('Continue'),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 16,
                                  color: Color(0xFF059669),
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Instant OTP Verification • Safe & Encrypted',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SignInBackdropPainter extends CustomPainter {
  const _SignInBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Top-right soft warm peach curve matching reference
    final topWave = Path()
      ..moveTo(size.width * 0.56, 0)
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.085,
        size.width,
        size.height * 0.09,
      )
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      topWave,
      Paint()..color = const Color(0xFFFDF1E8),
    );

    // Subtle construction skyline + cranes at bottom
    final skylinePaint = Paint()
      ..color = const Color(0xFF94A3B8).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final baseY = size.height * 0.90;
    final buildings = <Rect>[
      Rect.fromLTWH(size.width * 0.06, baseY - 72, 34, 72),
      Rect.fromLTWH(size.width * 0.16, baseY - 54, 42, 54),
      Rect.fromLTWH(size.width * 0.28, baseY - 78, 38, 78),
      Rect.fromLTWH(size.width * 0.42, baseY - 96, 46, 96),
      Rect.fromLTWH(size.width * 0.57, baseY - 62, 36, 62),
      Rect.fromLTWH(size.width * 0.70, baseY - 82, 44, 82),
      Rect.fromLTWH(size.width * 0.85, baseY - 58, 34, 58),
    ];
    for (final b in buildings) {
      canvas.drawRect(b, skylinePaint);
      // subtle floor grid lines
      for (double y = b.top + 10; y < b.bottom - 6; y += 11) {
        canvas.drawLine(
          Offset(b.left + 5, y),
          Offset(b.right - 5, y),
          skylinePaint,
        );
      }
    }

    // Left tower crane silhouette
    final leftCraneX = size.width * 0.14;
    final leftCraneTop = baseY - 122;
    canvas.drawLine(
      Offset(leftCraneX, baseY),
      Offset(leftCraneX, leftCraneTop),
      skylinePaint,
    );
    canvas.drawLine(
      Offset(leftCraneX - 38, leftCraneTop + 10),
      Offset(leftCraneX + 76, leftCraneTop + 2),
      skylinePaint,
    );
    canvas.drawLine(
      Offset(leftCraneX, leftCraneTop - 10),
      Offset(leftCraneX + 54, leftCraneTop + 4),
      skylinePaint,
    );

    // Right tower crane silhouette
    final rightCraneX = size.width * 0.78;
    final rightCraneTop = baseY - 134;
    canvas.drawLine(
      Offset(rightCraneX, baseY),
      Offset(rightCraneX, rightCraneTop),
      skylinePaint,
    );
    canvas.drawLine(
      Offset(rightCraneX - 72, rightCraneTop + 8),
      Offset(rightCraneX + 46, rightCraneTop + 2),
      skylinePaint,
    );
    canvas.drawLine(
      Offset(rightCraneX, rightCraneTop - 12),
      Offset(rightCraneX - 52, rightCraneTop + 7),
      skylinePaint,
    );
    canvas.drawLine(
      Offset(rightCraneX - 36, rightCraneTop + 6),
      Offset(rightCraneX - 36, rightCraneTop + 34),
      skylinePaint,
    );

    // Bottom layered orange waves
    final backWave = Path()
      ..moveTo(0, size.height * 0.90)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.85,
        size.width * 0.54,
        size.height * 0.91,
      )
      ..quadraticBezierTo(
        size.width * 0.80,
        size.height * 0.96,
        size.width,
        size.height * 0.88,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      backWave,
      Paint()..color = const Color(0xFFFDE6D6),
    );

    final frontWave = Path()
      ..moveTo(0, size.height * 0.93)
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.99,
        size.width * 0.65,
        size.height * 0.92,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.88,
        size.width,
        size.height * 0.92,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      frontWave,
      Paint()..color = const Color(0xFFF6C29C),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
