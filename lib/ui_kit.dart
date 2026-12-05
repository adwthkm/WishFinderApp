import 'package:material_ui/material_ui.dart';
import 'theme.dart';
import 'widgets.dart';

/// Back button of every app bar: a gradient ring, white centre, gradient arrow.
class _BackIcon extends StatelessWidget {
  const _BackIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(1.8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [
            Color(0xFFFF6BBA),
            Color(0xFF3FD0F0)
          ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [
            BoxShadow(color: C.pink.withAlpha(60), blurRadius: 10, offset: const Offset(0, 3))
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          alignment: Alignment.center,
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [
              Color(0xFFFF3F9F),
              Color(0xFF1AAEF5)
            ]).createShader(r),
            child: const Icon(Icons.arrow_back_rounded, size: 22, color: Colors.white),
          ),
        ),
      );
}

class _CloseIcon extends StatelessWidget {
  const _CloseIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: C.pink.withAlpha(120), width: 1.4)),
        child: const Icon(Icons.close_rounded, size: 19, color: C.pinkDark),
      );
}

/// The "3 dots" button: use as `PopupMenuButton(icon: const StyledMoreIcon(), …)`.
class StyledMoreIcon extends StatelessWidget {
  const StyledMoreIcon({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(1.8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [
            Color(0xFF3FD0F0),
            Color(0xFFFF6BBA)
          ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(60), blurRadius: 10, offset: const Offset(0, 3))
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          child: const Icon(Icons.more_vert_rounded, size: 21, color: C.cyanDark),
        ),
      );
}

/// Every page opens inside the app's coloured background from the very first
/// frame (no white flash, no waiting for the theme).
class _ThemedTransitions extends PageTransitionsBuilder {
  const _ThemedTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final fade = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return GradientBg(
      child: FadeTransition(
        opacity: fade,
        child: SlideTransition(position: Tween<Offset>(begin: const Offset(0.035, 0), end: Offset.zero).animate(fade), child: child),
      ),
    );
  }
}

/// Loads the logo and the badge pictures once, so no page waits for them.
Future<void> precacheAppAssets(BuildContext context) async {
  const files = [
    'assets/images/logo.png',
    'assets/badges/badge_1.png',
    'assets/badges/badge_2.png',
    'assets/badges/badge_3.png',
    'assets/badges/badge_4.png',
    'assets/badges/badge_5.png',
    'assets/badges/badge_normal.png',
  ];
  for (final f in files) {
    if (!context.mounted) return;
    try {
      await precacheImage(AssetImage(f), context);
    } catch (_) {}
  }
}

/// Wrap your app theme with this: `theme: polishTheme(yourTheme)`.
/// It restyles, for the WHOLE app: page titles, back / close buttons, dialogs
/// and their buttons, the date picker (calendar), pop-up menus, bottom sheets,
/// snack bars and the way every page opens.
ThemeData polishTheme(ThemeData t) => t.copyWith(
      colorScheme: t.colorScheme.copyWith(primary: C.pink, onPrimary: Colors.white),
      appBarTheme: t.appBarTheme.copyWith(
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
          foreground: Paint()
            ..shader = const LinearGradient(colors: [
              Color(0xFFFF3F9F),
              Color(0xFF8E6BFF),
              Color(0xFF1AAEF5)
            ]).createShader(const Rect.fromLTWH(0, 0, 240, 30)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _ThemedTransitions(),
        TargetPlatform.iOS: _ThemedTransitions(),
        TargetPlatform.windows: _ThemedTransitions(),
        TargetPlatform.macOS: _ThemedTransitions(),
        TargetPlatform.linux: _ThemedTransitions(),
        TargetPlatform.fuchsia: _ThemedTransitions(),
      }),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const _BackIcon(),
        closeButtonIconBuilder: (_) => const _CloseIcon(),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: C.pink.withAlpha(70),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: BorderSide(color: C.cyan.withAlpha(60))),
        titleTextStyle: ts(20, w: FontWeight.w900),
        contentTextStyle: ts(14, c: C.sub, w: FontWeight.w600),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: C.pinkDark, textStyle: ts(14, w: FontWeight.w800), shape: const StadiumBorder()),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: C.pink,
          foregroundColor: Colors.white,
          textStyle: ts(14, w: FontWeight.w800),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: C.pink,
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        elevation: 12,
        shadowColor: C.cyan.withAlpha(110),
        surfaceTintColor: Colors.transparent,
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: C.cyan.withAlpha(70))),
        textStyle: ts(14.5, w: FontWeight.w700),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.ink,
        contentTextStyle: ts(14, w: FontWeight.w600, c: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
