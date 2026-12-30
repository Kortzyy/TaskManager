import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/reminders_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/task_provider.dart';
import 'screens/home_shell.dart';
import 'screens/welcome_screen.dart';
import 'theme/app_theme.dart';
import 'utils/phone.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The pages run on behind the status bar and the navigation bar of the phone.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final tasks = await TaskProvider.load();
  final settings = await SettingsProvider.load();
  final wasOpenedByReminder = await Phone.wasOpenedByReminder();
  runApp(
    // MultiProvider wraps the entire app so every screen shares the same instance of each provider.
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => tasks),
        ChangeNotifierProvider(create: (context) => settings),
        ChangeNotifierProvider(
          create: (context) => RemindersProvider()..check(),
        ),
      ],
      child: MyApp(wasOpenedByReminder: wasOpenedByReminder),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.wasOpenedByReminder = false});

  final bool wasOpenedByReminder;

  @override
  Widget build(BuildContext context) {
    final isLight = context.select<SettingsProvider, bool>((it) => it.isLight);
    return MaterialApp(
      title: 'ToDos',
      debugShowCheckedModeBanner: false,
      theme: isLight ? AppTheme.light : AppTheme.dark,
      // The light comes on when the switch arrives. It changes quickly, because
      // halfway, the text has the same color as the page.
      themeAnimationDuration: const Duration(milliseconds: 400),
      themeAnimationCurve: Curves.easeInOutExpo,
      builder: (context, child) => _PhoneBars(child: child!),
      home: HomeShell(showsNotifications: wasOpenedByReminder),
      // The app opens with the welcome page lying on top of the home screen. A
      // tap on a reminder skips it.
      initialRoute: wasOpenedByReminder ? '/' : WelcomeScreen.routeName,
      onGenerateRoute: (settings) => settings.name == WelcomeScreen.routeName
          ? WelcomeScreen.route()
          : null,
    );
  }
}

// Keeps the icons in the bars of the phone readable on the page behind them.
class _PhoneBars extends StatelessWidget {
  const _PhoneBars({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).brightness;
    final icons = page == Brightness.dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: page,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
      ),
      child: child,
    );
  }
}
