import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../../data/services/document_picker_service.dart';
import '../../domain/entities/kyc_entities.dart';
import '../providers/kyc_providers.dart';

/// Dedicated KYC Status Tracking, Admin Feedback & Permitted Resubmission screen.
class KycStatusScreen extends ConsumerStatefulWidget {
  final bool embedMode;

  const KycStatusScreen({super.key, this.embedMode = false});

  @override
  ConsumerState<KycStatusScreen> createState() => _KycStatusScreenState();
}

class _KycStatusScreenState extends ConsumerState<KycStatusScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(kycWorkflowControllerProvider.notifier).loadKyc();
    });
  }

  Future<void> _reuploadSpecificDocument(
    BuildContext context,
    KycUploadedDocument doc,
  ) async {
    final source = await showModalBottomSheet<KycDocumentSource>(
      context: context,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Re-upload ${doc.title}',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: const Text('Take Photo'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('Select File (JPG, PNG, PDF)'),
                onTap: () => Navigator.of(ctx).pop(KycDocumentSource.file),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picked =
        await ref.read(documentPickerServiceProvider).pickDocument(source);
    if (picked == null || !mounted) return;

    final isPdf = picked.mimeType.toLowerCase().contains('pdf');
    final confirmed = await showDialog<bool>(
      context: this.context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Confirm ${doc.title}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isPdf)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  picked.bytes,
                  height: 180,
                  fit: BoxFit.contain,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded,
                        color: AppColors.error),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        picked.fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'File: ${picked.fileName}',
              style: Theme.of(dlgCtx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: const Text('Confirm Upload'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final ok = await controller.uploadPickedDocument(
      docType: doc.docType,
      file: picked,
      requestId: doc.requestId,
    );
    if (!mounted) return;
    if (ok) {
      await controller.loadKyc();
      await ref.read(authSessionProvider.notifier).restoreSession();
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        const SnackBar(
          content: Text(
            'Document uploaded successfully. Waiting for admin verification.',
          ),
        ),
      );
    } else {
      final err = ref.read(kycWorkflowControllerProvider).errorMessage;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          content:
              Text(err ?? 'Failed to re-upload document. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final snap = kycState.snapshot;

    final bodyContent = Builder(
      builder: (context) {
        if (kycState.isLoading && snap == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap == null) {
          return AppErrorView(
            title: 'Status Unavailable',
            message: kycState.errorMessage ??
                'Unable to fetch KYC verification status right now.',
            retryLabel: 'Retry',
            onRetry: () => controller.loadKyc(),
          );
        }

        final meta = _statusMeta(snap);
        final textTheme = Theme.of(context).textTheme;
        final reuploadDocs = snap.documents.where((d) => d.isRejected).toList();
        final pendingRequests = snap.additionalRequests
            .where((r) => r.status == 'NOT_UPLOADED' || r.status == 'REJECTED')
            .toList();

        return SingleChildScrollView(
          child: ResponsivePadding(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: meta.bgColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(meta.icon, size: 32, color: meta.fgColor),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Center(
                        child: AppStatusBadge(
                          label: meta.badgeLabel,
                          tone: meta.tone,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        meta.title,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        meta.subtitle,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      if (snap.rejectionReason != null &&
                          snap.rejectionReason!.trim().isNotEmpty &&
                          reuploadDocs.isEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Reason: ${snap.rejectionReason}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      if (snap.kycStatus == 'APPROVED' ||
                          snap.kycStatus == 'VERIFIED')
                        AppButton(
                          label: 'Go to Dashboard',
                          leadingIcon: Icons.dashboard_outlined,
                          onPressed: () => context.go(RoutePaths.dashboard),
                        )
                      else
                        AppButton(
                          key: const Key('kyc_status_refresh_btn'),
                          label: 'Refresh Status',
                          isLoading: kycState.isLoading,
                          leadingIcon: Icons.refresh_rounded,
                          onPressed: kycState.isLoading
                              ? null
                              : () => controller.loadKyc(),
                        ),
                    ],
                  ),
                ),
                if (reuploadDocs.isNotEmpty || pendingRequests.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Document Re-upload Required',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ...reuploadDocs.map(
                          (doc) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Document: ${doc.title}',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (doc.rejectionReason != null &&
                                    doc.rejectionReason!.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Reason: ${doc.rejectionReason}',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                AppButton(
                                  key: Key('kyc_reupload_${doc.docType}'),
                                  label: 'Re-upload Now',
                                  leadingIcon: Icons.upload_file_rounded,
                                  isLoading: kycState.isSubmitting,
                                  onPressed: kycState.isSubmitting
                                      ? null
                                      : () => _reuploadSpecificDocument(
                                            context,
                                            doc,
                                          ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...pendingRequests.map(
                          (req) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Document: ${req.documentName}',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (req.instructions != null &&
                                    req.instructions!.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Reason: ${req.instructions!}',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                AppButton(
                                  label: 'Re-upload Now',
                                  leadingIcon: Icons.upload_file_rounded,
                                  onPressed: () {
                                    controller.startVerificationFromIntro();
                                    context.go(RoutePaths.kyc);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  key: const Key('kyc_status_logout_btn'),
                  label: 'Sign Out',
                  variant: AppButtonVariant.text,
                  onPressed: auth.isBusy
                      ? null
                      : () => ref.read(authSessionProvider.notifier).logout(),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (widget.embedMode) return bodyContent;

    return AppScaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: auth.isBusy
                ? null
                : () => ref.read(authSessionProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: bodyContent,
    );
  }

  _StatusVisual _statusMeta(KycStatusSnapshot s) {
    switch (s.kycStatus.toUpperCase()) {
      case 'APPROVED':
      case 'VERIFIED':
        return const _StatusVisual(
          badgeLabel: 'APPROVED',
          tone: AppStatusTone.success,
          title: 'Approved',
          subtitle:
              'Your account has been approved. You can now access your Delivery Partner Dashboard.',
          icon: Icons.verified_rounded,
          bgColor: AppColors.safetyGreenBg,
          fgColor: AppColors.safetyGreen,
        );
      case 'REJECTED':
        return const _StatusVisual(
          badgeLabel: 'REJECTED',
          tone: AppStatusTone.error,
          title: 'Rejected',
          subtitle:
              'Please review the Admin rejection reason below and follow the next permitted action.',
          icon: Icons.cancel_outlined,
          bgColor: AppColors.errorBg,
          fgColor: AppColors.error,
        );
      case 'RESUBMISSION_REQUIRED':
        return const _StatusVisual(
          badgeLabel: 'RE-UPLOAD REQUIRED',
          tone: AppStatusTone.warning,
          title: 'Document Re-upload Required',
          subtitle:
              'Admin requested an updated document. Use the Re-upload button on the highlighted document below.',
          icon: Icons.edit_document,
          bgColor: AppColors.brandOrange50,
          fgColor: AppColors.brandOrange600,
        );
      case 'UNDER_REVIEW':
        final hasResubmitted = s.documents.any((d) => d.isResubmitted);
        return _StatusVisual(
          badgeLabel: hasResubmitted ? 'RE-UPLOADED – UNDER REVIEW' : 'PENDING FOR APPROVAL',
          tone: AppStatusTone.info,
          title: hasResubmitted ? 'Re-uploaded – Under Review' : 'Registration Submitted Successfully',
          subtitle: hasResubmitted
              ? 'Your updated document has been submitted and is waiting for Admin verification.'
              : 'Your application is under verification. We will notify you once it is approved.',
          icon: Icons.manage_search_rounded,
          bgColor: AppColors.brandBlue50,
          fgColor: AppColors.brandBlue900,
        );
      case 'SUBMITTED':
        return const _StatusVisual(
          badgeLabel: 'PENDING FOR APPROVAL',
          tone: AppStatusTone.info,
          title: 'Registration Submitted Successfully',
          subtitle:
              'Your application is under verification. We will notify you once it is approved.',
          icon: Icons.hourglass_top_rounded,
          bgColor: AppColors.brandOrange50,
          fgColor: AppColors.brandOrange500,
        );
      case 'DRAFT':
        return const _StatusVisual(
          badgeLabel: 'DRAFT SAVED',
          tone: AppStatusTone.warning,
          title: 'KYC Draft Incomplete',
          subtitle:
              'Resume your saved verification draft to upload remaining documents and submit.',
          icon: Icons.pending_actions_rounded,
          bgColor: AppColors.warningBg,
          fgColor: AppColors.warning,
        );
      default:
        return const _StatusVisual(
          badgeLabel: 'NOT STARTED',
          tone: AppStatusTone.neutral,
          title: 'Verification Not Started',
          subtitle:
              'Start KYC verification to submit your identity, licence, vehicle, and bank details.',
          icon: Icons.assignment_outlined,
          bgColor: AppColors.surfaceSubtle,
          fgColor: AppColors.textSecondary,
        );
    }
  }
}

class _StatusVisual {
  final String badgeLabel;
  final AppStatusTone tone;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;

  const _StatusVisual({
    required this.badgeLabel,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
  });
}
