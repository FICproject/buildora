import 'package:flutter/material.dart';
import '../../../categories/presentation/screens/category_detail_screen.dart';
import '../../../filters/domain/entities/filter_entities.dart';

/// Standardized New Launches product listing screen (`RouteNames.newLaunches`),
/// reusing the common split-pane [CategoryDetailScreen] layout in
/// [CatalogListingMode.newLaunches] with zero promotional campaign cards.
class NewLaunchesScreen extends StatelessWidget {
  const NewLaunchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CategoryDetailScreen(
      slugOrId: 'new-launches',
      listingMode: CatalogListingMode.newLaunches,
    );
  }
}
