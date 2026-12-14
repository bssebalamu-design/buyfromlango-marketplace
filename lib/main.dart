import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'providers/app_settings_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/market_provider.dart';
import 'providers/navigation_provider.dart';
import 'screens/auth/google_profile_setup_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'utils/constants.dart';
import 'widgets/app_chrome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.softIvory,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.softIvory,
      systemNavigationBarDividerColor: AppColors.softIvory,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await Supabase.initialize(
    url: AppSupabaseConfig.url,
    publishableKey: AppSupabaseConfig.anonKey,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppSettingsProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(create: (_) => MarketProvider()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
      ],
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Buy From Lango',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.light,
        home: Consumer<AuthProvider>(
          builder: (BuildContext context, AuthProvider auth, Widget? child) =>
              auth.needsPhoneSetup
              ? const GoogleProfileSetupScreen()
              : const SplashScreen(),
        ),
        builder: (context, child) => _AppBackground(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => context.read<AuthProvider>().recordActivity(),
            onPointerMove: (_) => context.read<AuthProvider>().recordActivity(),
            onPointerUp: (_) => context.read<AuthProvider>().recordActivity(),
            child: AppChrome(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

class _AppBackground extends StatelessWidget {
  const _AppBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF08140D),
                  Color(0xFF102418),
                  Color(0xFF183422),
                ],
              )
            : AppColors.backgroundGradient,
      ),
      child: child,
    );
  }
}
