import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';

/// Modal explaining free delivery threshold vs standard fee (Website `DeliveryChargeModal.tsx`).
class BuildoraDeliveryChargeDialog {
  BuildoraDeliveryChargeDialog._();

  static Future<void> show(
    BuildContext context, {
    double freeThreshold = 1000,
    double standardFee = 199,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('delivery_charge_modal'),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Delivery Charge',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Orders above ${AppConstants.formatInr(freeThreshold)}',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
                const Text(
                  '₹0',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.actionGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Orders below ${AppConstants.formatInr(freeThreshold)}',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
                Text(
                  AppConstants.formatInr(standardFee),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}

/// Modal explaining heavy construction material handling charge (Website `HandlingChargeModal.tsx`).
class BuildoraHandlingChargeDialog {
  BuildoraHandlingChargeDialog._();

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('handling_charge_modal'),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Handling Charge',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
        content: const Text(
          'For proper handling and delivery of heavy or large products which need additional care.',
          style: TextStyle(color: AppColors.textPrimary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class GstinModalResult {
  final String gstin;
  final String companyName;
  final bool saveToProfile;

  const GstinModalResult({
    required this.gstin,
    required this.companyName,
    required this.saveToProfile,
  });
}

/// Bottom sheet / dialog matching Website `GstinModal.tsx` with 15-char validation,
/// optional Company/Legal Entity Name, and `saveToProfile` toggle.
class BuildoraGstinModal extends StatefulWidget {
  final String initialGstin;
  final String initialCompanyName;
  final bool initialSaveToProfile;

  const BuildoraGstinModal({
    super.key,
    this.initialGstin = '',
    this.initialCompanyName = '',
    this.initialSaveToProfile = true,
  });

  static Future<GstinModalResult?> show(
    BuildContext context, {
    String initialGstin = '',
    String initialCompanyName = '',
    bool initialSaveToProfile = true,
  }) {
    return showModalBottomSheet<GstinModalResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BuildoraGstinModal(
        initialGstin: initialGstin,
        initialCompanyName: initialCompanyName,
        initialSaveToProfile: initialSaveToProfile,
      ),
    );
  }

  @override
  State<BuildoraGstinModal> createState() => _BuildoraGstinModalState();
}

class _BuildoraGstinModalState extends State<BuildoraGstinModal> {
  late final TextEditingController _gstCtrl;
  late final TextEditingController _companyCtrl;
  late bool _saveToProfile;
  String? _error;

  @override
  void initState() {
    super.initState();
    _gstCtrl = TextEditingController(text: widget.initialGstin.toUpperCase());
    _companyCtrl = TextEditingController(text: widget.initialCompanyName);
    _saveToProfile = widget.initialSaveToProfile;
  }

  @override
  void dispose() {
    _gstCtrl.dispose();
    _companyCtrl.dispose();
    super.dispose();
  }

  String get _cleanGstin => _gstCtrl.text.trim().toUpperCase();
  bool get _isValidFormat => CheckoutNotifier.gstinRegex.hasMatch(_cleanGstin);

  void _confirm() {
    if (!_isValidFormat) {
      setState(() {
        _error =
            'Please enter a valid 15-character Indian GSTIN (e.g. 29ABCDE1234F1Z5).';
      });
      return;
    }
    Navigator.of(context).pop(
      GstinModalResult(
        gstin: _cleanGstin,
        companyName: _companyCtrl.text.trim(),
        saveToProfile: _saveToProfile,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      key: const Key('gstin_modal_root'),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: AppColors.actionGreen,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Enter Your GSTIN',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        Text(
                          'Add business GST details for ITC tax invoices.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('gstin_modal_input'),
                controller: _gstCtrl,
                maxLength: 15,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9a-zA-Z]')),
                ],
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  labelText: '15-Character GSTIN',
                  hintText: 'E.g. 29AAFCH7949K1ZT',
                  counterText: '${_cleanGstin.length}/15',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('gstin_modal_company_input'),
                controller: _companyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Company / Legal Entity Name (Optional)',
                  hintText: 'E.g. Sri Venkateswara Builders',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Material(
                color: AppColors.scaffoldBg,
                borderRadius: AppRadius.mdAll,
                child: RadioGroup<bool>(
                  groupValue: _saveToProfile,
                  onChanged: (v) {
                    if (v != null) setState(() => _saveToProfile = v);
                  },
                  child: const Column(
                    children: [
                      RadioListTile<bool>(
                        key: Key('gstin_save_profile_radio'),
                        dense: true,
                        value: true,
                        title: Text(
                          'Save to profile for future orders',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      RadioListTile<bool>(
                        key: Key('gstin_order_only_radio'),
                        dense: true,
                        value: false,
                        title: Text(
                          'Use only for this order',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              BuildoraPrimaryButton(
                key: const Key('gstin_modal_confirm_btn'),
                label: 'Confirm GSTIN',
                onPressed: _isValidFormat ? _confirm : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
