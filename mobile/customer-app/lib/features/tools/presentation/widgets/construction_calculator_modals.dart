import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../../search/presentation/providers/search_providers.dart';
import '../../data/construction_calculator_repository.dart';
import '../../domain/construction_calculator_engine.dart';

/// Saved Construction Projects bottom sheet (`GET` / `Load` / `DELETE`).
class SavedProjectsBottomSheet extends StatefulWidget {
  final List<SavedConstructionProjectDto> initialProjects;
  final ConstructionCalculatorRepository repository;
  final Future<void> Function(SavedConstructionProjectDto project) onLoad;
  final Future<void> Function(String projectId) onDelete;

  const SavedProjectsBottomSheet({
    super.key,
    required this.initialProjects,
    required this.repository,
    required this.onLoad,
    required this.onDelete,
  });

  @override
  State<SavedProjectsBottomSheet> createState() =>
      _SavedProjectsBottomSheetState();
}

class _SavedProjectsBottomSheetState extends State<SavedProjectsBottomSheet> {
  late List<SavedConstructionProjectDto> _projects;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _projects = List.of(widget.initialProjects);
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.repository.fetchSavedProjects();
      if (!mounted) return;
      setState(() {
        _projects = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to load saved projects right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bookmark_rounded,
                    color: AppColors.brandOrange500,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Expanded(
                    child: Text(
                      'Saved Construction Projects',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: AppSpacing.md),
              if (_isLoading && _projects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _projects.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_projects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Column(
                    children: [
                      Icon(
                        Icons.bookmark_border_rounded,
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: AppSpacing.sm),
                      Text(
                        'No saved construction projects yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _projects.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (_, idx) {
                      final p = _projects[idx];
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.projectName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${p.input.city}, ${p.input.state} • ${p.input.builtUpArea.round()} ${p.input.areaUnit.shortLabel}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  AppConstants.formatInr(
                                    p.resultSnapshot.totalEstimatedCost,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.brandBlue900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: AppSpacing.sm,
                              runSpacing: 4,
                              children: [
                                TextButton(
                                  key: Key('saved_project_load_${p.id}'),
                                  onPressed: () async {
                                    Navigator.of(context).pop();
                                    await widget.onLoad(p);
                                  },
                                  child: const Text('Load in Calculator →'),
                                ),
                                TextButton(
                                  key: Key('saved_project_delete_${p.id}'),
                                  onPressed: () async {
                                    await widget.onDelete(p.id);
                                    if (mounted) {
                                      setState(() {
                                        _projects.removeWhere(
                                          (item) => item.id == p.id,
                                        );
                                      });
                                    }
                                  },
                                  child: const Text(
                                    'Delete',
                                    style: TextStyle(color: AppColors.error),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deliverable category product purchase bottom sheet matching Website "Buy Materials".
class BuyCategoryMaterialsSheet extends ConsumerStatefulWidget {
  final ConstructionCategoryResult category;

  const BuyCategoryMaterialsSheet({super.key, required this.category});

  @override
  ConsumerState<BuyCategoryMaterialsSheet> createState() =>
      _BuyCategoryMaterialsSheetState();
}

class _BuyCategoryMaterialsSheetState
    extends ConsumerState<BuyCategoryMaterialsSheet> {
  bool _isLoading = true;
  String? _error;
  List<CatalogProductItem> _products = const [];
  final Map<String, int> _quantities = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadProducts);
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res =
          await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                filters: ActiveCatalogFilters(
                  categorySlug: widget.category.categorySlug,
                  searchQuery: widget.category.recommendedProductSlug ??
                      widget.category.name,
                ),
                page: 1,
                limit: 8,
              );
      if (!mounted) return;
      setState(() {
        _products = res.items;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to load store products for ${widget.category.name}.';
      });
    }
  }

  Future<void> _addToCart(CatalogProductItem prod) async {
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.homeConstructionCalculator,
    )) {
      return;
    }
    if (!mounted) return;
    final qty = _quantities[prod.id] ?? widget.category.quantity.clamp(1, 9999);
    final result = await ref.read(cartProvider.notifier).addItem(
          CartAddRequest(
            productId: prod.id,
            quantity: qty,
            name: prod.name,
            slug: prod.slug,
            brand: prod.brand,
            unit: prod.unit,
            price: prod.price,
            vendorId: prod.vendorId,
            vendorName: prod.vendorName,
          ),
        );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: result.success
          ? 'Added $qty × ${prod.name} to cart.'
          : (result.message ?? 'Unable to add item to cart.'),
      tone:
          result.success ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '60-MIN STORE DISPATCH',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.brandOrange600,
                          ),
                        ),
                        Text(
                          'Shop ${widget.category.name}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Calculated requirement: ${widget.category.quantity} ${widget.category.unit}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: AppSpacing.md),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Column(
                    children: [
                      Text(_error!, style: const TextStyle(color: AppColors.error)),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(onPressed: _loadProducts, child: const Text('Retry')),
                    ],
                  ),
                )
              else if (_products.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Column(
                    children: [
                      const Text(
                        'No exact catalog matches returned right now.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (widget.category.categorySlug != null) {
                            context.push(
                              '/categories/${widget.category.categorySlug}',
                            );
                          }
                        },
                        child: const Text('Browse Category Catalog →'),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _products.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (_, idx) {
                      final prod = _products[idx];
                      final qty = _quantities[prod.id] ??
                          widget.category.quantity.clamp(1, 9999);
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              prod.brand.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandBlue700,
                              ),
                            ),
                            Text(
                              prod.name,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              prod.price > 0
                                  ? '${AppConstants.formatInr(prod.price)} / ${prod.unit}'
                                  : 'Check live store price in cart',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                IconButton.outlined(
                                  iconSize: 16,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() {
                                    _quantities[prod.id] =
                                        qty > 1 ? qty - 1 : 1;
                                  }),
                                  icon: const Icon(Icons.remove),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    '$qty',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                IconButton.outlined(
                                  iconSize: 16,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() {
                                    _quantities[prod.id] = qty + 1;
                                  }),
                                  icon: const Icon(Icons.add),
                                ),
                                const Spacer(),
                                ElevatedButton.icon(
                                  onPressed: () => _addToCart(prod),
                                  icon: const Icon(
                                    Icons.shopping_cart_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Add'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Request Partner Quote dialog for non-deliverable construction categories.
class ConstructionQuoteDialog extends StatefulWidget {
  final String categoryName;
  final String stateName;
  final String cityName;
  final double builtUpArea;
  final ConstructionCalculatorRepository repository;

  const ConstructionQuoteDialog({
    super.key,
    required this.categoryName,
    required this.stateName,
    required this.cityName,
    required this.builtUpArea,
    required this.repository,
  });

  @override
  State<ConstructionQuoteDialog> createState() =>
      _ConstructionQuoteDialogState();
}

class _ConstructionQuoteDialogState extends State<ConstructionQuoteDialog> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.length < 10) {
      setState(
        () => _error = 'Enter your name and valid 10-digit mobile number.',
      );
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await widget.repository.submitQuotationRequest(
        customerName: name,
        phone: phone,
        email: _emailCtrl.text,
        state: widget.stateName,
        city: widget.cityName,
        builtUpArea: widget.builtUpArea,
        categoriesRequested: [widget.categoryName],
        notes: _notesCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = 'Unable to submit quotation request. Please retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('construction_quote_dialog'),
      title: Text('Request Quote: ${widget.categoryName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            BuildoraTextField(
              key: const Key('quote_name_input'),
              label: 'Full Name',
              hint: 'e.g. Rajesh Kumar',
              controller: _nameCtrl,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              key: const Key('quote_phone_input'),
              label: 'Mobile Phone',
              hint: '10-digit mobile number',
              keyboardType: TextInputType.phone,
              controller: _phoneCtrl,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Email Address (Optional)',
              hint: 'name@company.com',
              keyboardType: TextInputType.emailAddress,
              controller: _emailCtrl,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Project Notes / Quantities',
              hint: 'Site delivery & schedule notes for ${widget.cityName}',
              maxLines: 3,
              controller: _notesCtrl,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('quote_submit_btn'),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit Request'),
        ),
      ],
    );
  }
}

/// Save Project dialog (`POST /construction-calculator/projects`).
Future<String?> showSaveConstructionProjectDialog(
  BuildContext context, {
  required String defaultName,
}) async {
  final ctrl = TextEditingController(text: defaultName);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('save_construction_project_dialog'),
      title: const Text('Save Construction Project'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Save your current estimate, quality overrides, and specs so you can reopen them later.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraTextField(
              key: const Key('save_project_name_input'),
              label: 'Project Name',
              controller: ctrl,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('save_project_confirm_btn'),
          onPressed: () {
            final text = ctrl.text.trim();
            if (text.isNotEmpty) Navigator.of(ctx).pop(text);
          },
          child: const Text('Save Estimate'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

/// Methodology, Official Disclaimer & 10 FAQs accordion matching Website.
class ConstructionMethodologyAndFaqSection extends StatelessWidget {
  const ConstructionMethodologyAndFaqSection({super.key});

  static const _faqs = [
    (
      'How is the construction cost calculated?',
      'Combines your built-up area with city-specific material rates, construction stage, floor count, and quality tier using IS 456 consumption benchmarks (0.42 bags cement/sq.ft and 3.8 kg TMT steel/sq.ft).'
    ),
    (
      'How much does it cost per square foot in 2026?',
      'Urban Indian residential rates average ₹1,650–₹1,850/sq.ft (Basic), ₹1,950–₹2,250/sq.ft (Standard), and ₹2,600–₹3,500+/sq.ft (Premium turnkey).'
    ),
    (
      'How much cement is required for a 1,000 sq.ft house?',
      'Typically 400 to 450 bags (50kg) of PPC & OPC 53 grade cement across footings, columns, brickwork, plastering, and slabs.'
    ),
    (
      'How much TMT steel rebar is required?',
      'Around 3.5 to 4.2 metric tonnes (3,500–4,200 kg) of Fe 550D TMT rebar across structural elements.'
    ),
    (
      'What is the difference between OPC and PPC cement?',
      'OPC 53 achieves rapid early strength for columns and heavy frames; PPC releases lower heat of hydration with better crack resistance for slabs and masonry.'
    ),
    (
      'How do Basic, Standard, and Premium quality tiers differ?',
      'Basic uses economical materials (Fe 500, ceramic tiles); Standard uses balanced brands (UltraTech PPC, Fe 550D, Kajaria GVT, Havells, Asian Paints Royale); Premium upgrades to AAC blocks, German uPVC, smart automation, and luxury sanitaryware.'
    ),
    (
      'Can I change the quality of individual materials separately?',
      'Yes! Override quality per category (e.g. Global Basic + Cement Premium + Modular Kitchen excluded) and recalculate immediately.'
    ),
    (
      'Can I buy estimated materials directly on BUILDORA 60?',
      'Yes! Click Buy Materials on any 60-Min Dispatch category or use Add All to Cart to order matching store SKUs.'
    ),
    (
      'Can I export and share my estimate as a PDF?',
      'Yes! Use Export PDF or Share from the results bar to generate and send an estimate report.'
    ),
    (
      'Are labour and contractor costs included in this estimate?',
      'Yes: overall build splits into Materials (62%), Skilled & Unskilled Labour (28%), and Approvals & Architecture (~10%).'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          const Row(
            children: [
              Icon(Icons.verified_user_outlined,
                  color: AppColors.brandBlue800, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Civil Engineering Standards & FAQs',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: const Text(
              'Official Disclaimer: Indicative planning estimate based on IS 456 (M20 concrete, Fe 550D rebar) & 62/28/10 urban residential ratios. Actual costs vary by soil, municipal setbacks, and live material rates.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text(
              'Frequently Asked Questions (10)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.brandBlue900,
              ),
            ),
            children: [
              for (final (q, a) in _faqs)
                ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                  childrenPadding:
                      const EdgeInsets.fromLTRB(4, 0, 4, AppSpacing.sm),
                  title: Text(
                    q,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        a,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          ],
        ),
      ),
    );
  }
}
