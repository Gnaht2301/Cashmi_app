import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'services/firebase_options.dart';
import 'services/auth_service.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';

import 'models/app_theme.dart';
import 'models/app_config.dart';
import 'models/theme_provider.dart';
import 'models/locale_provider.dart';
import 'models/gold_provider.dart';
import 'models/network_wrapper.dart';

import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/main_screen.dart';

import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runZonedGuarded(() async {
    try {
      print("🔥 Step 0: Intl");
      await initializeDateFormatting('vi', null);
      await initializeDateFormatting('en', null);

      print("🔥 Step 1: Firebase");
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      print("🔥 Step 2: NotificationService");
      await NotificationService.init();
      await NotificationService.scheduleAllReminders();

      print("🔥 Step 3: HomeWidget");
      await HomeWidgetService.init();
      await HomeWidgetService.init();
      await HomeWidgetService.updateWidget();
    } catch (e, stack) {
      print("❌ INIT ERROR: $e");
      print(stack);
    }

    print("🔥 Step 4: runApp");

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ChangeNotifierProvider(create: (_) => GoldProvider()),
          ChangeNotifierProvider(create: (_) => AppConfig()),
        ],
        child: const MyApp(),
      ),
    );
  }, (error, stack) {
    print("❌ GLOBAL ERROR: $error");
    print(stack);
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider  = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cashmi',

      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,

      locale: localeProvider.locale,
      supportedLocales: const [
        Locale('vi'),
        Locale('en'),
      ],

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      builder: (context, child) => NetworkWrapper(child: child!),

      home: const AuthGate(), // ✅ FIX ở đây
    );
  }
}

////////////////////////////////////////////////////////////
/// ✅ AUTH GATE (FIX LỖI BẠN)
////////////////////////////////////////////////////////////
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _splashDone = false;

  void _onSplashComplete() {
    if (mounted) {
      setState(() => _splashDone = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    /// 1. Splash trước
    if (!_splashDone) {
      return SplashScreen(onComplete: _onSplashComplete);
    }

    /// 2. Sau splash → check login realtime
    return StreamBuilder(
      stream: AuthService().authStateChanges,
      builder: (context, snapshot) {
        /// Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF0D0518),
            body: Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
              ),
            ),
          );
        }

        /// Đã login
        if (snapshot.hasData) {
          return Consumer<AppConfig>(
            builder: (_, cfg, __) {
              if (cfg.maintenanceMode) {
                return _MaintenanceScreen(msg: cfg.maintenanceMsg);
              }
              return const MainScreen();
            },
          );
        }

        /// Chưa login
        return const LoginScreen();
      },
    );
  }
}

////////////////////////////////////////////////////////////
/// MAINTENANCE
////////////////////////////////////////////////////////////
class _MaintenanceScreen extends StatelessWidget {
  final String msg;

  const _MaintenanceScreen({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0518),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.warning.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.build_circle_outlined,
                  color: AppTheme.warning,
                  size: 44,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Đang bảo trì',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  color: Colors.white54,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}