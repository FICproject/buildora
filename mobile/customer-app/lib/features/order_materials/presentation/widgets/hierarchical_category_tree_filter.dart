import 'package:flutter/material.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../categories/domain/entities/category_entities.dart';

/// Expandable Main-to-Child Category Hierarchy Checkbox Tree matching
/// Customer Website `HierarchicalCategoryFilter.tsx` inside Order Materials Stage 3.
class HierarchicalCategoryTreeFilter extends StatefulWidget {
  final MainCategoryNode mainCategory;
  final List<String> selectedChildSlugs;
  final ValueChanged<List<String>> onChanged;

  const HierarchicalCategoryTreeFilter({
    super.key,
    required this.mainCategory,
    required this.selectedChildSlugs,
    required this.onChanged,
  });

  @override
  State<HierarchicalCategoryTreeFilter> createState() =>
      _HierarchicalCategoryTreeFilterState();
}

class _HierarchicalCategoryTreeFilterState
    extends State<HierarchicalCategoryTreeFilter> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final activeChildren = widget.mainCategory.childCategories
        .where((c) => c.isActive)
        .toList();
    if (activeChildren.isEmpty) return const SizedBox.shrink();

    final activeSlugs = activeChildren.map((c) => c.slug).toList();
    final uniqueSelected = widget.selectedChildSlugs
        .toSet()
        .where(activeSlugs.contains)
        .toList();
    final allSelected = activeSlugs.isNotEmpty &&
        activeSlugs.every((s) => uniqueSelected.contains(s));
    final someSelected = uniqueSelected.isNotEmpty && !allSelected;

    return Material(
      key: const Key('order_materials_hierarchy_tree'),
      color: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('hierarchy_tree_toggle_header'),
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: AppRadius.lgAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.account_tree_outlined,
                    size: 18,
                    color: AppColors.brandBlue900,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Category Hierarchy (${widget.mainCategory.name})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (uniqueSelected.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue50,
                        borderRadius: AppRadius.smAll,
                      ),
                      child: Text(
                        '${uniqueSelected.length} selected',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandBlue900,
                        ),
                      ),
                    ),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    key: const Key('hierarchy_parent_checkbox'),
                    value: allSelected ? true : (someSelected ? null : false),
                    tristate: true,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'All ${widget.mainCategory.name} (${activeChildren.length})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onChanged: (_) {
                      if (allSelected) {
                        widget.onChanged([activeSlugs.first]);
                      } else {
                        widget.onChanged(List<String>.from(activeSlugs));
                      }
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.md),
                    child: Column(
                      children: [
                        for (final child in activeChildren)
                          CheckboxListTile(
                            key: Key('hierarchy_child_${child.slug}'),
                            value: uniqueSelected.contains(child.slug),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              child.productCount > 0
                                  ? '${child.name} (${child.productCount})'
                                  : child.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onChanged: (_) {
                              final next = List<String>.from(uniqueSelected);
                              if (next.contains(child.slug)) {
                                if (next.length > 1) {
                                  next.remove(child.slug);
                                }
                              } else {
                                next.add(child.slug);
                              }
                              widget.onChanged(next);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
