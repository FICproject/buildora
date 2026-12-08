import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../search/presentation/providers/search_providers.dart';
import '../../data/calculator_pdf_generator.dart';
import '../../data/construction_calculator_repository.dart';
import '../../domain/construction_calculator_engine.dart';
import '../widgets/construction_calculator_modals.dart';
import '../widgets/construction_donut_chart.dart';

/// Home Construction Cost Calculator (`RouteNames.homeConstructionCalculator`).
/// Parity with `apps/customer-web/src/pages/HomeConstructionCalculatorPage.tsx`
/// and `/api/v1/construction-calculator/*`.
class HomeConstructionCalculatorScreen extends ConsumerStatefulWidget {
  const HomeConstructionCalculatorScreen({super.key});

  @override
  ConsumerState<HomeConstructionCalculatorScreen> createState() =>
      _HomeConstructionCalculatorScreenState();
}

class _HomeConstructionCalculatorScreenState
    extends ConsumerState<HomeConstructionCalculatorScreen> {
  // Master config loaded from `/construction-calculator/config`
  List<ConstructionLocationState> _locations =
      ConstructionCalculatorEngine.supportedLocations;
  Map<ConstructionQualityTier, int> _baseRates =
      ConstructionCalculatorEngine.globalBaseRates;

  // Core Form Inputs matching Website defaults
  String _selectedState = 'Karnataka';
  String _selectedCity = 'Bengaluru';
  double _builtUpArea = 1200;
  late final TextEditingController _areaCtrl;
  String? _areaError;
  ConstructionAreaUnit _areaUnit = ConstructionAreaUnit.sqFt;
  ConstructionPropertyType _propertyType =
      ConstructionPropertyType.independentHouse;
  int _floors = 2;
  ConstructionStageType _stage = ConstructionStageType.fullConstruction;
  ConstructionQualityTier _globalQuality = ConstructionQualityTier.standard;

  // Advanced Civil Options matching Website
  bool _showAdvanced = false;
  int _bedrooms = 3;
  int _bathrooms = 3;
  String _siteCondition = 'PLAIN';
  String _brandPreference = 'ANY';
  bool _compoundWall = true;
  bool _sumpAndTank = true;
  bool _rooftopSolar = false;
  bool _falseCeiling = false;

  // Per-Category Customization
  final Map<String, ConstructionQualityTier> _categoryOverrides = {};
  final Set<String> _excluded = {};
  bool _deliverableOnlyTab = false;

  // Calculation & Async States
  bool _hasCalculated = false;
  bool _isCalculating = false;
  bool _isBatchAdding = false;
  bool _isExportingPdf = false;
  String? _calcError;
  ConstructionEstimateResult? _estimate;

  // Saved projects (authenticated)
  List<SavedConstructionProjectDto> _savedProjects = const [];

  @override
  void initState() {
    super.initState();
    _areaCtrl = TextEditingController(text: '1200');
    Future.microtask(_bootstrapFromBackend);
  }

  @override
  void dispose() {
    _areaCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrapFromBackend() async {
    final repo = ref.read(constructionCalculatorRepositoryProvider);
    try {
      final cfg = await repo.fetchConfig();
      if (!mounted) return;
      setState(() {
        _locations = cfg.locations;
        _baseRates = cfg.baseRates;
      });
    } catch (_) {
      // Retain compiled master locations if config API is unreachable.
    }

    if (ref.read(authFoundationProvider).isAuthenticated) {
      try {
        final userId = ref.read(authFoundationProvider).customerId;
        final saved = await repo.fetchSavedProjects(userId: userId);
        if (!mounted) return;
        setState(() => _savedProjects = saved);
      } catch (_) {
        // Non-blocking on initial open.
      }
    }
  }

  ConstructionCalculatorInputDto _buildInputDto() =>
      ConstructionCalculatorInputDto(
        state: _selectedState,
        city: _selectedCity,
        builtUpArea: _builtUpArea,
        areaUnit: _areaUnit,
        propertyType: _propertyType,
        floors: _floors,
        stage: _stage,
        globalQuality: _globalQuality,
        categoryOverrides: Map.of(_categoryOverrides),
        excludedCategories: Set.of(_excluded),
        bedrooms: _bedrooms,
        bathrooms: _bathrooms,
        siteCondition: _siteCondition,
        brandPreference: _brandPreference,
        compoundWall: _compoundWall,
        sumpAndTank: _sumpAndTank,
        rooftopSolar: _rooftopSolar,
        falseCeiling: _falseCeiling,
      );

  String? _validateArea(String raw, ConstructionAreaUnit unit) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Built-up area is required.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return 'Please enter a positive built-up area.';
    }
    final equivSqFt =
        unit == ConstructionAreaUnit.sqM ? parsed * 10.7639 : parsed;
    if (equivSqFt < ConstructionCalculatorEngine.minAreaSqFt) {
      return unit == ConstructionAreaUnit.sqFt
          ? 'Minimum built-up area is 200 sq.ft.'
          : 'Minimum built-up area is 19 sq.m (200 sq.ft).';
    }
    if (equivSqFt > ConstructionCalculatorEngine.maxAreaSqFt) {
      return unit == ConstructionAreaUnit.sqFt
          ? 'Maximum supported built-up area is 50,000 sq.ft.'
          : 'Maximum supported area is 4,645 sq.m (50,000 sq.ft).';
    }
    return null;
  }

  void _onAreaTextChanged(String raw) {
    final err = _validateArea(raw, _areaUnit);
    final parsed = double.tryParse(raw.trim());
    setState(() {
      _areaError = err;
      if (parsed != null && parsed > 0) {
        _builtUpArea = parsed;
      }
    });
  }

  void _switchAreaUnit(ConstructionAreaUnit next) {
    if (next == _areaUnit) return;
    setState(() {
      if (next == ConstructionAreaUnit.sqM) {
        final conv = (_builtUpArea * 0.092903).roundToDouble();
        _builtUpArea = conv > 0 ? conv : 110;
      } else {
        final conv = (_builtUpArea * 10.7639).roundToDouble();
        _builtUpArea = conv > 0 ? conv : 1200;
      }
      _areaUnit = next;
      _areaCtrl.text = _builtUpArea.round().toString();
      _areaError = _validateArea(_areaCtrl.text, _areaUnit);
    });
  }

  Future<void> _runCalculation({bool offlineFallback = false}) async {
    final areaValidation = _validateArea(_areaCtrl.text, _areaUnit);
    if (areaValidation != null) {
      setState(() => _areaError = areaValidation);
      BuildoraFeedback.showSnackbar(
        context,
        message: areaValidation,
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }

    final inputDto = _buildInputDto();
    if (offlineFallback) {
      final local = ConstructionCalculatorEngine.calculateFromInput(
        inputDto,
        locationsOverride: _locations,
        baseRatesOverride: _baseRates,
      );
      setState(() {
        _estimate = local;
        _hasCalculated = true;
        _calcError = null;
        _isCalculating = false;
      });
      return;
    }

    setState(() {
      _isCalculating = true;
      _calcError = null;
    });
    try {
      final result = await ref
          .read(constructionCalculatorRepositoryProvider)
          .calculate(inputDto);
      if (!mounted) return;
      setState(() {
        _estimate = result;
        _hasCalculated = true;
        _isCalculating = false;
        _calcError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCalculating = false;
        _calcError =
            'Unable to reach calculation server. Check your connection and retry, or calculate offline using IS 456 benchmarks.';
      });
    }
  }

  void _resetAll() {
    setState(() {
      _selectedState = 'Karnataka';
      _selectedCity = 'Bengaluru';
      _builtUpArea = 1200;
      _areaCtrl.text = '1200';
      _areaError = null;
      _areaUnit = ConstructionAreaUnit.sqFt;
      _propertyType = ConstructionPropertyType.independentHouse;
      _floors = 2;
      _stage = ConstructionStageType.fullConstruction;
      _globalQuality = ConstructionQualityTier.standard;
      _showAdvanced = false;
      _bedrooms = 3;
      _bathrooms = 3;
      _siteCondition = 'PLAIN';
      _brandPreference = 'ANY';
      _compoundWall = true;
      _sumpAndTank = true;
      _rooftopSolar = false;
      _falseCeiling = false;
      _categoryOverrides.clear();
      _excluded.clear();
      _deliverableOnlyTab = false;
      _hasCalculated = false;
      _calcError = null;
      _estimate = null;
    });
    BuildoraFeedback.showSnackbar(
      context,
      message: 'Calculator reset to default specifications.',
      tone: BuildoraFeedbackTone.info,
    );
  }

  Future<void> _handleOpenSavedProjects() async {
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.homeConstructionCalculator,
    )) {
      return;
    }
    if (!mounted) return;
    final repo = ref.read(constructionCalculatorRepositoryProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => SavedProjectsBottomSheet(
        initialProjects: _savedProjects,
        repository: repo,
        onLoad: (proj) async {
          setState(() {
            _selectedState = proj.input.state;
            _selectedCity = proj.input.city;
            _builtUpArea = proj.input.builtUpArea;
            _areaUnit = proj.input.areaUnit;
            _areaCtrl.text = proj.input.builtUpArea.round().toString();
            _areaError = null;
            _propertyType = proj.input.propertyType;
            _floors = proj.input.floors;
            _stage = proj.input.stage;
            _globalQuality = proj.input.globalQuality;
            _categoryOverrides
              ..clear()
              ..addAll(proj.input.categoryOverrides);
            _excluded
              ..clear()
              ..addAll(proj.input.excludedCategories);
            _bedrooms = proj.input.bedrooms;
            _bathrooms = proj.input.bathrooms;
            _siteCondition = proj.input.siteCondition;
            _brandPreference = proj.input.brandPreference;
            _compoundWall = proj.input.compoundWall;
            _sumpAndTank = proj.input.sumpAndTank;
            _rooftopSolar = proj.input.rooftopSolar;
            _falseCeiling = proj.input.falseCeiling;
            _estimate = proj.resultSnapshot;
            _hasCalculated = true;
            _calcError = null;
          });
          if (!mounted) return;
          BuildoraFeedback.showSnackbar(
            context,
            message: 'Loaded "${proj.projectName}".',
            tone: BuildoraFeedbackTone.success,
          );
        },
        onDelete: (id) async {
          await repo.deleteProject(id);
          if (!mounted) return;
          setState(() {
            _savedProjects =
                _savedProjects.where((item) => item.id != id).toList();
          });
        },
      ),
    );
  }

  Future<void> _handleSaveProject() async {
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.homeConstructionCalculator,
    )) {
      return;
    }
    if (!mounted) return;
    final name = await showSaveConstructionProjectDialog(
      context,
      defaultName: 'My Home Construction — $_selectedCity',
    );
    if (name == null || !mounted) return;
    try {
      final userId = ref.read(authFoundationProvider).customerId;
      final saved = await ref
          .read(constructionCalculatorRepositoryProvider)
          .saveProject(
            projectName: name,
            input: _buildInputDto(),
            userId: userId,
          );
      if (!mounted) return;
      setState(() {
        _savedProjects = [saved, ..._savedProjects];
      });
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Project "${saved.projectName}" saved.',
        tone: BuildoraFeedbackTone.success,
      );
    } catch (_) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Unable to save project right now. Please retry.',
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _handleExportPdf(ConstructionEstimateResult est) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final bytes = CalculatorPdfGenerator.buildPdfBytes(
        title: 'Home Construction Cost Estimate Report',
        subtitle:
            '${est.builtUpAreaSqFt} sq.ft in $_selectedCity, $_selectedState • ${_globalQuality.label} Quality',
        summaryLines: [
          'Estimated Total Build Cost: ${AppConstants.formatInr(est.totalEstimatedCost)} (${AppConstants.formatInr(est.costPerSqFt)}/sq.ft)',
          'Property Type: ${_propertyType.label} | Floors: G+${_floors - 1} | Stage: ${_stage.label}',
          'Materials Share (62%): ${AppConstants.formatInr(est.materialCost)}',
          'Labour Share (28%): ${AppConstants.formatInr(est.labourCost)}',
          'Approvals & Arch (~10%): ${AppConstants.formatInr(est.architecturalCost)}',
        ],
        sectionTitleLines: const ['13-Category Construction Resource Breakdown'],
        rowLines: [
          for (final cat in est.categories)
            '${cat.name}: ${cat.isExcluded ? "Excluded" : "${cat.quantity} ${cat.unit} | ${cat.quality.label} | ${AppConstants.formatInr(cat.cost)} (${cat.percentage}%)"}',
        ],
        disclaimer:
            'Indicative civil planning estimate based on IS 456 & NBC benchmarks. Final quotations should be verified on site.',
      );
      final res = await CalculatorPdfGenerator.exportAndSharePdf(
        bytes: bytes,
        filename:
            'buildora-construction-estimate-${_selectedCity.toLowerCase().replaceAll(' ', '-')}.pdf',
        subject: 'BUILDORA 60 Home Construction Estimate ($_selectedCity)',
      );
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message:
            'PDF estimate generated (${(res.byteLength / 1024).toStringAsFixed(1)} KB).',
        tone: BuildoraFeedbackTone.success,
      );
    } catch (_) {
      if (mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message: 'Unable to generate PDF report right now.',
          tone: BuildoraFeedbackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _handleShare(ConstructionEstimateResult est) async {
    final text = [
      'BUILDORA 60 - Home Construction Estimate',
      'Location: $_selectedCity, $_selectedState | Area: ${est.builtUpAreaSqFt} sq.ft',
      'Total Estimate: ${AppConstants.formatInr(est.totalEstimatedCost)} (${AppConstants.formatInr(est.costPerSqFt)}/sq.ft)',
      'Materials (62%): ${AppConstants.formatInr(est.materialCost)} | Labour (28%): ${AppConstants.formatInr(est.labourCost)}',
    ].join('\n');
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'BUILDORA 60 Construction Estimate',
      ),
    );
  }

  Future<void> _handleAddAllDeliverables(ConstructionEstimateResult est) async {
    if (_isBatchAdding) return;
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.homeConstructionCalculator,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _isBatchAdding = true);
    try {
      final deliverable = est.categories
          .where((c) => c.isDeliverable && !c.isExcluded && c.quantity > 0)
          .toList();
      var addedCount = 0;
      for (final cat in deliverable) {
        final searchRes =
            await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                  filters: ActiveCatalogFilters(
                    categorySlug: cat.categorySlug,
                    searchQuery: cat.recommendedProductSlug ?? cat.name,
                  ),
                  page: 1,
                  limit: 1,
                );
        if (searchRes.items.isEmpty) continue;
        final prod = searchRes.items.first;
        final res = await ref.read(cartProvider.notifier).addItem(
              CartAddRequest(
                productId: prod.id,
                quantity: cat.quantity,
                name: prod.name,
                slug: prod.slug,
                brand: prod.brand,
                unit: prod.unit,
                price: prod.price,
                vendorId: prod.vendorId,
                vendorName: prod.vendorName,
              ),
            );
        if (res.success) addedCount++;
      }
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: addedCount > 0
            ? 'Added $addedCount key construction material categories to cart.'
            : 'No matching SKUs returned from catalog right now. Open individual categories to shop.',
        tone: addedCount > 0
            ? BuildoraFeedbackTone.success
            : BuildoraFeedbackTone.info,
      );
    } catch (_) {
      if (mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message: 'Unable to batch-add materials right now. Retry individually.',
          tone: BuildoraFeedbackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isBatchAdding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stateObj = _locations.firstWhere(
      (s) => s.state == _selectedState,
      orElse: () => _locations.first,
    );
    final cities = stateObj.cities;
    if (!cities.any((c) => c.name == _selectedCity)) {
      _selectedCity = cities.first.name;
    }

    final convHint = _areaUnit == ConstructionAreaUnit.sqFt
        ? '${_builtUpArea.round()} Sq. Feet ≈ ${(_builtUpArea * 0.092903).toStringAsFixed(2)} Sq. Meter'
        : '${_builtUpArea.round()} Sq. Meter ≈ ${(_builtUpArea * 10.7639).round()} Sq. Feet';

    final est = _estimate;
    final displayedCategories = est == null
        ? const <ConstructionCategoryResult>[]
        : (_deliverableOnlyTab
            ? est.categories.where((c) => c.isDeliverable).toList()
            : est.categories);

    return Scaffold(
      key: const Key('home_construction_calculator_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          'Home Construction Calculator',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const Key('calculator_reset_btn'),
            tooltip: 'Reset Calculator',
            onPressed: _resetAll,
            icon: const Icon(Icons.restart_alt_rounded),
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
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Hero Header matching Website
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.brandBlue950, AppColors.brandBlue800],
                      ),
                      borderRadius: AppRadius.xlAll,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const StatusBadge(
                          label: 'BUILD SMARTER • ORDER IN 60 MIN',
                          tone: StatusBadgeTone.orange,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Text(
                          'Home Construction Cost Calculator',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Estimate complete build costs, quantities, labour expenses, and 13-category budgets across India using IS 456 benchmarks.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.brandBlue100,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('calculator_saved_projects_btn'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white30),
                              ),
                              onPressed: _handleOpenSavedProjects,
                              icon: const Icon(
                                Icons.bookmark_outline_rounded,
                                size: 17,
                                color: AppColors.brandOrange500,
                              ),
                              label: Text(
                                'Saved Projects (${_savedProjects.length})',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Specification Form Card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Project Specifications & Location',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: const Key('calculator_state_dropdown'),
                          isExpanded: true,
                          initialValue: _selectedState,
                          decoration:
                              const InputDecoration(labelText: '1. State / UT'),
                          items: _locations
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.state,
                                  child: Text(s.state),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _selectedState = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: const Key('calculator_city_dropdown'),
                          isExpanded: true,
                          initialValue: _selectedCity,
                          decoration: const InputDecoration(
                            labelText: '2. City (Regional Rates)',
                          ),
                          items: cities.map((c) {
                            final deltaPct = ((c.multiplier - 1) * 100).round();
                            final sign = deltaPct >= 0 ? '+$deltaPct%' : '$deltaPct%';
                            return DropdownMenuItem(
                              value: c.name,
                              child: Text('${c.name} ($sign)'),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _selectedCity = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 3. Built-Up Area Numeric Field + Unit Switch + Hint
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              '3. Built-up Area',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_unit_sqft'),
                              label: const Text('Sq.Feet'),
                              selected:
                                  _areaUnit == ConstructionAreaUnit.sqFt,
                              onSelected: (_) =>
                                  _switchAreaUnit(ConstructionAreaUnit.sqFt),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_unit_sqm'),
                              label: const Text('Sq.Meter'),
                              selected: _areaUnit == ConstructionAreaUnit.sqM,
                              onSelected: (_) =>
                                  _switchAreaUnit(ConstructionAreaUnit.sqM),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          key: const Key('calculator_area_input'),
                          controller: _areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: false,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Enter total built-up area',
                            suffixText: _areaUnit.shortLabel,
                            errorText: _areaError,
                          ),
                          onChanged: _onAreaTextChanged,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          convHint,
                          key: const Key('calculator_area_conversion_hint'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandBlue700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 4. Property Type
                        DropdownButtonFormField<ConstructionPropertyType>(
                          key: const Key('calculator_property_type_dropdown'),
                          isExpanded: true,
                          initialValue: _propertyType,
                          decoration: const InputDecoration(
                            labelText: '4. Property Type',
                          ),
                          items: ConstructionPropertyType.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _propertyType = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 5. Floors
                        DropdownButtonFormField<int>(
                          key: const Key('calculator_floors_dropdown'),
                          isExpanded: true,
                          initialValue: _floors,
                          decoration: const InputDecoration(
                            labelText: '5. Number of Floors',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 1,
                              child: Text('Ground Floor Only (G+0)'),
                            ),
                            DropdownMenuItem(
                              value: 2,
                              child: Text('Ground + 1 Floor (G+1)'),
                            ),
                            DropdownMenuItem(
                              value: 3,
                              child: Text('Ground + 2 Floors (G+2)'),
                            ),
                            DropdownMenuItem(
                              value: 4,
                              child: Text('Ground + 3 Floors (G+3)'),
                            ),
                            DropdownMenuItem(
                              value: 5,
                              child: Text('Ground + 4 Floors (G+4)'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _floors = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 6. Construction Stage
                        DropdownButtonFormField<ConstructionStageType>(
                          key: const Key('calculator_stage_dropdown'),
                          isExpanded: true,
                          initialValue: _stage,
                          decoration: const InputDecoration(
                            labelText: '6. Construction Stage',
                          ),
                          items: ConstructionStageType.values
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _stage = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 7. Global Quality Tier Rate Cards
                        const Text(
                          '7. Construction Quality Tier',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final tier in ConstructionQualityTier.values)
                              _QualityTierCard(
                                cardKey: Key(
                                  'calculator_tier_${tier.name}',
                                ),
                                tier: tier,
                                rate: _baseRates[tier] ?? tier.baseRate,
                                selected: _globalQuality == tier,
                                onTap: () => setState(() => _globalQuality = tier),
                              ),
                          ],
                        ),

                        // Expandable Advanced Civil Options
                        const Divider(height: AppSpacing.xl),
                        InkWell(
                          key: const Key('calculator_advanced_toggle'),
                          borderRadius: AppRadius.smAll,
                          onTap: () =>
                              setState(() => _showAdvanced = !_showAdvanced),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  _showAdvanced
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: AppColors.brandBlue800,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _showAdvanced
                                        ? 'Hide Advanced Civil Options'
                                        : 'Show Advanced Civil Options (Rooms, Solar, Compound Wall)',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.brandBlue800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showAdvanced) ...[
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  key: const Key('calculator_bedrooms_dropdown'),
                                  initialValue: _bedrooms,
                                  decoration: const InputDecoration(
                                    labelText: 'Bedrooms',
                                  ),
                                  items: [
                                    for (var i = 1; i <= 10; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text('$i'),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _bedrooms = v);
                                  },
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  key:
                                      const Key('calculator_bathrooms_dropdown'),
                                  initialValue: _bathrooms,
                                  decoration: const InputDecoration(
                                    labelText: 'Bathrooms',
                                  ),
                                  items: [
                                    for (var i = 1; i <= 10; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text('$i'),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _bathrooms = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            key: const Key('calculator_site_condition_dropdown'),
                            isExpanded: true,
                            initialValue: _siteCondition,
                            decoration: const InputDecoration(
                              labelText: 'Site Soil Condition',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'PLAIN',
                                child: Text('Plain Ground'),
                              ),
                              DropdownMenuItem(
                                value: 'SLOPED_ROCKY',
                                child: Text('Sloped / Rocky'),
                              ),
                              DropdownMenuItem(
                                value: 'BLACK_COTTON',
                                child: Text('Black Cotton Soil'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _siteCondition = v);
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            key: const Key(
                              'calculator_brand_preference_dropdown',
                            ),
                            isExpanded: true,
                            initialValue: _brandPreference,
                            decoration: const InputDecoration(
                              labelText: 'Preferred Brand Group',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'ANY',
                                child: Text('Any Recommended Brand'),
                              ),
                              DropdownMenuItem(
                                value: 'ULTRATECH',
                                child: Text('UltraTech + Havells + Asian Paints'),
                              ),
                              DropdownMenuItem(
                                value: 'PREMIUM_TIER',
                                child: Text('Birla + Finolex + Kohler'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _brandPreference = v);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              FilterChip(
                                label: const Text('Compound Wall (+₹1.2L)'),
                                selected: _compoundWall,
                                onSelected: (v) =>
                                    setState(() => _compoundWall = v),
                              ),
                              FilterChip(
                                label: const Text('Sump & Tank (+₹95K)'),
                                selected: _sumpAndTank,
                                onSelected: (v) =>
                                    setState(() => _sumpAndTank = v),
                              ),
                              FilterChip(
                                label:
                                    const Text('Rooftop Solar (+₹75K)'),
                                selected: _rooftopSolar,
                                onSelected: (v) =>
                                    setState(() => _rooftopSolar = v),
                              ),
                              FilterChip(
                                label:
                                    const Text('False Ceiling (+₹85/sq.ft)'),
                                selected: _falseCeiling,
                                onSelected: (v) =>
                                    setState(() => _falseCeiling = v),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),

                        // Calculate & Reset Row
                        BuildoraButton(
                          key: const Key('calculator_submit_btn'),
                          label: 'Calculate Construction Cost',
                          variant: BuildoraButtonVariant.brandOrange,
                          leadingIcon: Icons.calculate_outlined,
                          isLoading: _isCalculating,
                          onPressed: _runCalculation,
                        ),
                      ],
                    ),
                  ),

                  // Calculation API Error + Retry + Offline Fallback State
                  if (_calcError != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      key: const Key('calculator_error_banner'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _calcError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              OutlinedButton.icon(
                                key: const Key('calculator_retry_btn'),
                                onPressed: _runCalculation,
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Retry Calculation'),
                              ),
                              TextButton(
                                key: const Key(
                                  'calculator_offline_fallback_btn',
                                ),
                                onPressed: () =>
                                    _runCalculation(offlineFallback: true),
                                child: const Text('Calculate Offline'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),

                  // Pre-Calculation Onboarding & 13 Categories Preview
                  if (!_hasCalculated || est == null) ...[
                    _buildPreCalculationOnboarding(),
                  ] else ...[
                    // 1. Results Summary Banner
                    Container(
                      key: const Key('calculator_results_section'),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.brandBlue950,
                            AppColors.brandBlue800,
                          ],
                        ),
                        borderRadius: AppRadius.xlAll,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTIMATED TOTAL BUILD • ${est.builtUpAreaSqFt} SQ.FT IN $_selectedCity',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandOrange500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppConstants.formatInr(est.totalEstimatedCost),
                            key: const Key('calculator_total_cost_text'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_globalQuality.label} Quality • ${est.categoriesIncludedCount} of 13 Categories Included • GST & Transport Included',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.brandBlue100,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              ElevatedButton.icon(
                                key: const Key('calculator_save_project_btn'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandOrange500,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _handleSaveProject,
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  size: 16,
                                ),
                                label: const Text('Save Project'),
                              ),
                              OutlinedButton.icon(
                                key: const Key('calculator_pdf_btn'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white30),
                                ),
                                onPressed: () => _handleExportPdf(est),
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 16,
                                ),
                                label: const Text('Export PDF'),
                              ),
                              OutlinedButton.icon(
                                key: const Key('calculator_share_btn'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white30),
                                ),
                                onPressed: () => _handleShare(est),
                                icon: const Icon(Icons.share_outlined, size: 16),
                                label: const Text('Share'),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              _DarkStat(
                                'Cost / Sq.Ft',
                                AppConstants.formatInr(est.costPerSqFt),
                              ),
                              _DarkStat(
                                'Materials (62%)',
                                AppConstants.formatInr(est.materialCost),
                              ),
                              _DarkStat(
                                'Labour (28%)',
                                AppConstants.formatInr(est.labourCost),
                              ),
                              _DarkStat(
                                'Approvals (~10%)',
                                AppConstants.formatInr(est.architecturalCost),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 2. Cost Distribution Donut Chart
                    ConstructionDonutChart(estimate: est),
                    const SizedBox(height: AppSpacing.lg),

                    // 3. Resource Allocation & Per-Category Customization
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadius.xlAll,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Resource Allocation & Customization',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Override quality tier per material category or exclude items not needed.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              ChoiceChip(
                                key: const Key('calculator_filter_all'),
                                label: const Text('All Materials (13)'),
                                selected: !_deliverableOnlyTab,
                                onSelected: (_) => setState(
                                  () => _deliverableOnlyTab = false,
                                ),
                              ),
                              ChoiceChip(
                                key: const Key('calculator_filter_deliverable'),
                                label: Text(
                                  'BUILDORA Materials (${est.deliverableCategoriesCount})',
                                ),
                                selected: _deliverableOnlyTab,
                                onSelected: (_) => setState(
                                  () => _deliverableOnlyTab = true,
                                ),
                              ),
                            ],
                          ),
                          if (_categoryOverrides.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.warningBg,
                                borderRadius: AppRadius.mdAll,
                                border: Border.all(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${_categoryOverrides.length} category override(s) active.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    key: const Key(
                                      'calculator_reset_overrides_btn',
                                    ),
                                    onPressed: () {
                                      setState(() => _categoryOverrides.clear());
                                      _runCalculation();
                                    },
                                    child: Text(
                                      'Reset to ${_globalQuality.label}',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_deliverableOnlyTab) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.brandOrange500,
                                borderRadius: AppRadius.mdAll,
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Add All Available Materials to Cart',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          '60-min site dispatch from nearest dark store.',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    key: const Key('calculator_add_all_btn'),
                                    onPressed: _isBatchAdding
                                        ? null
                                        : () => _handleAddAllDeliverables(est),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppColors.brandBlue900,
                                    ),
                                    child: Text(
                                      _isBatchAdding ? 'Adding...' : 'Add All',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          for (final cat in displayedCategories) ...[
                            _CategoryBreakdownCard(
                              category: cat,
                              onQualityChanged: (nextQ) {
                                setState(() {
                                  if (nextQ == _globalQuality) {
                                    _categoryOverrides.remove(cat.key);
                                  } else {
                                    _categoryOverrides[cat.key] = nextQ;
                                  }
                                });
                                _runCalculation();
                              },
                              onToggleInclude: () {
                                setState(() {
                                  if (_excluded.contains(cat.key)) {
                                    _excluded.remove(cat.key);
                                  } else {
                                    _excluded.add(cat.key);
                                  }
                                });
                                _runCalculation();
                              },
                              onBuyMaterials: cat.isDeliverable && !cat.isExcluded
                                  ? () => showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: AppColors.surfaceWhite,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(AppRadius.xl),
                                          ),
                                        ),
                                        builder: (_) =>
                                            BuyCategoryMaterialsSheet(
                                          category: cat,
                                        ),
                                      )
                                  : null,
                              onRequestQuote: !cat.isDeliverable && !cat.isExcluded
                                  ? () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (_) => ConstructionQuoteDialog(
                                          categoryName: cat.name,
                                          stateName: _selectedState,
                                          cityName: _selectedCity,
                                          builtUpArea: _builtUpArea,
                                          repository: ref.read(
                                            constructionCalculatorRepositoryProvider,
                                          ),
                                        ),
                                      );
                                      if (!context.mounted) return;
                                      if (ok == true) {
                                        BuildoraFeedback.showSnackbar(
                                          context,
                                          message:
                                              'Quotation submitted for ${cat.name}. Our engineer will contact you.',
                                          tone: BuildoraFeedbackTone.success,
                                        );
                                      }
                                    }
                                  : null,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.lg),
                  const ConstructionMethodologyAndFaqSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreCalculationOnboarding() {
    final previews = ConstructionCalculatorEngine.categoryPreviews;
    return Container(
      key: const Key('calculator_onboarding_preview'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '13 Essential Construction Categories Estimated',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Regional indices calibrated for $_selectedCity, $_selectedState. Tap Calculate Construction Cost above to view detailed BOQ quantities & costs.',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final item in previews)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Color(item.colorHex),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${item.name} (~${item.weightPct}%)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (item.isDeliverable) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.bolt_rounded,
                          size: 13,
                          color: AppColors.success,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QualityTierCard extends StatelessWidget {
  final Key cardKey;
  final ConstructionQualityTier tier;
  final int rate;
  final bool selected;
  final VoidCallback onTap;

  const _QualityTierCard({
    required this.cardKey,
    required this.tier,
    required this.rate,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: cardKey,
      borderRadius: AppRadius.mdAll,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandBlue900 : AppColors.surfaceWhite,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: selected ? AppColors.brandBlue900 : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${tier.label} • ${tier.tag}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${AppConstants.formatInr(rate)}/sq.ft',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.brandOrange500
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  final ConstructionCategoryResult category;
  final ValueChanged<ConstructionQualityTier> onQualityChanged;
  final VoidCallback onToggleInclude;
  final VoidCallback? onBuyMaterials;
  final VoidCallback? onRequestQuote;

  const _CategoryBreakdownCard({
    required this.category,
    required this.onQualityChanged,
    required this.onToggleInclude,
    this.onBuyMaterials,
    this.onRequestQuote,
  });

  @override
  Widget build(BuildContext context) {
    final isExcl = category.isExcluded;
    return Container(
      key: Key('calculator_cat_${category.key}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isExcl
            ? AppColors.surfaceSubtle
            : (category.hasOverride
                ? AppColors.warningBg.withValues(alpha: 0.45)
                : AppColors.surfaceWhite),
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: category.hasOverride && !isExcl
              ? AppColors.brandOrange500
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: Color(category.colorHex),
                child: Text(
                  '${category.percentage.round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          category.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            decoration:
                                isExcl ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: category.isDeliverable
                                ? AppColors.successBg
                                : AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            category.isDeliverable
                                ? '60m Dispatch'
                                : 'Partner Quote',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: category.isDeliverable
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (category.hasOverride && !isExcl)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.warningBg,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: const Text(
                              'Customized',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandOrange700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isExcl
                          ? 'Excluded from estimate'
                          : '${category.quantity} ${category.unit} • ${category.specification}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    isExcl ? '₹0' : AppConstants.formatInr(category.cost),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    isExcl ? '0%' : '${category.percentage}%',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final q in ConstructionQualityTier.values)
                ChoiceChip(
                  key: Key('calculator_cat_${category.key}_q_${q.name}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(q.label, style: const TextStyle(fontSize: 11)),
                  selected: category.quality == q,
                  onSelected: isExcl ? null : (_) => onQualityChanged(q),
                ),
              FilterChip(
                key: Key('calculator_cat_${category.key}_toggle'),
                visualDensity: VisualDensity.compact,
                label: Text(
                  isExcl ? 'Excluded' : 'Included',
                  style: const TextStyle(fontSize: 11),
                ),
                selected: !isExcl,
                onSelected: (_) => onToggleInclude(),
              ),
              if (onBuyMaterials != null)
                ElevatedButton.icon(
                  key: Key('calculator_buy_${category.key}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandOrange500,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onBuyMaterials,
                  icon: const Icon(Icons.shopping_cart_outlined, size: 14),
                  label: const Text('Buy Materials'),
                ),
              if (onRequestQuote != null)
                OutlinedButton.icon(
                  key: Key('calculator_quote_${category.key}'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onRequestQuote,
                  icon: const Icon(Icons.request_quote_outlined, size: 14),
                  label: const Text('Request Quote'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DarkStat extends StatelessWidget {
  final String label;
  final String value;

  const _DarkStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: AppRadius.mdAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: AppColors.brandBlue100),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.surfaceWhite,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
