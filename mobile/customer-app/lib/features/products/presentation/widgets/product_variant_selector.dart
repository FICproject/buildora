import 'package:flutter/material.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/product_entities.dart';

/// Renders purchasable attribute groups (`pills`, `color_swatches`, `dropdown`, `radio`, `cards`)
/// or direct variant cards when a product exposes multiple purchasable variants.
class ProductVariantSelector extends StatelessWidget {
  final ProductDetail product;
  final Map<String, String> selectedAttributes;
  final ProductVariantItem? selectedVariant;
  final void Function(String attrName, String value) onSelectAttribute;
  final ValueChanged<ProductVariantItem> onSelectVariantDirect;

  const ProductVariantSelector({
    super.key,
    required this.product,
    required this.selectedAttributes,
    required this.selectedVariant,
    required this.onSelectAttribute,
    required this.onSelectVariantDirect,
  });

  static const Map<String, Color> _namedColors = {
    'grey': Color(0xFF6B7280),
    'white': Color(0xFFFFFFFF),
    'black': Color(0xFF1F2937),
    'red': Color(0xFFEF4444),
    'blue': Color(0xFF3B82F6),
    'yellow': Color(0xFFEAB308),
    'green': Color(0xFF22C55E),
    'brilliant white': Color(0xFFF8FAFC),
    'morning mist grey': Color(0xFF94A3B8),
    'warm almond': Color(0xFFFED7AA),
    'soft ivory': Color(0xFFFEF3C7),
    'earthy beige': Color(0xFFD7CCC8),
    'slate blue': Color(0xFF475569),
  };

  @override
  Widget build(BuildContext context) {
    final showCombinationWarning = product.variants.isNotEmpty &&
        (selectedVariant == null || !selectedVariant!.hasStock);

    if (product.attributes.isNotEmpty) {
      return Column(
        key: const Key('pdp_variant_attributes_section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final attr in product.attributes) ...[
            _buildAttributeGroup(context, attr),
            const SizedBox(height: AppSpacing.md),
          ],
          if (showCombinationWarning)
            _VariantAvailabilityWarningBanner(
              key: const Key('pdp_variant_warning_banner'),
              message: selectedVariant == null
                  ? 'Selected combination is unavailable — tap another option to auto-select the closest available configuration.'
                  : 'Selected option (${selectedVariant!.name}) is currently out of stock.',
            ),
        ],
      );
    }

