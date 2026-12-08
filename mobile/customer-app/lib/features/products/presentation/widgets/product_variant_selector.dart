import 'package:flutter/material.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/product_entities.dart';

/// Common dynamic attribute-selection component rendering product-specific
/// controls (`cards`, `pills`, `color_swatches`, `dropdown`, `radio`)
/// or direct variant cards without hardcoding category-specific UI.
class ProductVariantSelector extends StatelessWidget {
  final ProductDetail product;
  final Map<String, String> selectedAttributes;
  final ProductVariantItem? selectedVariant;
  final bool hasMissingRequiredAttributes;
  final void Function(String attrName, String value) onSelectAttribute;
  final ValueChanged<ProductVariantItem> onSelectVariantDirect;

  const ProductVariantSelector({
    super.key,
    required this.product,
    required this.selectedAttributes,
    required this.selectedVariant,
    this.hasMissingRequiredAttributes = false,
    required this.onSelectAttribute,
    required this.onSelectVariantDirect,
  });

  static const Map<String, Color> _namedColors = {
    'grey': Color(0xFF6B7280),
    'gray': Color(0xFF6B7280),
    'white': Color(0xFFFFFFFF),
    'pure white': Color(0xFFFFFFFF),
    'black': Color(0xFF1F2937),
    'matt black': Color(0xFF18181B),
    'red': Color(0xFFEF4444),
    'blue': Color(0xFF3B82F6),
    'yellow': Color(0xFFEAB308),
    'green': Color(0xFF22C55E),
    'brown': Color(0xFF78350F),
    'beige': Color(0xFFD6C7B2),
    'ivory': Color(0xFFFFFBEB),
    'silver': Color(0xFFC0C0C0),
    'gold': Color(0xFFD4AF37),
    'rose gold': Color(0xFFB76E79),
    'brass': Color(0xFFB5A642),
    'antique brass': Color(0xFF8C7853),
    'chrome': Color(0xFFE2E8F0),
    'copper': Color(0xFFB87333),
    'brilliant white': Color(0xFFF8FAFC),
    'morning mist grey': Color(0xFF94A3B8),
    'warm almond': Color(0xFFFED7AA),
    'soft ivory': Color(0xFFFEF3C7),
    'earthy beige': Color(0xFFD7CCC8),
    'slate blue': Color(0xFF475569),
  };

  @override
  Widget build(BuildContext context) {
    final warningMessage = _resolveWarningMessage();

    if (product.attributes.isNotEmpty) {
      return Column(
        key: const Key('pdp_variant_attributes_section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < product.attributes.length; i++) ...[
            _buildAttributeGroup(context, product.attributes[i]),
            if (i < product.attributes.length - 1 || warningMessage != null)
              const SizedBox(height: AppSpacing.md),
          ],
          if (warningMessage != null)
            _VariantAvailabilityWarningBanner(
              key: const Key('pdp_variant_warning_banner'),
              message: warningMessage,
            ),
        ],
      );
    }

