import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/construction_calculator_engine.dart';

/// Home Construction Cost Calculator (`RouteNames.homeConstructionCalculator`).
class HomeConstructionCalculatorScreen extends ConsumerStatefulWidget {
  const HomeConstructionCalculatorScreen({super.key});

  @override
  ConsumerState<HomeConstructionCalculatorScreen> createState() =>
      _HomeConstructionCalculatorScreenState();
}

class _HomeConstructionCalculatorScreenState
    extends ConsumerState<HomeConstructionCalculatorScreen> {
  String _selectedState = 'Karnataka';
  String _selectedCity = 'Bengaluru';
  double _builtUpArea = 1200;
  ConstructionAreaUnit _areaUnit = ConstructionAreaUnit.sqFt;
  ConstructionPropertyType _propertyType =
      ConstructionPropertyType.independentHouse;
  int _floors = 2;
  ConstructionStageType _stage = ConstructionStageType.fullConstruction;
  ConstructionQualityTier _globalQuality = ConstructionQualityTier.standard;
  final Set<String> _excluded = {};
  bool _compoundWall = true;
  bool _sumpAndTank = true;
  bool _rooftopSolar = false;
  bool _falseCeiling = false;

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
    });
  }

  @override
  Widget build(BuildContext context) {
    final stateConfig = ConstructionCalculatorEngine.supportedLocations
        .firstWhere(
          (s) => s.state == _selectedState,
          orElse: () => ConstructionCalculatorEngine.supportedLocations.first,
        );
    final cities = stateConfig.cities;
    if (!cities.any((c) => c.name == _selectedCity)) {
      _selectedCity = cities.first.name;
    }

    final estimate = ConstructionCalculatorEngine.calculate(
      stateName: _selectedState,
      cityName: _selectedCity,
      builtUpArea: _builtUpArea,
      areaUnit: _areaUnit,
      propertyType: _propertyType,
      floors: _floors,
      stage: _stage,
      globalQuality: _globalQuality,
      excludedCategories: _excluded,
      includeCompoundWall: _compoundWall,
      includeSumpAndTank: _sumpAndTank,
      includeRooftopSolar: _rooftopSolar,
      includeFalseCeiling: _falseCeiling,
    );

    return Scaffold(
      key: const Key('home_construction_calculator_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Home Construction Calculator')),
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
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Summary Banner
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
                          label: 'IS 456 QUANTITY & COST ESTIMATE',
                          tone: StatusBadgeTone.orange,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          AppConstants.formatInr(estimate.totalEstimatedCost),
                          key: const Key('calculator_total_cost_text'),
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: AppColors.surfaceWhite,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${estimate.builtUpAreaSqFt} sq.ft • ₹${estimate.costPerSqFt}/sq.ft • $_selectedCity, $_selectedState',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.brandBlue100),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _DarkStat(
                              'Materials (62%)',
                              AppConstants.formatInr(estimate.materialCost),
                            ),
                            _DarkStat(
                              'Labour (28%)',
                              AppConstants.formatInr(estimate.labourCost),
                            ),
                            _DarkStat(
                              'Design & Approvals',
                              AppConstants.formatInr(estimate.architecturalCost),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Input Controls Card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Plot & Build Parameters',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: const Key('calculator_state_dropdown'),
                          isExpanded: true,
                          initialValue: _selectedState,
                          decoration: const InputDecoration(labelText: 'State'),
                          items: ConstructionCalculatorEngine.supportedLocations
                              .map((s) => DropdownMenuItem(
                                    value: s.state,
                                    child: Text(s.state),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedState = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: const Key('calculator_city_dropdown'),
                          isExpanded: true,
                          initialValue: _selectedCity,
                          decoration: const InputDecoration(labelText: 'City'),
                          items: cities
                              .map((c) => DropdownMenuItem(
                                    value: c.name,
                                    child: Text(c.name),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedCity = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Built-up Area: ${_builtUpArea.round()} ${_areaUnit == ConstructionAreaUnit.sqFt ? 'sq.ft' : 'sq.m'}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_unit_sqft'),
                              label: const Text('Sq.ft'),
                              selected:
                                  _areaUnit == ConstructionAreaUnit.sqFt,
                              onSelected: (_) =>
                                  _switchAreaUnit(ConstructionAreaUnit.sqFt),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_unit_sqm'),
                              label: const Text('Sq.m'),
                              selected: _areaUnit == ConstructionAreaUnit.sqM,
                              onSelected: (_) =>
                                  _switchAreaUnit(ConstructionAreaUnit.sqM),
                            ),
                          ],
                        ),
                        Slider(
                          value: _builtUpArea.clamp(
                            _areaUnit == ConstructionAreaUnit.sqFt ? 400 : 40,
                            _areaUnit == ConstructionAreaUnit.sqFt ? 8000 : 750,
                          ),
                          min: _areaUnit == ConstructionAreaUnit.sqFt ? 400 : 40,
                          max:
                              _areaUnit == ConstructionAreaUnit.sqFt ? 8000 : 750,
                          activeColor: AppColors.brandBlue900,
                          onChanged: (v) => setState(() => _builtUpArea = v),
                        ),
                        DropdownButtonFormField<ConstructionPropertyType>(
                          key: const Key('calculator_property_type_dropdown'),
                          isExpanded: true,
                          initialValue: _propertyType,
                          decoration: const InputDecoration(
                            labelText: 'Property Type',
                          ),
                          items: ConstructionPropertyType.values
                              .map((p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(p.label),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _propertyType = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<ConstructionStageType>(
                          key: const Key('calculator_stage_dropdown'),
                          isExpanded: true,
                          initialValue: _stage,
                          decoration: const InputDecoration(
                            labelText: 'Construction Stage',
                          ),
                          items: ConstructionStageType.values
                              .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s.label),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _stage = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Floors (G+${_floors - 1}) & Quality Tier',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final f in const [1, 2, 3, 4, 5])
                              ChoiceChip(
                                label: Text('$f Flr'),
                                selected: _floors == f,
                                onSelected: (_) => setState(() => _floors = f),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            ChoiceChip(
                              key: const Key('calculator_tier_basic'),
                              label: const Text('Basic'),
                              selected:
                                  _globalQuality == ConstructionQualityTier.basic,
                              onSelected: (_) => setState(
                                () => _globalQuality = ConstructionQualityTier.basic,
                              ),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_tier_standard'),
                              label: const Text('Standard'),
                              selected: _globalQuality ==
                                  ConstructionQualityTier.standard,
                              onSelected: (_) => setState(
                                () => _globalQuality =
                                    ConstructionQualityTier.standard,
                              ),
                            ),
                            ChoiceChip(
                              key: const Key('calculator_tier_premium'),
                              label: const Text('Premium'),
                              selected: _globalQuality ==
                                  ConstructionQualityTier.premium,
                              onSelected: (_) => setState(
                                () => _globalQuality =
                                    ConstructionQualityTier.premium,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: AppSpacing.xl),
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            FilterChip(
                              label: const Text('Compound Wall'),
                              selected: _compoundWall,
                              onSelected: (v) =>
                                  setState(() => _compoundWall = v),
                            ),
                            FilterChip(
                              label: const Text('Sump & Overhead Tank'),
                              selected: _sumpAndTank,
                              onSelected: (v) =>
                                  setState(() => _sumpAndTank = v),
                            ),
                            FilterChip(
                              label: const Text('Rooftop Solar'),
                              selected: _rooftopSolar,
                              onSelected: (v) =>
                                  setState(() => _rooftopSolar = v),
                            ),
                            FilterChip(
                              label: const Text('False Ceiling'),
                              selected: _falseCeiling,
                              onSelected: (v) =>
                                  setState(() => _falseCeiling = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // 13-Category Breakdown
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadius.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '13-Category Cost & Material Breakdown',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final cat in estimate.categories) ...[
                          Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 14,
                                backgroundColor: Color(cat.colorHex),
                                child: Text(
                                  '${cat.percentage.round()}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(
                                cat.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  decoration: cat.isExcluded
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                cat.isExcluded
                                    ? 'Excluded from stage / selection'
                                    : '${cat.quantity} ${cat.unit} • ${cat.specification}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    AppConstants.formatInr(cat.cost),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Checkbox(
                                    value: !cat.isExcluded,
                                    onChanged: (v) => setState(() {
                                      if (v == false) {
                                        _excluded.add(cat.key);
                                      } else {
                                        _excluded.remove(cat.key);
                                      }
                                    }),
                                  ),
                                ],
                              ),
                              onTap: cat.isDeliverable &&
                                      cat.categorySlug != null
                                  ? () => context.push(
                                        '/categories/${cat.categorySlug}',
                                      )
                                  : null,
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        BuildoraPrimaryButton(
                          key: const Key('calculator_browse_materials_btn'),
                          label: 'Open Material Estimator & Order Materials',
                          leadingIcon: Icons.build_circle_outlined,
                          onPressed: () {
                            BuildoraFeedback.showSnackbar(
                              context,
                              message:
                                  'Opening Material Quantity Estimator for detailed BOQ quantities.',
                              tone: BuildoraFeedbackTone.info,
                            );
                            context.push(RouteNames.materialEstimator);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
