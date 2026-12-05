import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../mailbox_service.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Bump this to fire a burst of confetti from anywhere.
final ValueNotifier<int> confettiBurst = ValueNotifier<int>(0);

const List<Color> _party = [
  Color(0xFFFF3F9F),
  Color(0xFF1AAEF5),
  Color(0xFF3FE3E8),
  Color(0xFFFFD84D),
  Color(0xFFFF8AC8),
  Color(0xFF8E7CFF),
  Color(0xFFFFFFFF),
];

class _Bit {
  final double x, speed, sway, phase, size, spin;
  final Color color;
  final int shape;
  _Bit(Random r)
      : x = r.nextDouble(),
        speed = 0.55 + r.nextDouble() * 0.7,
        sway = 0.01 + r.nextDouble() * 0.04,
        phase = r.nextDouble() * 6.28,
        size = 5 + r.nextDouble() * 6,
        spin = 2 + r.nextDouble() * 6,
        color = _party[r.nextInt(_party.length)],
        shape = r.nextInt(3);
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;
  _ConfettiPainter(this.bits, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bits) {
      final y = (-0.08 + t * b.speed * 1.25) * size.height;
      if (y > size.height + 10) continue;
      final x = (b.x + sin(t * 9 + b.phase) * b.sway) * size.width;
      final paint = Paint()..color = b.color.withAlpha(((1 - t * 0.6).clamp(0.0, 1.0) * 255).toInt());
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * b.spin + b.phase);
      if (b.shape == 0) {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * 0.5), paint);
      } else if (b.shape == 1) {
        canvas.drawCircle(Offset.zero, b.size * 0.38, paint);
      } else {
        final p = Path()
          ..moveTo(0, -b.size * 0.5)
          ..lineTo(b.size * 0.45, b.size * 0.4)
          ..lineTo(-b.size * 0.45, b.size * 0.4)
          ..close();
        canvas.drawPath(p, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t || old.bits != bits;
}

/// Falling confetti. Plays once when it appears and again on every
/// [confettiBurst] bump.
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({super.key});
  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final _r = Random();
  List<_Bit> _bits = [];

  void _fire() {
    _bits = [
      for (var i = 0; i < 110; i++) _Bit(_r)
    ];
    _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _fire();
    confettiBurst.addListener(_fire);
  }

  @override
  void dispose() {
    confettiBurst.removeListener(_fire);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_bits, _c.value), size: Size.infinite),
        ),
      );
}

class _BalloonPainter extends CustomPainter {
  final double t;
  _BalloonPainter(this.t);
  static const _cols = [
    Color(0xFFFF3F9F),
    Color(0xFF1AAEF5),
    Color(0xFFFFD84D),
    Color(0xFF8E7CFF),
    Color(0xFFFF8AC8),
    Color(0xFF3FE3E8),
    Color(0xFFFF6F61)
  ];
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _cols.length; i++) {
      final lane = (i + 0.5) / _cols.length;
      final speed = 0.7 + (i % 3) * 0.22;
      final p = ((t * speed + i * 0.17) % 1.0);
      final y = size.height * (1.12 - p * 1.3);
      final x = size.width * lane + sin(t * 6.28 * 2 + i) * 14;
      final w = 30.0 + (i % 3) * 5, h = w * 1.25;
      final col = _cols[i];
      canvas.drawLine(
          Offset(x, y + h / 2),
          Offset(x + sin(t * 12 + i) * 6, y + h / 2 + 46),
          Paint()
            ..color = Colors.black.withAlpha(60)
            ..strokeWidth = 1.2);
      final body = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
      canvas.drawOval(body, Paint()..color = col.withAlpha(215));
      canvas.drawOval(Rect.fromCenter(center: Offset(x - w * 0.18, y - h * 0.2), width: w * 0.22, height: h * 0.26), Paint()..color = Colors.white.withAlpha(120));
      final knot = Path()
        ..moveTo(x, y + h / 2 - 1)
        ..lineTo(x - 4, y + h / 2 + 6)
        ..lineTo(x + 4, y + h / 2 + 6)
        ..close();
      canvas.drawPath(knot, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(covariant _BalloonPainter old) => old.t != t;
}

/// Balloons floating up the screen, over and over.
class BalloonsOverlay extends StatefulWidget {
  const BalloonsOverlay({super.key});
  @override
  State<BalloonsOverlay> createState() => _BalloonsOverlayState();
}

class _BalloonsOverlayState extends State<BalloonsOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _BalloonPainter(_c.value), size: Size.infinite),
        ),
      );
}

