import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/home_entities.dart';
import 'home_product_section.dart';

/// Deal of the Day section styled after the Customer Website reference.
/// Only renders active, non-expired backend deals cleanly without countdown timers.
class HomeDealOfTheDaySection extends StatefulWidget {
  final List<HomeProduct> products;
  final DateTime? dealEndsAt;
  final ValueChanged<HomeProduct> onProductTap;
  final VoidCallback? onDealExpired;

  const HomeDealOfTheDaySection({
    super.key,
    required this.products,
    required this.onProductTap,
    this.dealEndsAt,
    this.onDealExpired,
  });

  @override
  State<HomeDealOfTheDaySection> createState() =>
      _HomeDealOfTheDaySectionState();
}

class _HomeDealOfTheDaySectionState extends State<HomeDealOfTheDaySection> {
  Timer? _expiryTimer;
  bool _notifiedExpiry = false;

  @override
  void initState() {
    super.initState();
    _syncExpiryWatcher();
  }

  @override
  void didUpdateWidget(covariant HomeDealOfTheDaySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dealEndsAt != widget.dealEndsAt ||
        oldWidget.products.length != widget.products.length) {
      _notifiedExpiry = false;
      _syncExpiryWatcher();
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  void _syncExpiryWatcher() {
    _expiryTimer?.cancel();
    final endsAt = widget.dealEndsAt;
    if (endsAt == null) return;

    final initial = endsAt.difference(DateTime.now());
    if (initial <= Duration.zero) {
      _notifyExpiredOnce();
      return;
    }

    _expiryTimer = Timer(initial, () {
      if (mounted) _notifyExpiredOnce();
    });
  }

  void _notifyExpiredOnce() {
    if (_notifiedExpiry) return;
    _notifiedExpiry = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDealExpired?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final activeProducts =
        widget.products.where((p) => p.isActiveDealAt(now)).toList();

    if (activeProducts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      key: const Key('home_deal_of_the_day_section'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.brandOrange50,
            AppColors.brandOrange50.withValues(alpha: 0.35),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.xlAll,
        border: Border.all(
          color: AppColors.brandOrange500.withValues(alpha: 0.28),
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const Key('home_deal_of_the_day_badge'),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.brandOrange600,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  size: 13,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  'DEAL OF THE DAY',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Deal of the Day',
                  key: const Key('home_deal_of_the_day_heading'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
              TextButton(
                key: const Key('home_deal_see_all_btn'),
                onPressed: () => context.push(RouteNames.deals),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.brandOrange600,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: const Size(44, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'See All Deals',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 17),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ProductHorizontalList(
            products: activeProducts,
            cardKeyPrefix: 'deal_day_card_',
            onProductTap: widget.onProductTap,
          ),
        ],
      ),
    );
  }
}
