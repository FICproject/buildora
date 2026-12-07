import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/product_models.dart';
import '../../domain/product_validators.dart';
import '../providers/product_wizard_controller.dart';
import '../widgets/product_status_badge.dart';

const List<String> kDefaultProductUnits = <String>[
  'Unit',
  'Bag',
  'Box',
  'Piece',
  'Coil',
  'Meter',
  'Kg',
  'Litre',
  'Sq.Ft',
  'Bundle',
  'Set',
  'Sheet',
  'Pair',
];

class WizardStep1BasicInfo extends StatelessWidget {
  const WizardStep1BasicInfo({
    super.key,
    required this.state,
    required this.controller,
  });

  final ProductWizardState state;
  final ProductWizardController controller;

  @override
  Widget build(BuildContext context) {
    final form = state.form;
    final taxonomy = state.taxonomy;
    final children = taxonomy.childrenForMain(
      form.mainCategoryId.isEmpty ? null : form.mainCategoryId,
    );
    final types = taxonomy.typesForChild(form.childCategoryId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Category & Product Identity',
            style: AppTextStyles.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Choose Admin-published categories and assign a unique SKU.',
          style: AppTextStyles.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue:
              taxonomy.mainCategories.any((m) => m.id == form.mainCategoryId)
                  ? form.mainCategoryId
                  : null,
          decoration: const InputDecoration(
            labelText: 'Main Category *',
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
          items: taxonomy.mainCategories
              .map(
                (m) => DropdownMenuItem<String>(
                  value: m.id,
                  child: Text(m.name),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) controller.selectMainCategory(val);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: children.any((c) => c.id == form.childCategoryId)
              ? form.childCategoryId
              : null,
          decoration: const InputDecoration(
            labelText: 'Child Category *',
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
          items: children
              .map(
                (c) => DropdownMenuItem<String>(
                  value: c.id,
                  child: Text(c.name),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) controller.selectChildCategory(val);
          },
        ),
        if (types.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: types.any((t) => t.id == form.productTypeId)
                ? form.productTypeId
                : null,
            decoration: const InputDecoration(
              labelText: 'Product Type *',
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            items: types
                .map(
                  (t) => DropdownMenuItem<String>(
                    value: t.id,
                    child: Text(t.name),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) controller.selectProductType(val);
            },
          ),
        ],
        if (taxonomy.newLaunchCollections.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: taxonomy.newLaunchCollections
                    .any((c) => c.id == form.newLaunchCollectionId)
                ? form.newLaunchCollectionId
                : '',
            decoration: const InputDecoration(
              labelText: 'New Launch Collection (Optional)',
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            items: <DropdownMenuItem<String>>[
              const DropdownMenuItem<String>(
                value: '',
                child: Text('None'),
              ),
              ...taxonomy.newLaunchCollections.map(
                (col) => DropdownMenuItem<String>(
                  value: col.id,
                  child: Text(col.title),
                ),
              ),
            ],
            onChanged: (val) => controller.selectNewLaunchCollection(val ?? ''),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>('name_${state.isInitialized}'),
          initialValue: form.name,
          decoration: const InputDecoration(
            labelText: 'Product Title *',
            hintText: 'e.g., Polycab FR PVC Insulated Copper Wire 90m',
            border: OutlineInputBorder(),
          ),
          onChanged: (val) =>
              controller.updateForm((f) => f.copyWith(name: val)),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('sku_${form.sku}'),
                initialValue: form.sku,
                readOnly: state.isEditMode,
                decoration: InputDecoration(
                  labelText: 'SKU Code *',
                  hintText: 'SKU-BLR-6166',
                  border: const OutlineInputBorder(),
                  helperText: state.isEditMode
                      ? 'SKU is locked after product creation.'
                      : null,
                ),
                onChanged: (val) =>
                    controller.updateForm((f) => f.copyWith(sku: val)),
              ),
            ),
            if (!state.isEditMode) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton(
                  onPressed: () => controller.updateForm(
                    (f) => f.copyWith(sku: ProductValidators.generateAutoSku()),
                  ),
                  child: const Text('Auto'),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (taxonomy.brands.isNotEmpty) ...<Widget>[
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: taxonomy.brands.any((b) => b.name == form.brand)
                ? form.brand
                : null,
            decoration: const InputDecoration(
              labelText: 'Registered Brand (Quick Pick)',
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            items: taxonomy.brands
                .map(
                  (b) => DropdownMenuItem<String>(
                    value: b.name,
                    child: Text(b.name),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                final match = taxonomy.brands.firstWhere((b) => b.name == val);
                controller.updateForm(
                  (f) => f.copyWith(brand: match.name, brandId: match.id),
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        TextFormField(
          key: ValueKey<String>('brand_${form.brandId}'),
          initialValue: form.brand,
          decoration: const InputDecoration(
            labelText: 'Brand Name *',
            hintText: 'e.g., Polycab, UltraTech, Asian Paints',
            border: OutlineInputBorder(),
          ),
          onChanged: (val) =>
              controller.updateForm((f) => f.copyWith(brand: val)),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: kDefaultProductUnits.contains(form.unit)
                    ? form.unit
                    : 'Unit',
                decoration: const InputDecoration(
                  labelText: 'Unit of Sale *',
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
                items: kDefaultProductUnits
                    .map(
                      (u) => DropdownMenuItem<String>(value: u, child: Text(u)),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    controller.updateForm((f) => f.copyWith(unit: val));
                  }
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('pack_${state.isInitialized}'),
                initialValue: form.packSize,
                decoration: const InputDecoration(
                  labelText: 'Pack Size (Optional)',
                  hintText: 'e.g., 50 Kg, 90 Meter',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) =>
                    controller.updateForm((f) => f.copyWith(packSize: val)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class WizardStep2AttributesVariants extends StatefulWidget {
  const WizardStep2AttributesVariants({
    super.key,
    required this.state,
    required this.controller,
  });

  final ProductWizardState state;
  final ProductWizardController controller;

  @override
  State<WizardStep2AttributesVariants> createState() =>
      _WizardStep2AttributesVariantsState();
}

class _WizardStep2AttributesVariantsState
    extends State<WizardStep2AttributesVariants> {
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _groupValuesController = TextEditingController();
  final TextEditingController _specKeyController = TextEditingController();
  final TextEditingController _specValueController = TextEditingController();

  @override
  void dispose() {
    _groupNameController.dispose();
    _groupValuesController.dispose();
    _specKeyController.dispose();
    _specValueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = widget.state.form;
    final schemas = widget.state.categoryFields;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Category Specifications & Variants',
            style: AppTextStyles.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Fields below adapt automatically to your chosen category.',
          style: AppTextStyles.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        if (widget.state.isLoadingFields)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: LinearProgressIndicator(),
          ),
        if (schemas.isEmpty && !widget.state.isLoadingFields)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'No extra mandatory template attributes required for this category. Add custom specifications or variants below if needed.',
              style: AppTextStyles.bodyMedium,
            ),
          ),
        for (final field in schemas) ...<Widget>[
          _buildDynamicField(field, form.categoryAttributes[field.fieldKey]),
          const SizedBox(height: AppSpacing.md),
        ],
        const Divider(height: AppSpacing.xl),
        const Text('Custom Specifications (Optional)',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _specKeyController,
                decoration: const InputDecoration(
                  labelText: 'Property',
                  hintText: 'Voltage Grade',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _specValueController,
                decoration: const InputDecoration(
                  labelText: 'Value',
                  hintText: '1100V',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_rounded,
                  color: AppColors.primary),
              onPressed: () {
                final k = _specKeyController.text.trim();
                final v = _specValueController.text.trim();
                if (k.isEmpty || v.isEmpty) return;
                final next = Map<String, String>.from(form.specifications)
                  ..[k] = v;
                widget.controller
                    .updateForm((f) => f.copyWith(specifications: next));
                _specKeyController.clear();
                _specValueController.clear();
              },
            ),
          ],
        ),
        if (form.specifications.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: form.specifications.entries
                .map(
                  (e) => InputChip(
                    label: Text('${e.key}: ${e.value}'),
                    onDeleted: () {
                      final next = Map<String, String>.from(form.specifications)
                        ..remove(e.key);
                      widget.controller
                          .updateForm((f) => f.copyWith(specifications: next));
                    },
                  ),
                )
                .toList(),
          ),
        ],
        const Divider(height: AppSpacing.xl),
        const Text('Variant Options Matrix (Optional)',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Define option groups like Size (1.5 sq.mm, 2.5 sq.mm) or Color to generate SKUs.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: TextField(
                controller: _groupNameController,
                decoration: const InputDecoration(
                  labelText: 'Option Name',
                  hintText: 'Size',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              flex: 3,
              child: TextField(
                controller: _groupValuesController,
                decoration: const InputDecoration(
                  labelText: 'Comma Values',
                  hintText: '1.5sq, 2.5sq',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_rounded,
                  color: AppColors.primary),
              onPressed: () {
                final name = _groupNameController.text.trim();
                final vals = _groupValuesController.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                if (name.isEmpty || vals.isEmpty) return;
                final next = List<ProductAttributeOptionGroup>.from(
                  form.optionGroups,
                )..add(ProductAttributeOptionGroup(name: name, values: vals));
                widget.controller
                    .updateForm((f) => f.copyWith(optionGroups: next));
                _groupNameController.clear();
                _groupValuesController.clear();
              },
            ),
          ],
        ),
        if (form.optionGroups.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < form.optionGroups.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(form.optionGroups[i].name),
              subtitle: Text(form.optionGroups[i].values.join(', ')),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  final next = List<ProductAttributeOptionGroup>.from(
                    form.optionGroups,
                  )..removeAt(i);
                  widget.controller
                      .updateForm((f) => f.copyWith(optionGroups: next));
                },
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: widget.controller.generateVariantsFromOptionGroups,
              icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
              label: const Text('Generate Variant Matrix'),
            ),
          ),
        ],
        if (form.variants.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < form.variants.length; i++)
            Card(
              elevation: 0,
              color: AppColors.surfaceSubtle,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(form.variants[i].label,
                            style: AppTextStyles.labelLarge),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: AppColors.danger),
                          onPressed: () {
                            final next =
                                List<ProductVariantItem>.from(form.variants)
                                  ..removeAt(i);
                            widget.controller
                                .updateForm((f) => f.copyWith(variants: next));
                          },
                        ),
                      ],
                    ),
                    Text('SKU: ${form.variants[i].sku}',
                        style: AppTextStyles.caption),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextFormField(
                            initialValue: form.variants[i].price.toString(),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Price (₹)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              final parsed = double.tryParse(v);
                              if (parsed == null) return;
                              final next =
                                  List<ProductVariantItem>.from(form.variants);
                              next[i] = next[i].copyWith(price: parsed);
                              widget.controller.updateForm(
                                  (f) => f.copyWith(variants: next));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            initialValue:
                                form.variants[i].stockCount.toString(),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stock',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              final parsed = int.tryParse(v);
                              if (parsed == null) return;
                              final next =
                                  List<ProductVariantItem>.from(form.variants);
                              next[i] = next[i].copyWith(stockCount: parsed);
                              widget.controller.updateForm(
                                  (f) => f.copyWith(variants: next));
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildDynamicField(
      CategoryFieldSchemaModel field, dynamic currentVal) {
    final label = '${field.label}${field.isRequired ? ' *' : ''}'
        '${field.unit != null && field.unit!.isNotEmpty ? ' (${field.unit})' : ''}';

    switch (field.fieldType) {
      case 'dropdown':
      case 'select':
        final currentStr = currentVal?.toString();
        return DropdownButtonFormField<String>(
          initialValue: field.options.contains(currentStr) ? currentStr : null,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          items: field.options
              .map(
                (opt) => DropdownMenuItem<String>(value: opt, child: Text(opt)),
              )
              .toList(),
          onChanged: (val) =>
              widget.controller.setCategoryAttribute(field.fieldKey, val),
        );
      case 'multiselect':
        final selected = currentVal is List
            ? currentVal.map((e) => e.toString()).toSet()
            : <String>{};
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: AppTextStyles.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: field.options.map((opt) {
                final isSelected = selected.contains(opt);
                return FilterChip(
                  label: Text(opt),
                  selected: isSelected,
                  onSelected: (on) {
                    final next = Set<String>.from(selected);
                    if (on) {
                      next.add(opt);
                    } else {
                      next.remove(opt);
                    }
                    widget.controller.setCategoryAttribute(
                      field.fieldKey,
                      next.toList(),
                    );
                  },
                );
              }).toList(),
            ),
          ],
        );
      case 'checkbox':
      case 'boolean':
        return SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: currentVal == true ||
              currentVal?.toString().toLowerCase() == 'true',
          onChanged: (val) =>
              widget.controller.setCategoryAttribute(field.fieldKey, val),
        );
      case 'number':
        return TextFormField(
          key: ValueKey<String>(
              'dyn_${field.fieldKey}_${widget.state.isInitialized}'),
          initialValue: currentVal?.toString() ?? '',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            hintText: field.placeholder,
            border: const OutlineInputBorder(),
          ),
          onChanged: (val) => widget.controller.setCategoryAttribute(
            field.fieldKey,
            double.tryParse(val.trim()) ?? val.trim(),
          ),
        );
      default:
        return TextFormField(
          key: ValueKey<String>(
              'dyn_${field.fieldKey}_${widget.state.isInitialized}'),
          initialValue: currentVal?.toString() ?? '',
          maxLines: field.fieldType == 'textarea' ? 3 : 1,
          decoration: InputDecoration(
            labelText: label,
            hintText: field.placeholder,
            border: const OutlineInputBorder(),
          ),
          onChanged: (val) =>
              widget.controller.setCategoryAttribute(field.fieldKey, val),
        );
    }
  }
}

class WizardStep3PricingAndStock extends StatefulWidget {
  const WizardStep3PricingAndStock({
    super.key,
    required this.state,
    required this.controller,
  });

