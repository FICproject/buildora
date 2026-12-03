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

/// Phase 13 Personal Information Read View (`RoutePaths.profilePersonalInfo`).
class PersonalInformationScreen extends ConsumerStatefulWidget {
  const PersonalInformationScreen({super.key});

  @override
  ConsumerState<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState
    extends ConsumerState<PersonalInformationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(profileControllerProvider.notifier);
      if (ref.read(profileControllerProvider).snapshot == null) {
        ctrl.initialize();
      } else {
        ctrl.refresh(silent: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final controller = ref.read(profileControllerProvider.notifier);
    final snap = state.snapshot;

    return AppScaffold(
      appBar: AppHeader(
        title: 'Personal Information',
        actions: [
          if (snap != null && snap.capabilities.canEditProfile)
            IconButton(
              key: const Key('personal_info_edit_icon'),
              tooltip: 'Edit Profile',
              onPressed: () {
                final router = GoRouter.maybeOf(context);
                router?.push(RoutePaths.profileEdit);
              },
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading personal details...',
            );
          }
          if (snap == null) {
            return AppErrorView(
              title: 'Profile Unavailable',
              message: state.errorMessage ?? 'Unable to load personal details.',
              retryLabel: 'Retry',
              onRetry: () => controller.initialize(),
            );
          }

          final info = snap.personalInfo;
          final id = snap.identitySummary;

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
                          title: 'Basic & Contact Details',
                          trailing: AppStatusBadge(
                            label: snap.partner.isPhoneVerified
                                ? 'Mobile Verified'
                                : 'Unverified',
                            tone: snap.partner.isPhoneVerified
                                ? AppStatusTone.success
                                : AppStatusTone.warning,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _DetailRow(
                          label: 'Full Name',
                          value: info.fullName,
                          lockedReason: snap.capabilities.canEditFullName
                              ? null
                              : 'Locked to verified KYC identity',
                        ),
                        _DetailRow(
                          label: 'Registered Mobile',
                          value: '+91 ${info.phone}',
                          lockedReason:
                              'Primary OTP login number · Verification required',
                        ),
                        _DetailRow(
                          label: 'Email Address',
                          value: (info.email ?? '').isEmpty
                              ? 'Not added'
                              : info.email!,
                        ),
                        _DetailRow(
                          label: 'Date of Birth',
                          value: (info.dateOfBirth ?? '').isEmpty
                              ? 'Pending KYC entry'
                              : info.dateOfBirth!,
                          lockedReason: 'KYC identity field',
                        ),
                        _DetailRow(
                          label: 'Gender',
                          value: (info.gender ?? '').isEmpty
                              ? 'Not specified'
                              : info.gender!,
                          lockedReason: 'KYC identity field',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Registered Address'),
                        const SizedBox(height: AppSpacing.md),
                        _DetailRow(
                          label: 'Street / Locality',
                          value: (info.residentialAddress ?? '').isEmpty
                              ? 'Not provided yet'
                              : info.residentialAddress!,
                        ),
                        _DetailRow(
                          label: 'District',
                          value: (info.district ?? '').isEmpty
                              ? 'Not specified'
                              : info.district!,
                        ),
                        _DetailRow(label: 'City', value: info.city),
                        _DetailRow(label: 'State', value: info.state),
                        _DetailRow(label: 'PIN Code', value: info.pincode),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Verified Identity References (Masked)',
                          subtitle: 'Managed exclusively via Admin KYC review',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _DetailRow(
                          label: 'Aadhaar',
                          value: id.hasAadhaar
                              ? (id.aadhaarNumberMasked ?? 'Verified')
                              : 'Not submitted',
                        ),
                        _DetailRow(
                          label: 'PAN Card',
                          value: id.hasPan
                              ? (id.panNumberMasked ?? 'Verified')
                              : 'Not submitted',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (snap.capabilities.canEditProfile)
                    AppButton(
                      key: const Key('personal_info_edit_btn'),
                      label: 'Edit Permitted Personal Details',
                      leadingIcon: Icons.edit_outlined,
                      onPressed: () {
                        final router = GoRouter.maybeOf(context);
                        router?.push(RoutePaths.profileEdit);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final String? lockedReason;

  const _DetailRow({
    required this.label,
    required this.value,
    this.lockedReason,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 112,
                child: Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (lockedReason != null) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 120),
              child: Text(
                lockedReason!,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
