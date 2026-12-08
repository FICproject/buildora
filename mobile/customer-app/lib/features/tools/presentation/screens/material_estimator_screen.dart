import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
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
import '../../data/calculator_pdf_generator.dart';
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

class _LiveSkuPriceState {
  final bool isLoading;
  final bool hasError;
  final CatalogProductItem? primary;
  final CatalogProductItem? secondary;

  const _LiveSkuPriceState({
    this.isLoading = false,
    this.hasError = false,
    this.primary,
    this.secondary,
  });
}

/// Construction Material Estimator (`RouteNames.materialEstimator`).
/// Parity with `apps/customer-web/src/pages/MaterialEstimatorPage.tsx`.
class MaterialEstimatorScreen extends ConsumerStatefulWidget {
  const MaterialEstimatorScreen({super.key});

  @override
  ConsumerState<MaterialEstimatorScreen> createState() =>
      _MaterialEstimatorScreenState();
}

class _MaterialEstimatorScreenState
    extends ConsumerState<MaterialEstimatorScreen> {
  _EstimatorTool _activeTool = _EstimatorTool.cement;

  // Cement defaults matching Website (30ft x 20ft x 5in)
  int _slabLength = 30;
  int _slabWidth = 20;
  int _slabThickness = 5;

  // Paint defaults matching Website (1200 sq.ft, 2 coats)
  int _carpetArea = 1200;
  int _paintCoats = 2;

  // Tiles defaults matching Website (16ft x 14ft, 24"x24")
  int _tileRoomLength = 16;
  int _tileRoomWidth = 14;
  int _tileSize = 24;

  // Waterproofing defaults matching Website (40ft x 25ft)
  int _terraceLength = 40;
  int _terraceWidth = 25;

  // Plywood defaults matching Website (8ft x 7ft, 2ft internal depth)
  int _wardrobeWidth = 8;
  int _wardrobeHeight = 7;

  // Controllers + validation errors for direct numeric entry
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _fieldErrors = {};

  // Live catalog pricing cache keyed by estimator tool
  final Map<_EstimatorTool, _LiveSkuPriceState> _skuPrices = {};

  bool _isAddingToCart = false;
  bool _isExportingPdf = false;
  String? _addedBanner;

  @override
  void initState() {
    super.initState();
    _syncAllControllersFromState();
    Future.microtask(() => _loadLivePricing(_activeTool));
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String key, int initial) {
    return _controllers.putIfAbsent(
      key,
      () => TextEditingController(text: '$initial'),
    );
  }

  void _setCtrlText(String key, int val) {
    final c = _ctrl(key, val);
    final str = '$val';
    if (c.text != str) {
      c.text = str;
    }
  }

  void _syncAllControllersFromState() {
    _setCtrlText('slabLength', _slabLength);
    _setCtrlText('slabWidth', _slabWidth);
    _setCtrlText('slabThickness', _slabThickness);
    _setCtrlText('carpetArea', _carpetArea);
    _setCtrlText('tileRoomLength', _tileRoomLength);
    _setCtrlText('tileRoomWidth', _tileRoomWidth);
    _setCtrlText('terraceLength', _terraceLength);
    _setCtrlText('terraceWidth', _terraceWidth);
    _setCtrlText('wardrobeWidth', _wardrobeWidth);
    _setCtrlText('wardrobeHeight', _wardrobeHeight);
  }

  Future<CatalogProductItem?> _findSku(String query) async {
    final res = await ref
        .read(searchRepositoryProvider)
        .searchAndFilterProducts(
          filters: ActiveCatalogFilters(searchQuery: query),
          page: 1,
          limit: 3,
        );
    if (res.items.isNotEmpty) return res.items.first;
    return null;
  }

  Future<void> _loadLivePricing(_EstimatorTool tool,
      {bool force = false}) async {
    final existing = _skuPrices[tool];
    if (!force &&
        existing != null &&
        !existing.isLoading &&
        !existing.hasError &&
        existing.primary != null) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _skuPrices[tool] = const _LiveSkuPriceState(isLoading: true);
    });
    try {
      CatalogProductItem? primary;
      CatalogProductItem? secondary;
      switch (tool) {
        case _EstimatorTool.cement:
          primary = await _findSku('ultratech-super') ??
              await _findSku('UltraTech Super Cement');
        case _EstimatorTool.paint:
          primary = await _findSku('asian-paints') ??
              await _findSku('Asian Paints');
        case _EstimatorTool.tiles:
          final results = await Future.wait([
            _findSku('kajaria'),
            _findSku('roff'),
          ]);
          primary = results[0];
          secondary = results[1];
        case _EstimatorTool.waterproof:
          primary =
              await _findSku('dr-fixit') ?? await _findSku('Dr. Fixit');
        case _EstimatorTool.plywood:
          final results = await Future.wait([
            _findSku('greenply'),
            _findSku('fevicol'),
          ]);
          primary = results[0];
          secondary = results[1];
      }
      if (!mounted) return;
      setState(() {
        _skuPrices[tool] = _LiveSkuPriceState(
          primary: primary,
          secondary: secondary,
          hasError: primary == null,
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _skuPrices[tool] = const _LiveSkuPriceState(hasError: true);
      });
    }
  }

  void _resetActiveTool() {
    setState(() {
      _addedBanner = null;
      switch (_activeTool) {
        case _EstimatorTool.cement:
          _slabLength = 30;
          _slabWidth = 20;
          _slabThickness = 5;
          for (final k in const ['slabLength', 'slabWidth', 'slabThickness']) {
            _fieldErrors.remove(k);
          }
        case _EstimatorTool.paint:
          _carpetArea = 1200;
          _paintCoats = 2;
          _fieldErrors.remove('carpetArea');
        case _EstimatorTool.tiles:
          _tileRoomLength = 16;
          _tileRoomWidth = 14;
          _tileSize = 24;
          for (final k in const ['tileRoomLength', 'tileRoomWidth']) {
            _fieldErrors.remove(k);
          }
        case _EstimatorTool.waterproof:
          _terraceLength = 40;
          _terraceWidth = 25;
          for (final k in const ['terraceLength', 'terraceWidth']) {
            _fieldErrors.remove(k);
          }
        case _EstimatorTool.plywood:
          _wardrobeWidth = 8;
          _wardrobeHeight = 7;
          for (final k in const ['wardrobeWidth', 'wardrobeHeight']) {
            _fieldErrors.remove(k);
          }
      }
      _syncAllControllersFromState();
    });
    BuildoraFeedback.showSnackbar(
      context,
      message: '${_activeTool.label} inputs reset to defaults.',
      tone: BuildoraFeedbackTone.info,
    );
  }

  bool get _hasActiveValidationError {
    return switch (_activeTool) {
      _EstimatorTool.cement =>
        (_fieldErrors['slabLength'] ??
                _fieldErrors['slabWidth'] ??
                _fieldErrors['slabThickness']) !=
            null,
      _EstimatorTool.paint => _fieldErrors['carpetArea'] != null,
      _EstimatorTool.tiles =>
        (_fieldErrors['tileRoomLength'] ?? _fieldErrors['tileRoomWidth']) !=
            null,
      _EstimatorTool.waterproof =>
        (_fieldErrors['terraceLength'] ?? _fieldErrors['terraceWidth']) != null,
      _EstimatorTool.plywood =>
        (_fieldErrors['wardrobeWidth'] ?? _fieldErrors['wardrobeHeight']) !=
            null,
    };
  }

  void _onNumericChanged({
    required String fieldKey,
    required String raw,
    required int min,
    required int max,
    required ValueChanged<int> onValid,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _fieldErrors[fieldKey] = 'Enter a value ($min–$max)');
      return;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      setState(
        () => _fieldErrors[fieldKey] = 'Must be greater than 0 ($min–$max)',
      );
      return;
    }
    if (parsed < min || parsed > max) {
      setState(
        () => _fieldErrors[fieldKey] = 'Allowed range: $min to $max',
      );
      return;
    }
    setState(() {
      _fieldErrors[fieldKey] = null;
      onValid(parsed);
    });
  }

  Future<void> _addEstimatedItemsToCart(
    List<({String query, int quantity, String label})> requests,
  ) async {
    if (_isAddingToCart || _hasActiveValidationError) return;
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.materialEstimator,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _isAddingToCart = true;
      _addedBanner = null;
    });
    try {
      final addedNames = <String>[];
      for (final req in requests) {
        if (req.quantity <= 0) continue;
        final match = await _findSku(req.query);
        if (match == null) continue;
        final res = await ref.read(cartProvider.notifier).addItem(
              CartAddRequest(
                productId: match.id,
                quantity: req.quantity,
                name: match.name,
                slug: match.slug,
                brand: match.brand,
                unit: match.unit,
                price: match.price,
                vendorId: match.vendorId,
                vendorName: match.vendorName,
              ),
            );
        if (res.success) {
          addedNames.add('${req.quantity} × ${match.name}');
        }
      }
      if (!mounted) return;
      if (addedNames.isEmpty) {
        BuildoraFeedback.showSnackbar(
          context,
          message:
              'Catalog SKU unavailable right now. Browse catalog to add ${requests.first.label}.',
          tone: BuildoraFeedbackTone.info,
        );
        context.push(
          '${RouteNames.search}?q=${Uri.encodeComponent(requests.first.query)}',
        );
        return;
      }
      final summary = 'Added ${addedNames.join(' & ')} to cart!';
      setState(() => _addedBanner = summary);
      BuildoraFeedback.showSnackbar(
        context,
        message: summary,
        tone: BuildoraFeedbackTone.success,
      );
    } catch (_) {
      if (mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message:
              'Unable to reach cart right now. Retry or search catalog directly.',
          tone: BuildoraFeedbackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  List<String> _buildActiveReportRows({
    required ConcreteEstimate cement,
    required PaintEstimate paint,
    required TileEstimate tiles,
    required WaterproofingEstimate waterproof,
    required PlywoodEstimate plywood,
  }) {
    return switch (_activeTool) {
      _EstimatorTool.cement => [
          'Slab Dimensions: $_slabLength ft x $_slabWidth ft x $_slabThickness in',
          'Total Slab Area: ${cement.areaSqFt} sq.ft',
          'Wet Concrete Volume: ${cement.volumeCuM} cu.m',
          'Cement Bags Required (50kg): ${cement.cementBags} Bags',
          'Manufactured Sand (M-Sand): ${cement.sandTons} Tons',
          'Aggregate (20mm Jelly): ${cement.aggregateTons} Tons',
        ],
      _EstimatorTool.paint => [
          'Carpet Area: ${paint.carpetAreaSqFt} sq.ft | Coats: $_paintCoats',
          'Total Wall Surface Area: ${paint.wallAreaSqFt} sq.ft',
          'Wall Primer: ${paint.primerLitres} Litres',
          'Acrylic Wall Putty: ${paint.puttyKg} kg',
          'Emulsion Paint Volume: ${paint.paintLitres} Litres (${MaterialEstimatorsEngine.paintBuckets20L(paint.paintLitres)} x 20L Buckets)',
        ],
      _EstimatorTool.tiles => [
          'Room Dimensions: $_tileRoomLength ft x $_tileRoomWidth ft | Tile: $_tileSize"x$_tileSize"',
          'Total Net Area: ${tiles.floorAreaSqFt} sq.ft',
          'Total Tiles (incl. 10% waste): ${tiles.totalTiles} Tiles',
          'Boxes Required (4 Tiles/Box): ${tiles.tileBoxes} Boxes',
          'Roff Polymer Adhesive (20kg Bags): ${tiles.adhesiveBags20Kg} Bags',
          'Epoxy Grout: ${tiles.groutKg} kg',
        ],
      _EstimatorTool.waterproof => [
          'Terrace Dimensions: $_terraceLength ft x $_terraceWidth ft',
          'Total Roof Area: ${waterproof.areaSqFt} sq.ft',
          'Polymer Coating Compound: ${waterproof.waterproofingCompoundKg} kg (${MaterialEstimatorsEngine.waterproofCans5L(waterproof.waterproofingCompoundKg)} x 5L Cans)',
          'Fiberglass Mesh: ${waterproof.fiberglassMeshSqM} sq.m',
        ],
      _EstimatorTool.plywood => [
          'Wardrobe Dimensions: $_wardrobeWidth ft (W) x $_wardrobeHeight ft (H) x 2 ft (D)',
          'Total Box Surface Area: ${plywood.totalPanelSqFt} sq.ft',
          'Standard 8x4 ft Sheets (19mm): ${plywood.plywoodSheets8x4} Sheets',
          'Fevicol Marine Waterproof Adhesive: ${plywood.fevicolKg} kg (${MaterialEstimatorsEngine.fevicolPacks5Kg(plywood.fevicolKg)} x 5kg packs)',
        ],
    };
  }

  Future<void> _shareSummary(List<String> rows) async {
    final text = [
      'BUILDORA 60 - Material Quantity Estimate (${_activeTool.label})',
      ...rows,
      'Note: Includes standard site handling and cutting wastage factors.',
    ].join('\n');
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'BUILDORA 60 - ${_activeTool.label} Estimate',
      ),
    );
  }

  Future<void> _exportPdf(List<String> rows) async {
    if (_isExportingPdf || _hasActiveValidationError) return;
    setState(() => _isExportingPdf = true);
    try {
      final skuState = _skuPrices[_activeTool];
      final priceLine = skuState?.primary != null
          ? 'Live Catalog Reference (${skuState!.primary!.name}): ${AppConstants.formatInr(skuState.primary!.price)} / ${skuState.primary!.unit}'
          : 'Live Store Price: Check BUILDORA 60 store catalog at checkout.';
      final bytes = CalculatorPdfGenerator.buildPdfBytes(
        title: 'Material Quantity Estimator - ${_activeTool.label}',
        subtitle: 'Generated on ${DateTime.now().toIso8601String().split('T').first}',
        summaryLines: [
          'Category: ${_activeTool.label}',
          priceLine,
        ],
        sectionTitleLines: const ['Estimated Quantities & Measurements'],
        rowLines: rows,
        disclaimer:
            'Indicative engineering quantity calculation based on standard wastage allowances.',
      );
      final res = await CalculatorPdfGenerator.exportAndSharePdf(
        bytes: bytes,
        filename: 'buildora-material-estimate-${_activeTool.code.toLowerCase()}.pdf',
        subject: 'BUILDORA 60 ${_activeTool.label} PDF Report',
      );
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'PDF estimate ready (${(res.byteLength / 1024).toStringAsFixed(1)} KB).',
        tone: BuildoraFeedbackTone.success,
      );
    } catch (_) {
      if (mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message: 'Unable to export PDF report right now.',
          tone: BuildoraFeedbackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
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

    final reportRows = _buildActiveReportRows(
      cement: cement,
      paint: paint,
      tiles: tiles,
      waterproof: waterproof,
      plywood: plywood,
    );

    return Scaffold(
      key: const Key('material_estimator_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Material Estimator'),
        actions: [
          IconButton(
            key: const Key('estimator_reset_btn'),
            tooltip: 'Reset Inputs',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: _resetActiveTool,
          ),
          IconButton(
            key: const Key('estimator_share_btn'),
            tooltip: 'Share Summary',
            icon: const Icon(Icons.share_outlined),
            onPressed: _hasActiveValidationError
                ? null
                : () => _shareSummary(reportRows),
          ),
          IconButton(
            key: const Key('estimator_pdf_btn'),
            tooltip: 'Download / Share PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _hasActiveValidationError
                ? null
                : () => _exportPdf(reportRows),
          ),
        ],
      ),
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
                    'Calculate precise quantities for cement, paint, floor tiles, terrace waterproofing, and plywood with industry wastage factors.',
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
                          selectedColor: AppColors.brandBlue900,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _activeTool == tool
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _activeTool = tool;
                              _addedBanner = null;
                            });
                            _loadLivePricing(tool);
                          },
                        ),
                    ],
                  ),
                  if (_addedBanner != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      key: const Key('estimator_added_cart_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.success,
                            size: 18,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              _addedBanner!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.push(RouteNames.cart),
                            child: const Text('Go to Cart'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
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

  Widget _buildCatalogPriceSummary({
    required _EstimatorTool tool,
    required int primaryQty,
    String? primaryQtyUnit,
    int secondaryQty = 0,
    String? secondaryQtyUnit,
  }) {
    final skuState = _skuPrices[tool] ?? const _LiveSkuPriceState();
    if (skuState.isLoading) {
      return Container(
        key: const Key('estimator_price_loading'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Checking live BUILDORA 60 store catalog prices...',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    final primary = skuState.primary;
    final secondary = skuState.secondary;
    if (primary == null || primary.price <= 0) {
      return Container(
        key: const Key('estimator_price_unavailable'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.warningBg,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: AppColors.brandOrange700,
            ),
            const SizedBox(width: AppSpacing.sm),
            const Expanded(
              child: Text(
                'Live catalog unit pricing unavailable right now. Quantities calculated using engineering standards.',
                style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
              ),
            ),
            TextButton(
              key: const Key('estimator_price_retry_btn'),
              onPressed: () => _loadLivePricing(tool, force: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final primarySubtotal = primary.price * primaryQty;
    final hasSecondary = secondary != null && secondary.price > 0 && secondaryQty > 0;
    final secondarySubtotal = hasSecondary ? secondary.price * secondaryQty : 0.0;
    final grandLiveTotal = primarySubtotal + secondarySubtotal;

    return Container(
      key: const Key('estimator_live_price_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.brandBlue100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 16,
                color: AppColors.brandBlue900,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Live BUILDORA Store Catalog Estimate',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue900,
                  ),
                ),
              ),
              Text(
                AppConstants.formatInr(grandLiveTotal),
                key: const Key('estimator_live_total_cost'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.brandBlue900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${primary.name}: $primaryQty ${primaryQtyUnit ?? primary.unit} × ${AppConstants.formatInr(primary.price)} = ${AppConstants.formatInr(primarySubtotal)}',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hasSecondary) ...[
            const SizedBox(height: 2),
            Text(
              '${secondary.name}: $secondaryQty ${secondaryQtyUnit ?? secondary.unit} × ${AppConstants.formatInr(secondary.price)} = ${AppConstants.formatInr(secondarySubtotal)}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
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
        _NumericSliderField(
          fieldKey: const Key('estimator_input_slab_length'),
          label: 'Slab Length (Feet)',
          unit: 'ft',
          controller: _ctrl('slabLength', _slabLength),
          errorText: _fieldErrors['slabLength'],
          value: _slabLength.toDouble(),
          min: MaterialEstimatorsEngine.minSlabLengthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxSlabLengthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'slabLength',
            raw: raw,
            min: MaterialEstimatorsEngine.minSlabLengthFt,
            max: MaterialEstimatorsEngine.maxSlabLengthFt,
            onValid: (v) => _slabLength = v,
          ),
          onSliderChanged: (v) => setState(() {
            _slabLength = v.round();
            _fieldErrors['slabLength'] = null;
            _setCtrlText('slabLength', _slabLength);
          }),
        ),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_slab_width'),
          label: 'Slab Width (Feet)',
          unit: 'ft',
          controller: _ctrl('slabWidth', _slabWidth),
          errorText: _fieldErrors['slabWidth'],
          value: _slabWidth.toDouble(),
          min: MaterialEstimatorsEngine.minSlabWidthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxSlabWidthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'slabWidth',
            raw: raw,
            min: MaterialEstimatorsEngine.minSlabWidthFt,
            max: MaterialEstimatorsEngine.maxSlabWidthFt,
            onValid: (v) => _slabWidth = v,
          ),
          onSliderChanged: (v) => setState(() {
            _slabWidth = v.round();
            _fieldErrors['slabWidth'] = null;
            _setCtrlText('slabWidth', _slabWidth);
          }),
        ),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_slab_thickness'),
          label: 'Slab Thickness (Inches — Standard 5")',
          unit: 'in',
          controller: _ctrl('slabThickness', _slabThickness),
          errorText: _fieldErrors['slabThickness'],
          value: _slabThickness.toDouble(),
          min: MaterialEstimatorsEngine.minSlabThicknessIn.toDouble(),
          max: MaterialEstimatorsEngine.maxSlabThicknessIn.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'slabThickness',
            raw: raw,
            min: MaterialEstimatorsEngine.minSlabThicknessIn,
            max: MaterialEstimatorsEngine.maxSlabThicknessIn,
            onValid: (v) => _slabThickness = v,
          ),
          onSliderChanged: (v) => setState(() {
            _slabThickness = v.round();
            _fieldErrors['slabThickness'] = null;
            _setCtrlText('slabThickness', _slabThickness);
          }),
        ),
        const _FormulaHint(
          'M20 Grade Mix (1:1.5:3). Includes 5% standard concrete casting and site handling wastage factor.',
        ),
        const SizedBox(height: AppSpacing.md),
        _HighlightResultCard(
          label: 'Cement Bags Required (50kg)',
          value: '${est.cementBags} Bags',
          subtitle: 'UltraTech Super PPC Grade Recommended',
          borderColor: AppColors.brandBlue700,
          accentColor: AppColors.brandBlue900,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsWrap(items: [
          ('Total Slab Area', '${est.areaSqFt} sq.ft'),
          ('Wet Concrete Volume', '${est.volumeCuM} cu.m'),
          ('Manufactured Sand', '${est.sandTons} Tons'),
          ('Aggregate (20mm)', '${est.aggregateTons} Tons'),
        ]),
        const SizedBox(height: AppSpacing.md),
        _buildCatalogPriceSummary(
          tool: _EstimatorTool.cement,
          primaryQty: est.cementBags,
          primaryQtyUnit: 'Bags',
        ),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_cement_btn'),
          label: 'Add ${est.cementBags} Cement Bags to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: _hasActiveValidationError
              ? null
              : () => _addEstimatedItemsToCart([
                    (
                      query: 'ultratech-super',
                      quantity: est.cementBags,
                      label: 'UltraTech Cement 50kg',
                    ),
                  ]),
        ),
      ],
    );
  }

  Widget _buildPaintBody(PaintEstimate est) {
    final buckets = MaterialEstimatorsEngine.paintBuckets20L(est.paintLitres);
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
        _NumericSliderField(
          fieldKey: const Key('estimator_input_carpet_area'),
          label: 'Carpet Area (Sq.ft)',
          unit: 'sq.ft',
          controller: _ctrl('carpetArea', _carpetArea),
          errorText: _fieldErrors['carpetArea'],
          value: _carpetArea.toDouble(),
          min: MaterialEstimatorsEngine.minPaintAreaSqFt.toDouble(),
          max: MaterialEstimatorsEngine.maxPaintAreaSqFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'carpetArea',
            raw: raw,
            min: MaterialEstimatorsEngine.minPaintAreaSqFt,
            max: MaterialEstimatorsEngine.maxPaintAreaSqFt,
            onValid: (v) => _carpetArea = v,
          ),
          onSliderChanged: (v) => setState(() {
            _carpetArea = (v / 50).round() * 50;
            _fieldErrors['carpetArea'] = null;
            _setCtrlText('carpetArea', _carpetArea);
          }),
        ),
        Text(
          'Number of Emulsion Coats: $_paintCoats Coats',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final c in const [1, 2, 3])
              ChoiceChip(
                key: Key('estimator_paint_coats_$c'),
                label: Text('$c ${c == 1 ? 'Coat' : 'Coats'}'),
                selected: _paintCoats == c,
                onSelected: (_) => setState(() => _paintCoats = c),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _HighlightResultCard(
          label: 'Emulsion Paint Volume',
          value: '${est.paintLitres} Litres',
          subtitle: 'Approx $buckets × 20L Buckets (incl. 5% wastage)',
          borderColor: AppColors.brandOrange500,
          accentColor: AppColors.brandOrange600,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsWrap(items: [
          ('Total Wall Area', '${est.wallAreaSqFt} sq.ft'),
          ('Wall Primer', '${est.primerLitres} L'),
          ('Acrylic Wall Putty', '${est.puttyKg} kg'),
        ]),
        const SizedBox(height: AppSpacing.md),
        _buildCatalogPriceSummary(
          tool: _EstimatorTool.paint,
          primaryQty: buckets,
          primaryQtyUnit: 'Buckets (20L)',
        ),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_paint_btn'),
          label: 'Add $buckets Paint Bucket(s) to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: _hasActiveValidationError
              ? null
              : () => _addEstimatedItemsToCart([
                    (
                      query: 'asian-paints',
                      quantity: buckets,
                      label: 'Asian Paints Interior Emulsion',
                    ),
                  ]),
        ),
      ],
    );
  }

  Widget _buildTilesBody(TileEstimate est) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Floor Room Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_tile_length'),
          label: 'Room Length (Feet)',
          unit: 'ft',
          controller: _ctrl('tileRoomLength', _tileRoomLength),
          errorText: _fieldErrors['tileRoomLength'],
          value: _tileRoomLength.toDouble(),
          min: MaterialEstimatorsEngine.minTileLengthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxTileLengthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'tileRoomLength',
            raw: raw,
            min: MaterialEstimatorsEngine.minTileLengthFt,
            max: MaterialEstimatorsEngine.maxTileLengthFt,
            onValid: (v) => _tileRoomLength = v,
          ),
          onSliderChanged: (v) => setState(() {
            _tileRoomLength = v.round();
            _fieldErrors['tileRoomLength'] = null;
            _setCtrlText('tileRoomLength', _tileRoomLength);
          }),
        ),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_tile_width'),
          label: 'Room Width (Feet)',
          unit: 'ft',
          controller: _ctrl('tileRoomWidth', _tileRoomWidth),
          errorText: _fieldErrors['tileRoomWidth'],
          value: _tileRoomWidth.toDouble(),
          min: MaterialEstimatorsEngine.minTileWidthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxTileWidthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'tileRoomWidth',
            raw: raw,
            min: MaterialEstimatorsEngine.minTileWidthFt,
            max: MaterialEstimatorsEngine.maxTileWidthFt,
            onValid: (v) => _tileRoomWidth = v,
          ),
          onSliderChanged: (v) => setState(() {
            _tileRoomWidth = v.round();
            _fieldErrors['tileRoomWidth'] = null;
            _setCtrlText('tileRoomWidth', _tileRoomWidth);
          }),
        ),
        Text(
          'Tile Format Size',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final sz in const [16, 24, 32])
              ChoiceChip(
                key: Key('estimator_tile_size_$sz'),
                label: Text('$sz" × $sz"'),
                selected: _tileSize == sz,
                onSelected: (_) => setState(() => _tileSize = sz),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _HighlightResultCard(
          label: 'Boxes Required (4 Tiles/Box)',
          value: '${est.tileBoxes} Boxes',
          subtitle: '${est.totalTiles} Total Tiles (includes 10% cutting waste)',
          borderColor: AppColors.brandBlue700,
          accentColor: AppColors.brandBlue900,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsWrap(items: [
          ('Total Net Area', '${est.floorAreaSqFt} sq.ft'),
          ('Roff Adhesive (20kg)', '${est.adhesiveBags20Kg} Bags'),
          ('Epoxy Grout', '${est.groutKg} kg'),
        ]),
        const SizedBox(height: AppSpacing.md),
        _buildCatalogPriceSummary(
          tool: _EstimatorTool.tiles,
          primaryQty: est.tileBoxes,
          primaryQtyUnit: 'Boxes',
          secondaryQty: est.adhesiveBags20Kg,
          secondaryQtyUnit: 'Bags (20kg)',
        ),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_tiles_btn'),
          label: 'Add Tiles & Adhesive to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: _hasActiveValidationError
              ? null
              : () => _addEstimatedItemsToCart([
                    (
                      query: 'kajaria',
                      quantity: est.tileBoxes,
                      label: 'Kajaria Vitrified Tiles',
                    ),
                    (
                      query: 'roff',
                      quantity: est.adhesiveBags20Kg,
                      label: 'Roff Polymer Adhesive',
                    ),
                  ]),
        ),
      ],
    );
  }

  Widget _buildWaterproofBody(WaterproofingEstimate est) {
    final cans = MaterialEstimatorsEngine.waterproofCans5L(
      est.waterproofingCompoundKg,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Terrace Roof Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_terrace_length'),
          label: 'Terrace Length (Feet)',
          unit: 'ft',
          controller: _ctrl('terraceLength', _terraceLength),
          errorText: _fieldErrors['terraceLength'],
          value: _terraceLength.toDouble(),
          min: MaterialEstimatorsEngine.minWaterproofLengthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxWaterproofLengthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'terraceLength',
            raw: raw,
            min: MaterialEstimatorsEngine.minWaterproofLengthFt,
            max: MaterialEstimatorsEngine.maxWaterproofLengthFt,
            onValid: (v) => _terraceLength = v,
          ),
          onSliderChanged: (v) => setState(() {
            _terraceLength = v.round();
            _fieldErrors['terraceLength'] = null;
            _setCtrlText('terraceLength', _terraceLength);
          }),
        ),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_terrace_width'),
          label: 'Terrace Width (Feet)',
          unit: 'ft',
          controller: _ctrl('terraceWidth', _terraceWidth),
          errorText: _fieldErrors['terraceWidth'],
          value: _terraceWidth.toDouble(),
          min: MaterialEstimatorsEngine.minWaterproofWidthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxWaterproofWidthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'terraceWidth',
            raw: raw,
            min: MaterialEstimatorsEngine.minWaterproofWidthFt,
            max: MaterialEstimatorsEngine.maxWaterproofWidthFt,
            onValid: (v) => _terraceWidth = v,
          ),
          onSliderChanged: (v) => setState(() {
            _terraceWidth = v.round();
            _fieldErrors['terraceWidth'] = null;
            _setCtrlText('terraceWidth', _terraceWidth);
          }),
        ),
        _HighlightResultCard(
          label: 'Polymer Coating Compound',
          value: '${est.waterproofingCompoundKg} kg',
          subtitle: 'Approx $cans × 5L Cans Dr. Fixit LW+ (incl. 8% wastage)',
          borderColor: AppColors.success,
          accentColor: AppColors.success,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsWrap(items: [
          ('Total Roof Area', '${est.areaSqFt} sq.ft'),
          ('Fiberglass Mesh', '${est.fiberglassMeshSqM} sq.m'),
        ]),
        const SizedBox(height: AppSpacing.md),
        _buildCatalogPriceSummary(
          tool: _EstimatorTool.waterproof,
          primaryQty: cans,
          primaryQtyUnit: 'Cans (5L)',
        ),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_waterproof_btn'),
          label: 'Add $cans Waterproofing Can(s) to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: _hasActiveValidationError
              ? null
              : () => _addEstimatedItemsToCart([
                    (
                      query: 'dr-fixit',
                      quantity: cans,
                      label: 'Dr. Fixit LW+',
                    ),
                  ]),
        ),
      ],
    );
  }

  Widget _buildPlywoodBody(PlywoodEstimate est) {
    final fevicolPacks =
        MaterialEstimatorsEngine.fevicolPacks5Kg(est.fevicolKg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Wardrobe / Cabinet Dimensions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_wardrobe_width'),
          label: 'Wardrobe Width (Feet)',
          unit: 'ft',
          controller: _ctrl('wardrobeWidth', _wardrobeWidth),
          errorText: _fieldErrors['wardrobeWidth'],
          value: _wardrobeWidth.toDouble(),
          min: MaterialEstimatorsEngine.minWardrobeWidthFt.toDouble(),
          max: MaterialEstimatorsEngine.maxWardrobeWidthFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'wardrobeWidth',
            raw: raw,
            min: MaterialEstimatorsEngine.minWardrobeWidthFt,
            max: MaterialEstimatorsEngine.maxWardrobeWidthFt,
            onValid: (v) => _wardrobeWidth = v,
          ),
          onSliderChanged: (v) => setState(() {
            _wardrobeWidth = v.round();
            _fieldErrors['wardrobeWidth'] = null;
            _setCtrlText('wardrobeWidth', _wardrobeWidth);
          }),
        ),
        _NumericSliderField(
          fieldKey: const Key('estimator_input_wardrobe_height'),
          label: 'Wardrobe Height (Feet)',
          unit: 'ft',
          controller: _ctrl('wardrobeHeight', _wardrobeHeight),
          errorText: _fieldErrors['wardrobeHeight'],
          value: _wardrobeHeight.toDouble(),
          min: MaterialEstimatorsEngine.minWardrobeHeightFt.toDouble(),
          max: MaterialEstimatorsEngine.maxWardrobeHeightFt.toDouble(),
          onTextChanged: (raw) => _onNumericChanged(
            fieldKey: 'wardrobeHeight',
            raw: raw,
            min: MaterialEstimatorsEngine.minWardrobeHeightFt,
            max: MaterialEstimatorsEngine.maxWardrobeHeightFt,
            onValid: (v) => _wardrobeHeight = v,
          ),
          onSliderChanged: (v) => setState(() {
            _wardrobeHeight = v.round();
            _fieldErrors['wardrobeHeight'] = null;
            _setCtrlText('wardrobeHeight', _wardrobeHeight);
          }),
        ),
        const _FormulaHint(
          'Includes 6 box panels + 3 internal shelves (2 ft standard depth) with 15% sheet cutting wastage.',
        ),
        const SizedBox(height: AppSpacing.md),
        _HighlightResultCard(
          label: 'Standard 8x4 ft Sheets (19mm)',
          value: '${est.plywoodSheets8x4} Sheets',
          subtitle: 'Greenply Marine BWP Grade',
          borderColor: AppColors.brandBlue700,
          accentColor: AppColors.brandBlue900,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsWrap(items: [
          ('Total Box Surface Area', '${est.totalPanelSqFt} sq.ft'),
          ('Fevicol Adhesive', '${est.fevicolKg} kg ($fevicolPacks × 5kg)'),
        ]),
        const SizedBox(height: AppSpacing.md),
        _buildCatalogPriceSummary(
          tool: _EstimatorTool.plywood,
          primaryQty: est.plywoodSheets8x4,
          primaryQtyUnit: 'Sheets',
          secondaryQty: fevicolPacks,
          secondaryQtyUnit: 'Packs (5kg)',
        ),
        const SizedBox(height: AppSpacing.lg),
        BuildoraPrimaryButton(
          key: const Key('estimator_add_plywood_btn'),
          label: 'Add Plywood & Fevicol to Cart',
          leadingIcon: Icons.add_shopping_cart_rounded,
          isLoading: _isAddingToCart,
          onPressed: _hasActiveValidationError
              ? null
              : () => _addEstimatedItemsToCart([
                    (
                      query: 'greenply',
                      quantity: est.plywoodSheets8x4,
                      label: 'Greenply Marine Plywood',
                    ),
                    (
                      query: 'fevicol',
                      quantity: fevicolPacks,
                      label: 'Fevicol Marine Adhesive',
                    ),
                  ]),
        ),
      ],
    );
  }
}

class _NumericSliderField extends StatelessWidget {
  final Key? fieldKey;
  final String label;
  final String unit;
  final TextEditingController controller;
  final String? errorText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<String> onTextChanged;
  final ValueChanged<double> onSliderChanged;

  const _NumericSliderField({
    this.fieldKey,
    required this.label,
    required this.unit,
    required this.controller,
    required this.errorText,
    required this.value,
    required this.min,
    required this.max,
    required this.onTextChanged,
    required this.onSliderChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              SizedBox(
                width: 96,
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue900,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    suffixText: ' $unit',
                    suffixStyle: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.smAll,
                      borderSide: BorderSide(
                        color: errorText != null
                            ? AppColors.error
                            : AppColors.border,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadius.smAll,
                      borderSide: BorderSide(
                        color: errorText != null
                            ? AppColors.error
                            : AppColors.brandBlue800,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: onTextChanged,
                ),
              ),
            ],
          ),
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                errorText!,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: AppColors.brandBlue900,
            onChanged: onSliderChanged,
          ),
        ],
      ),
    );
  }
}

class _HighlightResultCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final Color borderColor;
  final Color accentColor;

  const _HighlightResultCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.borderColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: borderColor, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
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
