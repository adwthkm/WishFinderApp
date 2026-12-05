import 'package:material_ui/material_ui.dart';
import 'theme.dart';
import 'widgets.dart';

/// Give this key to MaterialApp(navigatorKey: appNavKey). Alerts open through
/// it, so they can be shown from anywhere — even after a sheet was closed.
final GlobalKey<NavigatorState> appNavKey = GlobalKey<NavigatorState>();

/// A context that is guaranteed to be inside the app's navigator.
BuildContext _safe(BuildContext fallback) => appNavKey.currentState?.overlay?.context ?? fallback;

/// A themed success pop-up: animated colour tick, a title, a message and an
/// OK button. (The old [emoji] argument is ignored — only the tick is shown.)
Future<void> showDoneAlert(
  BuildContext context, {
  required String title,
  required String message,
  String emoji = '',
  String button = 'OK',
}) =>
    _alert(_safe(context), title: title, message: message, button: button, ok: true);

/// The same pop-up for a problem.
Future<void> showFailAlert(BuildContext context, {required String title, required String message, String button = 'OK'}) => _alert(_safe(context), title: title, message: message, button: button, ok: false);

BoxDecoration _card(Color glow) => BoxDecoration(
      gradient: const LinearGradient(colors: [
        Color(0xFFFFFFFF),
        Color(0xFFF1FAFF)
      ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(color: glow.withAlpha(70), blurRadius: 28, offset: const Offset(0, 10))
      ],
    );

Widget _badge(List<Color> colors, IconData icon) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutBack,
      builder: (c, v, child) => Transform.scale(scale: v.clamp(0.0, 1.2), child: child),
      child: Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [
            BoxShadow(color: colors.first.withAlpha(90), blurRadius: 18)
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 46),
      ),
    );

Future<void> _alert(BuildContext context, {required String title, required String message, required String button, required bool ok}) {
  final colors = ok
      ? const [
          Color(0xFFFF6BBA),
          Color(0xFF3FD0F0)
        ]
      : const [
          Color(0xFFFF8A5B),
          Color(0xFFFF4F7B)
        ];
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withAlpha(110),
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
        decoration: _card(colors.first),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _badge(colors, ok ? Icons.check_rounded : Icons.priority_high_rounded),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: ts(22, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: ts(14, c: C.sub, w: FontWeight.w600)),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: GradBtn(button, height: 48, fontSize: 16, onTap: () => Navigator.of(d).pop())),
        ]),
      ),
    ),
  );
}

/// The app's confirmation box (log out, remove friend, block, report, delete …).
/// Returns true when the person confirms. [danger] makes it a red warning.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool danger = false,
  IconData? icon,
}) async {
  final colors = danger
      ? const [
          Color(0xFFFF8A5B),
          Color(0xFFFF3B5C)
        ]
      : const [
          Color(0xFFFF6BBA),
          Color(0xFF3FD0F0)
        ];
  final res = await showDialog<bool>(
    context: _safe(context),
    barrierColor: Colors.black.withAlpha(110),
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
        decoration: _card(colors.first),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _badge(colors, icon ?? (danger ? Icons.warning_amber_rounded : Icons.help_outline_rounded)),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: ts(21, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: ts(14, c: C.sub, w: FontWeight.w600)),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: C.sub,
                    side: BorderSide(color: C.sub.withAlpha(120), width: 1.5),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.of(d).pop(false),
                  child: Text(cancelLabel, style: ts(15, w: FontWeight.w800, c: C.sub)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GradBtn(confirmLabel, height: 48, fontSize: 15, gradient: LinearGradient(colors: colors), onTap: () => Navigator.of(d).pop(true)),
            ),
          ]),
        ]),
      ),
    ),
  );
  return res ?? false;
}
