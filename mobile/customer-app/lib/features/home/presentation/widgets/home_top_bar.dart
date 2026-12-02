import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../domain/entities/home_entities.dart';
import '../providers/home_providers.dart';

/// Mobile-first Top App Bar displaying the BUILDORA 60 logo, delivery location,
/// notification badge icon, and account shortcut.
class HomeTopAppBar extends ConsumerWidget {
  final HomeDeliveryLocation location;
  final int unreadNotificationCount;

  const HomeTopAppBar({
    super.key,
    required this.location,
    required this.unreadNotificationCount,
  });

  Future<void> _openLocationSelector(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final isAuth = ref.read(authFoundationProvider).isAuthenticated;
    if (isAuth && !ref.read(addressListProvider).hasInitialized) {
      // Trigger non-blocking saved addresses load so quick switcher populates.
      ref.read(addressListProvider.notifier).loadAddresses();
    }
    final pinController = TextEditingController(
      text: location.pincode,
    );
    final cityController = TextEditingController(
      text: location.city.isNotEmpty ? location.city : AppConstants.defaultCity,
    );
    String? errorMsg;

    await BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Delivery Location',
      child: StatefulBuilder(
        builder: (ctx, setSheetState) => Consumer(
          builder: (ctx, sheetRef, _) {
            final addressState = sheetRef.watch(addressListProvider);
            final savedAddresses = addressState.addresses;
            final activeId = addressState.selectedAddress?.id;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isAuth && savedAddresses.isNotEmpty) ...[
                  Text(
                    'Saved Delivery Addresses',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 165),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: savedAddresses.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (_, idx) {
                        final addr = savedAddresses[idx];
                        final selected = addr.id == activeId;
                        return InkWell(
                          onTap: () async {
                            await ref
                                .read(addressListProvider.notifier)
                                .selectDeliveryAddress(addr);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          borderRadius: AppRadius.mdAll,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.brandBlue50
                                  : AppColors.scaffoldBg,
                              borderRadius: AppRadius.mdAll,
                              border: Border.all(
                                color: selected
                                    ? AppColors.brandBlue700
                                    : AppColors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  size: 18,
                                  color: selected
                                      ? AppColors.brandBlue700
                                      : AppColors.textMuted,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${addr.typeDisplayLabel} • ${addr.pincode}',
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      Text(
                                        addr.formattedAddressLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Text(
                  'Enter your site delivery pincode or manage saved addresses.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: pinController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: '6-Digit Pincode',
                    hintText: 'e.g. 560072',
                    errorText: errorMsg,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: cityController,
                  decoration: const InputDecoration(
                    labelText: 'City',
                    hintText: 'e.g. Bengaluru',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                BuildoraPrimaryButton(
                  label: 'Apply Pincode',
                  onPressed: () async {
                    final pin = pinController.text.trim();
                    final city = cityController.text.trim().isEmpty
                        ? AppConstants.defaultCity
                        : cityController.text.trim();
                    if (!AppConstants.isValidPincode(pin)) {
                      setSheetState(
                        () =>
                            errorMsg = 'Enter a valid 6-digit Indian pincode.',
                      );
                      return;
                    }
                    await ref
                        .read(homeProvider.notifier)
                        .updateDeliveryLocation(city: city, pincode: pin);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                BuildoraOutlinedButton(
                  label: isAuth
                      ? 'Manage Saved Site Addresses'
                      : 'Sign In to Use Saved Addresses',
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.push(RouteNames.addresses);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
    pinController.dispose();
    cityController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BuildoraFadeIn(
      duration: BuildoraMotion.fast,
      child: Container(
        color: AppColors.surfaceWhite,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BuildoraLogo(markSize: 28),
                  ),
                ),
                const CartBadgeActionButton(
                  buttonKey: Key('home_cart_button'),
                ),
                IconButton(
                  key: const Key('home_notifications_button'),
                  tooltip: 'Notifications',
                  onPressed: () => context.push(RouteNames.notifications),
                  icon: Badge(
                    isLabelVisible: unreadNotificationCount > 0,
                    label: Text(
                      unreadNotificationCount > 99
                          ? '99+'
                          : '$unreadNotificationCount',
                    ),
                    backgroundColor: AppColors.brandOrange500,
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('home_account_shortcut'),
                  tooltip: 'Account',
                  onPressed: () => context.go(RouteNames.account),
                  icon: const Icon(
                    Icons.account_circle_outlined,
                    color: AppColors.brandBlue900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            InkWell(
              key: const Key('home_location_selector'),
              onTap: () => _openLocationSelector(context, ref),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue50,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: AppColors.brandBlue500.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 16,
                      color: AppColors.brandOrange600,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        location.shortDisplayText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: AppColors.brandBlue900,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: AppColors.brandBlue800,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Prominent Search Bar below the Top App Bar navigating to the Phase 6 Search experience.
class HomeSearchHeader extends StatefulWidget {
  final List<String> recentSearches;
  final ValueChanged<String> onSearchSubmit;
  final VoidCallback onSearchTap;

  const HomeSearchHeader({
    super.key,
    required this.recentSearches,
    required this.onSearchSubmit,
    required this.onSearchTap,
  });

  @override
  State<HomeSearchHeader> createState() => _HomeSearchHeaderState();
}

class _HomeSearchHeaderState extends State<HomeSearchHeader> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleSubmit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      widget.onSearchTap();
      return;
    }
    widget.onSearchSubmit(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceWhite,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: ResponsiveContainer(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BuildoraSearchField(
              key: const Key('home_search_field'),
              controller: _controller,
              hintText: 'Search construction materials, brands and products...',
              onTap: widget.onSearchTap,
              onChanged: (_) => setState(() {}),
              onSubmitted: _handleSubmit,
              onClear: () => setState(() {}),
            ),
            if (widget.recentSearches.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 30,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.recentSearches.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (ctx, idx) {
                    final term = widget.recentSearches[idx];
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(
                        Icons.history_rounded,
                        size: 14,
                        color: AppColors.brandBlue700,
                      ),
                      label: Text(
                        term,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      backgroundColor: AppColors.surfaceSubtle,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () => widget.onSearchSubmit(term),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
