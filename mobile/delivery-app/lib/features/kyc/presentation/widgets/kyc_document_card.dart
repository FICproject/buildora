import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/services/document_picker_service.dart';
import '../../domain/entities/kyc_entities.dart';
import '../providers/kyc_providers.dart';

/// Reusable private KYC document uploader card with camera/gallery/file capture,
/// upload progress bar, retry on failure, authenticated preview, and rejection callout.
class KycDocumentCard extends ConsumerWidget {
  final String docType;
  final String title;
  final String helperTip;
  final bool mandatory;
  final String? requestId;
  final bool allowEdit;
  final bool allowRemoveDraft;
  final KycUploadedDocument? existingDoc;

  const KycDocumentCard({
    super.key,
    required this.docType,
    required this.title,
    required this.helperTip,
    this.mandatory = true,
    this.requestId,
    this.allowEdit = true,
    this.allowRemoveDraft = false,
    this.existingDoc,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final uploadKey = kycDocUploadKey(docType, requestId: requestId);
    final progress = kycState.uploadProgress[uploadKey];
    final uploadError = kycState.uploadErrors[uploadKey];
    final hasRetry = kycState.lastPickedForRetry.containsKey(uploadKey);
    final isUploading = progress != null;
    final canModifyDoc = allowEdit && existingDoc?.isApproved != true;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: existingDoc?.isRejected == true
          ? AppColors.error
          : AppColors.borderLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      helperTip,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppStatusBadge(
                label: _badgeLabel(existingDoc, mandatory),
                tone: _badgeTone(existingDoc, mandatory),
              ),
            ],
          ),
          if (existingDoc?.isRejected == true &&
              existingDoc?.rejectionReason != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Rejection reason: ${existingDoc!.rejectionReason}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (existingDoc != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm + 2,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  Icon(
                    existingDoc!.mimeType == 'application/pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    color: AppColors.brandBlue900,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          existingDoc!.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${(existingDoc!.fileSize / 1024).toStringAsFixed(0)} KB • v${existingDoc!.version}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Preview Document',
                    onPressed: () =>
                        _showPrivatePreview(context, ref, existingDoc!),
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                  ),
                  if (allowRemoveDraft && canModifyDoc)
                    IconButton(
                      key: Key('kyc_remove_$docType'),
                      tooltip: 'Remove Draft Document',
                      onPressed: () =>
                          controller.removeDraftDocument(existingDoc!.id),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppColors.error,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (isUploading) ...[
            const SizedBox(height: AppSpacing.sm),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 4),
            Text(
              'Uploading encrypted document ${(progress * 100).round()}%...',
              style:
                  textTheme.bodySmall?.copyWith(color: AppColors.brandBlue900),
            ),
          ],
          if (uploadError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      uploadError,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (hasRetry && canModifyDoc)
                    TextButton(
                      key: Key('kyc_retry_$docType'),
                      onPressed: () => controller.retryUpload(
                        docType,
                        requestId: requestId,
                      ),
                      child: const Text('Retry'),
                    ),
                ],
              ),
            ),
          ],
          if (existingDoc?.isApproved == true) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Verified & locked by Admin reviewer.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.safetyGreenDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (canModifyDoc && !isUploading) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: Key('kyc_camera_$docType'),
                  onPressed: () => controller.pickAndUploadDocument(
                    docType: docType,
                    source: KycDocumentSource.camera,
                    requestId: requestId,
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: Text(existingDoc == null ? 'Camera' : 'Retake'),
                ),
                OutlinedButton.icon(
                  key: Key('kyc_gallery_$docType'),
                  onPressed: () => controller.pickAndUploadDocument(
                    docType: docType,
                    source: KycDocumentSource.gallery,
                    requestId: requestId,
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 16),
                  label: const Text('Gallery'),
                ),
                OutlinedButton.icon(
                  key: Key('kyc_file_$docType'),
                  onPressed: () => controller.pickAndUploadDocument(
                    docType: docType,
                    source: KycDocumentSource.file,
                    requestId: requestId,
                  ),
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: const Text('PDF / File'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _badgeLabel(KycUploadedDocument? doc, bool mandatory) {
    if (doc == null) return mandatory ? 'Required' : 'Optional';
    return switch (doc.verificationStatus) {
      'APPROVED' => 'Verified',
      'REJECTED' => 'Rejected',
      _ => 'Uploaded',
    };
  }

  AppStatusTone _badgeTone(KycUploadedDocument? doc, bool mandatory) {
    if (doc == null) {
      return mandatory ? AppStatusTone.warning : AppStatusTone.neutral;
    }
    return switch (doc.verificationStatus) {
      'APPROVED' => AppStatusTone.success,
      'REJECTED' => AppStatusTone.error,
      _ => AppStatusTone.info,
    };
  }

  Future<void> _showPrivatePreview(
    BuildContext context,
    WidgetRef ref,
    KycUploadedDocument doc,
  ) async {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  doc.title,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (doc.mimeType == 'application/pdf')
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Column(
                      children: [
                        const Icon(Icons.picture_as_pdf_rounded,
                            size: 48, color: AppColors.brandBlue900),
                        const SizedBox(height: AppSpacing.sm),
                        Text(doc.fileName, textAlign: TextAlign.center),
                        Text(
                          'Stored securely (${(doc.fileSize / 1024).toStringAsFixed(0)} KB)',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    height: 240,
                    child: FutureBuilder<Uint8List>(
                      future: ref
                          .read(kycWorkflowControllerProvider.notifier)
                          .loadDocumentPreviewBytes(doc.downloadPath),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        if (snap.hasError || !snap.hasData) {
                          return const Center(
                            child: Text('Unable to load private preview.'),
                          );
                        }
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(snap.data!, fit: BoxFit.contain),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Close',
                  variant: AppButtonVariant.outlined,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
