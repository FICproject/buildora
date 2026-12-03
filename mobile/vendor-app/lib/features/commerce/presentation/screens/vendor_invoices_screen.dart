import 'dart:io';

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

class VendorInvoicesScreen extends ConsumerStatefulWidget {
  const VendorInvoicesScreen({super.key});

  @override
  ConsumerState<VendorInvoicesScreen> createState() =>
      _VendorInvoicesScreenState();
}

class _VendorInvoicesScreenState extends ConsumerState<VendorInvoicesScreen> {
  List<VendorInvoiceModel> _invoices = const <VendorInvoiceModel>[];
  bool _loading = true;
  String? _error;
  String? _downloadingId;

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
      final list = await ref.read(commerceRepositoryProvider).fetchInvoices();
      if (!mounted) return;
      setState(() {
        _invoices = list;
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
        _error = 'Unable to load GST tax invoices.';
        _loading = false;
      });
    }
  }

  Future<void> _downloadPdf(VendorInvoiceModel inv) async {
    setState(() => _downloadingId = inv.id);
    try {
      final bytes =
          await ref.read(commerceRepositoryProvider).downloadInvoicePdf(inv.id);
      String savedNote = '(${(bytes.length / 1024).toStringAsFixed(1)} KB)';
      try {
        final tmpFile = File(
          '${Directory.systemTemp.path}/${inv.invoiceNumber}.pdf',
        );
        await tmpFile.writeAsBytes(bytes, flush: true);
        savedNote = 'Saved to ${tmpFile.path}';
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Downloaded ${inv.invoiceNumber}.pdf $savedNote'),
          ),
        );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  void _showPreview(VendorInvoiceModel inv) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: AppSpacing.screenPadding,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Tax Invoice ${inv.invoiceNumber}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Order #${inv.orderNumber} · ${inv.isInterState ? 'Inter-State (IGST)' : 'Intra-State (CGST+SGST)'}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const Divider(height: 24),
              Text(
                'Supplier: ${inv.supplierName.isNotEmpty ? inv.supplierName : 'Vendor Entity'}',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              if (inv.supplierGstin.isNotEmpty)
                Text('GSTIN: ${inv.supplierGstin} (${inv.supplierStateCode})'),
              const SizedBox(height: 10),
              Text(
                'Buyer: ${inv.buyerName}',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              if (inv.buyerGstin.isNotEmpty)
                Text('Buyer GSTIN: ${inv.buyerGstin}'),
              if (inv.buyerAddress.isNotEmpty) Text(inv.buyerAddress),
              if (inv.placeOfSupply.isNotEmpty)
                Text('Place of Supply: ${inv.placeOfSupply}'),
              const Divider(height: 24),
              ...inv.items.map(
                (it) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(it.description),
                  subtitle: Text(
                    'SKU: ${it.sku} · HSN: ${it.hsnCode} · Qty: ${it.quantity} ${it.unit}',
                  ),
                  trailing: Text(
                    '₹${it.total.toStringAsFixed(2)}',
                    style: Theme.of(ctx).textTheme.labelLarge,
                  ),
                ),
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text('Taxable / GST'),
                  Text(
                    '₹${inv.taxableAmount.toStringAsFixed(2)} + ₹${inv.totalTax.toStringAsFixed(2)}',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Grand Total',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  Text(
                    '₹${inv.totalAmount.toStringAsFixed(2)}',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _downloadPdf(inv);
                  },
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Download A4 PDF'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return VendorShellScaffold(
      currentRoute: RoutePaths.invoices,
      appBar: AppBar(
        title: const Text('GST Tax Invoices'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: AppSpacing.screenPadding,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _invoices.isEmpty
                    ? ListView(
                        padding: AppSpacing.screenPadding,
                        children: const <Widget>[
                          AppCard(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: Text(
                                  'No GST Tax Invoices issued yet. Invoices generate automatically when an order is dispatched.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: AppSpacing.screenPadding,
                        itemCount: _invoices.length,
                        itemBuilder: (context, index) {
                          final inv = _invoices[index];
                          final dt = DateTime.tryParse(inv.invoiceDate);
                          final dateLabel = dt != null
                              ? DateFormat('dd MMM yyyy').format(dt.toLocal())
                              : inv.invoiceDate;
                          return Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          inv.invoiceNumber,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                      ),
                                      StatusBadge(
                                        label: inv.status,
                                        tone: inv.status == 'PAID'
                                            ? StatusTone.success
                                            : inv.status == 'CANCELLED'
                                                ? StatusTone.danger
                                                : StatusTone.info,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Order #${inv.orderNumber} · ${inv.customerName} · $dateLabel',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Text(
                                        'Total: ₹${inv.totalAmount.toStringAsFixed(2)} (Tax ₹${inv.totalTax.toStringAsFixed(2)})',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge,
                                      ),
                                      Row(
                                        children: <Widget>[
                                          TextButton(
                                            onPressed: () => _showPreview(inv),
                                            child: const Text('Preview'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: _downloadingId == inv.id
                                                ? null
                                                : () => _downloadPdf(inv),
                                            icon: const Icon(
                                              Icons.download_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('PDF'),
                                          ),
                                        ],
                                      ),
                                    ],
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
