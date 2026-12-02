import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/kyc_models.dart';
import '../providers/kyc_wizard_controller.dart';

class KycDocumentUploadCard extends StatelessWidget {
  const KycDocumentUploadCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isMandatory,
    required this.uploadState,
    this.document,
    this.errorText,
    this.helperHint,
    required this.onUploadTap,
    this.onRetryTap,
    this.onPreviewTap,
    this.onRemoveTap,
  });

  final String title;
  final String subtitle;
  final bool isMandatory;
  final KycSlotUploadState uploadState;
  final KycDocumentRecord? document;
  final String? errorText;
  final String? helperHint;
  final VoidCallback onUploadTap;
  final VoidCallback? onRetryTap;
  final VoidCallback? onPreviewTap;
  final VoidCallback? onRemoveTap;

  @override
  Widget build(BuildContext context) {
    final hasDoc = document != null;
    final isVerified = document?.verificationStatus.isVerified ?? false;
    final isRejected = document?.isRejected ?? false;
    final effectiveError = uploadState.errorMessage ?? errorText;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: AppTextStyles.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _buildBadge(hasDoc: hasDoc),
            ],
          ),
          if (helperHint != null && helperHint!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              helperHint!,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (uploadState.isUploading) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            LinearProgressIndicator(
              value: uploadState.progress > 0 ? uploadState.progress : null,
              color: AppColors.primary,
              backgroundColor: AppColors.primarySoft,
            ),
            const SizedBox(height: 4),
            Text(
              'Encrypting & uploading (${(uploadState.progress * 100).round()}%)...',
              style: AppTextStyles.caption.copyWith(color: AppColors.primary),
            ),
          ],
          if (hasDoc) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: isRejected
                    ? AppColors.dangerSoft
                    : isVerified
                        ? AppColors.successSoft
                        : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: isRejected
                      ? AppColors.danger.withValues(alpha: 0.35)
                      : isVerified
                          ? AppColors.success.withValues(alpha: 0.35)
                          : AppColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        document!.isPdf
                            ? Icons.picture_as_pdf_outlined
                            : Icons.image_outlined,
                        size: 20,
                        color: isRejected
                            ? AppColors.danger
                            : isVerified
                                ? AppColors.success
                                : AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              document!.fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelLarge,
                            ),
                            Text(
                              _formatMeta(document!),
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (isRejected &&
                      (document!.rejectionReason?.isNotEmpty ??
                          false)) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Admin Remark: ${document!.rejectionReason!}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (document!.additionalInstructions?.isNotEmpty ??
                      false) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Instructions: ${document!.additionalInstructions!}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (effectiveError != null && effectiveError.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              effectiveError,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              if (!isVerified)
                SizedBox(
                  height: 40,
                  child: AppButton(
                    label: hasDoc
                        ? (isRejected
                            ? 'Upload Corrected File'
                            : 'Replace File')
                        : 'Upload PDF / Image',
                    variant: isRejected
                        ? AppButtonVariant.danger
                        : hasDoc
                            ? AppButtonVariant.outline
                            : AppButtonVariant.secondary,
                    fullWidth: false,
                    icon: Icons.upload_file_rounded,
                    isLoading: uploadState.isUploading,
                    onPressed: uploadState.isUploading ? null : onUploadTap,
                  ),
                ),
              if (uploadState.errorMessage != null && onRetryTap != null)
                SizedBox(
                  height: 40,
                  child: AppButton(
                    label: 'Retry Upload',
                    variant: AppButtonVariant.outline,
                    fullWidth: false,
                    icon: Icons.refresh_rounded,
                    onPressed: uploadState.isUploading ? null : onRetryTap,
                  ),
                ),
              if (hasDoc && document!.id.isNotEmpty && onPreviewTap != null)
                SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: onPreviewTap,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Preview'),
                  ),
                ),
              if (hasDoc && !isVerified && onRemoveTap != null)
                SizedBox(
                  height: 40,
                  child: TextButton.icon(
                    onPressed: uploadState.isUploading ? null : onRemoveTap,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({required bool hasDoc}) {
    if (!hasDoc) {
      return StatusBadge(
        label: isMandatory ? 'Required' : 'Optional',
        tone: isMandatory ? StatusTone.warning : StatusTone.neutral,
      );
    }

    final status = document!.verificationStatus;
    final tone = switch (status) {
      KycVerificationStatus.verified => StatusTone.success,
      KycVerificationStatus.rejected ||
      KycVerificationStatus.resubmissionRequired =>
        StatusTone.danger,
      KycVerificationStatus.underReview => StatusTone.info,
      _ => StatusTone.brand,
    };

    return StatusBadge(
      label: document!.displayStatus ?? status.label,
      tone: tone,
    );
  }

  String _formatMeta(KycDocumentRecord doc) {
    final kb = (doc.fileSize / 1024).toStringAsFixed(0);
    final parts = <String>[
      if (doc.fileSize > 0) '$kb KB',
      'v${doc.version}',
      if (doc.identificationNumberMasked?.isNotEmpty ?? false)
        'ID: ${doc.identificationNumberMasked}',
    ];
    return parts.join(' · ');
  }
}
