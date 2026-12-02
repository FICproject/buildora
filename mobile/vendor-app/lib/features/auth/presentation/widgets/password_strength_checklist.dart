import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/vendor_validators.dart';

/// Live password strength meter & 5-rule compliance checklist matching `VendorForgotPasswordPage`.
class PasswordStrengthChecklist extends StatelessWidget {
  const PasswordStrengthChecklist({
    super.key,
    required this.password,
  });

  final String password;

  @override
  Widget build(BuildContext context) {
    final criteria = VendorValidators.inspectPassword(password);
    final score = criteria.score;
    final Color barColor = switch (score) {
      <= 2 => AppColors.danger,
      <= 4 => AppColors.warning,
      _ => AppColors.success,
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: List<Widget>.generate(5, (int index) {
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: index == 4 ? 0 : 4),
                  decoration: BoxDecoration(
                    color: index < score ? barColor : AppColors.border,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 4,
            children: <Widget>[
              _RuleChip(label: '8+ chars', met: criteria.hasLength),
              _RuleChip(label: 'Uppercase (A-Z)', met: criteria.hasUppercase),
              _RuleChip(label: 'Lowercase (a-z)', met: criteria.hasLowercase),
              _RuleChip(label: 'Number (0-9)', met: criteria.hasDigit),
              _RuleChip(label: 'Special char', met: criteria.hasSpecial),
              _RuleChip(label: 'No spaces', met: criteria.noSpaces),
            ],
          ),
        ],
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met ? AppColors.success : AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          met
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    );
  }
}
