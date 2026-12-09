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

class VendorCustomersScreen extends ConsumerStatefulWidget {
  const VendorCustomersScreen({super.key});

  @override
  ConsumerState<VendorCustomersScreen> createState() =>
      _VendorCustomersScreenState();
}

class _VendorCustomersScreenState extends ConsumerState<VendorCustomersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  List<VendorCustomerSummary> _customers = const <VendorCustomerSummary>[];
  List<VendorProductReviewModel> _reviews = const <VendorProductReviewModel>[];
  double _averageRating = 5.0;
  String _search = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(commerceRepositoryProvider);
      final res = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchCustomers(),
        repo.fetchReviews(),
      ]);
      if (!mounted) return;
      final revData = res[1] as ({
        double averageRating,
        List<VendorProductReviewModel> reviews
      });
      setState(() {
        _customers = res[0] as List<VendorCustomerSummary>;
        _averageRating = revData.averageRating;
        _reviews = revData.reviews;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openCustomerDetail(VendorCustomerSummary c) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(c.name, style: Theme.of(ctx).textTheme.titleLarge),
            if (c.company.isNotEmpty) Text(c.company),
            const Divider(height: 20),
            if (c.phone.isNotEmpty) Text('Phone: ${c.phone}'),
            if (c.email.isNotEmpty) Text('Email: ${c.email}'),
            if (c.city.isNotEmpty || c.pincode.isNotEmpty)
              Text('Location: ${c.city} ${c.pincode}'),
            if (c.gstin != null && c.gstin!.isNotEmpty)
              Text('GSTIN: ${c.gstin}'),
            const SizedBox(height: 10),
            Text(
              'Orders: ${c.totalOrders} · Total Spend: ₹${c.totalSpend.round()}',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }

  void _openReplySheet(VendorProductReviewModel rev) {
    final replyCtrl = TextEditingController();
    bool sending = false;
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Reply to ${rev.customerName}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: replyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Vendor Reply *',
                    hintText: 'Thank the customer or address their feedback...',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: sending
                      ? null
                      : () async {
                          final msg = replyCtrl.text.trim();
                          if (msg.isEmpty) return;
                          setModalState(() => sending = true);
                          try {
                            await ref
                                .read(commerceRepositoryProvider)
                                .replyToReview(reviewId: rev.id, message: msg);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _load();
                          } finally {
                            if (ctx.mounted) setModalState(() => sending = false);
                          }
                        },
                  child: Text(sending ? 'Posting...' : 'Post Reply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final filteredCustomers = _customers.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.company.toLowerCase().contains(q) ||
          c.pincode.contains(q);
    }).toList();

    return VendorShellScaffold(
      currentRoute: RoutePaths.customers,
      appBar: AppBar(
        title: const Text('Customers & Reviews'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: <Tab>[
            Tab(text: 'Customers (${_customers.length})'),
            Tab(text: 'Reviews (${_averageRating.toStringAsFixed(1)}★)'),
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
                    TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        hintText:
                            'Search buyers by name, company, or pincode...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (filteredCustomers.isEmpty)
                      const AppCard(child: Text('No buyer records found.'))
                    else
                      ...filteredCustomers.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            onTap: () => _openCustomerDetail(c),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        c.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      Text(
                                        '${c.customerType} · ${c.city} ${c.pincode} · ${c.totalOrders} orders',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '₹${c.totalSpend.round()}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                ListView(
                  padding: AppSpacing.screenPadding,
                  children: <Widget>[
                    if (_reviews.isEmpty)
                      const AppCard(child: Text('No buyer reviews yet.'))
                    else
                      ..._reviews.map(
                        (rev) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        rev.customerName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    if (rev.verifiedPurchase)
                                      const StatusBadge(
                                        label: 'Verified',
                                        tone: StatusTone.success,
                                      ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${rev.rating}★',
                                      style: const TextStyle(
                                        color: AppColors.warning,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${rev.productName} (${rev.sku})',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Text(rev.comment),
                                const SizedBox(height: 8),
                                if (rev.replyMessage != null &&
                                    rev.replyMessage!.isNotEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Your Reply: ${rev.replyMessage}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  )
                                else
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: OutlinedButton(
                                      onPressed: () => _openReplySheet(rev),
                                      child: const Text('Reply'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
