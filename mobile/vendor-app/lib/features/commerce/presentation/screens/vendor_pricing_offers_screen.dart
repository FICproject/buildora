import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/commerce_models.dart';
import '../providers/commerce_providers.dart';

class VendorPricingOffersScreen extends ConsumerStatefulWidget {
  const VendorPricingOffersScreen({super.key});

  @override
  ConsumerState<VendorPricingOffersScreen> createState() =>
      _VendorPricingOffersScreenState();
}

class _EditableBulkTier {
  _EditableBulkTier({
    required int minQuantity,
    required double discountPercentage,
    required this.unitPrice,
  })  : qtyCtrl = TextEditingController(text: minQuantity.toString()),
        discCtrl = TextEditingController(
          text: discountPercentage == discountPercentage.roundToDouble()
              ? discountPercentage.toStringAsFixed(0)
              : discountPercentage.toStringAsFixed(1),
        );

  final TextEditingController qtyCtrl;
  final TextEditingController discCtrl;
  double unitPrice;

  void dispose() {
    qtyCtrl.dispose();
    discCtrl.dispose();
  }
}

class _VendorPricingOffersScreenState
    extends ConsumerState<VendorPricingOffersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  List<CommerceProductSummary> _products = const <CommerceProductSummary>[];
  List<VendorPromotionModel> _promotions = const <VendorPromotionModel>[];
  String? _selectedProductId;
  final List<_EditableBulkTier> _tierRows = <_EditableBulkTier>[];
  String? _bulkError;
  bool _loading = true;
  bool _savingBulk = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final row in _tierRows) {
      row.dispose();
    }
    _tabCtrl.dispose();
    super.dispose();
  }

  void _replaceTierRows(List<BulkTierDraft> drafts) {
    for (final row in _tierRows) {
      row.dispose();
    }
    _tierRows
      ..clear()
      ..addAll(
        drafts.map(
          (t) => _EditableBulkTier(
            minQuantity: t.minQuantity,
            discountPercentage: t.discountPercentage,
            unitPrice: t.unitPrice,
          ),
        ),
      );
    _bulkError = null;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(commerceRepositoryProvider);
      final res = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchProducts(),
        repo.fetchPromotions(),
      ]);
      if (!mounted) return;
      final products = res[0] as List<CommerceProductSummary>;
      final promos = res[1] as List<VendorPromotionModel>;
      final selected = products.isEmpty
          ? null
          : products.firstWhere(
              (p) => p.id == _selectedProductId,
              orElse: () => products.first,
            );
      setState(() {
        _products = products;
        _promotions = promos;
        _selectedProductId = selected?.id;
        _replaceTierRows(
          selected != null
              ? _initialTiersFor(selected)
              : const <BulkTierDraft>[],
        );
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<BulkTierDraft> _initialTiersFor(CommerceProductSummary p) {
    if (p.bulkPricing.isNotEmpty) {
      return List<BulkTierDraft>.from(p.bulkPricing);
    }
    return <BulkTierDraft>[
      BulkTierDraft(
        minQuantity: 10,
        discountPercentage: 5,
        unitPrice: (p.price * 0.95).roundToDouble(),
      ),
      BulkTierDraft(
        minQuantity: 50,
        discountPercentage: 8,
        unitPrice: (p.price * 0.92).roundToDouble(),
      ),
    ];
  }

  void _addBulkTier(CommerceProductSummary product) {
    final lastQty = _tierRows.isEmpty
        ? 5
        : (int.tryParse(_tierRows.last.qtyCtrl.text.trim()) ?? 10);
    final lastDisc = _tierRows.isEmpty
        ? 2.0
        : (double.tryParse(_tierRows.last.discCtrl.text.trim()) ?? 5.0);
    final nextQty = _tierRows.isEmpty ? 10 : lastQty * 2;
    final nextDisc =
        (_tierRows.isEmpty ? 5.0 : lastDisc + 3.0).clamp(1.0, 30.0).toDouble();
    final unitPrice = (product.price * (1 - nextDisc / 100)).roundToDouble();
    setState(() {
      _bulkError = null;
      _tierRows.add(
        _EditableBulkTier(
          minQuantity: nextQty,
          discountPercentage: nextDisc,
          unitPrice: unitPrice,
        ),
      );
    });
  }

  void _removeBulkTier(int index) {
    if (index < 0 || index >= _tierRows.length) return;
    setState(() {
      _bulkError = null;
      final removed = _tierRows.removeAt(index);
      removed.dispose();
    });
  }

  void _updateTierDiscount(int index, CommerceProductSummary product) {
    final row = _tierRows[index];
    final disc = double.tryParse(row.discCtrl.text.trim()) ?? 0;
    setState(() {
      _bulkError = null;
      row.unitPrice = (product.price * (1 - disc / 100))
          .clamp(0.0, product.price)
          .roundToDouble();
    });
  }

  Future<void> _saveBulkTiers() async {
    final pid = _selectedProductId;
    if (pid == null || _savingBulk) return;
    final product = _products.cast<CommerceProductSummary?>().firstWhere(
          (p) => p?.id == pid,
          orElse: () => null,
        );
    if (product == null) return;

    if (_tierRows.isEmpty) {
      const msg = 'Add at least one bulk pricing tier before saving.';
      setState(() => _bulkError = msg);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
      );
      return;
    }

    final validated = <BulkTierDraft>[];
    int? prevQty;
    for (int i = 0; i < _tierRows.length; i++) {
      final qty = int.tryParse(_tierRows[i].qtyCtrl.text.trim());
      final disc = double.tryParse(_tierRows[i].discCtrl.text.trim());
      if (qty == null || qty < 2) {
        final msg =
            'Minimum quantity must be at least 2 units (Tier ${i + 1}).';
        setState(() => _bulkError = msg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
        );
        return;
      }
      if (disc == null || disc <= 0 || disc > 50) {
        final msg = 'Bulk discount must be between 1% and 50% (Tier ${i + 1}).';
        setState(() => _bulkError = msg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
        );
        return;
      }
      if (prevQty != null && qty <= prevQty) {
        final msg =
            'Tier ${i + 1} minimum quantity must exceed Tier $i ($prevQty).';
        setState(() => _bulkError = msg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
        );
        return;
      }
      final unitPrice =
          double.parse((product.price * (1 - disc / 100)).toStringAsFixed(2));
      if (product.price > 0 && unitPrice >= product.price) {
        final msg =
            'Tier ${i + 1} unit price must be lower than base selling price.';
        setState(() => _bulkError = msg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
        );
        return;
      }
      prevQty = qty;
      validated.add(
        BulkTierDraft(
          minQuantity: qty,
          discountPercentage: disc,
          unitPrice: unitPrice,
        ),
      );
    }

    setState(() {
      _bulkError = null;
      _savingBulk = true;
    });
    try {
      await ref.read(commerceRepositoryProvider).updateBulkPricing(
            productId: pid,
            tiers: validated,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bulk pricing tiers saved.')),
      );
      _load();
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _savingBulk = false);
    }
  }

  void _openCreatePromoSheet() {
    final titleCtrl = TextEditingController();
    final valueCtrl = TextEditingController(text: '10');
    String discountType = 'PERCENTAGE';
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.md,
            right: AppSpacing.md,
            top: AppSpacing.md,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Create Promotional Offer',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Offer Title *',
                  hintText: 'e.g. Monsoon Cement Discount',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: discountType,
                decoration: const InputDecoration(labelText: 'Discount Type'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(
                    value: 'PERCENTAGE',
                    child: Text('Percentage (%)'),
                  ),
                  DropdownMenuItem(
                      value: 'FLAT', child: Text('Flat Amount (₹)')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => discountType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: valueCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Discount Value *'),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final title = titleCtrl.text.trim();
                        final val = double.tryParse(valueCtrl.text.trim()) ?? 0;
                        if (title.isEmpty || val <= 0) return;
                        setModalState(() => submitting = true);
                        final now = DateTime.now();
                        final end = now.add(const Duration(days: 14));
                        try {
                          await ref
                              .read(commerceRepositoryProvider)
                              .createPromotion(
                                title: title,
                                discountType: discountType,
                                discountValue: val,
                                startDate:
                                    now.toIso8601String().split('T').first,
                                endDate: end.toIso8601String().split('T').first,
                              );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          _load();
                        } finally {
                          if (ctx.mounted) {
                            setModalState(() => submitting = false);
                          }
                        }
                      },
                child: Text(submitting ? 'Publishing...' : 'Publish Offer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedProduct = _products
        .cast<CommerceProductSummary?>()
        .firstWhere((p) => p?.id == _selectedProductId, orElse: () => null);

    return VendorShellScaffold(
      currentRoute: RoutePaths.pricingOffers,
      appBar: AppBar(
        title: const Text('Pricing & Offers'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const <Tab>[
            Tab(text: 'Bulk Tiers'),
            Tab(text: 'Promotions'),
            Tab(text: 'Catalog Price'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: <Widget>[
                ListView(
                  padding: AppSpacing.screenPadding,
                  children: <Widget>[
                    if (_products.isEmpty)
                      const AppCard(
                        child: Text('No products found in your catalog.'),
                      )
                    else ...<Widget>[
                      DropdownButtonFormField<String>(
                        initialValue: _selectedProductId,
                        decoration:
                            const InputDecoration(labelText: 'Select Product'),
                        items: _products
                            .map(
                              (p) => DropdownMenuItem<String>(
                                value: p.id,
                                child: Text('${p.name} (₹${p.price.round()})'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          final prod = _products.firstWhere((p) => p.id == v);
                          setState(() {
                            _selectedProductId = v;
                            _replaceTierRows(_initialTiersFor(prod));
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (selectedProduct != null) ...<Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'Volume Tiers (${_tierRows.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            OutlinedButton.icon(
                              key: const Key('add_bulk_tier_button'),
                              onPressed: () => _addBulkTier(selectedProduct),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Tier'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (_bulkError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _bulkError!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.danger),
                            ),
                          ),
                        ..._tierRows.asMap().entries.map(
                          (entry) {
                            final idx = entry.key;
                            final row = entry.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        Text(
                                          'Tier ${idx + 1} · ₹${row.unitPrice.toStringAsFixed(0)}/unit',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        IconButton(
                                          key: Key('remove_bulk_tier_$idx'),
                                          tooltip: 'Remove tier',
                                          onPressed: () => _removeBulkTier(idx),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 20,
                                            color: AppColors.danger,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: TextField(
                                            key: Key('bulk_qty_$idx'),
                                            controller: row.qtyCtrl,
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              labelText: 'Min Qty',
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextField(
                                            key: Key('bulk_disc_$idx'),
                                            controller: row.discCtrl,
                                            keyboardType: const TextInputType
                                                .numberWithOptions(
                                              decimal: true,
                                            ),
                                            onChanged: (_) =>
                                                _updateTierDiscount(
                                              idx,
                                              selectedProduct,
                                            ),
                                            decoration: const InputDecoration(
                                              labelText: 'Discount %',
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      FilledButton(
                        key: const Key('save_bulk_tiers_button'),
                        onPressed: _savingBulk ? null : _saveBulkTiers,
                        child: Text(
                          _savingBulk ? 'Saving...' : 'Save Bulk Pricing Tiers',
                        ),
                      ),
                    ],
                  ],
                ),
                ListView(
                  padding: AppSpacing.screenPadding,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _openCreatePromoSheet,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Create Offer'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_promotions.isEmpty)
                      const AppCard(
                        child: Text('No promotional offers created yet.'),
                      )
                    else
                      ..._promotions.map(
                        (promo) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        promo.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    StatusBadge(
                                      label: promo.status,
                                      tone: promo.status == 'ACTIVE'
                                          ? StatusTone.success
                                          : StatusTone.neutral,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${promo.discountType == 'FLAT' ? '₹' : ''}${promo.discountValue.round()}${promo.discountType == 'PERCENTAGE' ? '%' : ''} OFF · ${promo.startDate} to ${promo.endDate}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () async {
                                      final next = promo.status == 'ACTIVE'
                                          ? 'PAUSED'
                                          : 'ACTIVE';
                                      await ref
                                          .read(commerceRepositoryProvider)
                                          .updatePromotionStatus(
                                            promoId: promo.id,
                                            status: next,
                                          );
                                      _load();
                                    },
                                    child: Text(
                                      promo.status == 'ACTIVE'
                                          ? 'Pause'
                                          : 'Activate',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                ListView.builder(
                  padding: AppSpacing.screenPadding,
                  itemCount: _products.length,
                  itemBuilder: (context, index) {
                    final p = _products[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    p.name,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  Text(
                                    'SKU: ${p.sku} · Base ₹${p.price.round()} · MRP ₹${p.mrp.round()}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => context
                                  .push('${RoutePaths.products}/${p.id}/edit'),
                              child: const Text('Edit Price'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
