import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../support/presentation/providers/support_providers.dart';

/// Verified Privacy Policy, Terms & Conditions, and Data Usage viewer (`RouteNames.legalPolicy`).
/// Content aligns with `apps/customer-web/src/pages/StaticPages.tsx`.
class LegalPolicyScreen extends ConsumerStatefulWidget {
  final String policyType;

  const LegalPolicyScreen({
    super.key,
    required this.policyType,
  });

  @override
  ConsumerState<LegalPolicyScreen> createState() => _LegalPolicyScreenState();
}

class _LegalPolicyScreenState extends ConsumerState<LegalPolicyScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(supportHomeProvider).contact.websiteUrl == null) {
        ref.read(supportHomeProvider.notifier).load();
      }
    });
  }

  Future<void> _openPortal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final normalized = widget.policyType.trim().toLowerCase();
    final contact = ref.watch(supportHomeProvider).contact;
    final policy = _resolvePolicy(normalized);

    return Scaffold(
      key: const Key('legal_policy_screen_root'),
      appBar: AppBar(title: Text(policy.title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: ResponsiveContainer(
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(
                        color: Theme.of(context).colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        policy.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final section in policy.sections) ...[
                        Text(
                          section.heading,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          section.body,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    height: 1.5,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (contact.supportEmail != null ||
                          contact.websiteUrl != null) ...[
                        const Divider(height: AppSpacing.lg),
                        Text(
                          'Official Company Channels',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        if (contact.supportEmail != null)
                          Text(
                            'Support Email: ${contact.supportEmail}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (contact.supportPhone != null)
                          Text(
                            'Helpline: ${contact.supportPhone}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (contact.websiteUrl != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          BuildoraOutlinedButton(
                            label: 'View on Official Website',
                            leadingIcon: Icons.open_in_new_rounded,
                            onPressed: () {
                              final base = contact.websiteUrl!
                                  .replaceAll(RegExp(r'/$'), '');
                              final path = switch (normalized) {
                                'terms' => '/terms-and-conditions',
                                'shipping' => '/shipping-policy',
                                'refund' => '/refund-policy',
                                'return' => '/return-policy',
                                _ => '/privacy-policy',
                              };
                              _openPortal('$base$path');
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _PolicyContent _resolvePolicy(String type) {
    switch (type) {
      case 'terms':
        return const _PolicyContent(
          title: 'Terms & Conditions',
          sections: [
            _PolicySection(
              heading: '1. General Agreement',
              body:
                  'By placing orders on BUILDORA 60, customers agree to our serviceability terms, site offloading guidelines, and payment schedules.',
            ),
            _PolicySection(
              heading: '2. Commercial Pricing & GST',
              body:
                  'All listed rates include GST at applicable statutory rates (18% or 28% depending on material classification). Orders, invoices, and payment ledger records are retained as legally required.',
            ),
          ],
        );
      case 'shipping':
        return const _PolicyContent(
          title: 'Shipping & Site Delivery Policy',
          sections: [
            _PolicySection(
              heading: '1. Delivery Speeds & Windows',
              body:
                  'BUILDORA 60 offers ASAP 60-Minute Site Dispatch for tools, fasteners, electricals, plumbing, and scheduled slots for bulk cement and sheet deliveries.',
            ),
            _PolicySection(
              heading: '2. Vehicle Access & Offloading',
              body:
                  'Delivery partners transport materials to the nearest accessible vehicular gate or site point.',
            ),
          ],
        );
      case 'refund':
      case 'return':
        return const _PolicyContent(
          title: 'Return, Refund & Cancellation Policy',
          sections: [
            _PolicySection(
              heading: '1. Return Window',
              body:
                  'Unused, factory-sealed materials in resalable condition are eligible for return per category policy within 48 hours of delivery.',
            ),
            _PolicySection(
              heading: '2. Refund Processing',
              body:
                  'Verified refunds for prepaid UPI/Card/NetBanking orders are credited to the original payment source within 3–5 business days or credited directly to Buildora Wallet.',
            ),
          ],
        );
      case 'data-usage':
        return const _PolicyContent(
          title: 'Data Usage & Security',
          sections: [
            _PolicySection(
              heading: '1. Credential & Session Protection',
              body:
                  'Authentication access and refresh tokens are encrypted in device Secure Storage and never written to unencrypted preferences or logs.',
            ),
            _PolicySection(
              heading: '2. Profile Media & Order Retention',
              body:
                  'Customer profile photos are stored securely on backend storage with magic-byte verification. Completed order records, GST tax invoices, and wallet/payment ledger histories are retained according to statutory financial rules.',
            ),
          ],
        );
      default:
        return const _PolicyContent(
          title: 'Privacy & Data Protection Policy',
          sections: [
            _PolicySection(
              heading: '1. Information Collection',
              body:
                  'We collect customer contact credentials, site delivery coordinates, and GSTIN identifiers solely to fulfill material delivery and generate compliant tax invoices.',
            ),
            _PolicySection(
              heading: '2. Payment Security',
              body:
                  'BUILDORA 60 does not store credit/debit card numbers or UPI MPINs. All online payments are routed through PCI-DSS compliant Razorpay infrastructure.',
            ),
          ],
        );
    }
  }
}

class _PolicyContent {
  final String title;
  final List<_PolicySection> sections;

  const _PolicyContent({required this.title, required this.sections});
}

class _PolicySection {
  final String heading;
  final String body;

  const _PolicySection({required this.heading, required this.body});
}
