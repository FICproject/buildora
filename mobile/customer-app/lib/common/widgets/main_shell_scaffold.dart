import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/navigation/presentation/providers/navigation_providers.dart';
import '../../theme/app_colors.dart';
import 'bottom_sticky_cart_bar.dart';

/// Persistent 5-tab mobile bottom navigation shell (`Home`, `Categories`,
/// `Wishlist`, `Orders`, `Account`) with safe-area padding & Android back support.
class MainShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShellScaffold({
    super.key,
    required this.navigationShell,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && navigationShell.currentIndex != 0) {
          ref.read(selectedNavTabProvider.notifier).setTab(0);
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (navigationShell.currentIndex <= 2) const BottomStickyCartBar(),
              NavigationBar(
                selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              ref.read(selectedNavTabProvider.notifier).setTab(index);
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
            backgroundColor: AppColors.surfaceWhite,
            indicatorColor: AppColors.brandBlue50,
            surfaceTintColor: Colors.transparent,
            elevation: 8,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon:
                    Icon(Icons.home_rounded, color: AppColors.brandBlue900),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded,
                    color: AppColors.brandBlue900),
                label: 'Categories',
              ),
              NavigationDestination(
                icon: Icon(Icons.favorite_border_rounded),
                selectedIcon: Icon(Icons.favorite_rounded,
                    color: AppColors.brandOrange600),
                label: 'Wishlist',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded,
                    color: AppColors.brandBlue900),
                label: 'Orders',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon:
                    Icon(Icons.person_rounded, color: AppColors.brandBlue900),
                label: 'Account',
              ),
            ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
