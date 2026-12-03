import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/warehouse_models.dart';
import '../providers/warehouse_form_controller.dart';
import '../providers/warehouse_providers.dart';

class VendorWarehouseFormScreen extends ConsumerStatefulWidget {
  const VendorWarehouseFormScreen({
    super.key,
    this.warehouseId,
  });

  final String? warehouseId;

  @override
  ConsumerState<VendorWarehouseFormScreen> createState() =>
      _VendorWarehouseFormScreenState();
}

class _VendorWarehouseFormScreenState
    extends ConsumerState<VendorWarehouseFormScreen> {
  static const List<String> _allDays = <String>[
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(warehouseFormControllerProvider(widget.warehouseId).notifier)
          .initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = warehouseFormControllerProvider(widget.warehouseId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    ref.listen<WarehouseMutationResult?>(
      provider.select((s) => s.submissionResult),
      (_, res) {
        if (res != null && mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(res.message)));
          context.pop(res.warehouse);
        }
      },
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(state.isEditMode
            ? 'Edit Dispatch Warehouse'
            : 'Add Dispatch Warehouse'),
        backgroundColor: AppColors.surface,
      ),
      body: state.isLoadingInit && !state.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: <Widget>[
                if (state.errorMessage != null)
                  Container(
                    width: double.infinity,
                    color: AppColors.dangerSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: state.isReviewStep
                        ? _buildReviewView(state)
                        : _buildFormView(state, controller),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: !state.isInitialized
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
                    if (state.isReviewStep) ...<Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              state.isSubmitting ? null : controller.backToEdit,
                          child: const Text('Back to Edit'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed:
                              state.isSubmitting ? null : controller.submit,
                          child: state.isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(state.isEditMode
                                  ? 'Save Changes'
                                  : 'Create Warehouse'),
                        ),
                      ),
                    ] else
                      Expanded(
                        child: FilledButton(
                          onPressed: state.isSubmitting
                              ? null
                              : controller.proceedToReview,
                          child: const Text('Review & Confirm'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFormView(
    WarehouseFormState state,
    WarehouseFormController controller,
  ) {
    final f = state.form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('A. Basic Information', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          key: ValueKey<String>('wh_name_${state.isInitialized}'),
          initialValue: f.name,
          decoration: const InputDecoration(
            labelText: 'Warehouse / Depot Name *',
            hintText: 'e.g., Peenya Central Dispatch Hub',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => controller.updateForm((c) => c.copyWith(name: v)),
        ),
        const SizedBox(height: AppSpacing.md),
        DropdownButtonFormField<WarehouseLocationType>(
          initialValue: f.locationType,
          decoration: const InputDecoration(
            labelText: 'Location Type *',
            border: OutlineInputBorder(),
          ),
          items: WarehouseLocationType.values
              .map(
                (t) => DropdownMenuItem<WarehouseLocationType>(
                  value: t,
                  child: Text(t.label),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) {
              controller.updateForm((c) => c.copyWith(locationType: v));
            }
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_contact_${state.isInitialized}'),
                initialValue: f.contactPerson,
                decoration: const InputDecoration(
                  labelText: 'Contact Person *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(contactPerson: v)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_phone_${state.isInitialized}'),
                initialValue: f.phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Mobile *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(phone: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>('wh_email_${state.isInitialized}'),
          initialValue: f.email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Dispatch Email (Optional)',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => controller.updateForm((c) => c.copyWith(email: v)),
        ),
        const Divider(height: AppSpacing.xl),
        const Text('B. Address & Location', style: AppTextStyles.titleMedium),
        if (!state.isEditMode && state.registeredAddress.isPopulated)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use Registered Business Address'),
            subtitle: Text(
              state.registeredAddress.fullSnapshot,
              style: AppTextStyles.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            value: f.useRegisteredBusinessAddress,
            onChanged: controller.toggleUseRegisteredAddress,
          ),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          key: ValueKey<String>(
              'wh_addr1_${f.useRegisteredBusinessAddress}_${state.isInitialized}'),
          initialValue: f.address,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Address Line 1 *',
            hintText: 'Plot number, street, industrial estate',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) =>
              controller.updateForm((c) => c.copyWith(address: v)),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_addr2_${state.isInitialized}'),
                initialValue: f.addressLine2,
                decoration: const InputDecoration(
                  labelText: 'Address Line 2 (Optional)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(addressLine2: v)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_landmark_${state.isInitialized}'),
                initialValue: f.landmark,
                decoration: const InputDecoration(
                  labelText: 'Landmark (Optional)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(landmark: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>(
              'wh_pin_${f.useRegisteredBusinessAddress}_${state.isInitialized}'),
          initialValue: f.pincode,
          maxLength: 6,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: '6-Digit PIN Code *',
            border: const OutlineInputBorder(),
            suffixIcon: state.isLookingUpPincode
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
          onChanged: (v) {
            controller.updateForm((c) => c.copyWith(pincode: v));
            if (v.trim().length == 6) {
              controller.lookupPincode(v.trim());
            }
          },
        ),
        if (state.pincodeFeedback != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              state.pincodeFeedback!,
              style: AppTextStyles.caption.copyWith(color: AppColors.primary),
            ),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>(
                    'wh_city_${f.city}_${state.isInitialized}'),
                initialValue: f.city,
                decoration: const InputDecoration(
                  labelText: 'City *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(city: v)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>(
                    'wh_state_${f.state}_${state.isInitialized}'),
                initialValue: f.state,
                decoration: const InputDecoration(
                  labelText: 'State *',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(state: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_lat_${state.isInitialized}'),
                initialValue: f.latitudeText,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitude (Optional)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(latitudeText: v)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_lng_${state.isInitialized}'),
                initialValue: f.longitudeText,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitude (Optional)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(longitudeText: v)),
              ),
            ),
          ],
        ),
        const Divider(height: AppSpacing.xl),
        const Text('C. Operational Schedule & Pickup',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          children: _allDays.map((day) {
            final selected = f.operatingDays.contains(day);
            return FilterChip(
              label: Text(day),
              selected: selected,
              onSelected: (on) {
                final next = List<String>.from(f.operatingDays);
                if (on && !next.contains(day)) {
                  next.add(day);
                } else if (!on && next.length > 1) {
                  next.remove(day);
                }
                controller.updateForm((c) => c.copyWith(operatingDays: next));
              },
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_open_${state.isInitialized}'),
                initialValue: f.openingTime,
                decoration: const InputDecoration(
                  labelText: 'Opening Time (HH:mm)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(openingTime: v)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                key: ValueKey<String>('wh_close_${state.isInitialized}'),
                initialValue: f.closingTime,
                decoration: const InputDecoration(
                  labelText: 'Closing Time (HH:mm)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) =>
                    controller.updateForm((c) => c.copyWith(closingTime: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextFormField(
          key: ValueKey<String>('wh_instr_${state.isInitialized}'),
          initialValue: f.loadingInstructions,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Loading / Gate Instructions (Optional)',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) =>
              controller.updateForm((c) => c.copyWith(loadingInstructions: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pickup Available for Delivery Partners'),
          value: f.pickupAvailable,
          onChanged: (v) =>
              controller.updateForm((c) => c.copyWith(pickupAvailable: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Set as Default Dispatch Location'),
          value: f.isPrimary,
          onChanged: (v) =>
              controller.updateForm((c) => c.copyWith(isPrimary: v)),
        ),
      ],
    );
  }

  Widget _buildReviewView(WarehouseFormState state) {
    final f = state.form;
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
            const Text('Review Warehouse Submission',
                style: AppTextStyles.titleLarge),
            const SizedBox(height: 4),
            Text(
              state.isEditMode
                  ? 'Confirm your updates. Existing inventory balances and confirmed historical order addresses stay unchanged.'
                  : 'New warehouses start with 0 stock units and belong exclusively to your vendor account.',
              style: AppTextStyles.bodyMedium,
            ),
            const Divider(height: AppSpacing.lg),
            _reviewRow('Name', f.name),
            _reviewRow('Location Type', f.locationType.label),
            _reviewRow('Address',
                '${f.address}, ${f.city}, ${f.state} - ${f.pincode}'),
            _reviewRow('Contact', '${f.contactPerson} · ${f.phone}'),
            _reviewRow('Pickup Hours',
                '${f.openingTime}–${f.closingTime} (${f.operatingDays.join(', ')})'),
            _reviewRow('Pickup Enabled', f.pickupAvailable ? 'Yes' : 'No'),
            _reviewRow('Default Dispatch', f.isPrimary ? 'Yes' : 'No'),
          ],
        ),
      ),
    );
  }

  Widget _reviewRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 124, child: Text(k, style: AppTextStyles.caption)),
          Expanded(
            child: Text(
              v,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
