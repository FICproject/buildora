import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/status_badge.dart';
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
import '../providers/projects_providers.dart';

/// Site Projects & Material Requisition Lists (`RouteNames.projects`).
class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  String? _activeProjectId;

  Future<void> _openCreateProjectModal() async {
    final titleCtrl = TextEditingController();
    final locationCtrl = TextEditingController(text: 'Bengaluru');
    final pincodeCtrl = TextEditingController(text: AppConstants.defaultPincode);
    final budgetCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String selectedType = 'RESIDENTIAL';
    final formKey = GlobalKey<FormState>();

    final created = await BuildoraFeedback.showBottomSheet<SiteProjectEntity?>(
      context: context,
      title: 'Create Site Project',
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  BuildoraTextField(
                    key: const Key('project_title_field'),
                    label: 'Project / Site Name *',
                    hint: 'e.g. Indiranagar Duplex Villa',
                    controller: titleCtrl,
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Enter project title'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    key: const Key('project_type_dropdown'),
                    isExpanded: true,
                    initialValue: selectedType,
                    decoration:
                        const InputDecoration(labelText: 'Project Type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'RESIDENTIAL',
                        child: Text('Residential Build'),
                      ),
                      DropdownMenuItem(
                        value: 'COMMERCIAL',
                        child: Text('Commercial Complex'),
                      ),
                      DropdownMenuItem(
                        value: 'RENOVATION',
                        child: Text('Renovation / Interior'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedType = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: BuildoraTextField(
                          key: const Key('project_location_field'),
                          label: 'Area / Location *',
                          hint: 'Whitefield / HSR Layout',
                          controller: locationCtrl,
                          validator: (v) => (v ?? '').trim().isEmpty
                              ? 'Enter location'
                              : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: BuildoraTextField(
                          key: const Key('project_pincode_field'),
                          label: 'Site Pincode *',
                          hint: '560066',
                          controller: pincodeCtrl,
                          keyboardType: TextInputType.number,
                          validator: (v) => (v ?? '').trim().length < 6
                              ? '6-digit pincode'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    key: const Key('project_budget_field'),
                    label: 'Estimated Material Budget (INR)',
                    hint: 'e.g. 500000',
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    key: const Key('project_notes_field'),
                    label: 'Site Engineer Notes',
                    hint: 'Gate access hours, unloading constraints...',
                    controller: notesCtrl,
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  BuildoraPrimaryButton(
                    key: const Key('project_save_btn'),
                    label: 'Create Project',
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final p = await ref
                          .read(projectsProvider.notifier)
                          .createProject(
                            title: titleCtrl.text,
                            type: selectedType,
                            location: locationCtrl.text,
                            pincode: pincodeCtrl.text,
                            budget: double.tryParse(budgetCtrl.text.trim()) ?? 0,
                            notes: notesCtrl.text,
                          );
                      if (sheetCtx.mounted) Navigator.of(sheetCtx).pop(p);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (created != null && mounted) {
      setState(() => _activeProjectId = created.id);
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Project "${created.title}" created.',
        tone: BuildoraFeedbackTone.success,
      );
    }
  }

  Future<void> _openAddMaterialPicker(SiteProjectEntity project) async {
    final searchCtrl = TextEditingController();
    List<CatalogProductItem> results = const [];
    bool loading = false;
    bool loadedInitial = false;
    String? errorMsg;

    await BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Add Materials to ${project.title}',
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          Future<void> runSearch(String query) async {
            setSheetState(() {
              loading = true;
              errorMsg = null;
            });
            try {
              final res =
                  await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                        filters: ActiveCatalogFilters(searchQuery: query.trim()),
                        page: 1,
                        limit: 12,
                      );
              if (sheetCtx.mounted) {
                setSheetState(() {
                  results = res.items;
                  loading = false;
                });
              }
            } catch (e) {
              if (sheetCtx.mounted) {
                setSheetState(() {
                  loading = false;
                  errorMsg = 'Unable to load catalog materials.';
                });
              }
            }
          }

          if (!loadedInitial) {
            loadedInitial = true;
            Future.microtask(() => runSearch(''));
          }

          return SizedBox(
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('project_material_search_field'),
                  controller: searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search cement, TMT steel, wires, tiles...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded),
                      onPressed: () => runSearch(searchCtrl.text),
                    ),
                  ),
                  onSubmitted: runSearch,
                ),
                const SizedBox(height: AppSpacing.md),
                if (loading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (errorMsg != null)
                  Expanded(
                    child: Center(
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                  )
                else if (results.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text('No matching catalog materials found.'),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final item = results[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${item.brand} • ${AppConstants.formatInr(item.price)} / ${item.unit}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: FilledButton(
                            onPressed: () async {
                              await ref
                                  .read(projectsProvider.notifier)
                                  .addMaterial(
                                    project.id,
                                    ProjectMaterialItem(
                                      productId: item.id,
                                      name: item.name,
                                      slug: item.slug,
                                      brand: item.brand,
                                      unit: item.unit,
                                      price: item.price,
                                      quantity: item.moq > 0 ? item.moq : 1,
                                      vendorId: item.vendorId,
                                      vendorName: item.vendorName,
                                    ),
                                  );
                              if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            },
                            child: const Text('Add'),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _addAllToCart(SiteProjectEntity project) async {
    if (project.materials.isEmpty) return;
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: RouteNames.projects,
    )) {
      return;
    }
    if (!mounted) return;
    final notifier = ref.read(cartProvider.notifier);
    int added = 0;
    for (final mat in project.materials) {
      final res = await notifier.addItem(
        CartAddRequest(
          productId: mat.productId,
          quantity: mat.quantity,
          name: mat.name,
          slug: mat.slug,
          brand: mat.brand,
          unit: mat.unit,
          price: mat.price,
          vendorId: mat.vendorId,
          vendorName: mat.vendorName,
        ),
      );
      if (res.success) added++;
    }
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: added > 0
          ? 'Added $added material line(s) from "${project.title}" to cart.'
          : 'Unable to add project materials to cart.',
      tone: added > 0
          ? BuildoraFeedbackTone.success
          : BuildoraFeedbackTone.error,
    );
    if (added > 0) {
      context.push(RouteNames.cart);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    final activeProject = projects.isEmpty
        ? null
        : projects.firstWhere(
            (p) => p.id == _activeProjectId,
            orElse: () => projects.first,
          );

    return Scaffold(
      key: const Key('projects_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Site Projects & BOQ Lists'),
        actions: [
          IconButton(
            key: const Key('projects_add_icon_btn'),
            tooltip: 'New Project',
            onPressed: _openCreateProjectModal,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: projects.isEmpty
            ? BuildoraEmptyState(
                icon: Icons.apartment_rounded,
                title: 'No Site Projects Yet',
                subtitle:
                    'Organize construction sites, plan material quantities by site gate pincode, and reorder full BOQ lists in 1 tap.',
                actionLabel: 'Create First Project',
                onAction: _openCreateProjectModal,
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Project selector pills
                        SizedBox(
                          height: 44,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: projects.length + 1,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: AppSpacing.sm),
                            itemBuilder: (_, idx) {
                              if (idx == projects.length) {
                                return ActionChip(
                                  key: const Key('projects_new_chip'),
                                  avatar: const Icon(Icons.add_rounded, size: 16),
                                  label: const Text('New Site'),
                                  onPressed: _openCreateProjectModal,
                                );
                              }
                              final p = projects[idx];
                              final selected = activeProject?.id == p.id;
                              return ChoiceChip(
                                key: Key('project_chip_${p.id}'),
                                label: Text(p.title),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _activeProjectId = p.id),
                              );
                            },
                          ),
                        ),
                        if (activeProject != null) ...[
                          const SizedBox(height: AppSpacing.lg),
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
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          StatusBadge(
                                            label:
                                                '${activeProject.type} • ${activeProject.status}',
                                            tone: StatusBadgeTone.info,
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            activeProject.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                    fontWeight:
                                                        FontWeight.w800),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${activeProject.location} (${activeProject.pincode})',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    color: AppColors
                                                        .textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete Project',
                                      onPressed: () => ref
                                          .read(projectsProvider.notifier)
                                          .deleteProject(activeProject.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Wrap(
                                  spacing: AppSpacing.md,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    _ProjectMetricPill(
                                      label: 'Materials Cost',
                                      value: AppConstants.formatInr(
                                          activeProject.estimatedMaterialCost),
                                    ),
                                    if (activeProject.budget > 0)
                                      _ProjectMetricPill(
                                        label: 'Target Budget',
                                        value: AppConstants.formatInr(
                                            activeProject.budget),
                                      ),
                                    _ProjectMetricPill(
                                      label: 'Saved SKUs',
                                      value:
                                          '${activeProject.materials.length}',
                                    ),
                                  ],
                                ),
                                if (activeProject.notes.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    activeProject.notes,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: AppColors.textSecondary),
                                  ),
                                ],
                                const Divider(height: AppSpacing.xl),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Project Material List',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                                fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    TextButton.icon(
                                      key: const Key('project_add_material_btn'),
                                      onPressed: () =>
                                          _openAddMaterialPicker(activeProject),
                                      icon: const Icon(
                                          Icons.add_circle_outline_rounded,
                                          size: 18),
                                      label: const Text('Add Material'),
                                    ),
                                  ],
                                ),
                                if (activeProject.materials.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.md,
                                    ),
                                    child: Text(
                                      'No materials added to this project yet. Tap "Add Material" to build your site BOQ list.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: AppColors.textMuted),
                                    ),
                                  )
                                else ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  for (final mat in activeProject.materials) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                mat.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700),
                                              ),
                                              Text(
                                                '${AppConstants.formatInr(mat.price)} / ${mat.unit}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                        color: AppColors
                                                            .textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.remove_circle_outline_rounded,
                                            size: 20,
                                          ),
                                          onPressed: () => ref
                                              .read(projectsProvider.notifier)
                                              .updateMaterialQty(
                                                activeProject.id,
                                                mat.productId,
                                                mat.quantity - 1,
                                              ),
                                        ),
                                        Text(
                                          '${mat.quantity}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.add_circle_outline_rounded,
                                            size: 20,
                                          ),
                                          onPressed: () => ref
                                              .read(projectsProvider.notifier)
                                              .updateMaterialQty(
                                                activeProject.id,
                                                mat.productId,
                                                mat.quantity + 1,
                                              ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 1),
                                  ],
                                  const SizedBox(height: AppSpacing.lg),
                                  BuildoraPrimaryButton(
                                    key: const Key('project_add_all_to_cart_btn'),
                                    label: 'Add All Project Materials to Cart',
                                    leadingIcon:
                                        Icons.shopping_cart_checkout_rounded,
                                    onPressed: () =>
                                        _addAllToCart(activeProject),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _ProjectMetricPill extends StatelessWidget {
  final String label;
  final String value;

  const _ProjectMetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandBlue50,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.brandBlue100),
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
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue900,
                ),
          ),
        ],
      ),
    );
  }
}
