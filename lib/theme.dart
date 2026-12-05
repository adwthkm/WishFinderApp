import 'package:material_ui/material_ui.dart';

class C {
  static const cyan = Color(0xFF22C7F2);
  static const cyanDark = Color(0xFF0A9AD1);
  static const pink = Color(0xFFFF5CB0);
  static const pinkDark = Color(0xFFE6198A);
  static const ink = Color(0xFF14204A);
  static const sub = Color(0xFF7480A6);
  static const gold = Color(0xFFFFB300);
  static const green = Color(0xFF2EB872);

  static const pinkGrad = LinearGradient(colors: [
    Color(0xFFFF3F9F),
    Color(0xFFFF7CC6)
  ], begin: Alignment.centerLeft, end: Alignment.centerRight);
  static const cyanGrad = LinearGradient(colors: [
    Color(0xFF1AAEF5),
    Color(0xFF3FE3E8)
  ], begin: Alignment.centerLeft, end: Alignment.centerRight);
  static const goldGrad = LinearGradient(colors: [
    Color(0xFFFFA000),
    Color(0xFFFFCA28)
  ], begin: Alignment.centerLeft, end: Alignment.centerRight);
  static const heroGrad = LinearGradient(colors: [
    Color(0xFFFF5CB0),
    Color(0xFF33D1F0)
  ], begin: Alignment.centerLeft, end: Alignment.centerRight);
  static const bgGrad = LinearGradient(colors: [
    Color(0xFFD3F4FF),
    Color(0xFFF3E7FF),
    Color(0xFFFFDDF0)
  ], begin: Alignment.topLeft, end: Alignment.bottomRight);
}

TextStyle ts(double size, {FontWeight w = FontWeight.w500, Color c = C.ink}) => TextStyle(fontSize: size, fontWeight: w, color: c);

ThemeData buildTheme() {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.cyan, primary: C.cyanDark, secondary: C.pink),
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: C.ink,
      titleTextStyle: ts(20, w: FontWeight.w800),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withAlpha(235),
      border: b(C.cyan.withAlpha(90)),
      enabledBorder: b(C.cyan.withAlpha(90)),
      focusedBorder: b(C.pink, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
  );
}
