import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/support_providers.dart';

/// About BUILDORA 60 (`RouteNames.about`).
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(supportHomeProvider).contact;

    return Scaffold(
      key: const Key('about_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('About BUILDORA 60')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: StatusBadge(
                      label: 'ABOUT BUILDORA 60',
                      tone: StatusBadgeTone.orange,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Reimagining Construction Materials Supply in India',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'We eliminate site downtime, delivery delays, and middleman markups by connecting contractors, builders, and homeowners directly to regional automated dark stores.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Our Mission',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'In modern construction, time is money. A delay in receiving 10 bags of cement or a few coils of wire can halt an entire team of masons or electricians for an entire workday. BUILDORA 60 was built on a singular promise: Build Smart. Deliver Fast.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary, height: 1.5),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Hyperlocal Dark Store Infrastructure',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Operating through dense networks of mechanized fulfillment hubs across top urban centers, our electric mini-trucks and heavy carriers ensure materials reach your exact job site gate in as fast as 60 minutes.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary, height: 1.5),
                        ),
                        const Divider(height: AppSpacing.xl),
                        LayoutBuilder(
                          builder: (ctx, constraints) {
                            final cols = constraints.maxWidth >= 520 ? 3 : 1;
                            const gap = AppSpacing.sm;
                            final w =
                                (constraints.maxWidth - gap * (cols - 1)) / cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                _AboutMetricTile(
                                  width: w,
                                  value: '60 Mins',
                                  caption: 'Average Site Dispatch Window',
                                  color: AppColors.brandBlue900,
                                ),
                                _AboutMetricTile(
                                  width: w,
                                  value: '28+',
                                  caption: 'Core Construction Categories',
                                  color: AppColors.brandOrange600,
                                ),
                                _AboutMetricTile(
                                  width: w,
                                  value: '100%',
                                  caption: 'Direct Brand Genuine Materials',
                                  color: AppColors.actionGreen,
                                ),
                              ],
                            );
                          },
                        ),
                        if (contact.legalName != null ||
                            contact.supportEmail != null ||
                            contact.supportPhone != null) ...[
                          const Divider(height: AppSpacing.xl),
                          if (contact.legalName != null)
                            Text(
                              contact.legalName!,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          if (contact.cityState != null)
                            Text(
                              contact.cityState!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          if (contact.supportPhone != null ||
                              contact.supportEmail != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                [
                                  if (contact.supportPhone != null)
                                    contact.supportPhone!,
                                  if (contact.supportEmail != null)
                                    contact.supportEmail!,
                                ].join(' • '),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(color: AppColors.brandBlue900),
                              ),
                            ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.support_agent_rounded,
                                  size: 16),
                              label: const Text('Support Desk'),
                              onPressed: () => context.push(RouteNames.support),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.local_shipping_outlined,
                                  size: 16),
                              label: const Text('Serviceable Zones'),
                              onPressed: () =>
                                  context.push(RouteNames.serviceability),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.policy_outlined, size: 16),
                              label: const Text('Terms & Privacy'),
                              onPressed: () => context
                                  .push(RouteNames.legalPolicyPage('terms')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutMetricTile extends StatelessWidget {
  final double width;
  final String value;
  final String caption;
  final Color color;

  const _AboutMetricTile({
    required this.width,
    required this.value,
    required this.caption,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBg,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
