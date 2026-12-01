import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/core_providers.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';

/// Root BUILDORA 60 Customer Mobile widget wired with Riverpod + GoRouter + Material 3 theme.
class BuildoraCustomerApp extends ConsumerWidget {
  const BuildoraCustomerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'BUILDORA 60',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
