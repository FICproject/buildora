import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class PickupChecklistCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;
  final Set<String> checkedItemKeys;
  final bool packageCountVerified;
  final String Function(DeliveryRequestItem) itemKeyFor;
  final ValueChanged<String> onToggleItem;
  final VoidCallback onTogglePackageCount;
  final VoidCallback onReportIssue;

  const PickupChecklistCard({
    super.key,
    required this.assignment,
    required this.checkedItemKeys,
    required this.packageCountVerified,
    required this.itemKeyFor,
    required this.onToggleItem,
    required this.onTogglePackageCount,
    required this.onReportIssue,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final p = assignment.packing;
    final locked = assignment.isPickedUp;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Goods Collection Checklist',
            subtitle: 'Verify read-only order items and packages before pickup',
            trailing: AppStatusBadge(
              label:
                  '${checkedItemKeys.length}/${assignment.items.length} Checked',
              tone: checkedItemKeys.length == assignment.items.length &&
                      packageCountVerified
                  ? AppStatusTone.success
                  : AppStatusTone.neutral,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (p.packageCount != null)
                _SpecTag(label: 'Packages: ${p.packageCount}'),
              if (p.totalWeightKg != null)
                _SpecTag(
                    label:
                        'Weight: ${p.totalWeightKg!.toStringAsFixed(p.totalWeightKg! % 1 == 0 ? 0 : 1)} kg'),
              if ((p.dimensions ?? '').isNotEmpty)
                _SpecTag(label: 'Dims: ${p.dimensions!}'),
              _SpecTag(
                  label: 'Vehicle: ${assignment.vehicle.requiredVehicleType}'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...assignment.items.map((it) {
            final key = itemKeyFor(it);
            final checked = locked || checkedItemKeys.contains(key);
            return CheckboxListTile(
              key: Key('pickup_item_check_$key'),
              value: checked,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: locked ? null : (_) => onToggleItem(key),
              title: Text(
                it.name,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                'Qty: ${it.quantity} ${it.unit}${it.sku.isNotEmpty ? ' • SKU: ${it.sku}' : ''}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            );
          }),
          const Divider(height: 12),
          CheckboxListTile(
            key: const Key('pickup_package_count_check'),
            value: locked || packageCountVerified,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: locked ? null : (_) => onTogglePackageCount(),
            title: Text(
              'Verified package count & safe vehicle loading (${p.packageCount ?? assignment.items.length} packages)',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (!locked &&
              assignment.requestStatus != DeliveryRequestStatus.cancelled) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              key: const Key('pickup_report_issue_btn'),
              label: 'Report Pickup Discrepancy / Issue',
              variant: AppButtonVariant.outlined,
              leadingIcon: Icons.report_problem_outlined,
              onPressed: onReportIssue,
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecTag extends StatelessWidget {
  final String label;

  const _SpecTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
