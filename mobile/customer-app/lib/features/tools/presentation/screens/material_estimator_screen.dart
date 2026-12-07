import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../../search/presentation/providers/search_providers.dart';
import '../../domain/material_estimators_engine.dart';

enum _EstimatorTool {
  cement('CEMENT', 'Cement & Concrete Slab'),
  paint('PAINT', 'Wall Paint & Primer'),
  tiles('TILES', 'Vitrified Tiles & Adhesive'),
  waterproof('WATERPROOF', 'Terrace Waterproofing'),
  plywood('PLYWOOD', 'Wardrobe Plywood');

  final String code;
  final String label;
  const _EstimatorTool(this.code, this.label);
}

/// Construction Material Estimator (`RouteNames.materialEstimator`).
class MaterialEstimatorScreen extends ConsumerStatefulWidget {
  const MaterialEstimatorScreen({super.key});

  @override
  ConsumerState<MaterialEstimatorScreen> createState() =>
      _MaterialEstimatorScreenState();
}

class _MaterialEstimatorScreenState
    extends ConsumerState<MaterialEstimatorScreen> {
  _EstimatorTool _activeTool = _EstimatorTool.cement;

  // Cement
  int _slabLength = 30;
  int _slabWidth = 20;
  int _slabThickness = 5;

  // Paint
  int _carpetArea = 1200;
  int _paintCoats = 2;

  // Tiles
  int _tileRoomLength = 16;
  int _tileRoomWidth = 14;
  int _tileSize = 24;

  // Waterproofing
  int _terraceLength = 40;
  int _terraceWidth = 25;

  // Plywood
  int _wardrobeWidth = 8;
  int _wardrobeHeight = 7;

  bool _isAddingToCart = false;

  Future<void> _addEstimatedItemToCart({
    required String searchQuery,
    required int quantity,
    required String fallbackLabel,
  }) async {
    if (_isAddingToCart || quantity <= 0) return;
    setState(() => _isAddingToCart = true);
    try {
      final res =
          await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                filters: ActiveCatalogFilters(searchQuery: searchQuery),
                page: 1,
                limit: 3,
              );
      CatalogProductItem? match;
      if (res.items.isNotEmpty) {
        match = res.items.first;
      } else {
        final broad = await ref
            .read(searchRepositoryProvider)
            .searchAndFilterProducts(
              filters: const ActiveCatalogFilters(),
              page: 1,
              limit: 1,
            );
        if (broad.items.isNotEmpty) match = broad.items.first;
      }
      if (match == null) {
        if (mounted) {
          BuildoraFeedback.showSnackbar(
            context,
            message:
                'Estimated $quantity units ($fallbackLabel). Browse catalog to select brand.',
            tone: BuildoraFeedbackTone.info,
          );
          context.push(
            '${RouteNames.search}?q=${Uri.encodeComponent(searchQuery)}',
          );
        }
        return;
      }

      final addResult = await ref.read(cartProvider.notifier).addItem(
            CartAddRequest(
              productId: match.id,
              quantity: quantity,
              name: match.name,
              slug: match.slug,
              brand: match.brand,
              unit: match.unit,
              price: match.price,
              vendorId: match.vendorId,
              vendorName: match.vendorName,
            ),
          );
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: addResult.success
            ? 'Added $quantity × ${match.name} to cart.'
            : (addResult.message ?? 'Unable to add item to cart.'),
        tone: addResult.success
            ? BuildoraFeedbackTone.success
            : BuildoraFeedbackTone.error,
      );
      if (addResult.success) {
        context.push(RouteNames.cart);
      }
    } catch (_) {
      if (mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message:
              'Calculated $quantity units of $fallbackLabel. Open search to pick SKU.',
          tone: BuildoraFeedbackTone.info,
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cement = MaterialEstimatorsEngine.calculateConcrete(
      _slabLength,
      _slabWidth,
      _slabThickness,
    );
    final paint = MaterialEstimatorsEngine.calculatePaint(
      _carpetArea,
      coats: _paintCoats,
    );
    final tiles = MaterialEstimatorsEngine.calculateTiles(
      _tileRoomLength,
      _tileRoomWidth,
      tileSizeInches: _tileSize,
    );
    final waterproof = MaterialEstimatorsEngine.calculateWaterproofing(
      _terraceLength,
      _terraceWidth,
    );
    final plywood = MaterialEstimatorsEngine.calculatePlywood(
      _wardrobeWidth,
      _wardrobeHeight,
    );

    return Scaffold(
      key: const Key('material_estimator_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Material Quantity Estimator')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Calculate precise quantities with industry wastage factors and add required bags, buckets, boxes, or sheets straight to cart.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final tool in _EstimatorTool.values)
                        ChoiceChip(
                          key: Key('estimator_tab_${tool.code}'),
                          label: Text(tool.label),
                          selected: _activeTool == tool,
                          onSelected: (_) => setState(() => _activeTool = tool),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: switch (_activeTool) {
                      _EstimatorTool.cement => _buildCementBody(cement),
                      _EstimatorTool.paint => _buildPaintBody(paint),
                      _EstimatorTool.tiles => _buildTilesBody(tiles),
                      _EstimatorTool.waterproof =>
                        _buildWaterproofBody(waterproof),
                      _EstimatorTool.plywood => _buildPlywoodBody(plywood),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCementBody(ConcreteEstimate est) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Slab & RCC Casting Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _SliderRow(
          label: 'Slab Length: $_slabLength ft',
          value: _slabLength.toDouble(),
          min: 10,
          max: 100,
          onChanged: (v) => setState(() => _slabLength = v.round()),
        ),
        _SliderRow(
          label: 'Slab Width: $_slabWidth ft',
          value: _slabWidth.toDouble(),
          min: 10,
          max: 80,
          onChanged: (v) => setState(() => _slabWidth = v.round()),
        ),
        _SliderRow(
          label: 'Slab Thickness: $_slabThickness inches',
          value: _slabThickness.toDouble(),
          min: 4,
          max: 9,
          onChanged: (v) => setState(() => _slabThickness = v.round()),
        ),
        const SizedBox(height: AppSpacing.sm),
        const _FormulaHint(
          'M20 Grade Mix (1:1.5:3). Includes 5% standard casting and handling wastage factor.',
        ),
        const SizedBox(height: AppSpacing.md),
        _MetricsWrap(items: [
          ('Total Slab Area', '${est.areaSqFt} sq.ft'),
          ('Wet Volume', '${est.volumeCuM} cu.m'),
          ('Cement Bags (50kg)', '${est.cementBags} Bags'),
          ('M-Sand', '${est.sandTons} Tons'),
          ('20mm Aggregate', '${est.aggregateTons} Tons'),
          ('Est. Material Cost', AppConstants.formatInr(est.estimatedCost)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_cement_btn'),
          label: 'Add ${est.cementBags} Cement Bags to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: () => _addEstimatedItemToCart(
            searchQuery: 'UltraTech Super Cement',
            quantity: est.cementBags,
            fallbackLabel: 'UltraTech Cement 50kg',
          ),
        ),
      ],
    );
  }

  Widget _buildPaintBody(PaintEstimate est) {
    final buckets = (est.paintLitres / 20).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Apartment / House Carpet Area',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _SliderRow(
          label: 'Carpet Area: $_carpetArea sq.ft',
          value: _carpetArea.toDouble(),
          min: 400,
          max: 4000,
          onChanged: (v) => setState(() => _carpetArea = (v / 50).round() * 50),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final c in const [1, 2, 3])
              ChoiceChip(
                label: Text('$c ${c == 1 ? 'Coat' : 'Coats'}'),
                selected: _paintCoats == c,
                onSelected: (_) => setState(() => _paintCoats = c),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _MetricsWrap(items: [
          ('Wall Surface Area', '${est.wallAreaSqFt} sq.ft'),
          ('Interior Emulsion', '${est.paintLitres} L ($buckets × 20L)'),
          ('Wall Primer', '${est.primerLitres} L'),
          ('Wall Putty', '${est.puttyKg} kg'),
          ('Est. Cost', AppConstants.formatInr(est.estimatedCost)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_paint_btn'),
          label: 'Add $buckets Paint Bucket(s) to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: () => _addEstimatedItemToCart(
            searchQuery: 'Asian Paints',
            quantity: buckets,
            fallbackLabel: 'Interior Emulsion Paint',
          ),
        ),
      ],
    );
  }

  Widget _buildTilesBody(TileEstimate est) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Flooring Room Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _SliderRow(
          label: 'Room Length: $_tileRoomLength ft',
          value: _tileRoomLength.toDouble(),
          min: 6,
          max: 60,
          onChanged: (v) => setState(() => _tileRoomLength = v.round()),
        ),
        _SliderRow(
          label: 'Room Width: $_tileRoomWidth ft',
          value: _tileRoomWidth.toDouble(),
          min: 6,
          max: 50,
          onChanged: (v) => setState(() => _tileRoomWidth = v.round()),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final sz in const [16, 24, 32])
              ChoiceChip(
                label: Text('$sz" × $sz"'),
                selected: _tileSize == sz,
                onSelected: (_) => setState(() => _tileSize = sz),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _MetricsWrap(items: [
          ('Floor Area', '${est.floorAreaSqFt} sq.ft'),
          ('Tile Boxes (10% waste)', '${est.tileBoxes} Boxes'),
          ('Tile Adhesive (20kg)', '${est.adhesiveBags20Kg} Bags'),
          ('Epoxy Grout', '${est.groutKg} kg'),
          ('Est. Cost', AppConstants.formatInr(est.estimatedCost)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_tiles_btn'),
          label: 'Add ${est.tileBoxes} Tile Boxes to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: () => _addEstimatedItemToCart(
            searchQuery: 'Kajaria Vitrified Tiles',
            quantity: est.tileBoxes,
            fallbackLabel: 'Kajaria Vitrified Tiles',
          ),
        ),
      ],
    );
  }

  Widget _buildWaterproofBody(WaterproofingEstimate est) {
    final cans = (est.waterproofingCompoundKg / 5).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Terrace / Wet Area Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _SliderRow(
          label: 'Terrace Length: $_terraceLength ft',
          value: _terraceLength.toDouble(),
          min: 10,
          max: 120,
          onChanged: (v) => setState(() => _terraceLength = v.round()),
        ),
        _SliderRow(
          label: 'Terrace Width: $_terraceWidth ft',
          value: _terraceWidth.toDouble(),
          min: 10,
          max: 80,
          onChanged: (v) => setState(() => _terraceWidth = v.round()),
        ),
        const SizedBox(height: AppSpacing.md),
        _MetricsWrap(items: [
          ('Terrace Area', '${est.areaSqFt} sq.ft'),
          ('Polymer Chemical', '${est.waterproofingCompoundKg} kg ($cans × 5L)'),
          ('Fiberglass Mesh', '${est.fiberglassMeshSqM} sq.m'),
          ('Est. Cost', AppConstants.formatInr(est.estimatedCost)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_waterproof_btn'),
          label: 'Add $cans Waterproofing Can(s) to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: () => _addEstimatedItemToCart(
            searchQuery: 'Dr. Fixit',
            quantity: cans,
            fallbackLabel: 'Dr. Fixit Waterproofing',
          ),
        ),
      ],
    );
  }

  Widget _buildPlywoodBody(PlywoodEstimate est) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Wardrobe & Cabinetry Sizing',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _SliderRow(
          label: 'Wardrobe Width: $_wardrobeWidth ft',
          value: _wardrobeWidth.toDouble(),
          min: 3,
          max: 24,
          onChanged: (v) => setState(() => _wardrobeWidth = v.round()),
        ),
        _SliderRow(
          label: 'Wardrobe Height: $_wardrobeHeight ft',
          value: _wardrobeHeight.toDouble(),
          min: 4,
          max: 12,
          onChanged: (v) => setState(() => _wardrobeHeight = v.round()),
        ),
        const SizedBox(height: AppSpacing.md),
        _MetricsWrap(items: [
          ('Total Panel Area', '${est.totalPanelSqFt} sq.ft'),
          ('Plywood Sheets (8x4 ft)', '${est.plywoodSheets8x4} Sheets'),
          ('Adhesive (Fevicol)', '${est.fevicolKg} kg'),
          ('Est. Cost', AppConstants.formatInr(est.estimatedCost)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_plywood_btn'),
          label: 'Add ${est.plywoodSheets8x4} Plywood Sheets to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: () => _addEstimatedItemToCart(
            searchQuery: 'Greenply Marine',
            quantity: est.plywoodSheets8x4,
            fallbackLabel: 'Greenply Marine Plywood',
          ),
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          activeColor: AppColors.brandBlue900,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _FormulaHint extends StatelessWidget {
  final String text;
  const _FormulaHint(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.brandBlue100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 16, color: AppColors.brandBlue900),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.brandBlue900),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsWrap extends StatelessWidget {
  final List<(String, String)> items;
  const _MetricsWrap({required this.items});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 520 ? 3 : 2;
        const gap = AppSpacing.sm;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (label, val) in items)
              Container(
                width: w,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.scaffoldBg,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      val,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandBlue900,
                          ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
