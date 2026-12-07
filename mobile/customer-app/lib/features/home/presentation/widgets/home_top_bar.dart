import 'dart:async';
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
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../addresses/data/services/bengaluru_location_directory.dart';
import '../../../addresses/domain/entities/address_entities.dart';
import '../../../addresses/domain/repositories/address_repository.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../addresses/presentation/widgets/osm_location_pin_picker.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../domain/entities/home_entities.dart';
import '../providers/home_providers.dart';

enum _LocationSheetAction { applied, manageAddresses, serviceability }

/// Opens the unified BUILDORA 60 Delivery Location selector modal and returns `true`
/// if the active location was updated (so calling screens can immediately refresh).
Future<bool> showBuildoraLocationSelector(
  BuildContext context,
  WidgetRef ref,
) async {
  final isAuth = ref.read(authFoundationProvider).isAuthenticated;
  if (isAuth && !ref.read(addressListProvider).hasInitialized) {
    ref.read(addressListProvider.notifier).loadAddresses();
  }

  final shell = ref.read(appShellProvider);
  final homeLoc = ref.read(homeProvider).deliveryLocation;
  final initialLocation = homeLoc.hasSelection
      ? homeLoc
      : HomeDeliveryLocation(
          id: shell.selectedAddressId,
          label: 'Delivery Site',
          city: shell.city,
          pincode: shell.pincode,
          hasSelection: shell.pincode.isNotEmpty || shell.city.isNotEmpty,
        );

  final result = await BuildoraFeedback.showBottomSheet<_LocationSheetAction>(
    context: context,
    title: 'Delivery Location',
    child: _LocationSelectorSheet(
      initialLocation: initialLocation,
      isAuthenticated: isAuth,
    ),
  );

  if (!context.mounted) return false;

  if (result == _LocationSheetAction.serviceability) {
    await context.push(RouteNames.serviceability);
    return false;
  }

  if (result == _LocationSheetAction.manageAddresses) {
    await context.push(RouteNames.addresses);
    if (!context.mounted) return false;
    final authNow = ref.read(authFoundationProvider).isAuthenticated;
    if (authNow) {
      await ref
          .read(addressListProvider.notifier)
          .loadAddresses(forceRefresh: true);
    }
    if (!context.mounted) return false;
    return await showBuildoraLocationSelector(context, ref);
  }

  return result == _LocationSheetAction.applied;
}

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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BuildoraLogo(markSize: 26),
                  const SizedBox(height: 3),
                  InkWell(
                    key: const Key('home_location_selector'),
                    onTap: () => showBuildoraLocationSelector(context, ref),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: AppColors.brandOrange600,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              location.shortDisplayText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (location.compactEtaBadge != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              key: const Key('home_location_eta_badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: location.isServiceable
                                    ? AppColors.successBg
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: location.isServiceable
                                      ? AppColors.success.withValues(alpha: 0.35)
                                      : AppColors.warningBorder,
                                ),
                              ),
                              child: Text(
                                location.compactEtaBadge!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: location.isServiceable
                                      ? AppColors.actionGreen
                                      : AppColors.brandOrange700,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 2),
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
  static const List<String> _rotatingPrompts = [
    'Search construction materials, brands and products...',
    'Search for Cement',
    'Search for Tiles',
    'Search for Plywood',
    'Search for Waterproofing',
    'Search for Electrical Wires',
  ];

  final TextEditingController _controller = TextEditingController();
  Timer? _hintTimer;
  int _hintIndex = 0;

  @override
  void initState() {
    super.initState();
    _hintTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || _controller.text.isNotEmpty) return;
      setState(() {
        _hintIndex = (_hintIndex + 1) % _rotatingPrompts.length;
      });
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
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
              hintText: _rotatingPrompts[_hintIndex],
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

class _LocationSelectorSheet extends ConsumerStatefulWidget {
  final HomeDeliveryLocation initialLocation;
  final bool isAuthenticated;

  const _LocationSelectorSheet({
    required this.initialLocation,
    required this.isAuthenticated,
  });

  @override
  ConsumerState<_LocationSelectorSheet> createState() =>
      _LocationSelectorSheetState();
}

class _LocationSelectorSheetState
    extends ConsumerState<_LocationSelectorSheet> {
  late final TextEditingController _pinController;
  late final TextEditingController _cityController;
  late final TextEditingController _searchController;
  Timer? _lookupDebounce;
  String? _selectedAddressId;
  String _selectedLocality = '';
  List<BengaluruLocationSuggestion> _searchSuggestions = const [];
  String? _pinError;
  String? _cityError;
  String? _generalError;
  bool _isLookingUpPin = false;
  bool _isApplying = false;
  PincodeServiceabilityInfo? _previewInfo;
  String? _lastLookedUpPin;
  bool _cityManuallyEdited = false;

  @override
  void initState() {
    super.initState();
    final initialPin = widget.initialLocation.pincode.trim();
    final initialCity = widget.initialLocation.city.trim();
    _pinController = TextEditingController(text: initialPin);
    _cityController = TextEditingController(text: initialCity);
    _searchController = TextEditingController();
    _selectedLocality = widget.initialLocation.locality;

    final addrState = ref.read(addressListProvider);
    final shellSelectedId = ref.read(appShellProvider).selectedAddressId;
    final candidateId = shellSelectedId ?? addrState.selectedAddressId;
    if (candidateId != null && candidateId.isNotEmpty) {
      for (final a in addrState.addresses) {
        if (a.id == candidateId &&
            (initialPin.isEmpty || a.pincode == initialPin)) {
          _selectedAddressId = a.id;
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    _pinController.dispose();
    _cityController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  static String _normalizeCity(String value) {
    final lower = value.trim().toLowerCase();
    if (lower == 'bangalore' || lower == 'bengaluru urban') {
      return 'bengaluru';
    }
    return lower;
  }

  bool _citiesAreCompatible(String entered, PincodeServiceabilityInfo info) {
    final cleanEntered = _normalizeCity(entered);
    if (cleanEntered.isEmpty) return true;
    final candidates = <String>[
      info.city,
      info.district,
      ...info.localities,
    ].map(_normalizeCity).where((s) => s.isNotEmpty);

    for (final c in candidates) {
      if (c == cleanEntered || c.contains(cleanEntered) || cleanEntered.contains(c)) {
        return true;
      }
    }
    return false;
  }

  void _onPincodeChanged(String raw) {
    final pin = raw.trim();
    CustomerAddress? matchingSelected;
    if (_selectedAddressId != null) {
      for (final a in ref.read(addressListProvider).addresses) {
        if (a.id == _selectedAddressId) {
          matchingSelected = a;
          break;
        }
      }
    }

    setState(() {
      _pinError = null;
      _cityError = null;
      _generalError = null;
      if (matchingSelected != null && matchingSelected.pincode != pin) {
        _selectedAddressId = null;
      }
      if (pin.length < 6) {
        _previewInfo = null;
        _lastLookedUpPin = null;
      }
    });

    _lookupDebounce?.cancel();
    if (pin.length == 6 && AppConstants.isValidPincode(pin)) {
      _lookupDebounce = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          unawaited(_lookupPincode(pin, overwriteCity: !_cityManuallyEdited));
        }
      });
    }
  }

  Future<PincodeServiceabilityInfo?> _lookupPincode(
    String pin, {
    bool overwriteCity = true,
  }) async {
    setState(() {
      _isLookingUpPin = true;
      _generalError = null;
    });
    try {
      final info = await ref
          .read(addressRepositoryProvider)
          .lookupAndCheckPincode(pin);
      if (!mounted) return info;
      final resolvedCity = info.city.isNotEmpty ? info.city : info.district;
      setState(() {
        _isLookingUpPin = false;
        _previewInfo = info;
        _lastLookedUpPin = pin;
        if (overwriteCity && resolvedCity.isNotEmpty) {
          _cityController.text = resolvedCity;
          _cityError = null;
        }
      });
      return info;
    } catch (e) {
      if (!mounted) return null;
      setState(() {
        _isLookingUpPin = false;
        _previewInfo = null;
        _lastLookedUpPin = null;
        _pinError = e is AddressFailure
            ? e.message
            : 'Unable to verify pincode $pin right now.';
      });
      return null;
    }
  }

  void _applyGeocodedSelection({
    required String pincode,
    required String city,
    required String locality,
  }) {
    _lookupDebounce?.cancel();
    setState(() {
      _selectedAddressId = null;
      _selectedLocality = locality;
      _searchSuggestions = const [];
      _pinController.text = pincode;
      _cityController.text = city;
      _cityManuallyEdited = false;
      _pinError = null;
      _cityError = null;
      _generalError = null;
    });
    if (AppConstants.isValidPincode(pincode)) {
      unawaited(_lookupPincode(pincode, overwriteCity: false));
    }
  }

  Future<void> _openMapPinPicker() async {
    final existingCoords =
        BengaluruLocationDirectory.coordinatesForPincode(_pinController.text);
    final picked = await OsmLocationPinPickerSheet.show(
      context,
      initialLatitude: existingCoords?.latitude,
      initialLongitude: existingCoords?.longitude,
    );
    if (!mounted || picked == null) return;
    _searchController.text = '${picked.locality} • ${picked.pincode}';
    _applyGeocodedSelection(
      pincode: picked.pincode,
      city: picked.city,
      locality: picked.locality,
    );
  }

  void _useCurrentZoneDefault() {
    final loc = BengaluruLocationDirectory.reverseGeocode(
      BengaluruLocationDirectory.defaultLat,
      BengaluruLocationDirectory.defaultLng,
    );
    _searchController.text = '${loc.locality} • ${loc.pincode}';
    _applyGeocodedSelection(
      pincode: loc.pincode,
      city: loc.city,
      locality: loc.locality,
    );
  }

  void _onSelectSavedAddress(CustomerAddress addr) {
    _lookupDebounce?.cancel();
    setState(() {
      _selectedAddressId = addr.id;
      _selectedLocality = addr.area;
      _pinController.text = addr.pincode;
      _cityController.text = addr.city;
      _cityManuallyEdited = false;
      _pinError = null;
      _cityError = null;
      _generalError = null;
      _previewInfo = null;
      _lastLookedUpPin = null;
    });
    if (AppConstants.isValidPincode(addr.pincode)) {
      unawaited(
        _lookupPincode(
          addr.pincode,
          overwriteCity: addr.city.trim().isEmpty,
        ),
      );
    }
  }

  Future<void> _handleApplyPincode() async {
    if (_isApplying) return;
    _lookupDebounce?.cancel();

    final pin = _pinController.text.trim();
    if (!AppConstants.isValidPincode(pin)) {
      setState(() {
        _pinError = 'Enter a valid 6-digit Indian pincode.';
      });
      return;
    }

    setState(() {
      _isApplying = true;
      _pinError = null;
      _cityError = null;
      _generalError = null;
    });

    final info = (_lastLookedUpPin == pin && _previewInfo != null)
        ? _previewInfo!
        : await _lookupPincode(pin, overwriteCity: false);

    if (!mounted) return;
    if (info == null) {
      setState(() => _isApplying = false);
      return;
    }

    if (!info.isServiceable) {
      setState(() {
        _isApplying = false;
        _generalError = info.message.isNotEmpty
            ? info.message
            : 'Delivery is currently not available for pincode $pin.';
      });
      return;
    }

    final resolvedCity = info.city.isNotEmpty ? info.city : info.district;
    final enteredCity = _cityController.text.trim();
    if (enteredCity.isNotEmpty &&
        resolvedCity.isNotEmpty &&
        !_citiesAreCompatible(enteredCity, info)) {
      setState(() {
        _isApplying = false;
        _cityError =
            'City "$enteredCity" does not match pincode $pin ($resolvedCity).';
      });
      return;
    }

    final finalCity = resolvedCity.isNotEmpty ? resolvedCity : enteredCity;
    if (finalCity.isEmpty) {
      setState(() {
        _isApplying = false;
        _cityError = 'Please enter a valid city for pincode $pin.';
      });
      return;
    }

    _cityController.text = finalCity;

    CustomerAddress? matchedAddress;
    if (_selectedAddressId != null) {
      for (final a in ref.read(addressListProvider).addresses) {
        if (a.id == _selectedAddressId && a.pincode == pin) {
          matchedAddress = a;
          break;
        }
      }
    }

    if (matchedAddress != null) {
      await ref
          .read(addressListProvider.notifier)
          .selectDeliveryAddress(matchedAddress);
      await ref.read(homeProvider.notifier).updateDeliveryLocation(
            city: matchedAddress.city.isNotEmpty
                ? matchedAddress.city
                : finalCity,
            pincode: pin,
            addressId: matchedAddress.id,
            label: matchedAddress.typeDisplayLabel,
            locality: matchedAddress.area.isNotEmpty
                ? matchedAddress.area
                : _selectedLocality,
            isServiceable: info.isServiceable,
            etaMinutes: info.etaMinutes,
            etaText: info.etaText,
            deliveryMessage: info.message,
          );
    } else {
      await ref
          .read(addressListProvider.notifier)
          .clearExplicitAddressSelection();
      await ref.read(homeProvider.notifier).updateDeliveryLocation(
            city: finalCity,
            pincode: pin,
            label: _selectedLocality.isNotEmpty ? _selectedLocality : 'Delivery Site',
            locality: _selectedLocality.isNotEmpty
                ? _selectedLocality
                : (info.localities.isNotEmpty ? info.localities.first : ''),
            isServiceable: info.isServiceable,
            etaMinutes: info.etaMinutes,
            etaText: info.etaText,
            deliveryMessage: info.message,
          );
    }

    if (!mounted) return;
    setState(() => _isApplying = false);
    Navigator.of(context).pop(_LocationSheetAction.applied);
  }

  @override
  Widget build(BuildContext context) {
    final addressState = ref.watch(addressListProvider);
    final savedAddresses = addressState.addresses;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          if (widget.isAuthenticated &&
              addressState.isLoading &&
              savedAddresses.isEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: LinearProgressIndicator(minHeight: 2),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (widget.isAuthenticated && savedAddresses.isNotEmpty) ...[
            Text(
              'Saved Delivery Addresses',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 130),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: savedAddresses.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, idx) {
                  final addr = savedAddresses[idx];
                  final selected = addr.id == _selectedAddressId;
                  return InkWell(
                    key: Key('location_saved_address_${addr.id}'),
                    onTap: () => _onSelectSavedAddress(addr),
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '${addr.typeDisplayLabel} • ${addr.pincode}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    if (addr.city.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        addr.city,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: AppColors.brandBlue700,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  addr.formattedAddressLine,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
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
            'Search Bengaluru landmarks, pick a pin on the map, or enter a 6-digit pincode.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('location_search_autocomplete'),
            controller: _searchController,
            onChanged: (q) {
              setState(() {
                _searchSuggestions = q.trim().isEmpty
                    ? const []
                    : BengaluruLocationDirectory.searchSuggestions(q);
              });
            },
            decoration: InputDecoration(
              labelText: 'Search Area or Landmark',
              hintText: 'e.g. Indiranagar, Whitefield, 560038...',
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear area search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _searchSuggestions = const [];
                        });
                      },
                    )
                  : null,
            ),
          ),
          if (_searchSuggestions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 145),
              child: Material(
                color: AppColors.scaffoldBg,
                borderRadius: AppRadius.mdAll,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _searchSuggestions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final s = _searchSuggestions[idx];
                    return ListTile(
                      key: Key('location_suggestion_${s.id}'),
                      dense: true,
                      leading: const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: AppColors.brandOrange600,
                      ),
                      title: Text(
                        s.mainText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        s.secondaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () {
                        _searchController.text = s.mainText;
                        _applyGeocodedSelection(
                          pincode: s.pincode,
                          city: s.city,
                          locality: s.locality,
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ActionChip(
                key: const Key('location_open_map_picker_btn'),
                avatar: const Icon(Icons.map_outlined, size: 16),
                label: const Text('Pick on Map'),
                onPressed: _isApplying ? null : _openMapPinPicker,
              ),
              ActionChip(
                key: const Key('location_use_gps_btn'),
                avatar: const Icon(Icons.my_location_rounded, size: 16),
                label: const Text('Use Current Zone'),
                onPressed: _isApplying ? null : _useCurrentZoneDefault,
              ),
              ActionChip(
                key: const Key('location_view_serviceability_btn'),
                avatar: const Icon(Icons.radar_rounded, size: 16),
                label: const Text('Serviceability'),
                onPressed: _isApplying
                    ? null
                    : () {
                        Navigator.of(context)
                            .pop(_LocationSheetAction.serviceability);
                      },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('location_pincode_input'),
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  onChanged: _onPincodeChanged,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: '6-Digit Pincode',
                    hintText: '560038',
                    isDense: true,
                    errorText: _pinError,
                    suffixIcon: _isLookingUpPin
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  key: const Key('location_city_input'),
                  controller: _cityController,
                  onChanged: (_) {
                    setState(() {
                      _cityManuallyEdited = true;
                      _cityError = null;
                      _generalError = null;
                    });
                  },
                  decoration: InputDecoration(
                    labelText: 'City',
                    hintText: 'Bengaluru',
                    isDense: true,
                    errorText: _cityError,
                  ),
                ),
              ),
            ],
          ),
          if (_previewInfo != null && _generalError == null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: _previewInfo!.isServiceable
                    ? AppColors.successBg
                    : AppColors.errorBg,
                borderRadius: AppRadius.smAll,
                border: Border.all(
                  color: _previewInfo!.isServiceable
                      ? AppColors.success.withValues(alpha: 0.35)
                      : AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _previewInfo!.isServiceable
                        ? Icons.check_circle_outline_rounded
                        : Icons.info_outline_rounded,
                    size: 16,
                    color: _previewInfo!.isServiceable
                        ? AppColors.success
                        : AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _previewInfo!.isServiceable
                          ? (_previewInfo!.etaText.isNotEmpty
                              ? '${_previewInfo!.city} • ${_previewInfo!.etaText}'
                              : 'Delivery available in ${_previewInfo!.city}')
                          : (_previewInfo!.message.isNotEmpty
                              ? _previewInfo!.message
                              : 'Delivery unavailable for ${_previewInfo!.pincode}'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: _previewInfo!.isServiceable
                                ? AppColors.success
                                : AppColors.error,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_generalError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              key: const Key('location_validation_error'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: AppRadius.smAll,
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _generalError!,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        BuildoraPrimaryButton(
          key: const Key('location_apply_pincode_btn'),
          label: _isApplying ? 'Validating...' : 'Apply Pincode',
          isLoading: _isApplying,
          onPressed: _isApplying ? null : _handleApplyPincode,
        ),
        const SizedBox(height: AppSpacing.sm),
        BuildoraOutlinedButton(
          key: const Key('location_manage_addresses_btn'),
          label: widget.isAuthenticated
              ? 'Manage Saved Site Addresses'
              : 'Sign In to Use Saved Addresses',
          onPressed: _isApplying
              ? null
              : () {
                  Navigator.of(context)
                      .pop(_LocationSheetAction.manageAddresses);
                },
        ),
      ],
    );
  }
}
