import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/warehouse_models.dart';
import '../providers/warehouse_detail_controller.dart';
import '../providers/warehouse_providers.dart';
import '../widgets/warehouse_badges_and_kpis.dart';

class VendorWarehouseDetailScreen extends ConsumerStatefulWidget {
  const VendorWarehouseDetailScreen({
    super.key,
    required this.warehouseId,
  });

  final String warehouseId;

  @override
  ConsumerState<VendorWarehouseDetailScreen> createState() =>
      _VendorWarehouseDetailScreenState();
}

class _VendorWarehouseDetailScreenState
    extends ConsumerState<VendorWarehouseDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(warehouseDetailControllerProvider(widget.warehouseId).notifier)
          .load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = warehouseDetailControllerProvider(widget.warehouseId);
    final state = ref.watch(provider);
    final wh = state.warehouse;

    ref.listen<String?>(provider.select((s) => s.feedbackMessage), (_, next) {
      if (next != null && next.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next)));
        ref.read(provider.notifier).clearFeedback();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(wh?.name ?? 'Warehouse Details'),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          if (wh != null) ...<Widget>[
            IconButton(
              tooltip: 'Edit location',
              onPressed: state.isMutating
                  ? null
                  : () => context.push('/warehouses/${wh.id}/edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
            if (!wh.isPrimary)
              IconButton(
                tooltip: 'Delete location',
                onPressed: state.isMutating ? null : () => _confirmDelete(wh),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.danger),
              ),
          ],
        ],
      ),
      body: state.isLoading && wh == null
          ? const Center(child: CircularProgressIndicator())
          : wh == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.error_outline_rounded,
                            size: 48, color: AppColors.danger),
                        const SizedBox(height: AppSpacing.md),
                        Text(state.errorMessage ?? 'Warehouse not found.'),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: () => ref
                              .read(provider.notifier)
                              .load(forceRefresh: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(provider.notifier).load(forceRefresh: true),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: <Widget>[
                      if (wh.verificationStatus ==
                              WarehouseVerificationStatus.rejected &&
                          (wh.rejectionReason ?? '').isNotEmpty)
                        _buildRejectionBanner(wh),
                      _buildOverviewCard(wh),
                      const SizedBox(height: AppSpacing.md),
                      _buildAddressAndOperationsCard(wh),
                      const SizedBox(height: AppSpacing.md),
                      _buildLocationInventoryCard(context, wh, state),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
      bottomNavigationBar: wh == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: state.isMutating
                            ? null
                            : () => _confirmToggleActive(wh),
                        child: Text(wh.isActive ? 'Deactivate' : 'Activate'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (!wh.isPrimary && wh.isActive) ...<Widget>[
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: state.isMutating
                              ? null
                              : () => _confirmSetDefault(wh),
                          child: const Text('Set Default'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: state.isMutating
                            ? null
                            : () => context.push('/warehouses/${wh.id}/edit'),
                        child: const Text('Edit Details'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildRejectionBanner(VendorWarehouseModel wh) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Text(
        'Admin Rejection Remark: ${wh.rejectionReason}',
        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.danger),
      ),
    );
  }

  Widget _buildOverviewCard(VendorWarehouseModel wh) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: 6,
              children: <Widget>[
                WarehouseOperationalBadge(isActive: wh.isActive),
                WarehouseVerificationBadge(status: wh.verificationStatus),
                if (wh.isPrimary)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Default Dispatch Location',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(wh.name, style: AppTextStyles.headlineMedium),
            const SizedBox(height: 4),
            Text(
              '${wh.locationType.label} · ID: ${wh.id}',
              style: AppTextStyles.caption,
            ),
            const Divider(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                _metric('Linked SKUs', '${wh.skuCount}'),
                _metric('Stock Units', '${wh.totalUnits}'),
                _metric('Reserved Units', '${wh.reservedUnits}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String val) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTextStyles.caption),
          const SizedBox(height: 2),
          Text(val, style: AppTextStyles.titleLarge),
        ],
      ),
    );
  }

  Widget _buildAddressAndOperationsCard(VendorWarehouseModel wh) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Address, Contact & Pickup Hours',
                style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _infoRow('Address', wh.formattedAddress),
            if (wh.contactPerson.isNotEmpty)
              _infoRow('Contact Person', wh.contactPerson),
            if (wh.phone.isNotEmpty) _infoRow('Phone', wh.phone),
            if (wh.email.isNotEmpty) _infoRow('Email', wh.email),
            _infoRow(
              'Pickup Availability',
              wh.pickupAvailable ? 'Available' : 'Paused',
            ),
            _infoRow(
              'Operating Window',
              '${wh.openingTime} – ${wh.closingTime} (${wh.operatingDays.join(', ')})',
            ),
            if (wh.hasCoordinates)
              _infoRow(
                'Coordinates',
                '${wh.latitude!.toStringAsFixed(5)}, ${wh.longitude!.toStringAsFixed(5)}',
              ),
            if (wh.loadingInstructions.isNotEmpty)
              _infoRow('Loading Notes', wh.loadingInstructions),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationInventoryCard(
    BuildContext context,
    VendorWarehouseModel wh,
    WarehouseDetailState state,
  ) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Location Inventory (${state.locationInventory.length})',
                  style: AppTextStyles.titleMedium,
                ),
                TextButton(
                  onPressed: () => context
                      .push('${RoutePaths.inventory}?warehouseId=${wh.id}'),
                  child: const Text('Manage Stock'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (state.locationInventory.isEmpty)
              const Text(
                'No products stocked at this dispatch location yet. New warehouses start with zero inventory until stock is added.',
                style: AppTextStyles.bodyMedium,
              )
            else
              for (final item in state.locationInventory)
                Builder(
                  builder: (_) {
                    final alloc = item.allocationFor(wh.id);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.name, style: AppTextStyles.labelLarge),
                      subtitle: Text(
                        'SKU: ${item.sku} · Reserved: ${alloc?.reservedQty ?? 0} ${item.unit}',
                        style: AppTextStyles.caption,
                      ),
                      trailing: Text(
                        '${alloc?.availableQty ?? item.availableStock} avail',
                        style: AppTextStyles.labelLarge
                            .copyWith(color: AppColors.primary),
                      ),
                      onTap: () => context.push('/inventory/${item.productId}'),
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 124,
            child: Text(k, style: AppTextStyles.caption),
          ),
          Expanded(
            child: Text(
              v,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSetDefault(VendorWarehouseModel wh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Default Location'),
        content: Text(
          'Set "${wh.name}" as your default dispatch hub? Existing orders and location stock quantities stay unchanged.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(warehouseDetailControllerProvider(widget.warehouseId).notifier)
          .setAsDefault();
    }
  }

  Future<void> _confirmToggleActive(VendorWarehouseModel wh) async {
    final nextActive = !wh.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(nextActive ? 'Activate Warehouse?' : 'Deactivate Warehouse?'),
        content: Text(
          nextActive
              ? 'Allow "${wh.name}" to be selected for new pickups and order dispatches?'
              : 'Deactivate "${wh.name}"? Open orders or reserved stock will block deactivation if active fulfilments rely on this hub.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(nextActive ? 'Activate' : 'Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(warehouseDetailControllerProvider(widget.warehouseId).notifier)
          .toggleActive();
    }
  }

  Future<void> _confirmDelete(VendorWarehouseModel wh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Warehouse?'),
        content: Text(
          'Remove "${wh.name}"? Historical shipments or stocked SKUs will safely mark it inactive instead of deleting.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final deleted = await ref
          .read(warehouseDetailControllerProvider(widget.warehouseId).notifier)
          .deleteWarehouse();
      if (deleted && mounted) {
        context.pop();
      }
    }
  }
}
