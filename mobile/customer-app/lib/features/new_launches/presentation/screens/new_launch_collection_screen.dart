import 'package:flutter/material.dart';
import '../../../categories/presentation/screens/category_detail_screen.dart';
import '../../../filters/domain/entities/filter_entities.dart';

/// Standardized New Launch Collection product listing route
/// (`RouteNames.newLaunchBySlug` / `/:childSlug`), reusing [CategoryDetailScreen]
/// scoped cleanly to the requested collection & optional child category.
class NewLaunchCollectionScreen extends StatelessWidget {
  final String slug;
  final String? initialChildSlug;

  const NewLaunchCollectionScreen({
    super.key,
    required this.slug,
    this.initialChildSlug,
  });

  @override
  Widget build(BuildContext context) {
    return CategoryDetailScreen(
      slugOrId: 'new-launches',
      listingMode: CatalogListingMode.newLaunches,
      collectionSlug: slug,
      initialChildSlugOrId: initialChildSlug,
    );
  }
}
