import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../auth/presentation/widgets/account_status_card.dart';
import '../../../kyc/presentation/providers/kyc_status_controller.dart';
import '../../../kyc/presentation/widgets/vendor_kyc_section_widget.dart';
import '../providers/profile_controller.dart';

class VendorKycDocumentsScreen extends ConsumerStatefulWidget {
  const VendorKycDocumentsScreen({super.key});

  @override
  ConsumerState<VendorKycDocumentsScreen> createState() =>
      _VendorKycDocumentsScreenState();
}

class _VendorKycDocumentsScreenState
    extends ConsumerState<VendorKycDocumentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(profileControllerProvider.notifier).loadAll();
      ref
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final vendorSession = ref.watch(authSessionProvider).vendor;
    final profile = ref.watch(profileControllerProvider).profile;

    return Scaffold(
      appBar: AppBar(title: const Text('KYC & Business Verification')),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait<void>(<Future<void>>[
            ref
                .read(profileControllerProvider.notifier)
                .loadAll(isRefresh: true),
            ref
                .read(kycStatusControllerProvider.notifier)
                .refreshAll(refreshAuthProfile: false),
          ]);
        },
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            if (vendorSession != null) ...<Widget>[
              AccountStatusCard(
                vendor: vendorSession,
                isRefreshing: ref.watch(kycStatusControllerProvider).isLoading,
                onRefreshStatus: () => ref
                    .read(kycStatusControllerProvider.notifier)
                    .refreshAll(refreshAuthProfile: true),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (profile != null) ...<Widget>[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Registered Tax & Compliance IDs',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Masked sensitive IDs are compliance-verified and read-only.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _IdRow(
                      label: 'Aadhaar',
                      value: profile.aadhaarMasked.isNotEmpty
                          ? profile.aadhaarMasked
                          : 'Not Provided',
                    ),
                    _IdRow(
                      label: 'PAN',
                      value: profile.panMasked.isNotEmpty
                          ? profile.panMasked
                          : 'Not Provided',
                    ),
                    _IdRow(
                      label: 'GSTIN',
                      value: profile.gstStatus == 'REGISTERED'
                          ? (profile.gstin.isNotEmpty
                              ? profile.gstin
                              : 'Not Provided')
                          : profile.gstStatus == 'APPLIED'
                              ? 'Applied (${profile.gstApplicationNumber})'
                              : 'Not Registered',
                    ),
                    _IdRow(
                      label: 'Udyam / MSME',
                      value: profile.msmeStatus == 'REGISTERED'
                          ? (profile.udyamNumber.isNotEmpty
                              ? profile.udyamNumber
                              : 'Registered')
                          : profile.msmeStatus == 'APPLIED'
                              ? 'Applied (${profile.msmeApplicationNumber})'
                              : 'Not Registered',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            const VendorKycSectionWidget(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _IdRow extends StatelessWidget {
  const _IdRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
