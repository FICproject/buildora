import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/address_entities.dart';
import '../providers/address_providers.dart';

/// "My Addresses" screen displaying saved delivery addresses with Add, Edit,
/// Delete, Set-as-Default, and Delivery Location selection support.
class AddressesScreen extends ConsumerStatefulWidget {
  final bool selectionMode;

  const AddressesScreen({
    super.key,
    this.selectionMode = false,
  });

  @override
  ConsumerState<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends ConsumerState<AddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authFoundationProvider).isAuthenticated) {
        ref.read(addressListProvider.notifier).loadAddresses();
      }
    });
  }

  Future<void> _openAddAddress() async {
    await context.push('${RouteNames.addresses}/new');
  }

  Future<void> _openEditAddress(CustomerAddress addr) async {
    await context.push(
      '${RouteNames.addresses}/edit/${Uri.encodeComponent(addr.id)}',
      extra: addr,
    );
  }

  Future<void> _handleDelete(CustomerAddress addr) async {
    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Delete Address?',
      message:
          'Remove "${addr.typeDisplayLabel}" (${addr.pincode}) from your saved addresses? Existing order delivery records remain unaffected.',
      confirmLabel: 'Delete',
      cancelLabel: 'Cancel',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final res =
        await ref.read(addressListProvider.notifier).deleteAddress(addr.id);
    if (!mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message ?? 'Address removed.',
        tone: BuildoraFeedbackTone.info,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _handleSetDefault(CustomerAddress addr) async {
    final res =
        await ref.read(addressListProvider.notifier).setDefaultAddress(addr.id);
    if (!mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message ?? 'Default address updated.',
        tone: BuildoraFeedbackTone.success,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _handleSelectForDelivery(CustomerAddress addr) async {
    await ref.read(addressListProvider.notifier).selectDeliveryAddress(addr);
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: 'Delivery location set to ${addr.shortLocationLabel}.',
      tone: BuildoraFeedbackTone.success,
    );
    if (widget.selectionMode && context.canPop()) {
      context.pop(addr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAuth = ref.watch(authFoundationProvider).isAuthenticated;
    final state = ref.watch(addressListProvider);
    final notifier = ref.read(addressListProvider.notifier);

    return Scaffold(
      key: const Key('addresses_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        leading: IconButton(
          key: const Key('addresses_back_button'),
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.home);
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Addresses'),
            if (isAuth && state.addresses.isNotEmpty)
              Text(
                '${state.addresses.length} saved ${state.addresses.length == 1 ? 'address' : 'addresses'}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('addresses_serviceability_link'),
            tooltip: 'Delivery Zones & Serviceability',
            icon: const Icon(Icons.radar_rounded),
            onPressed: () => context.push(RouteNames.serviceability),
          ),
          if (isAuth)
            IconButton(
              tooltip: 'Refresh addresses',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: state.isLoading
                  ? null
                  : () => notifier.loadAddresses(forceRefresh: true),
            ),
        ],
      ),
      floatingActionButton: isAuth && state.addresses.isNotEmpty
          ? FloatingActionButton.extended(
              key: const Key('addresses_fab_add'),
              onPressed: _openAddAddress,
              backgroundColor: AppColors.brandBlue900,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Add New Address'),
            )
          : null,
      body: _buildBody(context, isAuth, state, notifier),
    );
  }

  Widget _buildBody(
    BuildContext context,
    bool isAuth,
    AddressListState state,
    AddressListNotifier notifier,
  ) {
    if (!isAuth) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BuildoraEmptyState(
                icon: Icons.location_off_outlined,
                title: 'Sign In to Manage Addresses',
                subtitle:
                    'Save home, office, and project site delivery addresses to check serviceability and checkout faster.',
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 220,
                child: BuildoraPrimaryButton(
                  key: const Key('addresses_login_button'),
                  label: 'Sign In',
                  onPressed: () {
                    final encoded = Uri.encodeComponent(RouteNames.addresses);
                    context.push('${RouteNames.login}?from=$encoded');
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state.isLoading && state.addresses.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: const [
          ShimmerBox(height: 150),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 150),
        ],
      );
    }

    if (state.errorMessage != null && state.addresses.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.loadAddresses(forceRefresh: true),
      );
    }

    if (state.addresses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: BuildoraSlideIn(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BuildoraEmptyState(
                  icon: Icons.add_location_alt_outlined,
                  title: 'No Saved Addresses Yet',
                  subtitle:
                      'Add your home, office, or construction site address to validate delivery availability and shipping rates.',
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: 220,
                  child: BuildoraPrimaryButton(
                    key: const Key('empty_add_address_button'),
                    label: 'Add New Address',
                    onPressed: _openAddAddress,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= AppDimensions.tabletMinWidth;

        return RefreshIndicator(
          color: AppColors.brandBlue800,
          onRefresh: () => notifier.loadAddresses(forceRefresh: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.selectionMode
                          ? 'Choose a saved delivery address'
                          : 'Saved Delivery Locations',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('addresses_header_add_button'),
                    onPressed: _openAddAddress,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add New'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (isTablet)
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: state.addresses.map((addr) {
                    return SizedBox(
                      width: (constraints.maxWidth - AppSpacing.md * 3) / 2,
                      child: _AddressCard(
                        address: addr,
                        isSelected: state.selectedAddress?.id == addr.id,
                        isBusy: state.isMutating &&
                            state.mutatingAddressId == addr.id,
                        selectionMode: widget.selectionMode,
                        serviceabilityInfo:
                            state.selectedAddress?.id == addr.id
                                ? state.selectedServiceability
                                : null,
                        onSelect: () => _handleSelectForDelivery(addr),
                        onSetDefault: () => _handleSetDefault(addr),
                        onEdit: () => _openEditAddress(addr),
                        onDelete: () => _handleDelete(addr),
                      ),
                    );
                  }).toList(growable: false),
                )
              else
                ...state.addresses.map(
                  (addr) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: BuildoraFadeIn(
                      duration: BuildoraMotion.fast,
                      child: _AddressCard(
                        address: addr,
                        isSelected: state.selectedAddress?.id == addr.id,
                        isBusy: state.isMutating &&
                            state.mutatingAddressId == addr.id,
                        selectionMode: widget.selectionMode,
                        serviceabilityInfo:
                            state.selectedAddress?.id == addr.id
                                ? state.selectedServiceability
                                : null,
                        onSelect: () => _handleSelectForDelivery(addr),
                        onSetDefault: () => _handleSetDefault(addr),
                        onEdit: () => _openEditAddress(addr),
                        onDelete: () => _handleDelete(addr),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AddressCard extends StatelessWidget {
  final CustomerAddress address;
  final bool isSelected;
  final bool isBusy;
  final bool selectionMode;
  final PincodeServiceabilityInfo? serviceabilityInfo;
  final VoidCallback onSelect;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AddressCard({
    required this.address,
    required this.isSelected,
    required this.isBusy,
    required this.selectionMode,
    this.serviceabilityInfo,
    required this.onSelect,
    required this.onSetDefault,
    required this.onEdit,
    required this.onDelete,
  });

  bool get _isKnownBengaluruZone {
    final pin = address.pincode.trim();
    return RegExp(r'^(560|562)\d{3}$').hasMatch(pin);
  }

  IconData _typeIcon() => switch (address.type) {
        DeliveryAddressType.home => Icons.home_outlined,
        DeliveryAddressType.work => Icons.business_outlined,
        DeliveryAddressType.other => Icons.location_city_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final highlighted = isSelected || address.isDefault;

    return AnimatedContainer(
      key: Key('address_card_${address.id}'),
      duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.brandBlue50.withValues(alpha: 0.45)
            : AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: highlighted ? AppColors.brandBlue700 : AppColors.border,
          width: isSelected ? 1.6 : 1,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: AppRadius.smAll,
                ),
                child: Icon(
                  _typeIcon(),
                  size: 18,
                  color: AppColors.brandBlue800,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      address.recipientName.isNotEmpty
                          ? address.recipientName
                          : 'Recipient',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '+91 ${address.mobile}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              StatusBadge(
                label: address.typeDisplayLabel.toUpperCase(),
                tone: StatusBadgeTone.neutral,
              ),
              if (address.isDefault)
                const StatusBadge(
                  label: 'DEFAULT',
                  tone: StatusBadgeTone.info,
                  icon: Icons.check_circle_outline_rounded,
                ),
              if (serviceabilityInfo != null)
                StatusBadge(
                  label: serviceabilityInfo!.isServiceable
                      ? 'SERVICEABLE • ${serviceabilityInfo!.etaMinutes > 0 ? "${serviceabilityInfo!.etaMinutes}M" : "60M"}'
                      : 'CHECK SERVICEABILITY',
                  tone: serviceabilityInfo!.isServiceable
                      ? StatusBadgeTone.success
                      : StatusBadgeTone.warning,
                )
              else if (_isKnownBengaluruZone)
                const StatusBadge(
                  label: 'SERVICEABLE',
                  tone: StatusBadgeTone.success,
                  icon: Icons.bolt_rounded,
                ),
              if (address.latitude != null && address.longitude != null)
                const StatusBadge(
                  label: 'MAP PIN SAVED',
                  tone: StatusBadgeTone.neutral,
                  icon: Icons.pin_drop_outlined,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            address.formattedAddressLine,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.35,
                ),
          ),
          if (address.deliveryInstructions != null &&
              address.deliveryInstructions!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.brandOrange50,
                borderRadius: AppRadius.smAll,
              ),
              child: Text(
                'Note: ${address.deliveryInstructions}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.brandOrange700,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
          const Divider(height: AppSpacing.lg, color: AppColors.border),
          if (isBusy)
            const LinearProgressIndicator(minHeight: 2)
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (isSelected)
                  const StatusBadge(
                    label: 'SELECTED',
                    tone: StatusBadgeTone.success,
                    icon: Icons.check_rounded,
                  )
                else
                  TextButton.icon(
                    key: Key('address_select_${address.id}'),
                    onPressed: onSelect,
                    icon: const Icon(Icons.my_location_rounded, size: 16),
                    label: Text(selectionMode ? 'Deliver Here' : 'Use Address'),
                  ),
                Wrap(
                  spacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!address.isDefault)
                      TextButton(
                        key: Key('address_set_default_${address.id}'),
                        onPressed: onSetDefault,
                        child: const Text('Set Default'),
                      ),
                    IconButton(
                      key: Key('address_edit_${address.id}'),
                      tooltip: 'Edit address',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 19),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      key: Key('address_delete_${address.id}'),
                      tooltip: 'Delete address',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.error,
                      ),
                      onPressed: onDelete,
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
