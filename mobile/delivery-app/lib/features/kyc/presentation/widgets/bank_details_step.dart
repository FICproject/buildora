import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/kyc_providers.dart';
import 'kyc_document_card.dart';

/// Step 5: Payout Bank Details (AES-256-GCM encrypted on backend & masked in app).
class BankDetailsStep extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final bool allowEdit;
  final bool allowRemoveDraft;

  const BankDetailsStep({
    super.key,
    required this.formKey,
    required this.allowEdit,
    required this.allowRemoveDraft,
  });

  @override
  ConsumerState<BankDetailsStep> createState() => _BankDetailsStepState();
}

class _BankDetailsStepState extends ConsumerState<BankDetailsStep> {
  late final TextEditingController _holderCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _accCtrl;
  late final TextEditingController _confirmAccCtrl;
  late final TextEditingController _ifscCtrl;

  @override
  void initState() {
    super.initState();
    final form = ref.read(kycWorkflowControllerProvider).form;
    _holderCtrl = TextEditingController(text: form.bankAccountHolderName);
    _bankNameCtrl = TextEditingController(text: form.bankName);
    _accCtrl = TextEditingController(text: form.bankAccountNumber);
    _confirmAccCtrl =
        TextEditingController(text: form.confirmBankAccountNumber);
    _ifscCtrl = TextEditingController(text: form.bankIfsc);
  }

  @override
  void dispose() {
    _holderCtrl.dispose();
    _bankNameCtrl.dispose();
    _accCtrl.dispose();
    _confirmAccCtrl.dispose();
    _ifscCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(kycWorkflowControllerProvider.select((s) => s.form),
        (prev, next) {
      if (next.bankAccountNumber.isEmpty && _accCtrl.text.isNotEmpty) {
        _accCtrl.clear();
        _confirmAccCtrl.clear();
      }
    });

    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final bankInfo = snap?.bankDetails;
    final proofRequired = snap?.requirements.bankProofRequired ?? true;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Bank Account for Settlements',
                  subtitle:
                      'Account number is encrypted on upload and masked after save',
                ),
                const SizedBox(height: AppSpacing.md),
                if (bankInfo != null && bankInfo.hasAccountNumber) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.safetyGreenBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Saved Account on file: ${bankInfo.accountNumberMasked}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.safetyGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                AppTextField(
                  key: const Key('kyc_bank_holder_field'),
                  label: 'Account Holder Name *',
                  controller: _holderCtrl,
                  enabled: widget.allowEdit,
                  validator: (v) =>
                      Validators.personName(v, label: 'Account holder name'),
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(bankAccountHolderName: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_bank_name_field'),
                  label: 'Bank Name *',
                  hint: 'e.g., State Bank of India',
                  controller: _bankNameCtrl,
                  enabled: widget.allowEdit,
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Bank name'),
                  onChanged: (v) =>
                      controller.updateForm((f) => f.copyWith(bankName: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_bank_acc_field'),
                  label: bankInfo?.hasAccountNumber == true
                      ? 'Update Account Number (Optional)'
                      : 'Bank Account Number *',
                  hint: '9–18 digits',
                  controller: _accCtrl,
                  enabled: widget.allowEdit,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(18),
                  ],
                  validator: (v) {
                    if (bankInfo?.hasAccountNumber == true &&
                        (v == null || v.trim().isEmpty)) {
                      return null;
                    }
                    return Validators.bankAccountNumber(v);
                  },
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(bankAccountNumber: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_bank_confirm_field'),
                  label: 'Confirm Bank Account Number',
                  hint: 'Re-enter account number',
                  controller: _confirmAccCtrl,
                  enabled: widget.allowEdit,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(18),
                  ],
                  validator: (v) {
                    if (_accCtrl.text.trim().isEmpty &&
                        bankInfo?.hasAccountNumber == true) {
                      return null;
                    }
                    if ((v ?? '').trim() != _accCtrl.text.trim()) {
                      return 'Account numbers do not match.';
                    }
                    return null;
                  },
                  onChanged: (v) => controller.updateForm(
                      (f) => f.copyWith(confirmBankAccountNumber: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const Key('kyc_bank_ifsc_field'),
                  label: 'IFSC Code *',
                  hint: 'e.g., SBIN0001234',
                  controller: _ifscCtrl,
                  enabled: widget.allowEdit,
                  inputFormatters: [LengthLimitingTextInputFormatter(11)],
                  validator: Validators.ifscCode,
                  onChanged: (v) => controller
                      .updateForm((f) => f.copyWith(bankIfsc: v.toUpperCase())),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Account Type',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  children: ['SAVINGS', 'CURRENT'].map((type) {
                    final selected = kycState.form.bankAccountType == type;
                    return ChoiceChip(
                      label: Text(type),
                      selected: selected,
                      onSelected: widget.allowEdit
                          ? (_) => controller.updateForm(
                              (f) => f.copyWith(bankAccountType: type))
                          : null,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KycDocumentCard(
            docType: 'BANK_PROOF',
            title: proofRequired
                ? 'Cancelled Cheque / Passbook Front *'
                : 'Cancelled Cheque / Passbook Front',
            helperTip:
                'Must clearly show account holder name, account number & IFSC.',
            mandatory: proofRequired,
            allowEdit: widget.allowEdit,
            allowRemoveDraft: widget.allowRemoveDraft,
            existingDoc: snap?.documentForType('BANK_PROOF'),
          ),
        ],
      ),
    );
  }
}
