import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/vendor_app_bar.dart';
import '../../core/widgets/vendor_logo.dart';

/// Phase 1–2 architectural route placeholder before full business modules are implemented.
class PlaceholderFeatureScreen extends StatelessWidget {
  const PlaceholderFeatureScreen({
    super.key,
    required this.title,
    required this.routePath,
    required this.plannedPhase,
    this.subtitle,
    this.showBrandHeader = false,
    this.extraContent,
  });

  final String title;
  final String routePath;
  final String plannedPhase;
  final String? subtitle;
  final bool showBrandHeader;
  final Widget? extraContent;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      scrollable: true,
      appBar: VendorAppBar(
        title: title,
        subtitle: subtitle ?? 'BUILDORA 60 Vendor',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppCard(
            elevated: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showBrandHeader) ...<Widget>[
                  const VendorLogo(
                    size: 40,
                    subtitle: 'Build Smart. Supply Better.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                StatusBadge(
                  label: plannedPhase,
                  tone: StatusTone.brand,
                  icon: Icons.layers_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Route $routePath is registered and guarded cleanly.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (extraContent != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            extraContent!,
          ],
        ],
      ),
    );
  }
}
