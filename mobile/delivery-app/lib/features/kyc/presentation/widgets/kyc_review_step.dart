import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../providers/kyc_providers.dart';
import 'kyc_document_card.dart';

/// Step 6: Complete Pre-Submission KYC Review with masked PII & Missing Requirement Guards.
class KycReviewStep extends ConsumerWidget {
  final bool allowEdit;
  final bool allowRemoveDraft;

  const KycReviewStep({
    super.key,
    required this.allowEdit,
    required this.allowRemoveDraft,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final f = kycState.form;
    final textTheme = Theme.of(context).textTheme;

    final missing = computeMissingKycRequirements(kycState);
    final reqs = snap?.requirements;
    final showDl = reqs?.drivingLicenceRequired ?? true;
    final showBank = reqs?.bankDetailsRequired ?? true;

    final maskedAadhaar = f.aadhaarNumber.trim().isNotEmpty
        ? Validators.maskAadhaar(f.aadhaarNumber)
        : (snap?.identityInfo.aadhaarNumberMasked ?? 'Not entered');
    final maskedPan = f.panNumber.trim().isNotEmpty
        ? Validators.maskPan(f.panNumber)
        : (snap?.identityInfo.panNumberMasked ?? 'Not entered');
    final maskedDl = f.licenceNumber.trim().isNotEmpty
        ? Validators.maskDrivingLicence(f.licenceNumber)
        : (snap?.drivingLicence.licenceNumberMasked ?? 'Not entered');
    final maskedAcc = f.bankAccountNumber.trim().isNotEmpty
        ? Validators.maskBankAccount(f.bankAccountNumber)
        : (snap?.bankDetails.accountNumberMasked ?? 'Not entered');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snap != null && snap.additionalRequests.isNotEmpty) ...[
          const SectionHeader(
            title: 'Admin Additional Document Requests',
            subtitle: 'Upload requested follow-up documents below',
          ),
          const SizedBox(height: AppSpacing.sm),
          ...snap.additionalRequests.map((req) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: KycDocumentCard(
                docType: 'ADDITIONAL',
                requestId: req.id,
                title: req.documentName,
                helperTip: req.instructions ?? 'Requested by Admin Reviewer',
                mandatory: req.isMandatory,
                allowEdit: allowEdit,
                allowRemoveDraft: allowRemoveDraft,
                existingDoc:
                    snap.documentForType('ADDITIONAL', requestId: req.id),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.md),
        ],
        if (missing.isNotEmpty) ...[
          AppCard(
            backgroundColor: AppColors.warningBg,
            borderColor: AppColors.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete Missing Requirements Before Submitting:',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ...missing.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '• $m',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _SummaryCard(
          title: 'Personal Details',
          onEdit: allowEdit ? () => controller.setStep(0) : null,
          rows: [
            _ReviewRow('Name', f.fullName),
            _ReviewRow('Date of Birth', f.dateOfBirth),
            _ReviewRow(
              'Address',
              '${f.residentialAddress}, ${f.city}, ${f.state} - ${f.pincode}',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _SummaryCard(
          title: showDl ? 'Identity & Licence (Masked)' : 'Identity (Masked)',
          onEdit: allowEdit ? () => controller.setStep(1) : null,
          rows: [
            _ReviewRow('Aadhaar', maskedAadhaar),
            _ReviewRow('PAN', maskedPan),
            if (showDl) ...[
              _ReviewRow('Driving Licence', maskedDl),
              _ReviewRow(
                'DL Category / Expiry',
                '${f.licenceCategory.isNotEmpty ? f.licenceCategory : '-'} • ${f.licenceExpiryDate.isNotEmpty ? f.licenceExpiryDate : '-'}',
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _SummaryCard(
          title: showBank ? 'Vehicle & Bank Payout' : 'Vehicle Information',
          onEdit: allowEdit ? () => controller.setStep(3) : null,
          rows: [
            _ReviewRow('Vehicle Type', f.vehicleType),
            _ReviewRow('Registration No.', f.vehicleRegistrationNumber),
            if (showBank) ...[
              _ReviewRow('Bank', '${f.bankName} (${f.bankIfsc})'),
              _ReviewRow('Account No.', maskedAcc),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Uploaded Documents Status'),
              const SizedBox(height: AppSpacing.sm),
              if (snap == null || snap.documents.isEmpty)
                Text('No documents uploaded yet.', style: textTheme.bodySmall)
              else
                ...snap.documents.map(
                  (doc) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${doc.title} (v${doc.version})',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        AppStatusBadge(
                          label: doc.verificationStatus,
                          tone: doc.isRejected
                              ? AppStatusTone.error
                              : doc.isApproved
                                  ? AppStatusTone.success
                                  : AppStatusTone.info,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          backgroundColor: AppColors.surfaceSubtle,
          child: CheckboxListTile(
            key: const Key('kyc_declaration_checkbox'),
            contentPadding: EdgeInsets.zero,
            value: f.termsAccepted,
            onChanged: allowEdit
                ? (v) => controller.updateForm(
                      (cur) => cur.copyWith(termsAccepted: v ?? false),
                    )
                : null,
            title: const Text(
              'I declare that all personal, identity, driving licence, vehicle, and bank details submitted are genuine and belong to me.',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final VoidCallback? onEdit;
  final List<_ReviewRow> rows;

  const _SummaryCard({
    required this.title,
    this.onEdit,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: title,
            trailing: onEdit != null
                ? TextButton(onPressed: onEdit, child: const Text('Edit'))
                : null,
          ),
          const SizedBox(height: AppSpacing.xs),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      r.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.value.isNotEmpty ? r.value : '-',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow {
  final String label;
  final String value;
  const _ReviewRow(this.label, this.value);
}
