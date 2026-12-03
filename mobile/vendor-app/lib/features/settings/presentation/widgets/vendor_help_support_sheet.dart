import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';

/// Displays BUILDORA 60 Partner Support & Compliance contact details, FAQs,
/// account closure policy, and a navigation shortcut to the Support module.
class VendorHelpSupportSheet extends StatelessWidget {
  const VendorHelpSupportSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => const VendorHelpSupportSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: AppSpacing.screenPadding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.support_agent_rounded, color: colors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Help & Partner Support',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Divider(),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Partner Support Desk',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Email: vendor-support@buildora60.in\n'
                    '• Helpline: +91 1800-108-6060 (Mon–Sat, 07:00 AM – 09:00 PM)\n'
                    '• Escalation SLA: 4 business hours for active order & settlement issues',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Compliance & Account Closure Policy',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Account deactivation or permanent closure is processed through BUILDORA 60 Compliance Review so open customer orders, dispatch stock, and pending settlements are reconciled safely before restriction.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Quick Guides',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• KYC & Tax IDs: Upload or replace compliance documents inside Business Profile > KYC Vault.\n'
                    '• Bank Account Changes: Updating account number or IFSC in Payments re-triggers compliance verification.\n'
                    '• Warehouses: Configure pickup addresses & default dispatch hubs in Warehouses.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Open Support Ticket Center',
            icon: Icons.confirmation_number_outlined,
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push(RoutePaths.support);
            },
          ),
        ],
      ),
    );
  }
}
