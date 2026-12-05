import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../country_zones.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

/// A round clock face (pink/cyan ring, hour numbers, three hands).
class AnalogClock extends StatelessWidget {
  final DateTime time;
  final double size;
  const AnalogClock({super.key, required this.time, this.size = 160});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _ClockPainter(time)));
}

class _ClockPainter extends CustomPainter {
  final DateTime t;
  _ClockPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    // soft glow + gradient ring
    canvas.drawCircle(
        c,
        r * 0.98,
        Paint()
          ..color = const Color(0xFFFF6BBA).withAlpha(70)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12));
    canvas.drawCircle(
      c,
      r * 0.96,
      Paint()
        ..shader = const SweepGradient(colors: [
          Color(0xFFFF3F9F),
          Color(0xFF8E6BFF),
          Color(0xFF1AAEF5),
          Color(0xFFFF3F9F)
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // face
    canvas.drawCircle(
        c,
        r * 0.88,
        Paint()
          ..shader = const RadialGradient(colors: [
            Colors.white,
            Color(0xFFEFFAFF)
          ]).createShader(Rect.fromCircle(center: c, radius: r)));
    // ticks
    for (var i = 0; i < 60; i++) {
      final a = i * pi / 30 - pi / 2;
      final big = i % 5 == 0;
      final p1 = c + Offset(cos(a), sin(a)) * (r * (big ? 0.72 : 0.78));
      final p2 = c + Offset(cos(a), sin(a)) * (r * 0.83);
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..strokeWidth = big ? r * 0.035 : r * 0.015
            ..strokeCap = StrokeCap.round
            ..color = big ? const Color(0xFFFF3F9F) : const Color(0xFF1AAEF5).withAlpha(160));
    }
    // numbers 12 3 6 9
    for (final n in const [
      12,
      3,
      6,
      9
    ]) {
      final a = (n % 12) * pi / 6 - pi / 2;
      final tp = TextPainter(
        text: TextSpan(text: '$n', style: TextStyle(fontSize: r * 0.2, fontWeight: FontWeight.w900, color: const Color(0xFF1B2340))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c + Offset(cos(a), sin(a)) * (r * 0.58) - Offset(tp.width / 2, tp.height / 2));
    }
    // hands
    void hand(double angle, double len, double w, Color col) {
      final p = c + Offset(cos(angle), sin(angle)) * (r * len);
      canvas.drawLine(
          c,
          p,
          Paint()
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round
            ..color = col);
    }

    final sec = t.second.toDouble(), min = t.minute + sec / 60, hr = (t.hour % 12) + min / 60;
    hand(hr * pi / 6 - pi / 2, 0.42, r * 0.07, const Color(0xFFFF3F9F));
    hand(min * pi / 30 - pi / 2, 0.62, r * 0.05, const Color(0xFF1AAEF5));
    hand(sec * pi / 30 - pi / 2, 0.70, r * 0.02, const Color(0xFF8E6BFF));
    canvas.drawCircle(c, r * 0.06, Paint()..color = const Color(0xFFFF3F9F));
    canvas.drawCircle(c, r * 0.025, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ClockPainter old) => old.t.second != t.second || old.t.minute != t.minute;
}

/// What time is it for [u]? Shows their country's clock and live time.
Future<void> showCountryClock(BuildContext context, AppUser u) => showDialog<void>(context: context, builder: (d) => _ClockDialog(u));

class _ClockDialog extends StatefulWidget {
  final AppUser u;
  const _ClockDialog(this.u);
  @override
  State<_ClockDialog> createState() => _ClockDialogState();
}

class _ClockDialogState extends State<_ClockDialog> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final loc = zoneForCountry(u.nationality);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFFFFF),
            Color(0xFFEFFAFF),
            Color(0xFFFFEAF5)
          ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(color: C.pink.withAlpha(70), blurRadius: 28, offset: const Offset(0, 10))
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: C.cyan.withAlpha(120), width: 1.5)),
              child: Text(u.nationality.isEmpty ? '🌍' : flagFor(u.nationality), style: const TextStyle(fontSize: 26)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("${u.name}'s time", maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w900)),
                Text(u.nationality.isEmpty ? 'Country not set' : u.nationality, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, c: C.sub, w: FontWeight.w800)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          if (loc == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text("We don't have a time zone for this country yet.", textAlign: TextAlign.center, style: ts(13.5, c: C.sub, w: FontWeight.w600)),
            )
          else
            Builder(builder: (_) {
              final t = clock.wallIn(loc);
              final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
              return Column(children: [
                AnalogClock(time: t, size: 200),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFF8AC4),
                      Color(0xFF8E8CFF),
                      Color(0xFF3FD0F0)
                    ]),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(color: C.pink.withAlpha(50), blurRadius: 14, offset: const Offset(0, 5))
                    ],
                  ),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${_two(h12)}:${_two(t.minute)}',
                          style: ts(58, w: FontWeight.w900, c: Colors.white).copyWith(height: 1.0, fontFeatures: const [
                            FontFeature.tabularFigures()
                          ])),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(_two(t.second),
                              style: ts(20, w: FontWeight.w800, c: Colors.white.withAlpha(235)).copyWith(height: 1.0, fontFeatures: const [
                                FontFeature.tabularFigures()
                              ])),
                          const SizedBox(height: 2),
                          Text(t.hour < 12 ? 'AM' : 'PM', style: ts(16, w: FontWeight.w900, c: Colors.white).copyWith(height: 1.0)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text('${_weekdays[t.weekday - 1]} · ${fmtDate(t)}', style: ts(14.5, w: FontWeight.w800, c: Colors.white)),
                  ]),
                ),
              ]);
            }),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: GradBtn('OK', height: 48, fontSize: 16, onTap: () => Navigator.pop(context))),
        ]),
      ),
    );
  }
}