  final ProductWizardState state;
  final ProductWizardController controller;

  @override
  State<WizardStep3PricingAndStock> createState() =>
      _WizardStep3PricingAndStockState();
}

class _WizardStep3PricingAndStockState
    extends State<WizardStep3PricingAndStock> {
  final TextEditingController _tierQtyController = TextEditingController();
  final TextEditingController _tierPriceController = TextEditingController();

  @override
  void dispose() {
    _tierQtyController.dispose();
    _tierPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = widget.state.form;
    final cfg = widget.state.taxonomy.config;
    final price = form.parsedPrice ?? 0;
    final mrp = form.parsedMrp ?? 0;
    final discountPct =
        (mrp > price && mrp > 0) ? (((mrp - price) / mrp) * 100).round() : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Pricing, GST & Inventory Basics',
            style: AppTextStyles.titleLarge),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('price_${widget.state.isInitialized}'),
                initialValue: form.priceText,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Selling Price (₹) *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(priceText: val)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('mrp_${widget.state.isInitialized}'),
                initialValue: form.mrpText,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'MRP (₹) *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(mrpText: val)),
              ),
            ),
          ],
        ),
        if (discountPct > 0) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Calculated Customer Discount: $discountPct% OFF MRP',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.success,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: cfg.gstSlabs.contains(form.gstRate)
                    ? form.gstRate
                    : cfg.gstSlabs.first,
                decoration: const InputDecoration(
                  labelText: 'GST Slab (%) *',
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
                items: cfg.gstSlabs
                    .map(
                      (slab) => DropdownMenuItem<int>(
                        value: slab,
                        child: Text('$slab% GST'),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    widget.controller
                        .updateForm((f) => f.copyWith(gstRate: val));
                  }
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('hsn_${widget.state.isInitialized}'),
                initialValue: form.hsnCode,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'HSN Code (4–8 digits)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(hsnCode: val)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('stock_${widget.state.isInitialized}'),
                initialValue: form.stockCountText,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Opening Stock *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(stockCountText: val)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('lowstock_${widget.state.isInitialized}'),
                initialValue: form.lowStockThresholdText,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Low Stock Alert',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(lowStockThresholdText: val)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('moq_${widget.state.isInitialized}'),
                initialValue: form.moqText,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'MOQ *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) => widget.controller
                    .updateForm((f) => f.copyWith(moqText: val)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>(
              'reward_points_${widget.state.isInitialized}'),
          initialValue: form.rewardPointsText,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: const InputDecoration(
            labelText: 'Reward Points Per Unit',
            hintText: '0',
            helperText:
                'Customers will receive these reward points after successful delivery and completion of the 3-day waiting period.',
            helperMaxLines: 2,
            border: OutlineInputBorder(),
          ),
          onChanged: (val) => widget.controller
              .updateForm((f) => f.copyWith(rewardPointsText: val)),
        ),
        if (widget.state.taxonomy.warehouses.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: widget.state.taxonomy.warehouses
                    .any((w) => w.id == form.warehouseId)
                ? form.warehouseId
                : null,
            decoration: const InputDecoration(
              labelText: 'Dispatch Warehouse',
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            items: widget.state.taxonomy.warehouses
                .map(
                  (w) => DropdownMenuItem<String>(
                    value: w.id,
                    child: Text(w.displayLabel),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              final wh = widget.state.taxonomy.warehouses
                  .firstWhere((w) => w.id == val);
              widget.controller.updateForm(
                (f) => f.copyWith(
                  warehouseId: wh.id,
                  warehouseLocation: wh.displayLabel,
                ),
              );
            },
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const Text('Delivery Speeds Supported',
            style: AppTextStyles.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: cfg.supportedSpeeds.map((speed) {
            final selected = form.deliverySpeedAvailable.contains(speed);
            return FilterChip(
              label: Text(speed),
              selected: selected,
              onSelected: (on) {
                final next = List<String>.from(form.deliverySpeedAvailable);
                if (on && !next.contains(speed)) {
                  next.add(speed);
                } else if (!on) {
                  next.remove(speed);
                }
                widget.controller.updateForm(
                  (f) => f.copyWith(deliverySpeedAvailable: next),
                );
              },
            );
          }).toList(),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Cash on Delivery (COD) Available'),
          value: form.codAvailable,
          onChanged: (val) => widget.controller
              .updateForm((f) => f.copyWith(codAvailable: val)),
        ),
        const Divider(height: AppSpacing.lg),
        const Text('Bulk Tier Pricing (Optional)',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _tierQtyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Min Qty (>=2)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _tierPriceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Unit Price (₹)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_rounded,
                  color: AppColors.primary),
              onPressed: () {
                final qty = int.tryParse(_tierQtyController.text.trim());
                final unitPrice =
                    double.tryParse(_tierPriceController.text.trim());
                if (qty == null || unitPrice == null) return;
                final next = List<BulkPricingTier>.from(form.bulkPricing)
                  ..add(BulkPricingTier(minQty: qty, price: unitPrice));
                next.sort((a, b) => a.minQty.compareTo(b.minQty));
                widget.controller
                    .updateForm((f) => f.copyWith(bulkPricing: next));
                _tierQtyController.clear();
                _tierPriceController.clear();
              },
            ),
          ],
        ),
        if (form.bulkPricing.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: form.bulkPricing
                .map(
                  (t) => InputChip(
                    label: Text(
                        '${t.minQty}+ units @ ${formatProductInr(t.price)}'),
                    onDeleted: () {
                      final next = List<BulkPricingTier>.from(form.bulkPricing)
                        ..remove(t);
                      widget.controller
                          .updateForm((f) => f.copyWith(bulkPricing: next));
                    },
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}

class WizardStep4MediaContentPolicy extends StatefulWidget {
  const WizardStep4MediaContentPolicy({
    super.key,
    required this.state,
    required this.controller,
  });

  final ProductWizardState state;
  final ProductWizardController controller;

  @override
  State<WizardStep4MediaContentPolicy> createState() =>
      _WizardStep4MediaContentPolicyState();
}

class _WizardStep4MediaContentPolicyState
    extends State<WizardStep4MediaContentPolicy> {
  final TextEditingController _highlightController = TextEditingController();
  final TextEditingController _faqQuestionController = TextEditingController();
  final TextEditingController _faqAnswerController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void dispose() {
    _highlightController.dispose();
    _faqQuestionController.dispose();
    _faqAnswerController.dispose();
    super.dispose();
  }

  Future<void> _pickGalleryImages() async {
    final picked = await _imagePicker.pickMultiImage(
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 92,
    );
    if (picked.isEmpty) return;
    final payload = <({Uint8List bytes, String fileName})>[];
    for (final file in picked) {
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        payload.add((bytes: bytes, fileName: file.name));
      }
    }
    if (payload.isNotEmpty) {
      await widget.controller.uploadImages(payload);
    }
  }

  Future<void> _captureCameraImage() async {
    final photo = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 90,
    );
    if (photo == null) return;
    final bytes = await photo.readAsBytes();
    await widget.controller.uploadImages(<({Uint8List bytes, String fileName})>[
      (bytes: bytes, fileName: photo.name),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final form = widget.state.form;
    final policy = form.returnExchangePolicy;
    final imageCount = form.imageItems.length;
    final hasEnoughImages = imageCount >= ProductValidators.minProductImages;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
                'Product Photos ($imageCount/${ProductValidators.maxProductImages})',
                style: AppTextStyles.titleLarge),
            ProductTagChip(
              label: hasEnoughImages ? 'Min 3 Met' : 'Min 3 Required',
              color: hasEnoughImages ? AppColors.success : AppColors.warning,
              backgroundColor: hasEnoughImages
                  ? AppColors.successSoft
                  : AppColors.warningSoft,
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Upload 3–8 clear JPG, PNG, or WEBP photos (min 200x200 px, max 5 MB each).',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: imageCount >= ProductValidators.maxProductImages
                    ? null
                    : _pickGalleryImages,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Select Photos'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: imageCount >= ProductValidators.maxProductImages
                    ? null
                    : _captureCameraImage,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Camera'),
              ),
            ),
          ],
        ),
        if (widget.state.uploadingImages.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          for (final up in widget.state.uploadingImages)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Uploading ${up.fileName}...',
                      style: AppTextStyles.caption),
                  LinearProgressIndicator(
                      value: up.progress > 0 ? up.progress : null),
                ],
              ),
            ),
        ],
        if (form.imageItems.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < form.imageItems.length; i++)
            _buildImageTile(form.imageItems[i], i, form),
        ],
        const Divider(height: AppSpacing.xl),
        Text(
            'Key Highlights (${form.highlights.length}/${ProductValidators.maxProductHighlights}) *',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _highlightController,
                maxLength: ProductValidators.maxHighlightLength,
                decoration: const InputDecoration(
                  hintText: 'Add bullet highlight (e.g., ISI 694 certified)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_rounded,
                  color: AppColors.primary),
              onPressed: () {
                final text = _highlightController.text.trim();
                if (text.isEmpty ||
                    form.highlights.length >=
                        ProductValidators.maxProductHighlights) {
                  return;
                }
                final next = List<String>.from(form.highlights)..add(text);
                widget.controller
                    .updateForm((f) => f.copyWith(highlights: next));
                _highlightController.clear();
              },
            ),
          ],
        ),
        for (var i = 0; i < form.highlights.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.check_rounded,
                size: 18, color: AppColors.success),
            title: Text(form.highlights[i]),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () {
                final next = List<String>.from(form.highlights)..removeAt(i);
                widget.controller
                    .updateForm((f) => f.copyWith(highlights: next));
              },
            ),
          ),
        const Divider(height: AppSpacing.lg),
        TextFormField(
          key: ValueKey<String>('short_${widget.state.isInitialized}'),
          initialValue: form.shortDescription,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Short Summary (Optional)',
            border: OutlineInputBorder(),
          ),
          onChanged: (val) => widget.controller
              .updateForm((f) => f.copyWith(shortDescription: val)),
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>('desc_${widget.state.isInitialized}'),
          initialValue: form.descriptionHtml,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Detailed Description (Text or HTML) *',
            hintText: 'Describe applications, compliance standards, and usage.',
            border: OutlineInputBorder(),
          ),
          onChanged: (val) => widget.controller
              .updateForm((f) => f.copyWith(descriptionHtml: val)),
        ),
        const Divider(height: AppSpacing.xl),
        Text(
            'Product FAQs (${form.faqs.length}/${ProductValidators.maxProductFaqs})',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: _faqQuestionController,
          decoration: const InputDecoration(
            labelText: 'FAQ Question',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _faqAnswerController,
                decoration: const InputDecoration(
                  labelText: 'FAQ Answer',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_rounded,
                  color: AppColors.primary),
              onPressed: () {
                final q = _faqQuestionController.text.trim();
                final a = _faqAnswerController.text.trim();
                if (q.isEmpty ||
                    a.isEmpty ||
                    form.faqs.length >= ProductValidators.maxProductFaqs) {
                  return;
                }
                final next = List<ProductFaqItem>.from(form.faqs)
                  ..add(
                    ProductFaqItem(
                      id: 'faq-${DateTime.now().millisecondsSinceEpoch}',
                      question: q,
                      answer: a,
                    ),
                  );
                widget.controller.updateForm((f) => f.copyWith(faqs: next));
                _faqQuestionController.clear();
                _faqAnswerController.clear();
              },
            ),
          ],
        ),
        for (var i = 0; i < form.faqs.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('Q: ${form.faqs[i].question}'),
            subtitle: Text('A: ${form.faqs[i].answer}'),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () {
                final next = List<ProductFaqItem>.from(form.faqs)..removeAt(i);
                widget.controller.updateForm((f) => f.copyWith(faqs: next));
              },
            ),
          ),
        const Divider(height: AppSpacing.xl),
        const Text('Return & Exchange Policy *',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<ReturnExchangePolicyType>(
          isExpanded: true,
          initialValue: policy.policyType,
          decoration: const InputDecoration(
            labelText: 'Policy Type',
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
          items: ReturnExchangePolicyType.values
              .map(
                (t) => DropdownMenuItem<ReturnExchangePolicyType>(
                  value: t,
                  child: Text(t.label),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) {
              widget.controller.updateForm(
                (f) => f.copyWith(
                  returnExchangePolicy:
                      f.returnExchangePolicy.copyWith(policyType: val),
                ),
              );
            }
          },
        ),
        if (policy.policyType.allowsReturn || policy.policyType.allowsExchange)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Row(
              children: <Widget>[
                if (policy.policyType.allowsReturn)
                  Expanded(
                    child: TextFormField(
                      initialValue: policy.returnWindowDays.toString(),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Return Days (2–30)',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        final days = int.tryParse(val.trim());
                        if (days != null) {
                          widget.controller.updateForm(
                            (f) => f.copyWith(
                              returnExchangePolicy: f.returnExchangePolicy
                                  .copyWith(returnWindowDays: days),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                if (policy.policyType.allowsReturn &&
                    policy.policyType.allowsExchange)
                  const SizedBox(width: AppSpacing.sm),
                if (policy.policyType.allowsExchange)
                  Expanded(
                    child: TextFormField(
                      initialValue: policy.exchangeWindowDays.toString(),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Exchange Days (2–30)',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        final days = int.tryParse(val.trim());
                        if (days != null) {
                          widget.controller.updateForm(
                            (f) => f.copyWith(
                              returnExchangePolicy: f.returnExchangePolicy
                                  .copyWith(exchangeWindowDays: days),
                            ),
                          );
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reverse Pickup Available'),
          value: policy.pickupAvailable,
          onChanged: (val) => widget.controller.updateForm(
            (f) => f.copyWith(
              returnExchangePolicy:
                  f.returnExchangePolicy.copyWith(pickupAvailable: val),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.infoSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            ProductValidators.mandatoryProtectionNote,
            style: AppTextStyles.caption.copyWith(color: AppColors.info),
          ),
        ),
      ],
    );
  }

  Widget _buildImageTile(
    ProductImageItem img,
    int index,
    ProductWizardForm form,
  ) {
    final isPrimary = img.id == form.primaryImageId || index == 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      elevation: 0,
      color: AppColors.surfaceSubtle,
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: img.url,
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            errorWidget: (_, __, ___) =>
                const Icon(Icons.image_outlined, size: 32),
          ),
        ),
        title: Text(
          img.fileName ?? 'Photo ${index + 1}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.labelMedium,
        ),
        subtitle: Text(
          isPrimary
              ? 'Primary Listing Image'
              : (img.width != null && img.height != null
                  ? '${img.width}x${img.height} px'
                  : 'Gallery #${index + 1}'),
          style: AppTextStyles.caption,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              tooltip: 'Set primary',
              icon: Icon(
                isPrimary ? Icons.star_rounded : Icons.star_border_rounded,
                color: isPrimary ? AppColors.gold : AppColors.textSecondary,
              ),
              onPressed: () => widget.controller.setPrimaryImage(img.id),
            ),
            if (index > 0)
              IconButton(
                tooltip: 'Move up',
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                onPressed: () => widget.controller.moveImage(index, index - 1),
              ),
            IconButton(
              tooltip: 'Remove image',
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 18, color: AppColors.danger),
              onPressed: () => widget.controller.removeImage(img.id),
            ),
          ],
        ),
      ),
    );
  }
}

class WizardStep5PreviewAndSubmit extends StatelessWidget {
  const WizardStep5PreviewAndSubmit({
    super.key,
    required this.state,
    required this.controller,
  });

  final ProductWizardState state;
  final ProductWizardController controller;

  @override
  Widget build(BuildContext context) {
    final form = state.form;
    final validationIssue = controller.validateAllForSubmission();
    final isReady = validationIssue == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Review & Submit for Approval',
            style: AppTextStyles.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          state.isApprovedRevisionEdit
              ? 'Catalog edits on an approved product will be staged for Admin review while your current approved listing stays live.'
              : 'New submissions and rejected corrections enter Company Admin Review before going live on the customer storefront.',
          style: AppTextStyles.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isReady ? AppColors.successSoft : AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: (isReady ? AppColors.success : AppColors.warning)
                  .withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                isReady ? Icons.verified_outlined : Icons.warning_amber_rounded,
                color: isReady ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  isReady
                      ? 'All mandatory fields, 3+ photos, highlights, description, and return policy checks passed.'
                      : validationIssue,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          elevation: 0,
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  form.name.isEmpty ? 'Untitled Product' : form.name,
                  style: AppTextStyles.titleMedium,
                ),
                const SizedBox(height: 4),
                Text('SKU: ${form.sku} · Brand: ${form.brand}',
                    style: AppTextStyles.caption),
                const Divider(height: AppSpacing.lg),
                _summaryRow(
                  'Price / MRP',
                  '${formatProductInr(form.parsedPrice ?? 0)} / ${formatProductInr(form.parsedMrp ?? 0)}',
                ),
                _summaryRow('GST / Unit', '${form.gstRate}% · ${form.unit}'),
                _summaryRow('Stock / MOQ',
                    '${form.parsedStock ?? 0} · MOQ ${form.parsedMoq ?? 1}'),
                _summaryRow(
                  'Reward Points / Unit',
                  form.parsedRewardPoints > 0
                      ? '${form.parsedRewardPoints} pts (credited 3 days post-delivery)'
                      : '0 pts (disabled)',
                ),
                _summaryRow('Images',
                    '${form.imageItems.length} / ${ProductValidators.maxProductImages} uploaded'),
                _summaryRow(
                    'Highlights', '${form.highlights.length} bullet points'),
                _summaryRow('Return Policy',
                    form.returnExchangePolicy.policyType.label),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(k, style: AppTextStyles.caption),
          Text(
            v,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
