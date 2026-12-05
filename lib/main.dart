import 'dart:async';
import 'dart:ui';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'error_reporter.dart';
import 'firebase_options.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'screens/splash.dart';
import 'screens/welcome_tour.dart';
import 'services.dart';
import 'store.dart';
import 'theme.dart';
import 'ui_kit.dart';
import 'widgets.dart';

/// Full screen on every page: the status bar (time, battery) and the navigation bar (3 buttons)
/// are hidden. A small swipe from the top or the bottom edge shows them for a moment.
Future<void> hideSystemBars() async {
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    ));
  } catch (e) {
    debugPrint('system ui mode: $e'); // not essential
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _start();
}

/// Starts the app. Every step has its own safety net, so the screen can never stay black:
/// when something essential fails, the error is shown on screen with a RETRY button.
Future<void> _start() async {
  String? fatal;

  await hideSystemBars();

  try {
    tzdata.initializeTimeZones(); // time zones of every country
  } catch (e) {
    debugPrint('time zones: $e'); // not essential for the first screen
  }

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform).timeout(const Duration(seconds: 20));
    }
  } catch (e, s) {
    fatal = 'Firebase could not start.\n\n$e\n\n${s.toString().split('\n').take(6).join('\n')}';
  }

  if (fatal == null) {
    // App Check is a helper: if it fails, the app still opens (until you switch enforcement on in the console)
    try {
      if (!kIsWeb) {
        await FirebaseAppCheck.instance.activate(
          androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
        );
      }
    } catch (e) {
      debugPrint('app check could not start: $e');
    }
    // Crashlytics is only a helper: if it fails, the app still opens.
    try {
      await initCrashReporting().timeout(const Duration(seconds: 10));
    } catch (e, s) {
      debugPrint('crash reporting could not start: $e\n$s');
    }

    // Every error is reported (Crashlytics on phones) — nothing disappears silently.
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      if (!kIsWeb) {
        try {
          FirebaseCrashlytics.instance.recordFlutterFatalError(details);
        } catch (_) {}
      }
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      try {
        reportError(error, stack, where: 'uncaught', fatal: true);
      } catch (_) {}
      return true; // keep the app running
    };
    // In the installed app a widget error shows a calm message, not a red/grey box.
    if (kReleaseMode) {
      ErrorWidget.builder = (details) => const Material(
            color: Colors.transparent,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('Something went wrong here.\nPlease go back and try again.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A94A6), fontWeight: FontWeight.w600)),
              ),
            ),
          );
    }
  }

  runApp(fatal == null ? const WishFinderApp() : StartupErrorApp(message: fatal));
}

/// Shown instead of a black screen when the app could not start.
class StartupErrorApp extends StatelessWidget {
  final String message;
  const StartupErrorApp({super.key, required this.message});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 16),
                const Text('WISH FINDER could not start', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFD6478F))),
                const SizedBox(height: 8),
                const Text('Check your internet connection and press RETRY. If it keeps happening, send this text to the developer:', style: TextStyle(fontSize: 14, color: Color(0xFF444B5A))),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF0F0), borderRadius: BorderRadius.circular(14)),
                    child: SingleChildScrollView(child: SelectableText(message, style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A1F1F)))),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF3F9F)),
                    onPressed: _start,
                    child: const Text('RETRY', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class WishFinderApp extends StatefulWidget {
  const WishFinderApp({super.key});
  @override
  State<WishFinderApp> createState() => _WishFinderAppState();
}

class _WishFinderAppState extends State<WishFinderApp> with WidgetsBindingObserver {
  bool ready = false;
  Timer? _barsTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _barsTimer?.cancel();
    super.dispose();
  }

  /// Back from the background: hide the system bars again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) hideSystemBars();
  }

  /// The keyboard opening or closing can bring the bars back: hide them again a moment later.
  @override
  void didChangeMetrics() {
    _barsTimer?.cancel();
    _barsTimer = Timer(const Duration(milliseconds: 350), hideSystemBars);
  }

  /// Shows the splash screen while the app checks who is logged in — and for
  /// [kSplashMs] at least. The check has a time limit: if the network is slow,
  /// the login screen opens anyway (the check keeps running and the app follows by itself).
  Future<void> _boot() async {
    try {
      await Future.wait([
        store.init().timeout(const Duration(seconds: 25)),
        Future<void>.delayed(const Duration(milliseconds: kSplashMs)),
      ]);
    } catch (e, s) {
      try {
        reportError(e, s, where: 'start-up'); // we still continue — the login screen shows
      } catch (_) {}
    }
    try {
      startServices(); // Mailbox, Daily Tasks, Game Rewards, Devices and Audio follow login / logout
    } catch (e, s) {
      try {
        reportError(e, s, where: 'start services');
      } catch (_) {}
    }
    if (mounted) setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WISH FINDER',
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavKey,
      // 👇 ADDED 'as ThemeData' HERE TO FIX THE ERROR 👇
      theme: polishTheme(buildTheme()),
      builder: (context, child) => GradientBg(child: child!),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        switchInCurve: Curves.easeInOut,
        child: !ready
            ? const SplashScreen(key: ValueKey('splash'))
            : ListenableBuilder(
                key: const ValueKey('app'),
                listenable: store,
                builder: (context, _) => store.user == null ? const LoginScreen() : const TourHost(child: Shell()),
              ), // ListenableBuilder
      ), // AnimatedSwitcher
    ); // MaterialApp
  }
}