    if (product.variants.length > 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDirectVariantList(context),
          if (showCombinationWarning && selectedVariant != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _VariantAvailabilityWarningBanner(
              key: const Key('pdp_variant_warning_banner'),
              message:
                  'Selected option (${selectedVariant!.name}) is currently out of stock.',
            ),
          ],
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildAttributeGroup(
    BuildContext context,
    ProductAttributeGroup attr,
  ) {
    final activeVal = selectedAttributes[attr.name] ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              attr.name,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
            ),
            if (activeVal.isNotEmpty)
              Text(
                activeVal,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.brandBlue700,
                      fontWeight: FontWeight.w700,
                    ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        switch (attr.uiType) {
          'pills' => _buildPills(context, attr, activeVal),
          'color_swatches' => _buildColorSwatches(context, attr, activeVal),
          'dropdown' => _buildDropdown(context, attr, activeVal),
          'radio' => _buildRadioList(context, attr, activeVal),
          _ => _buildOptionCards(context, attr, activeVal),
        },
      ],
    );
  }

  ProductVariantItem? _resolveProspective(String attrName, String optVal) {
    if (product.variants.isEmpty) return null;
    final prospective = Map<String, String>.from(selectedAttributes)
      ..[attrName] = optVal;
    return product.findExactVariantForAttributes(prospective) ??
        product.findBestVariantForAttributes(prospective);
  }

  Widget _buildPills(
    BuildContext context,
    ProductAttributeGroup attr,
    String activeVal,
  ) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: attr.options.map((opt) {
        final isSelected = activeVal.toLowerCase() == opt.value.toLowerCase();
        final variant = _resolveProspective(attr.name, opt.value);
        final isAvail = variant == null || variant.isCombinable;
        return ChoiceChip(
          key: Key('pdp_attr_${attr.id}_${opt.value}'),
          label: Text(opt.label),
          selected: isSelected,
          onSelected:
              isAvail ? (_) => onSelectAttribute(attr.name, opt.value) : null,
          selectedColor: AppColors.textPrimary,
          labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: isSelected
                    ? Colors.white
                    : (isAvail ? AppColors.textPrimary : AppColors.textMuted),
                fontWeight: FontWeight.w700,
                decoration: isAvail ? null : TextDecoration.lineThrough,
              ),
        );
      }).toList(),
    );
  }

  Widget _buildColorSwatches(
    BuildContext context,
    ProductAttributeGroup attr,
    String activeVal,
  ) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: attr.options.map((opt) {
        final isSelected = activeVal.toLowerCase() == opt.value.toLowerCase();
        final swatchColor = _parseHex(opt.colorHex) ??
            _namedColors[opt.value.toLowerCase()] ??
            AppColors.borderStrong;
        return InkWell(
          key: Key('pdp_swatch_${attr.id}_${opt.value}'),
          onTap: () => onSelectAttribute(attr.name, opt.value),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color:
                  isSelected ? AppColors.brandBlue50 : AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isSelected ? AppColors.brandBlue600 : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: swatchColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderStrong),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  opt.label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDropdown(
    BuildContext context,
    ProductAttributeGroup attr,
    String activeVal,
  ) {
    final matchingValue = attr.options.any((o) => o.value == activeVal)
        ? activeVal
        : attr.options.first.value;
    return DropdownButtonFormField<String>(
      key: Key('pdp_dropdown_${attr.id}'),
      initialValue: matchingValue,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceWhite,
        border: OutlineInputBorder(borderRadius: AppRadius.mdAll),
      ),
      items: attr.options.map((opt) {
        final v = _resolveProspective(attr.name, opt.value);
        final suffix = v == null
            ? ''
            : !v.isCombinable
                ? ' (Unavailable)'
                : !v.hasStock
                    ? ' (Out of Stock)'
                    : '';
        return DropdownMenuItem<String>(
          value: opt.value,
          child: Text('${opt.label}$suffix'),
        );
      }).toList(),
      onChanged: (val) {
        if (val != null) onSelectAttribute(attr.name, val);
      },
    );
  }

  Widget _buildRadioList(
    BuildContext context,
    ProductAttributeGroup attr,
    String activeVal,
  ) {
    return Column(
      children: attr.options.map((opt) {
        final isSelected = activeVal.toLowerCase() == opt.value.toLowerCase();
        return InkWell(
          key: Key('pdp_radio_${attr.id}_${opt.value}'),
          onTap: () => onSelectAttribute(attr.name, opt.value),
          borderRadius: AppRadius.mdAll,
          child: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color:
                  isSelected ? AppColors.brandBlue50 : AppColors.surfaceWhite,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: isSelected ? AppColors.brandBlue600 : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 18,
                  color:
                      isSelected ? AppColors.brandBlue700 : AppColors.textMuted,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  opt.label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOptionCards(
    BuildContext context,
    ProductAttributeGroup attr,
    String activeVal,
  ) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: attr.options.map((opt) {
        final isSelected = activeVal.toLowerCase() == opt.value.toLowerCase();
        final v = _resolveProspective(attr.name, opt.value);
        final isCombinable =
            product.variants.isEmpty || (v != null && v.isCombinable);
        final hasAnyCombinableWithOption = product.variants.isEmpty ||
            product.variants.any(
              (variant) =>
                  variant.isCombinable &&
                  variant.attributes[attr.name]?.toLowerCase() ==
                      opt.value.toLowerCase(),
            );
        final canTap = isCombinable || hasAnyCombinableWithOption;
        final cardPrice = v?.price ?? product.price;
        final cardMrp = v?.mrp ?? product.mrp;
        final cardDiscount = (cardMrp > cardPrice && cardMrp > 0)
            ? (((cardMrp - cardPrice) / cardMrp) * 100).round()
            : 0;
        final hasStock = v == null ? product.inStock : v.hasStock;

        return InkWell(
          key: Key('pdp_card_${attr.id}_${opt.value}'),
          onTap: canTap ? () => onSelectAttribute(attr.name, opt.value) : null,
          borderRadius: AppRadius.mdAll,
          child: Container(
            constraints: const BoxConstraints(minWidth: 112),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: !isCombinable
                  ? AppColors.surfaceSubtle
                  : isSelected
                      ? AppColors.warmBeigeBg
                      : AppColors.surfaceWhite,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: !isCombinable
                    ? AppColors.border
                    : isSelected
                        ? AppColors.warningBorder
                        : AppColors.border,
                width: isSelected ? 1.8 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  opt.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: isCombinable
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 2),
                if (isCombinable)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppConstants.formatInr(cardPrice),
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                      ),
                      if (cardMrp > cardPrice) ...[
                        const SizedBox(width: 4),
                        Text(
                          AppConstants.formatInr(cardMrp),
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                    color: AppColors.textMuted,
                                  ),
                        ),
                      ],
                    ],
                  )
                else
                  Text(
                    hasAnyCombinableWithOption ? 'Tap to switch' : 'Unavailable',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                  ),
                if (isCombinable && cardDiscount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: AppRadius.smAll,
                      ),
                      child: Text(
                        '$cardDiscount% OFF',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.actionGreen,
                        ),
                      ),
                    ),
                  ),
                if (isCombinable && !hasStock)
                  Text(
                    'Out of Stock',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDirectVariantList(BuildContext context) {
    return Column(
      key: const Key('pdp_direct_variants_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Option / Pack Size',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: product.variants.map((v) {
            final isSelected = selectedVariant?.id == v.id;
            return InkWell(
              key: Key('pdp_variant_${v.id}'),
              onTap: v.isCombinable ? () => onSelectVariantDirect(v) : null,
              borderRadius: AppRadius.mdAll,
              child: Container(
                constraints: const BoxConstraints(minWidth: 112),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.warmBeigeBg
                      : AppColors.surfaceWhite,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(
                    color:
                        isSelected ? AppColors.warningBorder : AppColors.border,
                    width: isSelected ? 1.8 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      v.name,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Text(
                      AppConstants.formatInr(v.price),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (v.discountPercent > 0)
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successBg,
                          borderRadius: AppRadius.smAll,
                        ),
                        child: Text(
                          '${v.discountPercent}% OFF',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.actionGreen,
                          ),
                        ),
                      ),
                    Text(
                      !v.isCombinable
                          ? 'Unavailable'
                          : v.hasStock
                              ? 'In Stock'
                              : 'Out of Stock',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: v.hasStock
                                ? AppColors.success
                                : AppColors.error,
                          ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Color? _parseHex(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final clean = raw.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      return val != null ? Color(val) : null;
    }
    return null;
  }
}

class _VariantAvailabilityWarningBanner extends StatelessWidget {
  final String message;
  const _VariantAvailabilityWarningBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: AppColors.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppColors.warning,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