    if (product.variants.length > 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDirectVariantList(context),
          if (warningMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _VariantAvailabilityWarningBanner(
              key: const Key('pdp_variant_warning_banner'),
              message: warningMessage,
            ),
          ],
        ],
      );
    }

    return const SizedBox.shrink();
  }

  String? _resolveWarningMessage() {
    if (hasMissingRequiredAttributes) {
      return 'Please select all required product options before adding to cart.';
    }
    if (product.variants.isEmpty) return null;
    if (selectedVariant == null) {
      return 'Selected combination is unavailable — tap another option to switch to an available configuration.';
    }
    if (!selectedVariant!.isCombinable) {
      return 'Selected option (${selectedVariant!.name}) is currently unavailable.';
    }
    if (!selectedVariant!.hasStock) {
      return 'Selected option (${selectedVariant!.name}) is currently out of stock.';
    }
    return null;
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
          children: [
            Expanded(
              child: Text(
                attr.required && activeVal.isEmpty
                    ? '${attr.name} *'
                    : attr.name,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs + 2),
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

  ({
    ProductVariantItem? exactOrBest,
    bool isExactCombinable,
    bool hasAnyCombinable,
  }) _resolveOptionState(String attrName, String optVal) {
    if (product.variants.isEmpty) {
      return (
        exactOrBest: null,
        isExactCombinable: true,
        hasAnyCombinable: true,
      );
    }
    final prospective = Map<String, String>.from(selectedAttributes)
      ..[attrName] = optVal;
    final exact = product.findExactVariantForAttributes(prospective);
    final hasAny = product.variants.any(
      (v) =>
          v.isCombinable &&
          v.attributes[attrName]?.toLowerCase() == optVal.toLowerCase(),
    );
    if (exact != null) {
      return (
        exactOrBest: exact,
        isExactCombinable: exact.isCombinable,
        hasAnyCombinable: hasAny,
      );
    }
    final best = product.findBestVariantForAttributes({attrName: optVal});
    return (
      exactOrBest: best,
      isExactCombinable: false,
      hasAnyCombinable: hasAny,
    );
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
        final resolved = _resolveOptionState(attr.name, opt.value);
        final canTap = product.variants.isEmpty || resolved.hasAnyCombinable;
        final isOos = resolved.exactOrBest != null &&
            resolved.isExactCombinable &&
            !resolved.exactOrBest!.hasStock;
        return ChoiceChip(
          key: Key('pdp_attr_${attr.id}_${opt.value}'),
          label: Text(
            isOos ? '${opt.label} (Out of Stock)' : opt.label,
          ),
          selected: isSelected,
          onSelected:
              canTap ? (_) => onSelectAttribute(attr.name, opt.value) : null,
          selectedColor: AppColors.textPrimary,
          disabledColor: AppColors.surfaceSubtle,
          backgroundColor: AppColors.surfaceWhite,
          side: BorderSide(
            color: isSelected
                ? AppColors.textPrimary
                : (canTap ? AppColors.borderStrong : AppColors.border),
          ),
          labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: isSelected
                    ? Colors.white
                    : (canTap ? AppColors.textPrimary : AppColors.textMuted),
                fontWeight: FontWeight.w700,
                decoration: canTap ? null : TextDecoration.lineThrough,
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
        final resolved = _resolveOptionState(attr.name, opt.value);
        final canTap = product.variants.isEmpty || resolved.hasAnyCombinable;
        final swatchColor = _parseHex(opt.colorHex) ??
            _namedColors[opt.value.toLowerCase()] ??
            _matchNamedColorPartial(opt.value) ??
            AppColors.borderStrong;
        return Opacity(
          opacity: canTap ? 1.0 : 0.45,
          child: InkWell(
            key: Key('pdp_swatch_${attr.id}_${opt.value}'),
            onTap:
                canTap ? () => onSelectAttribute(attr.name, opt.value) : null,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: !canTap
                    ? AppColors.surfaceSubtle
                    : isSelected
                        ? AppColors.brandBlue50
                        : AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: !canTap
                      ? AppColors.border
                      : isSelected
                          ? AppColors.brandBlue600
                          : AppColors.borderStrong,
                  width: isSelected ? 1.8 : 1,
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
                          color: canTap
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                          decoration:
                              canTap ? null : TextDecoration.lineThrough,
                        ),
                  ),
                ],
              ),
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
    final matchingValue = attr.options
            .where((o) => o.value.toLowerCase() == activeVal.toLowerCase())
            .firstOrNull
            ?.value ??
        (attr.required ? null : attr.options.first.value);

    return DropdownButtonFormField<String>(
      key: Key('pdp_dropdown_${attr.id}_$matchingValue'),
      initialValue: matchingValue,
      hint: Text('Select ${attr.name}'),
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
      items: attr.options.map((opt) {
        final resolved = _resolveOptionState(attr.name, opt.value);
        final canTap = product.variants.isEmpty || resolved.hasAnyCombinable;
        final v = resolved.exactOrBest;
        final suffix = !canTap
            ? ' (Unavailable)'
            : (v != null && resolved.isExactCombinable && !v.hasStock)
                ? ' (Out of Stock)'
                : '';
        return DropdownMenuItem<String>(
          value: opt.value,
          enabled: canTap,
          child: Text(
            '${opt.label}$suffix',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: canTap ? AppColors.textPrimary : AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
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
        final resolved = _resolveOptionState(attr.name, opt.value);
        final canTap = product.variants.isEmpty || resolved.hasAnyCombinable;
        final v = resolved.exactOrBest;
        final isOos =
            v != null && resolved.isExactCombinable && !v.hasStock;

        return Opacity(
          opacity: canTap ? 1.0 : 0.5,
          child: InkWell(
            key: Key('pdp_radio_${attr.id}_${opt.value}'),
            onTap:
                canTap ? () => onSelectAttribute(attr.name, opt.value) : null,
            borderRadius: AppRadius.mdAll,
            child: Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.brandBlue50
                    : AppColors.surfaceWhite,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color:
                      isSelected ? AppColors.brandBlue600 : AppColors.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 18,
                    color: !canTap
                        ? AppColors.textMuted
                        : isSelected
                            ? AppColors.brandBlue700
                            : AppColors.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      opt.label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: canTap
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            decoration:
                                canTap ? null : TextDecoration.lineThrough,
                          ),
                    ),
                  ),
                  if (!canTap)
                    Text(
                      'Unavailable',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                    )
                  else if (isOos)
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
    final maxLabelLen = attr.options.fold<int>(
      0,
      (prev, o) => o.label.length > prev ? o.label.length : prev,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w < 330
            ? 2
            : (w >= 600
                ? (maxLabelLen > 16 ? 3 : 4)
                : (maxLabelLen > 13 ? 2 : 3));

        final rows = <List<ProductAttributeOption>>[];
        for (var i = 0; i < attr.options.length; i += cols) {
          rows.add(
            attr.options.sublist(
              i,
              (i + cols).clamp(0, attr.options.length),
            ),
          );
        }

        return Column(
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < cols; c++) ...[
                      if (c > 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: c < rows[r].length
                            ? _buildSingleOptionCard(
                                context,
                                attr,
                                rows[r][c],
                                activeVal,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
              if (r < rows.length - 1) const SizedBox(height: AppSpacing.sm),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSingleOptionCard(
    BuildContext context,
    ProductAttributeGroup attr,
    ProductAttributeOption opt,
    String activeVal,
  ) {
    final isSelected = activeVal.toLowerCase() == opt.value.toLowerCase();
    final resolved = _resolveOptionState(attr.name, opt.value);
    final v = resolved.exactOrBest;
    final canTap = product.variants.isEmpty || resolved.hasAnyCombinable;
    final showVariantPrice = product.variants.isEmpty ||
        (v != null && (resolved.isExactCombinable || resolved.hasAnyCombinable));

    final cardPrice = v?.price ?? product.price;
    final cardMrp = v?.mrp ?? product.mrp;
    final cardDiscount = (cardMrp > cardPrice && cardMrp > 0)
        ? (((cardMrp - cardPrice) / cardMrp) * 100).round()
        : 0;
    final hasStock = v == null ? product.inStock : v.hasStock;

    return Opacity(
      opacity: canTap ? 1.0 : 0.55,
      child: InkWell(
        key: Key('pdp_card_${attr.id}_${opt.value}'),
        onTap: canTap ? () => onSelectAttribute(attr.name, opt.value) : null,
        borderRadius: AppRadius.mdAll,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: !canTap
                ? AppColors.surfaceSubtle
                : isSelected
                    ? AppColors.warmBeigeBg
                    : AppColors.surfaceWhite,
            borderRadius: AppRadius.mdAll,
            border: Border.all(
              color: !canTap
                  ? AppColors.border
                  : isSelected
                      ? AppColors.warningBorder
                      : AppColors.border,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    opt.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: canTap
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 3),
                  if (canTap && showVariantPrice)
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          AppConstants.formatInr(cardPrice),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                        ),
                        if (cardMrp > cardPrice)
                          Text(
                            AppConstants.formatInr(cardMrp),
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      decoration: TextDecoration.lineThrough,
                                      color: AppColors.textMuted,
                                    ),
                          ),
                      ],
                    )
                  else
                    Text(
                      'Unavailable',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                ],
              ),
              if (canTap && resolved.isExactCombinable && cardDiscount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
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
                )
              else if (canTap && resolved.isExactCombinable && !hasStock)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Out of Stock',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDirectVariantList(BuildContext context) {
    final maxLabelLen = product.variants.fold<int>(
      0,
      (prev, v) => v.name.length > prev ? v.name.length : prev,
    );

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
        const SizedBox(height: AppSpacing.xs + 2),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final cols = w < 330
                ? 2
                : (w >= 600
                    ? (maxLabelLen > 16 ? 3 : 4)
                    : (maxLabelLen > 13 ? 2 : 3));

            final rows = <List<ProductVariantItem>>[];
            for (var i = 0; i < product.variants.length; i += cols) {
              rows.add(
                product.variants.sublist(
                  i,
                  (i + cols).clamp(0, product.variants.length),
                ),
              );
            }

            return Column(
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var c = 0; c < cols; c++) ...[
                          if (c > 0) const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: c < rows[r].length
                                ? _buildDirectVariantCard(context, rows[r][c])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (r < rows.length - 1) const SizedBox(height: AppSpacing.sm),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildDirectVariantCard(BuildContext context, ProductVariantItem v) {
    final isSelected = selectedVariant?.id == v.id;
    return Opacity(
      opacity: v.isCombinable ? 1.0 : 0.55,
      child: InkWell(
        key: Key('pdp_variant_${v.id}'),
        onTap: v.isCombinable ? () => onSelectVariantDirect(v) : null,
        borderRadius: AppRadius.mdAll,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: !v.isCombinable
                ? AppColors.surfaceSubtle
                : isSelected
                    ? AppColors.warmBeigeBg
                    : AppColors.surfaceWhite,
            borderRadius: AppRadius.mdAll,
            border: Border.all(
              color: !v.isCombinable
                  ? AppColors.border
                  : isSelected
                      ? AppColors.warningBorder
                      : AppColors.border,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    v.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: v.isCombinable
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        AppConstants.formatInr(v.price),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: v.isCombinable
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                            ),
                      ),
                      if (v.mrp > v.price)
                        Text(
                          AppConstants.formatInr(v.mrp),
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                    color: AppColors.textMuted,
                                  ),
                        ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (v.discountPercent > 0 && v.isCombinable)
                      Container(
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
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
                    if (!v.isCombinable || !v.hasStock)
                      Text(
                        !v.isCombinable ? 'Unavailable' : 'Out of Stock',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: v.isCombinable
                                  ? AppColors.error
                                  : AppColors.textMuted,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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

  Color? _matchNamedColorPartial(String value) {
    final lower = value.toLowerCase();
    for (final entry in _namedColors.entries) {
      if (lower.contains(entry.key)) return entry.value;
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
