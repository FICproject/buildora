import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/commerce_models.dart';
import '../providers/commerce_providers.dart';

class VendorNewLaunchesScreen extends ConsumerStatefulWidget {
  const VendorNewLaunchesScreen({super.key});

  @override
  ConsumerState<VendorNewLaunchesScreen> createState() =>
      _VendorNewLaunchesScreenState();
}

class _VendorNewLaunchesScreenState
    extends ConsumerState<VendorNewLaunchesScreen> {
  List<CommerceProductSummary> _newLaunches = const <CommerceProductSummary>[];
  List<CommerceProductSummary> _allProducts = const <CommerceProductSummary>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(commerceRepositoryProvider);
      final res = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchNewLaunches(),
        repo.fetchProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _newLaunches = res[0] as List<CommerceProductSummary>;
        _allProducts = res[1] as List<CommerceProductSummary>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openAddSheet() {
    final eligible = _allProducts.where((p) => !p.isNewLaunch).toList();
    String? selectedId = eligible.isNotEmpty ? eligible.first.id : null;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Add to New Launches',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (eligible.isEmpty)
                const Text('All catalog products are already spotlighted.')
              else ...<Widget>[
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  decoration:
                      const InputDecoration(labelText: 'Select Product *'),
                  items: eligible
                      .map(
                        (p) => DropdownMenuItem<String>(
                          value: p.id,
                          child: Text('${p.name} (${p.sku})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setModalState(() => selectedId = v),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: selectedId == null
                      ? null
                      : () async {
                          await ref
                              .read(commerceRepositoryProvider)
                              .addNewLaunch(selectedId!);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          _load();
                        },
                  child: const Text('Add Product'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return VendorShellScaffold(
      currentRoute: RoutePaths.newLaunches,
      appBar: AppBar(title: const Text('New Launches')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Product'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _newLaunches.isEmpty
                ? ListView(
                    padding: AppSpacing.screenPadding,
                    children: const <Widget>[
                      AppCard(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              'No featured new launches yet. Tap Add Product to spotlight items.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: AppSpacing.screenPadding,
                    itemCount: _newLaunches.length,
                    itemBuilder: (context, index) {
                      final p = _newLaunches[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const StatusBadge(
                                      label: 'New Launch',
                                      tone: StatusTone.brand,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      p.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      'SKU: ${p.sku} · ₹${p.price.round()} · ${p.stockCount} in stock',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove from New Launches',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.danger,
                                ),
                                onPressed: () async {
                                  await ref
                                      .read(commerceRepositoryProvider)
                                      .removeNewLaunch(p.id);
                                  _load();
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
