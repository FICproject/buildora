import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/auth/auth_foundation_notifier.dart';
import 'core/notifications/customer_push_notification_provider.dart';
import 'providers/core_providers.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';

/// Root BUILDORA 60 Customer Mobile widget wired with Riverpod + GoRouter + Material 3 theme.
class BuildoraCustomerApp extends ConsumerStatefulWidget {
  const BuildoraCustomerApp({super.key});

  @override
  ConsumerState<BuildoraCustomerApp> createState() =>
      _BuildoraCustomerAppState();
}

class _BuildoraCustomerAppState extends ConsumerState<BuildoraCustomerApp> {
  bool _notificationsInitialized = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    if (!_notificationsInitialized) {
      _notificationsInitialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(customerPushNotificationServiceProvider).initialize(
              isAuthenticated: ref.read(authFoundationProvider).isAuthenticated,
              onNavigate: (path) {
                router.push(path);
              },
            );
      });
    }

    return MaterialApp.router(
      title: 'BUILDORA 60',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.lightSystemUiOverlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
