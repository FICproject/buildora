import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';

/// Displays authoritative BUILDORA 60 Delivery Partner Terms & Privacy disclosures.
void showPartnerLegalSheet(
  BuildContext context, {
  String title = 'Delivery Partner Terms & Privacy Policy',
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final textTheme = Theme.of(ctx).textTheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (ctx, scrollCtrl) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollCtrl,
                    child: Text(
                      '1. Independent Partner Onboarding & Verification\n'
                      'Account activation requires Identity, Driving Licence, Vehicle Registration, and Bank Proof verification (KYC Phase 4) reviewed by Company Admin.\n\n'
                      '2. Operational Location & Live Tracking Privacy\n'
                      'GPS location telemetry runs only while you are marked Online or assigned to an active pickup/delivery to calculate ETA and protect high-value construction dispatches.\n\n'
                      '3. Identity, Vehicle & Financial Data Protection\n'
                      'Aadhaar, PAN, Driving Licence, and Payout Bank numbers are encrypted at rest on backend servers and returned exclusively in masked form. Identity documents are locked post-approval and require Admin re-verification to modify.\n\n'
                      '4. Delivery Integrity & Security\n'
                      'Warehouse pickup verification and customer 4-digit OTP Proof of Delivery are mandatory. Access and refresh tokens remain stored strictly inside encrypted device keystore storage and are revoked on secure logout.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Close',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
