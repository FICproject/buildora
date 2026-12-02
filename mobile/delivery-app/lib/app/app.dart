import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_constants.dart' show AppConstants;
import '../shared/providers/core_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root MaterialApp widget for the independent BUILDORA 60 Delivery Partner App.
class BuildoraDeliveryApp extends ConsumerWidget {
  const BuildoraDeliveryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appDisplayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