/// Wraps a page with balloons + confetti when [active] (their birthday).
class BirthdayFx extends StatelessWidget {
  final bool active;
  final Widget child;
  const BirthdayFx({super.key, required this.active, required this.child});
  @override
  Widget build(BuildContext context) => !active
      ? child
      : Stack(children: [
          child,
          const Positioned.fill(child: BalloonsOverlay()),
          const Positioned.fill(child: ConfettiOverlay()),
        ]);
}

// ---------------------------------------------------------------------------
// Playable birthday cake: tap a candle, or blow them all out
// ---------------------------------------------------------------------------
class BirthdayCakeCard extends StatefulWidget {
  final AppUser u;
  const BirthdayCakeCard(this.u, {super.key});
  @override
  State<BirthdayCakeCard> createState() => _BirthdayCakeCardState();
}

class _BirthdayCakeCardState extends State<BirthdayCakeCard> {
  static const int n = 5;
  final List<bool> lit = List<bool>.filled(n, true);
  bool blowing = false;

  bool get allOut => lit.every((l) => !l);

  void _check() {
    if (allOut) confettiBurst.value++;
  }

  void _toggle(int i) {
    if (blowing) return;
    setState(() => lit[i] = !lit[i]);
    _check();
  }

  Future<void> _blowAll() async {
    if (blowing || allOut) return;
    setState(() => blowing = true);
    for (var i = 0; i < n; i++) {
      await Future.delayed(const Duration(milliseconds: 170));
      if (!mounted) return;
      setState(() => lit[i] = false);
    }
    if (!mounted) return;
    setState(() => blowing = false);
    _check();
  }

