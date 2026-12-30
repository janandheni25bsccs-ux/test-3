import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screen.dart';
import 'screens/calendar_shell.dart';
import 'state/auth_controller.dart';
import 'state/calendar_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/app_logo.dart';

/// Root widget. Keeps the app easy to test by accepting already-created
/// controllers (often backed by in-memory storage in tests).
class CalendarCraftApp extends StatelessWidget {
  const CalendarCraftApp({
    super.key,
    required this.controller,
    required this.authController,
  });

  final CalendarController controller;
  final AuthController authController;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CalendarController>.value(value: controller),
        ChangeNotifierProvider<AuthController>.value(value: authController),
      ],
      child: Consumer<CalendarController>(
        builder: (context, controller, _) {
          return MaterialApp(
            title: 'CalendarCraft',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: controller.themeMode,
            scrollBehavior: const _AppScrollBehavior(),
            home: const _RootGate(),
          );
        },
      ),
    );
  }
}

/// Shows the auth experience until a local account is signed in, then swaps
/// to the calendar workspace.
class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final Widget child;
    if (!auth.isLoaded) {
      child = const _AuthLoadingScreen(key: ValueKey('auth-loading'));
    } else if (auth.isAuthenticated) {
      child = const CalendarShell(key: ValueKey('calendar-shell'));
    } else {
      child = const AuthScreen(key: ValueKey('auth-screen'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 52, radius: 16),
            const SizedBox(height: 20),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: colors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets desktop users drag scrollable panels with a mouse as well as a wheel.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
  };
}
