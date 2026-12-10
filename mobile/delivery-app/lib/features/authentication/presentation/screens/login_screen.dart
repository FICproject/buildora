import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

/// Dedicated BUILDORA 60 Delivery Partner Mobile OTP Login screen.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(
      text: ref.read(loginControllerProvider).phoneInput,
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(loginControllerProvider.notifier).submit();
    if (ok && mounted) {
      context.push(RoutePaths.otpVerification);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(loginControllerProvider);
    final controller = ref.read(loginControllerProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _LoginBackdropPainter(),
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
                    vertical: AppSpacing.lg,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 40)
                          .clamp(0.0, double.infinity),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Centered BUILDORA 60 Mark + Wordmark + DELIVERY PARTNER pill
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppColors.brandBlue900,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.brandOrange500,
                                        width: 2,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x140F172A),
                                          blurRadius: 12,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'B',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 32,
                                        height: 1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  RichText(
                                    text: const TextSpan(
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.4,
                                        color: AppColors.brandBlue900,
                                      ),
                                      children: [
                                        TextSpan(text: 'BUILDORA '),
                                        TextSpan(
                                          text: '60',
                                          style: TextStyle(
                                            color: AppColors.brandOrange500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF5EB),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: const Color(0xFFFED7AA),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: const Text(
                                      'DELIVERY PARTNER',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: AppColors.brandOrange600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: AppSpacing.lg),

                            // Delivery Rider Illustration
                            const Center(
                              child: SizedBox(
                                width: 190,
                                height: 145,
                                child: CustomPaint(
                                  painter: _DeliveryRiderPainter(),
                                ),
                              ),
                            ),

                            const SizedBox(height: AppSpacing.lg),

                            if (formState.errorMessage != null) ...[
                              AuthErrorBanner(message: formState.errorMessage!),
                              const SizedBox(height: AppSpacing.md),
                            ],

                            // +91 | Mobile Number rounded input
                            Container(
                              height: 52,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 62,
                                    height: double.infinity,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        right: BorderSide(
                                          color: Color(0xFFE2E8F0),
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      '+91',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandBlue900,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      key: const Key('login_phone_field'),
                                      controller: _phoneController,
                                      enabled: !formState.isSubmitting,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.done,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      onChanged: controller.updatePhone,
                                      onSubmitted: (_) => _submitLogin(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: 'Mobile Number',
                                        hintStyle: TextStyle(
                                          color: Color(0xFF94A3B8),
                                          fontWeight: FontWeight.w500,
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: AppSpacing.md),

                            // Orange Send OTP Button
                            SizedBox(
                              height: 50,
                              child: ElevatedButton.icon(
                                key: const Key('login_request_otp_btn'),
                                onPressed: formState.isSubmitting
                                    ? null
                                    : _submitLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandOrange500,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: AppColors
                                      .brandOrange500
                                      .withValues(alpha: 0.65),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                icon: formState.isSubmitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          valueColor: AlwaysStoppedAnimation(
                                            Colors.white,
                                          ),
                                        ),
                                      )
                                    : const Icon(Icons.sms_outlined, size: 19),
                                label: const Text('Send OTP'),
                              ),
                            ),

                            const SizedBox(height: AppSpacing.md),

                            // OR Divider
                            const Row(
                              children: [
                                Expanded(
                                  child: Divider(color: Color(0xFFE2E8F0)),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'OR',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(color: Color(0xFFE2E8F0)),
                                ),
                              ],
                            ),

                            const SizedBox(height: AppSpacing.md),

                            // Outlined Register Button
                            SizedBox(
                              height: 50,
                              child: OutlinedButton.icon(
                                key: const Key('login_go_register_btn'),
                                onPressed: formState.isSubmitting
                                    ? null
                                    : () => context.push(RoutePaths.register),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.brandBlue900,
                                  side: const BorderSide(
                                    color: Color(0xFFCBD5E1),
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.person_add_alt_1_outlined,
                                  size: 19,
                                ),
                                label: const Text('Register'),
                              ),
                            ),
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

class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..color = const Color(0xFFEFF6FF)
      ..style = PaintingStyle.fill;

    final topPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.48, 0)
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.08,
        0,
        size.height * 0.09,
      )
      ..close();
    canvas.drawPath(topPath, wavePaint);

    final bottomPath = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width * 0.42, size.height)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.93,
        size.width,
        size.height * 0.90,
      )
      ..close();
    canvas.drawPath(bottomPath, wavePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DeliveryRiderPainter extends CustomPainter {
  const _DeliveryRiderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft circular halo
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.48),
      h * 0.42,
      Paint()..color = const Color(0xFFF1F5F9),
    );

    // Speed lines on right
    final speedPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.78, h * 0.52), Offset(w * 0.90, h * 0.52), speedPaint);
    canvas.drawLine(Offset(w * 0.80, h * 0.60), Offset(w * 0.94, h * 0.60), speedPaint);
    canvas.drawLine(Offset(w * 0.77, h * 0.68), Offset(w * 0.87, h * 0.68), speedPaint);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.48, h * 0.86), width: w * 0.58, height: 10),
      Paint()..color = const Color(0xFFE2E8F0),
    );

    // Rear & Front Wheels
    final tirePaint = Paint()..color = const Color(0xFF1E293B);
    final rimPaint = Paint()..color = const Color(0xFFE2E8F0);
    final rearWheel = Offset(w * 0.62, h * 0.76);
    final frontWheel = Offset(w * 0.30, h * 0.76);
    canvas.drawCircle(rearWheel, 16, tirePaint);
    canvas.drawCircle(rearWheel, 7, rimPaint);
    canvas.drawCircle(frontWheel, 16, tirePaint);
    canvas.drawCircle(frontWheel, 7, rimPaint);

    // Scooter body (Blue)
    final scooterBlue = Paint()..color = const Color(0xFF3B82F6);
    final scooterBody = Path()
      ..moveTo(w * 0.28, h * 0.72)
      ..quadraticBezierTo(w * 0.30, h * 0.50, w * 0.38, h * 0.48)
      ..lineTo(w * 0.42, h * 0.66)
      ..lineTo(w * 0.55, h * 0.66)
      ..quadraticBezierTo(w * 0.66, h * 0.56, w * 0.70, h * 0.68)
      ..lineTo(w * 0.62, h * 0.75)
      ..lineTo(w * 0.34, h * 0.75)
      ..close();
    canvas.drawPath(scooterBody, scooterBlue);

    // Handlebar stem
    canvas.drawLine(
      Offset(w * 0.35, h * 0.49),
      Offset(w * 0.38, h * 0.38),
      Paint()
        ..color = const Color(0xFF1E3A8A)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Delivery Box (Orange) with 'B'
    final boxRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.58, h * 0.39, w * 0.17, h * 0.19),
      const Radius.circular(5),
    );
    canvas.drawRRect(boxRect, Paint()..color = AppColors.brandOrange500);
    final tp = TextPainter(
      text: const TextSpan(
        text: 'B',
        style: TextStyle(
          color: AppColors.brandBlue900,
          fontWeight: FontWeight.w900,
          fontSize: 13,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        w * 0.58 + (w * 0.17 - tp.width) / 2,
        h * 0.39 + (h * 0.19 - tp.height) / 2,
      ),
    );

    // Rider legs (Navy)
    final pantsPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final legPath = Path()
      ..moveTo(w * 0.50, h * 0.52)
      ..lineTo(w * 0.42, h * 0.56)
      ..lineTo(w * 0.44, h * 0.70);
    canvas.drawPath(legPath, pantsPaint);

    // Rider torso (Orange shirt)
    final shirtPaint = Paint()..color = AppColors.brandOrange500;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.45, h * 0.32, w * 0.10, h * 0.21),
        const Radius.circular(8),
      ),
      shirtPaint,
    );

    // Rider arm reaching handlebar
    canvas.drawLine(
      Offset(w * 0.47, h * 0.37),
      Offset(w * 0.38, h * 0.41),
      Paint()
        ..color = AppColors.brandOrange500
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );

    // Rider head & helmet
    canvas.drawCircle(
      Offset(w * 0.49, h * 0.24),
      10,
      Paint()..color = const Color(0xFFFDBA74),
    );
    final helmetPath = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(w * 0.495, h * 0.23), radius: 11.5),
        3.0,
        3.4,
      );
    canvas.drawPath(helmetPath, Paint()..color = AppColors.brandOrange500);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