  Widget _candle(int i) {
    const cols = [
      Color(0xFFFF3F9F),
      Color(0xFF1AAEF5),
      Color(0xFFFFD84D),
      Color(0xFF8E7CFF),
      Color(0xFF3FE3E8)
    ];
    return GestureDetector(
      onTap: () => _toggle(i),
      child: SizedBox(
        width: 34,
        height: 74,
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          SizedBox(
            height: 30,
            child: Stack(alignment: Alignment.bottomCenter, children: [
              AnimatedOpacity(
                opacity: lit[i] ? 0 : 0.55,
                duration: const Duration(milliseconds: 500),
                child: const Icon(Icons.cloud, size: 20, color: Colors.grey),
              ),
              AnimatedScale(
                scale: lit[i] ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: const Icon(Icons.local_fire_department_rounded, size: 28, color: Color(0xFFFF9A1F)),
              ),
            ]),
          ),
          Container(
            width: 9,
            height: 34,
            decoration: BoxDecoration(
              color: cols[i],
              borderRadius: BorderRadius.circular(3),
              gradient: LinearGradient(colors: [
                cols[i],
                Colors.white.withAlpha(200),
                cols[i]
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final done = allOut;
    return GlassCard(
      gradient: const LinearGradient(colors: [
        Color(0xFFFFE6F3),
        Color(0xFFDDF6FF)
      ], begin: Alignment.topLeft, end: Alignment.bottomRight),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(children: [
        Text(done ? '✨ Make a wish, ${widget.u.name}! ✨' : '🎂 Blow out the candles!', style: ts(18, w: FontWeight.w900, c: C.pinkDark)),
        const SizedBox(height: 2),
        Text(done ? 'Happy Birthday! May every wish come true 💖' : 'Tap a candle, or blow them all out.', style: ts(12, c: C.sub, w: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < n; i++) _candle(i)
        ]),
        Container(
          width: 190,
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFFFF8AC8),
              Color(0xFFFF3F9F)
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            border: const Border(top: BorderSide(color: Colors.white, width: 7)),
          ),
          child: const Center(child: Text('❤️  ❤️  ❤️', style: TextStyle(fontSize: 14))),
        ),
        Container(
          width: 250,
          height: 66,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFF5FD8F7),
              Color(0xFF1AAEF5)
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(8),
            border: const Border(top: BorderSide(color: Colors.white, width: 8)),
          ),
          child: Center(child: Text('HAPPY BIRTHDAY', style: ts(15, w: FontWeight.w900, c: Colors.white).copyWith(letterSpacing: 2))),
        ),
        Container(
          width: 290,
          height: 12,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(60), blurRadius: 8, offset: const Offset(0, 3)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: GradBtn(done ? 'RELIGHT 🕯️' : (blowing ? 'BLOWING…' : 'BLOW OUT 💨'),
                height: 42,
                fontSize: 14,
                gradient: done ? C.cyanGrad : C.pinkGrad,
                onTap: blowing
                    ? null
                    : () {
                        if (done) {
                          setState(() {
                            for (var i = 0; i < n; i++) {
                              lit[i] = true;
                            }
                          });
                        } else {
                          _blowAll();
                        }
                      }),
          ),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Birthday gift: shown once, when the user opens the app on their birthday
// ---------------------------------------------------------------------------
const int kBirthdayGiftCoins = 1000;

/// The Mailbox letter of this year's gift (one fixed id → once per year).
String _giftId(AppUser me) => 'birthday_${me.authUid}_${clock.now.year}';

class BirthdayGiftHost extends StatefulWidget {
  final Widget child;
  const BirthdayGiftHost({super.key, required this.child});
  @override
  State<BirthdayGiftHost> createState() => _BirthdayGiftHostState();
}

class _BirthdayGiftHostState extends State<BirthdayGiftHost> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (_checked || !mounted || store.user == null) return;
    _checked = true;
    final me = store.me;
    if (!store.isBirthdayToday(me)) return; // by the player's own country date
    try {
      if (!await clock.ensure()) return;
      final d = await FirebaseFirestore.instance.collection('mailbox').doc(_giftId(me)).get();
      if (d.exists || !mounted) return; // already received this year
    } catch (e, s) {
      reportError(e, s, where: 'birthday gift check');
      return;
    }
    if (!mounted) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Birthday gift',
      barrierColor: Colors.black.withAlpha(150),
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (c, a, b) => const _BirthdayGiftDialog(),
      transitionBuilder: (c, a, b, w) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: w),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _BirthdayGiftDialog extends StatefulWidget {
  const _BirthdayGiftDialog();
  @override
  State<_BirthdayGiftDialog> createState() => _BirthdayGiftDialogState();
}

class _BirthdayGiftDialogState extends State<_BirthdayGiftDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  bool opened = false, busy = false;

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _open() {
    setState(() => opened = true);
    _bounce.stop();
    confettiBurst.value++;
  }

  /// The gift is a Mailbox letter with a fixed id, claimed right away.
  Future<void> _collect() async {
    setState(() => busy = true);
    final me = store.me;
    final id = _giftId(me);
    var got = 0;
    var failed = false;
    try {
      final ok = await mailbox.grant(
        id: id,
        type: 'birthday',
        title: 'Your birthday gift 🎁',
        message: 'Happy Birthday, ${me.name}! Here is your gift of $kBirthdayGiftCoins Coins.',
        coins: kBirthdayGiftCoins,
        refKey: '${clock.now.year}',
      );
      if (!ok) {
        failed = true;
      } else {
        got = await mailbox.claim(MailItem(id: id, type: 'birthday', title: '', message: '', from: 'system', coins: kBirthdayGiftCoins, claimed: false, hidden: false, time: clock.now));
      }
    } catch (e, s) {
      reportError(e, s, where: 'birthday gift');
      failed = true;
    }
    if (!mounted) return;
    if (failed) {
      setState(() => busy = false);
      toast(context, 'Could not collect the gift. Please try again.');
      return;
    }
    final m = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    snack(m, got > 0 ? '+$kBirthdayGiftCoins Coins added to your account 🎁' : 'You already collected this year\'s gift.');
  }

  Widget _box() => AnimatedBuilder(
        animation: _bounce,
        builder: (_, __) => Transform.translate(
          offset: Offset(0, -10 * _bounce.value),
          child: SizedBox(
            width: 210,
            height: 200,
            child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
              Container(
                width: 190,
                height: 130,
                decoration: BoxDecoration(
                  gradient: C.pinkGrad,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(color: C.pink.withAlpha(120), blurRadius: 24, offset: const Offset(0, 10))
                  ],
                ),
              ),
              Container(width: 36, height: 130, color: Colors.white.withAlpha(235)),
              Positioned(
                top: 16,
                child: Container(
                  width: 210,
                  height: 56,
                  decoration: BoxDecoration(gradient: C.cyanGrad, borderRadius: BorderRadius.circular(16)),
                  child: Center(child: Container(width: 36, height: 56, color: Colors.white.withAlpha(235))),
                ),
              ),
              const Positioned(top: -12, child: Text('🎀', style: TextStyle(fontSize: 54))),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    return Material(
      color: Colors.transparent,
      child: Stack(children: [
        if (opened) const Positioned.fill(child: ConfettiOverlay()),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 380),
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [
                  Colors.white,
                  Color(0xFFFFEAF5),
                  Color(0xFFE2F7FF)
                ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(color: C.pink.withAlpha(90), blurRadius: 30)
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (!opened) ...[
                  Text('🎉 A gift for you! 🎉', style: ts(22, w: FontWeight.w900, c: C.pinkDark)),
                  const SizedBox(height: 4),
                  Text("It's your birthday, ${me.name}!", style: ts(14, c: C.sub, w: FontWeight.w700)),
                  const SizedBox(height: 22),
                  GestureDetector(onTap: _open, child: _box()),
                  const SizedBox(height: 14),
                  GradBtn('TAP TO OPEN 🎁', height: 50, fontSize: 16, onTap: _open),
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Later', style: ts(13, c: C.sub))),
                ] else ...[
                  const Text('🎂', style: TextStyle(fontSize: 54)),
                  ShaderMask(
                    shaderCallback: (r) => C.heroGrad.createShader(r),
                    child: Text('HAPPY BIRTHDAY!', textAlign: TextAlign.center, style: ts(30, w: FontWeight.w900, c: Colors.white)),
                  ),
                  Text(me.name, style: ts(20, w: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Text(
                    'Wishing you a day filled with joy, love and wonderful surprises. May all your wishes come true! 💖',
                    textAlign: TextAlign.center,
                    style: ts(14, c: C.sub, w: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [
                        Color(0xFFFFF3C4),
                        Color(0xFFFFE08A)
                      ]),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFFFFC107).withAlpha(90), blurRadius: 16)
                      ],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const CoinDot(size: 40),
                      const SizedBox(width: 12),
                      Text('+$kBirthdayGiftCoins', style: ts(34, w: FontWeight.w900, c: const Color(0xFF8A5A00))),
                      const SizedBox(width: 6),
                      Text('Coins', style: ts(16, w: FontWeight.w800, c: const Color(0xFF8A5A00))),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: GradBtn(busy ? 'COLLECTING…' : 'COLLECT $kBirthdayGiftCoins COINS', icon: Icons.card_giftcard, height: 52, fontSize: 16, onTap: busy ? null : _collect),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
