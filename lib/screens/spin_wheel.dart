import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../daily_service.dart';
import '../theme.dart';
import '../widgets.dart';

const List<Color> _segColors = [
  Color(0xFFFF3F9F),
  Color(0xFF1AAEF5),
  Color(0xFF8E5CFF),
  Color(0xFFFF8A00),
  Color(0xFF2EC27E),
  Color(0xFFFF5C7A),
  Color(0xFF1AAEF5)
];

Color _colorFor(int i) => kWheelOrder[i] == 1000 ? const Color(0xFFE0A100) : _segColors[i % _segColors.length];

/// The wheel is painted ONCE; turning it only rotates that picture, which keeps the animation smooth.
class _WheelPainter extends CustomPainter {
  const _WheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    // gold ring
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const SweepGradient(colors: [
            Color(0xFFFFE08A),
            Color(0xFFFF9F1A),
            Color(0xFFFFE08A),
            Color(0xFFFF9F1A),
            Color(0xFFFFE08A)
          ]).createShader(rect));
    final inner = r - 18;
    final n = kWheelOrder.length;
    final seg = 2 * pi / n;
    for (var i = 0; i < n; i++) {
      final start = -pi / 2 + i * seg;
      final arc = Rect.fromCircle(center: c, radius: inner);
      canvas.drawArc(arc, start, seg, true, Paint()..color = _colorFor(i));
      // a lighter shade toward the rim
      canvas.drawArc(
          arc,
          start,
          seg,
          true,
          Paint()
            ..shader = RadialGradient(colors: [
              Colors.white.withAlpha(0),
              Colors.white.withAlpha(60)
            ], stops: const [
              0.55,
              1
            ]).createShader(arc));
      canvas.drawArc(
          arc,
          start,
          seg,
          true,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.white);
      // the number, along the radius
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(start + seg / 2);
      final tp = TextPainter(
        text: TextSpan(
            text: '${kWheelOrder[i]}',
            style: TextStyle(fontSize: r * 0.16, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [
              Shadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))
            ])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(inner * 0.40, -tp.height / 2));
      canvas.drawCircle(Offset(inner * 0.86, 0), r * 0.045, Paint()..color = const Color(0xFFFFE08A));
      canvas.restore();
    }
    // bulbs on the ring
    const bulbs = 24;
    for (var k = 0; k < bulbs; k++) {
      final a = k * 2 * pi / bulbs;
      final p = c + Offset(cos(a), sin(a)) * (r - 9);
      canvas.drawCircle(p, 4.2, Paint()..color = k.isEven ? Colors.white : const Color(0xFFFFF3C4));
    }
    // hub
    canvas.drawCircle(c, r * 0.17, Paint()..color = Colors.black.withAlpha(40));
    canvas.drawCircle(
        c,
        r * 0.15,
        Paint()
          ..shader = const RadialGradient(colors: [
            Color(0xFFFFFFFF),
            Color(0xFFFFD36B)
          ]).createShader(Rect.fromCircle(center: c, radius: r * 0.15)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _PointerPainter extends CustomPainter {
  const _PointerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, true);
    canvas.drawPath(path, Paint()..color = const Color(0xFFE5173F));
    canvas.drawCircle(Offset(size.width / 2, size.height * 0.28), size.width * 0.16, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// BONUS SPIN: unlocked once EVERY daily task is done; one spin per day.
class BonusWheelScreen extends StatefulWidget {
  const BonusWheelScreen({super.key});
  @override
  State<BonusWheelScreen> createState() => _BonusWheelScreenState();
}

class _BonusWheelScreenState extends State<BonusWheelScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 6500));
  late final Animation<double> _curve = CurvedAnimation(parent: _ctl, curve: Curves.easeOutQuart);
  double _from = 0, _delta = 0, _angle = 0;
  bool _spinning = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    if (_spinning || !daily.canSpin) return;
    setState(() => _spinning = true);
    final prize = await daily.claimSpin(); // the prize is decided and saved FIRST
    if (!mounted) return;
    if (prize == null) {
      setState(() => _spinning = false);
      toast(context, 'Could not start the spin. Check your connection and try again.');
      return;
    }
    final idx = kWheelOrder.indexOf(prize);
    final seg = 2 * pi / kWheelOrder.length;
    final jitter = (Random().nextDouble() - 0.5) * seg * 0.7; // never exactly on the line
    var target = (-(idx + 0.5) * seg + jitter) % (2 * pi);
    if (target < 0) target += 2 * pi;
    final from = _angle % (2 * pi);
    var delta = 6 * 2 * pi + target - from;
    if (delta < 5 * 2 * pi) delta += 2 * pi;
    _from = _angle;
    _delta = delta;
    HapticFeedback.mediumImpact();
    await _ctl.forward(from: 0);
    _angle = _from + _delta;
    if (!mounted) return;
    setState(() => _spinning = false);
    HapticFeedback.heavyImpact();
    await _showWin(prize);
  }

  Future<void> _showWin(int prize) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (d) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 30),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Colors.white,
                Color(0xFFFFF3D6)
              ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(color: const Color(0xFFFF9F1A).withAlpha(90), blurRadius: 30, offset: const Offset(0, 10))
              ],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('🎉', style: TextStyle(fontSize: 54)),
              Text('You won', style: ts(18, w: FontWeight.w800, c: C.sub)),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const CoinDot(size: 34),
                const SizedBox(width: 8),
                Text('$prize', style: ts(44, w: FontWeight.w900, c: C.pinkDark)),
              ]),
              Text('Coins', style: ts(16, w: FontWeight.w800)),
              const SizedBox(height: 10),
              Text('Your prize is waiting in your Mailbox. Open it and press CLAIM.', textAlign: TextAlign.center, style: ts(13, c: C.sub, w: FontWeight.w600)),
              const SizedBox(height: 18),
              GradBtn('OK', height: 50, fontSize: 18, onTap: () => Navigator.pop(d)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bonus Spin')),
        body: ListenableBuilder(
          listenable: daily,
          builder: (context, _) {
            final size = min(MediaQuery.of(context).size.width - 28, 400.0);
            final can = daily.canSpin;
            final spun = daily.spunToday;
            final String status = spun ? 'You already spun today. Come back tomorrow!' : (can ? 'You unlocked today\'s spin! Good luck 🍀' : 'Finish all your daily tasks to unlock the spin.');
            return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              Center(child: Text('Bonus Spin 🎡', style: ts(26, w: FontWeight.w900, c: C.pinkDark))),
              const SizedBox(height: 4),
              Center(child: Text(status, textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: spun || !can ? C.sub : C.green))),
              const SizedBox(height: 18),
              Center(
                child: SizedBox(
                  width: size,
                  height: size + 26,
                  child: Stack(alignment: Alignment.topCenter, children: [
                    Positioned(
                      top: 26,
                      child: Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                          BoxShadow(color: const Color(0xFFFF9F1A).withAlpha(can ? 110 : 40), blurRadius: 36, spreadRadius: 2)
                        ]),
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _curve,
                            child: CustomPaint(size: Size(size, size), painter: const _WheelPainter()),
                            builder: (_, child) => Transform.rotate(angle: _from + _delta * _curve.value, child: child),
                          ),
                        ),
                      ),
                    ),
                    // the spin button in the middle
                    Positioned(
                      top: 26 + size / 2 - 34,
                      child: GestureDetector(
                        onTap: can && !_spinning ? _spin : null,
                        child: Container(
                          width: 68,
                          height: 68,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: can && !_spinning
                                ? C.pinkGrad
                                : const LinearGradient(colors: [
                                    Color(0xFFB8C0D8),
                                    Color(0xFF9AA5C4)
                                  ]),
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withAlpha(50), blurRadius: 10, offset: const Offset(0, 4))
                            ],
                          ),
                          child: Text('SPIN', style: ts(15, w: FontWeight.w900, c: Colors.white)),
                        ),
                      ),
                    ),
                    const Positioned(top: 0, child: SizedBox(width: 38, height: 44, child: CustomPaint(painter: _PointerPainter()))),
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              GradBtn(_spinning ? 'SPINNING…' : (spun ? 'SPIN TODAY' : 'SPIN THE WHEEL'), icon: Icons.casino_rounded, height: 56, fontSize: 18, onTap: can && !_spinning ? _spin : null),
              const SizedBox(height: 18),
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your chances', style: ts(16, w: FontWeight.w900)),
                  const SizedBox(height: 8),
                  for (final e in kSpinChances.entries.toList().reversed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        const CoinDot(size: 16),
                        const SizedBox(width: 6),
                        SizedBox(width: 56, child: Text('${e.key}', style: ts(14, w: FontWeight.w900))),
                        Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: e.value / 25, minHeight: 8, color: C.pink, backgroundColor: C.pink.withAlpha(30)))),
                        const SizedBox(width: 8),
                        SizedBox(width: 38, child: Text('${e.value}%', textAlign: TextAlign.right, style: ts(13, w: FontWeight.w800, c: C.sub))),
                      ]),
                    ),
                ]),
              ),
            ]);
          },
        ),
      );
}
