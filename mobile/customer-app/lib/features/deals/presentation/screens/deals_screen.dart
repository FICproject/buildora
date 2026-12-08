import 'package:flutter/material.dart';
import '../../../categories/presentation/screens/category_detail_screen.dart';
import '../../../filters/domain/entities/filter_entities.dart';

/// Standardized Deals product listing screen (`RouteNames.deals`), reusing the
/// common split-pane [CategoryDetailScreen] layout in [CatalogListingMode.deals]
/// so customers browse verified active deals with category navigation, search,
/// filters, sorting, cart, and wishlist parity.
class DealsScreen extends StatelessWidget {
  const DealsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CategoryDetailScreen(
      slugOrId: 'deals',
      listingMode: CatalogListingMode.deals,
    );
  }
}
