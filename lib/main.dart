import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app_store.dart';
import 'analytics.dart';
import 'auth_navigation.dart';
import 'auth_service.dart';
import 'dashboard.dart';
import 'firebase_options.dart';
import 'firebase_sync_service.dart';
import 'notification_service.dart';
import 'profile.dart';
import 'route_names.dart';
import 'signup.dart';
import 'theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChronosBootstrap());
}

class ChronosBootstrap extends StatefulWidget {
  const ChronosBootstrap({super.key});

  @override
  State<ChronosBootstrap> createState() => _ChronosBootstrapState();
}

class _ChronosBootstrapState extends State<ChronosBootstrap> {
  Object? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() {
      _error = null;
      _ready = false;
    });
    try {
      await Firebase.initializeApp(
        options: kIsWeb ? ChronosFirebaseOptions.web : null,
      ).timeout(const Duration(seconds: 20));
      await ChronosStore.instance.load().timeout(const Duration(seconds: 20));
      chronosThemeMode.value =
          await ChronosStore.instance.loadThemeMode().timeout(
                const Duration(seconds: 20),
              );
      if (!mounted) return;
      setState(() => _ready = true);
      unawaited(_initializeNotifications());
    } on Exception catch (error, stackTrace) {
      debugPrint('CHRONOS startup failed: $error\n$stackTrace');
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const ChronosApp();

    return MaterialApp(
      title: 'CHRONOS',
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 54,
                    color: Color(0xFF287BFF),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'CHRONOS',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_error == null) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    const Text('Starting your planner…'),
                  ] else ...[
                    const Text(
                      'CHRONOS could not start. Check your connection and '
                      'try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$_error',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _initialize,
                      child: const Text('Retry'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _initializeNotifications() async {
  try {
    await ChronosNotifications.instance.initialize();
    if (!kIsWeb) return;

    await ChronosNotifications.instance.syncManagedNotifications();
    final timerEnd = await ChronosStore.instance.loadTimerEnd();
    if (timerEnd != null && timerEnd.isAfter(DateTime.now())) {
      await ChronosNotifications.instance.scheduleTimer(timerEnd);
    }
  } on Exception catch (error, stackTrace) {
    debugPrint('Notification setup failed: $error\n$stackTrace');
  }
}

class ChronosApp extends StatelessWidget {
  const ChronosApp({
    super.key,
    this.authService,
    this.cloudSync,
  });

  final ChronosAuthService? authService;
  final ChronosCloudSync? cloudSync;

  ChronosAuthService get _authService =>
      authService ?? FirebaseAuthService.instance;
  ChronosCloudSync get _cloudSync => cloudSync ?? FirebaseCloudSync.instance;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: chronosThemeMode,
      builder: (context, currentTheme, child) {
        return MaterialApp(
          title: 'CHRONOS',
          debugShowCheckedModeBanner: false,

          // Theme configuration
          theme: _lightTheme(),
          darkTheme: _darkTheme(),
          themeMode: currentTheme,
          onGenerateRoute: _generateRoute,

          // Initial screen
          home: AuthNavigation(
            authService: _authService,
            cloudSync: _cloudSync,
          ),
        );
      },
    );
  }

  Route<dynamic> _generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case ChronosRoutes.auth:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthNavigation(
            authService: _authService,
            cloudSync: _cloudSync,
          ),
        );
      case ChronosRoutes.signup:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (context) => SignupPage(
            onGoogleSignIn: () => _signInWithGoogle(context),
            onSignIn: () => Navigator.pop(context),
          ),
        );
      case ChronosRoutes.dashboard:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const Dashboard(),
        );
      case ChronosRoutes.profile:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (context) => ProfilePage(
            onLogout: () async {
              await _authService.signOut();
              if (!context.mounted) return;
              Navigator.pushNamedAndRemoveUntil(
                context,
                ChronosRoutes.auth,
                (_) => false,
              );
            },
          ),
        );
      case ChronosRoutes.analytics:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const AnalyticsPage(),
        );
      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Scaffold(
            body: Center(
              child: Text('Unknown route: ${settings.name ?? '(unnamed)'}'),
            ),
          ),
        );
    }
  }

  Future<void> _signInWithGoogle(BuildContext context) async {
    final user = await _authService.signInWithGoogle();
    if (user == null) return;
    await ChronosStore.instance.setAuthenticatedUser(user);
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      ChronosRoutes.dashboard,
      (_) => false,
    );
  }

  // LIGHT THEME

  ThemeData _lightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF287BFF),
        brightness: Brightness.light,
      ).copyWith(
        primary: const Color(0xFF287BFF),
        surface: const Color(0xFFFFFFFF),
      ),
      scaffoldBackgroundColor: const Color(0xFFF5F7FA),
      cardColor: const Color(0xFFFFFFFF),
      dividerColor: const Color(0xFFE5E7EB),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF5F7FA),
        foregroundColor: Color(0xFF171717),
        elevation: 0,
        centerTitle: false,
      ),
    );
  }

  // DARK THEME

  ThemeData _darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF398BFF),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF398BFF),
        surface: const Color(0xFF171717),
      ),
      scaffoldBackgroundColor: const Color(0xFF080808),
      cardColor: const Color(0xFF171717),
      dividerColor: const Color(0xFF303030),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF080808),
        foregroundColor: Color(0xFFFFFFFF),
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
