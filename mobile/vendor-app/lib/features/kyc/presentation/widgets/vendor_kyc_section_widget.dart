import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/kyc_models.dart';
import '../providers/kyc_status_controller.dart';
import 'kyc_document_preview_sheet.dart';

class VendorKycSectionWidget extends ConsumerStatefulWidget {
  const VendorKycSectionWidget({super.key});

  @override
  ConsumerState<VendorKycSectionWidget> createState() =>
      _VendorKycSectionWidgetState();
}

class _VendorKycSectionWidgetState
    extends ConsumerState<VendorKycSectionWidget> {
  final Set<String> _expandedHistoryDocIds = <String>{};
  final Map<String, TextEditingController> _requestNumberControllers =
      <String, TextEditingController>{};

  @override
  void dispose() {
    for (final ctrl in _requestNumberControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForRequest(String requestId) {
    return _requestNumberControllers.putIfAbsent(
      requestId,
      TextEditingController.new,
    );
  }

  Future<void> _toggleHistory(KycDocumentRecord doc) async {
    if (_expandedHistoryDocIds.contains(doc.id)) {
      setState(() => _expandedHistoryDocIds.remove(doc.id));
      return;
    }
    setState(() => _expandedHistoryDocIds.add(doc.id));
    await ref.read(kycStatusControllerProvider.notifier).loadDocumentHistory(
          doc.id,
        );
  }

  @override
  Widget build(BuildContext context) {
    final kycState = ref.watch(kycStatusControllerProvider);
    final controller = ref.read(kycStatusControllerProvider.notifier);
    final summary = kycState.summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (kycState.errorMessage != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              kycState.errorMessage!,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (kycState.successMessage != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.successSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              kycState.successMessage!,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (summary != null) _buildProgressCard(summary),
        if (summary != null) const SizedBox(height: AppSpacing.md),
        if (kycState.requests.isNotEmpty) ...<Widget>[
          _buildRequestsCard(context, kycState, controller),
          const SizedBox(height: AppSpacing.md),
        ],
        _buildDocumentsCard(context, kycState, controller),
      ],
    );
  }

  Widget _buildProgressCard(KycSummary summary) {
    final ratio = summary.totalApplicable > 0
        ? (summary.verifiedCount / summary.totalApplicable).clamp(0.0, 1.0)
        : 0.0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'KYC Verification Progress',
                  style: AppTextStyles.titleMedium,
                ),
              ),
              StatusBadge(
                label:
                    '${summary.verifiedCount}/${summary.totalApplicable} Verified',
                tone: summary.isFullyVerified
                    ? StatusTone.success
                    : StatusTone.brand,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              color: summary.isFullyVerified
                  ? AppColors.success
                  : AppColors.primary,
              backgroundColor: AppColors.surfaceSubtle,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              StatusBadge(
                label: 'Verified: ${summary.verifiedCount}',
                tone: StatusTone.success,
              ),
              StatusBadge(
                label: 'Under Review: ${summary.pendingCount}',
                tone: StatusTone.info,
              ),
              if (summary.rejectedCount > 0)
                StatusBadge(
                  label: 'Action Required: ${summary.rejectedCount}',
                  tone: StatusTone.danger,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsCard(
    BuildContext context,
    KycStatusState kycState,
    KycStatusController controller,
  ) {
    final activeRequests =
        kycState.requests.where((r) => !r.isCancelled).toList(growable: false);
    if (activeRequests.isEmpty) return const SizedBox.shrink();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Admin Additional Document Requests',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 4),
          Text(
            'Compliance requested the following supplementary document(s) before final sign-off.',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...activeRequests.map((req) {
            final numController = _controllerForRequest(req.id);
            final status = KycVerificationStatus.fromBackend(req.status);
            final canUpload = status != KycVerificationStatus.verified;

            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: status.isRejected
                    ? AppColors.dangerSoft
                    : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          req.documentName,
                          style: AppTextStyles.labelLarge,
                        ),
                      ),
                      StatusBadge(
                        label: req.isMandatory ? 'Mandatory' : 'Optional',
                        tone: req.isMandatory
                            ? StatusTone.warning
                            : StatusTone.neutral,
                      ),
                    ],
                  ),
                  if (req.reasonForRequest?.isNotEmpty ?? false) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Reason: ${req.reasonForRequest!}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                  if (req.instructions?.isNotEmpty ?? false) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Instructions: ${req.instructions!}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (req.rejectionReason?.isNotEmpty ?? false) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Rejection Remark: ${req.rejectionReason!}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (req.dueDate?.isNotEmpty ?? false) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Due Date: ${req.dueDate!}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (canUpload) ...<Widget>[
                    if (req.documentNumberRequired) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      AppTextField(
                        label: 'Document Reference Number',
                        controller: numController,
                        hintText: 'Enter certificate / reference number',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    AppButton(
                      label: req.document != null
                          ? 'Replace Requested Document'
                          : 'Upload Requested Document',
                      icon: Icons.upload_file_rounded,
                      isLoading: kycState.isUploadingReplacement,
                      onPressed: kycState.isUploadingReplacement
                          ? null
                          : () {
                              if (req.documentNumberRequired &&
                                  numController.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Enter the required document reference number first.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              controller.replaceOrFulfilDocument(
                                type: KycDocumentType.other,
                                title: req.documentName,
                                requestId: req.id,
                                docId: req.latestDocumentId,
                                identificationNumber:
                                    numController.text.trim().isEmpty
                                        ? null
                                        : numController.text.trim(),
                              );
                            },
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDocumentsCard(
    BuildContext context,
    KycStatusState kycState,
    KycStatusController controller,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Submitted KYC Documents',
                  style: AppTextStyles.titleMedium,
                ),
              ),
              if (kycState.isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'All files are stored privately in BUILDORA Compliance Vault. Tap Preview to view with authenticated access.',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (kycState.documents.isEmpty)
            Text(
              'No KYC documents uploaded yet.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else
            ...kycState.documents.map((doc) {
              final isExpanded = _expandedHistoryDocIds.contains(doc.id);
              final isLoadingHistory =
                  kycState.loadingHistoryDocIds.contains(doc.id);
              final tone = switch (doc.verificationStatus) {
                KycVerificationStatus.verified => StatusTone.success,
                KycVerificationStatus.rejected ||
                KycVerificationStatus.resubmissionRequired =>
                  StatusTone.danger,
                KycVerificationStatus.underReview => StatusTone.info,
                _ => StatusTone.brand,
              };

              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: doc.isRejected
                      ? AppColors.dangerSoft
                      : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(
                    color: doc.isRejected
                        ? AppColors.danger.withValues(alpha: 0.4)
                        : AppColors.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(doc.title, style: AppTextStyles.labelLarge),
                              Text(
                                '${doc.fileName} · v${doc.version}'
                                '${doc.identificationNumberMasked != null ? ' · ID ${doc.identificationNumberMasked}' : ''}',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          label:
                              doc.displayStatus ?? doc.verificationStatus.label,
                          tone: tone,
                        ),
                      ],
                    ),
                    if (doc.isRejected &&
                        (doc.rejectionReason?.isNotEmpty ?? false)) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Admin Rejection Remark: ${doc.rejectionReason!}',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () => KycDocumentPreviewSheet.show(
                            context,
                            document: doc,
                            fetchBytes: controller.fetchPrivateDocumentBytes,
                          ),
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('View File'),
                        ),
                        if (!doc.verificationStatus.isVerified)
                          OutlinedButton.icon(
                            onPressed: kycState.isUploadingReplacement
                                ? null
                                : () => controller.replaceOrFulfilDocument(
                                      type: doc.type,
                                      title: doc.title,
                                      docId: doc.id,
                                      requestId: doc.requestId,
                                    ),
                            icon:
                                const Icon(Icons.upload_file_rounded, size: 17),
                            label: Text(
                              doc.isRejected
                                  ? 'Replace Rejected Doc'
                                  : 'Replace',
                            ),
                          ),
                        TextButton.icon(
                          onPressed: () => _toggleHistory(doc),
                          icon: Icon(
                            isExpanded
                                ? Icons.expand_less_rounded
                                : Icons.history_rounded,
                            size: 17,
                          ),
                          label: Text(isExpanded ? 'Hide History' : 'History'),
                        ),
                      ],
                    ),
                    if (isExpanded) ...<Widget>[
                      const Divider(),
                      if (isLoadingHistory)
                        const Padding(
                          padding: EdgeInsets.all(AppSpacing.xs),
                          child: LinearProgressIndicator(minHeight: 3),
                        )
                      else ...<Widget>[
                        if (doc.previousVersions.isNotEmpty) ...<Widget>[
                          Text(
                            'Previous Versions (${doc.previousVersions.length})',
                            style: AppTextStyles.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          ...doc.previousVersions.map(
                            (v) => Text(
                              '• v${v.version}: ${v.fileName} (${v.verificationStatus.label})'
                              '${v.rejectionReason != null ? ' — ${v.rejectionReason}' : ''}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                        if (doc.auditHistory.isNotEmpty) ...<Widget>[
                          const Text(
                            'Compliance Audit Trail',
                            style: AppTextStyles.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          ...doc.auditHistory.map(
                            (entry) => Text(
                              '• ${entry.action}${entry.notes != null ? ': ${entry.notes}' : ''}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                        if (doc.previousVersions.isEmpty &&
                            doc.auditHistory.isEmpty)
                          Text(
                            'No prior revisions recorded for this document.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
