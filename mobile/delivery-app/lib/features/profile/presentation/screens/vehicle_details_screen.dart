import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../providers/profile_providers.dart';

/// Phase 13 Vehicle & Driving Compliance View (`RoutePaths.profileVehicle`).
class VehicleDetailsScreen extends ConsumerStatefulWidget {
  const VehicleDetailsScreen({super.key});

  @override
  ConsumerState<VehicleDetailsScreen> createState() =>
      _VehicleDetailsScreenState();
}

class _VehicleDetailsScreenState extends ConsumerState<VehicleDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(profileControllerProvider.notifier);
      if (ref.read(profileControllerProvider).snapshot == null) {
        ctrl.initialize();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final snap = state.snapshot;

    return AppScaffold(
      appBar: const AppHeader(title: 'Vehicle Details'),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading vehicle details...',
            );
          }
          if (snap == null) {
            return AppErrorView(
              title: 'Vehicle Info Unavailable',
              message: state.errorMessage ?? 'Unable to load vehicle details.',
              retryLabel: 'Retry',
              onRetry: () =>
                  ref.read(profileControllerProvider.notifier).initialize(),
            );
          }

          final v = snap.vehicleDetails;
          final id = snap.identitySummary;
          final tone = switch (v.verificationStatus.toUpperCase()) {
            'VERIFIED' => AppStatusTone.success,
            'RESUBMISSION_REQUIRED' => AppStatusTone.error,
            'PENDING_VERIFICATION' => AppStatusTone.warning,
            _ => AppStatusTone.neutral,
          };

          return SingleChildScrollView(
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: v.vehicleLabel ??
                              v.vehicleType ??
                              'Registered Vehicle',
                          subtitle:
                              'Suitability & capacity controlled by Admin KYC verification',
                          trailing: AppStatusBadge(
                            label: v.verificationStatus.replaceAll('_', ' '),
                            tone: tone,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _VehRow(
                          label: 'Vehicle Type',
                          value: v.vehicleLabel ?? v.vehicleType ?? 'Not set',
                        ),
                        _VehRow(
                          label: 'Registration No.',
                          value: v.registrationNumberMasked ??
                              v.registrationNumber ??
                              'Not submitted',
                        ),
                        _VehRow(
                          label: 'Make & Model',
                          value: (v.makeModel ?? '').isEmpty
                              ? 'Not specified'
                              : v.makeModel!,
                        ),
                        _VehRow(
                          label: 'Ownership',
                          value: v.ownershipType ?? 'Not specified',
                        ),
                        _VehRow(
                          label: 'Max Load Capacity',
                          value: v.maxWeightKg != null
                              ? '${v.maxWeightKg} kg'
                              : 'Pending vehicle class assignment',
                        ),
                        if ((v.suitability ?? '').isNotEmpty)
                          _VehRow(
                            label: 'Material Suitability',
                            value: v.suitability!,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Driving Licence Compliance',
                          subtitle:
                              'Verified category must match vehicle class',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _VehRow(
                          label: 'Licence Number',
                          value: id.hasLicence
                              ? (id.licenceNumberMasked ?? 'Verified')
                              : 'Not submitted',
                        ),
                        _VehRow(
                          label: 'Licence Category',
                          value:
                              id.licenceCategory ?? v.vehicleCategory ?? '--',
                        ),
                        _VehRow(
                          label: 'Valid Until',
                          value: id.licenceExpiryDate ?? '--',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Vehicle Document Status'),
                        const SizedBox(height: AppSpacing.sm),
                        if (v.documents.isEmpty)
                          Text(
                            'No vehicle documents uploaded yet.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          )
                        else
                          ...v.documents.map((doc) {
                            final docTone = doc.verificationStatus == 'APPROVED'
                                ? AppStatusTone.success
                                : doc.verificationStatus == 'REJECTED'
                                    ? AppStatusTone.error
                                    : AppStatusTone.warning;
                            return Padding(
                              padding:
                                  const EdgeInsets.only(top: AppSpacing.sm),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          doc.title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        if ((doc.rejectionReason ?? '')
                                            .isNotEmpty)
                                          Text(
                                            doc.rejectionReason!,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: AppColors.error,
                                                ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  AppStatusBadge(
                                    label: doc.verificationStatus,
                                    tone: docTone,
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (v.canEditInKyc)
                    AppButton(
                      key: const Key('vehicle_update_kyc_btn'),
                      label: 'Update Vehicle Details in KYC',
                      leadingIcon: Icons.edit_outlined,
                      onPressed: () {
                        final router = GoRouter.maybeOf(context);
                        router?.push(RoutePaths.kyc);
                      },
                    )
                  else ...[
                    AppCard(
                      backgroundColor: AppColors.surfaceSubtle,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        v.editLockReason ??
                            'Vehicle specifications are locked after verification.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      key: const Key('vehicle_request_change_support_btn'),
                      label: 'Request Vehicle Change via Support',
                      variant: AppButtonVariant.outlined,
                      leadingIcon: Icons.support_agent_outlined,
                      onPressed: () {
                        final router = GoRouter.maybeOf(context);
                        router?.push(RoutePaths.createSupportTicket);
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VehRow extends StatelessWidget {
  final String label;
  final String value;

  const _VehRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style:
                  textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
