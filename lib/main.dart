import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/login_screen.dart';
import 'screens/athlete_dashboard_screen.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/push_service.dart';
import 'services/timer_manager.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (error) {
    debugPrint('Background push handler not registered. $error');
  }
  runApp(const AthleteApp());
}

class AthleteApp extends StatelessWidget {
  const AthleteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'OB Athlete',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF0866E7),
            brightness: Brightness.light,
          ).copyWith(secondary: const Color(0xFF00BCD4)),
          scaffoldBackgroundColor: const Color(0xFFF4F8FC),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Color(0xFF071B32),
            elevation: 0,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF168BFF),
            brightness: Brightness.dark,
          ).copyWith(secondary: const Color(0xFF00D5F2)),
          scaffoldBackgroundColor: const Color(0xFF071522),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF0A1D2D),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          useMaterial3: true,
        ),
        themeMode: ThemeMode.system,
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        switch (auth.state) {
          case AuthState.checking:
            return const _SplashScreen();
          case AuthState.authenticated:
            return AthleteDashboardScreen(
              onLogout: () => context.read<AuthProvider>().logout(),
            );
          case AuthState.unauthenticated:
            return LoginScreen(
              onLoginSuccess: () => context.read<AuthProvider>().checkAuth(),
            );
        }
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/ob_logo.png', height: 160),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class AuthProvider extends ChangeNotifier with WidgetsBindingObserver {
  final AuthService _authService;
  final ApiService _apiService;

  AuthState state = AuthState.checking;
  bool isAthlete = false;

  AuthProvider({AuthService? authService, ApiService? apiService})
      : _authService = authService ?? AuthService(),
        _apiService = apiService ?? ApiService() {
    WidgetsBinding.instance.addObserver(this);
    AuthService.sessionExpired.addListener(_onSessionExpired);
    checkAuth();
  }

  Future<void> checkAuth() async {
    final loggedIn = await _authService.isLoggedIn();
    final user = await _authService.getUser();
    isAthlete = user?['role'] == 'athlete';

    state = loggedIn && isAthlete
        ? AuthState.authenticated
        : AuthState.unauthenticated;
    notifyListeners();
  }

  Future<void> refreshSession() async {
    if (state != AuthState.authenticated) {
      return;
    }

    final result = await _apiService.getCurrentAthlete();
    if (result.statusCode == 401) {
      await logout();
    }
  }

  Future<void> logout() async {
    await _apiService.logout();
    TimerManager.instance.clearAll();
    state = AuthState.unauthenticated;
    isAthlete = false;
    notifyListeners();
  }

  void _onSessionExpired() {
    if (state == AuthState.authenticated) {
      TimerManager.instance.clearAll();
      state = AuthState.unauthenticated;
      isAthlete = false;
      notifyListeners();
      appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AuthService.sessionExpired.removeListener(_onSessionExpired);
    super.dispose();
  }
}

enum AuthState { checking, authenticated, unauthenticated }
