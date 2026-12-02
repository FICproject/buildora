import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';

enum LegalDocumentType { terms, privacy }

/// Displays BUILDORA 60 Vendor Terms of Partnership or Privacy Policy inside a modal sheet.
class LegalPolicySheet extends StatelessWidget {
  const LegalPolicySheet({
    super.key,
    required this.type,
  });

  final LegalDocumentType type;

  static Future<void> show(
    BuildContext context, {
    required LegalDocumentType type,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => LegalPolicySheet(type: type),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTerms = type == LegalDocumentType.terms;
    final title = isTerms
        ? 'BUILDORA 60 Vendor Terms of Partnership'
        : 'BUILDORA 60 Vendor Privacy & Data Policy';

    final sections = isTerms
        ? const <_PolicySection>[
            _PolicySection(
              heading: '1. Authorized Supplier Onboarding',
              body:
                  'Vendors must provide accurate legal entity, contact, and registered business address details. Operational catalog and order fulfilment access unlocks only after compliance approval.',
            ),
            _PolicySection(
              heading: '2. Order Fulfilment & Pickup Compliance',
              body:
                  'Approved vendors must confirm orders accurately, maintain real-time stock counts across registered pickup warehouses, and prepare shipments before dispatch handoff.',
            ),
            _PolicySection(
              heading: '3. Account Security & Suspension',
              body:
                  'Account credentials and OTP codes must never be shared. Accounts violating material quality, tax, or compliance standards may be restricted or suspended by BUILDORA 60.',
            ),
          ]
        : const <_PolicySection>[
            _PolicySection(
              heading: '1. Authentication & Credential Security',
              body:
                  'Passwords are verified securely on BUILDORA servers and are never stored locally on your device. Session tokens are protected in encrypted device keychains.',
            ),
            _PolicySection(
              heading: '2. Business & Compliance Data Usage',
              body:
                  'Contact details, business registration metadata, and warehouse addresses are used strictly for vendor verification, order dispatch coordination, GST invoicing, and settlement payouts.',
            ),
            _PolicySection(
              heading: '3. Compliance Support',
              body:
                  'For privacy or compliance inquiries, reach the BUILDORA Merchant Compliance Desk at compliance@buildora.in or 1800-60-BUILD.',
            ),
          ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: AppTextStyles.titleLarge.copyWith(
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: sections
                    .map(
                      (section) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              section.heading,
                              style: AppTextStyles.labelLarge.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              section.body,
                              style: AppTextStyles.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _PolicySection {
  const _PolicySection({
    required this.heading,
    required this.body,
  });

  final String heading;
  final String body;
}
