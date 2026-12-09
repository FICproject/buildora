import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';

/// Confirmation dialog for rejecting a delivery request without inventing
/// backend-unsupported reason categories.
class RejectRequestDialog extends StatefulWidget {
  final String orderNumber;

  const RejectRequestDialog({
    super.key,
    required this.orderNumber,
  });

  static Future<(bool confirmed, String? reason)> show(
    BuildContext context, {
    required String orderNumber,
  }) async {
    final res = await showDialog<(bool, String?)>(
      context: context,
      builder: (_) => RejectRequestDialog(orderNumber: orderNumber),
    );
    return res ?? (false, null);
  }

  @override
  State<RejectRequestDialog> createState() => _RejectRequestDialogState();
}

class _RejectRequestDialogState extends State<RejectRequestDialog> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text('Decline #${widget.orderNumber}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Declining removes this request from your active queue and notifies dispatch so it can be offered to another eligible partner.',
              style:
                  textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Optional note (not required)',
                hintText: 'Add a short note if helpful',
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Keep Request',
                variant: AppButtonVariant.outlined,
                onPressed: () => Navigator.of(context).pop((false, null)),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton(
                key: const Key('confirm_reject_request_btn'),
                label: 'Decline',
                variant: AppButtonVariant.primary,
                onPressed: () =>
                    Navigator.of(context).pop((true, _noteCtrl.text.trim())),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
