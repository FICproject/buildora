import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/widgets/vendor_shell_scaffold.dart';
import '../../data/models/commerce_models.dart';
import '../providers/commerce_providers.dart';

class VendorReturnsScreen extends ConsumerStatefulWidget {
  const VendorReturnsScreen({super.key});

  @override
  ConsumerState<VendorReturnsScreen> createState() =>
      _VendorReturnsScreenState();
}

class _VendorReturnsScreenState extends ConsumerState<VendorReturnsScreen> {
  List<VendorReturnModel> _returns = const <VendorReturnModel>[];
  String _statusFilter = 'ALL';
  String _search = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(commerceRepositoryProvider)
          .fetchReturns(status: _statusFilter == 'ALL' ? null : _statusFilter);
      if (!mounted) return;
      setState(() {
        _returns = list;
        _loading = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load return requests.';
        _loading = false;
      });
    }
  }

  void _openInspectionSheet(VendorReturnModel ret) {
    bool restock = true;
    final reasonCtrl = TextEditingController();
    bool busy = false;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Return Inspection · #${ret.orderNumber}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Restock into Inventory'),
                subtitle: const Text(
                  'Return is sealed and undamaged. Add quantity back to available stock.',
                ),
                value: restock,
                onChanged:
                    busy ? null : (v) => setModalState(() => restock = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Rejection Reason (required if rejecting)',
                  hintText: 'e.g. Damaged packaging or opened material',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final r = reasonCtrl.text.trim();
                            if (r.isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Enter a rejection reason first.',
                                  ),
                                ),
                              );
                              return;
                            }
                            setModalState(() => busy = true);
                            try {
                              await ref
                                  .read(commerceRepositoryProvider)
                                  .updateReturnStatus(
                                    returnId: ret.id,
                                    status: 'REJECTED',
                                    restockDecision: false,
                                    rejectionReason: r,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              _load();
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => busy = false);
                              }
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('Reject'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setModalState(() => busy = true);
                            try {
                              await ref
                                  .read(commerceRepositoryProvider)
                                  .updateReturnStatus(
                                    returnId: ret.id,
                                    status: 'REFUNDED',
                                    restockDecision: restock,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              _load();
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => busy = false);
                              }
                            }
                          },
                    child: Text(busy ? 'Saving...' : 'Approve & Refund'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final filtered = _returns.where((r) {
      if (q.isEmpty) return true;
      return r.orderNumber.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          r.items.any(
            (i) =>
                i.name.toLowerCase().contains(q) ||
                i.sku.toLowerCase().contains(q),
          );
    }).toList();

    return VendorShellScaffold(
      currentRoute: RoutePaths.returns,
      appBar: AppBar(title: const Text('Returns & Inspections')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: <Widget>[
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search by order #, customer, or SKU...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: const <String>[
                  'ALL',
                  'REQUESTED',
                  'INSPECTION_PENDING',
                  'REFUNDED',
                  'REJECTED',
                ].map((st) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(st.replaceAll('_', ' ')),
                      selected: _statusFilter == st,
                      onSelected: (_) {
                        setState(() => _statusFilter = st);
                        _load();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              AppCard(
                child: Column(
                  children: <Widget>[
                    Text(_error!),
                    const SizedBox(height: 8),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              )
            else if (filtered.isEmpty)
              const AppCard(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child:
                        Text('No return requests match the selected filter.'),
                  ),
                ),
              )
            else
              ...filtered.map(
                (ret) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '#${ret.orderNumber} · ${ret.customerName}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            StatusBadge(
                              label: ret.status.replaceAll('_', ' '),
                              tone: ret.status == 'REFUNDED'
                                  ? StatusTone.success
                                  : ret.status == 'REJECTED'
                                      ? StatusTone.danger
                                      : StatusTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ...ret.items.map(
                          (item) => Text(
                            '• ${item.name} (${item.sku}) × ${item.quantity} — ${item.returnReason}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              '₹${ret.totalRefundAmount.toStringAsFixed(0)} · ${_fmt(ret.requestedAt)}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if (ret.canInspect)
                              FilledButton.tonal(
                                onPressed: () => _openInspectionSheet(ret),
                                child: const Text('Inspect Return'),
                              )
                            else if (ret.restockDecision)
                              const Text(
                                'Restocked',
                                style: TextStyle(color: AppColors.success),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _fmt(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy').format(dt);
  }
}
