import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'providers/auth_provider.dart';
import 'providers/division_provider.dart';
import 'providers/keep_notes_provider.dart';
import 'providers/maintenance_notes_provider.dart';
import 'providers/managed_sites_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/zonal_provider.dart';
import 'screens/auth/auth_wrapper.dart';
import 'screens/auth/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/dashboard/maintenance_notes_screen.dart';
import 'utils/constants.dart';

/// Custom scroll behavior enabling drag-to-scroll across desktop browsers and touch devices.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeProvider = ThemeProvider();
  await themeProvider.loadFromPrefs();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );

  runApp(EngineerScheduleApp(themeProvider: themeProvider));
}

/// Root widget of the Engineer Schedule application.
class EngineerScheduleApp extends StatelessWidget {
  final ThemeProvider? themeProvider;

  const EngineerScheduleApp({super.key, this.themeProvider});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => themeProvider ?? ThemeProvider(),
        ),
        ChangeNotifierProvider(create: (_) => ScheduleProvider()),
        ChangeNotifierProvider(
          create: (_) => ZonalProvider(loadComplaints: false),
        ),
        ChangeNotifierProvider(create: (_) => DivisionProvider()),
        ChangeNotifierProvider(create: (_) => ManagedSitesProvider()),
        ChangeNotifierProvider(create: (_) => MaintenanceNotesProvider()),
        ChangeNotifierProvider(create: (_) => KeepNotesProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          theme: theme.buildThemeData(),
          initialRoute: '/',
          routes: {
            '/': (_) => const AuthWrapper(),
            '/login': (_) => const LoginScreen(),
            '/dashboard': (_) => const DashboardScreen(),
            '/maintenance-notes': (_) => const MaintenanceNotesScreen(),
          },
        ),
      ),
    );
  }
}
