import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Persistent 5-tab navigation shell index matching Home, Categories, Wishlist, Orders, Account.
enum MainNavTab {
  home(0, 'Home'),
  categories(1, 'Categories'),
  wishlist(2, 'Wishlist'),
  orders(3, 'Orders'),
  account(4, 'Account');

  final int tabIndex;
  final String label;
  const MainNavTab(this.tabIndex, this.label);
}

class NavigationNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) {
    if (index >= 0 && index <= 4 && state != index) {
      state = index;
    }
  }
}

final selectedNavTabProvider = NotifierProvider<NavigationNotifier, int>(
  NavigationNotifier.new,
);
