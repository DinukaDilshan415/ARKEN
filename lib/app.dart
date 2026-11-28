import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/security/auto_lock.dart';
import 'core/theme/arken_theme.dart';
import 'core/theme/theme_mode_controller.dart';

class ArkenApp extends ConsumerWidget {
  const ArkenApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'ARKEN',
      debugShowCheckedModeBanner: false,
      theme: ref.watch(lightThemeProvider),
      darkTheme: ref.watch(darkThemeProvider),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(appRouterProvider),
      // Above the navigator, so every route and dialog counts as activity.
      builder: (context, child) {
        // Status/navigation bar icons must contrast with the page: no
        // screen has an AppBar to set this per route.
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: AutoLockScope(child: child!),
        );
      },
    );
  }
}
