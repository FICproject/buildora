import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/route_names.dart';
import '../../core/widgets/app_error_view.dart';
import '../../core/widgets/vendor_app_bar.dart';

/// Fallback view displayed when an unknown deep link or route path is visited.
class RouteErrorScreen extends StatelessWidget {
  const RouteErrorScreen({
    super.key,
    required this.location,
  });

  final String location;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const VendorAppBar(title: 'Page Not Found'),
      body: AppErrorView(
        title: 'Route Not Found',
        message: 'No vendor screen is registered for "$location".',
        retryLabel: 'Go to Dashboard',
        onRetry: () => context.go(RoutePaths.dashboard),
      ),
    );
  }
}
