import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../brand_switcher.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'branding.dart';

/// How long the splash screen stays, in milliseconds.
const int kSplashMs = 6400;

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _main = AnimationController(vsync: this, duration: const Duration(milliseconds: kSplashMs))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();
  bool _pre = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pre) {
      _pre = true;
      precacheAppAssets(context);
      precacheImage(const AssetImage(kAppIconAsset), context, onError: (e, s) {});
      precacheImage(const AssetImage(kLogoAsset), context, onError: (e, s) {});
    }
  }

  @override
  void dispose() {
    _main.dispose();
    _loop.dispose();
    super.dispose();
  }

  /// A glowing gradient bar with a moving shine and a travelling spark,
  /// and a row of pulsing hearts below it. No text.
  Widget _loader(double progress, double a, double shimmer) {
    const w = 250.0;
    final p = progress.clamp(0.02, 1.0);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: w,
        height: 22,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
          // track
          Container(
            width: w,
            height: 12,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(200),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: [
                BoxShadow(color: C.cyan.withAlpha(60), blurRadius: 10)
              ],
            ),
          ),
          // fill with a gliding shine
          SizedBox(
            width: w * p,
            height: 12,
            child: ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(-2 + 4 * shimmer, 0),
                end: Alignment(-1 + 4 * shimmer, 0),
                colors: [
                  Colors.white.withAlpha(0),
                  Colors.white.withAlpha(190),
                  Colors.white.withAlpha(0)
                ],
              ).createShader(r),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(colors: [
                    Color(0xFF2FD3F5),
                    Color(0xFFA58BFF),
                    Color(0xFFFF3F9F)
                  ]),
                  boxShadow: [
                    BoxShadow(color: C.pink.withAlpha(110), blurRadius: 12)
                  ],
                ),
              ),
            ),
          ),
          // the spark at the end of the bar
          Positioned(
            left: w * p - 11,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Colors.white,
                  const Color(0xFFFF8AC8).withAlpha(200),
                  const Color(0xFFFF3F9F).withAlpha(0)
                ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Builder(builder: (_) {
              final pulse = max(0.0, sin(a * 5 - i * 0.9));
              final colors = [
                const Color(0xFFFF3F9F),
                const Color(0xFFA58BFF),
                const Color(0xFF1AAEF5),
                const Color(0xFFA58BFF),
                const Color(0xFFFF3F9F)
              ];
              return Icon(Icons.favorite_rounded, size: 13 + 8 * pulse, color: colors[i].withAlpha((110 + 145 * pulse).round()));
            }),
          ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final boxH = size.height * 0.46;
    final iconSize = min(min(size.width * 0.84, 400.0), boxH);
    final logoH = min(min(size.width * 0.96, 460.0) * 701 / 900, boxH);
    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([
          _main,
          _loop
        ]),
        builder: (context, _) {
          final t = _main.value;
          final l = _loop.value;
          final a = l * 2 * pi;
          double ramp(double x, double y) => ((t - x) / (y - x)).clamp(0.0, 1.0);
          double ease(double v) => Curves.easeInOut.transform(v);
          // 1) the icon comes first, zooming slowly, then fades out
          final iconOp = ease(ramp(0.0, 0.10)) * (1 - ease(ramp(0.46, 0.55)));
          final iconScale = 0.88 + 0.22 * ease(ramp(0.0, 0.56));
          // 2) then the word logo fades in and zooms slowly too
          final logoOp = ease(ramp(0.56, 0.68));
          final logoScale = 0.88 + 0.22 * ease(ramp(0.56, 1.0));
          final progress = Curves.easeInOutCubic.transform(t);
          return Stack(fit: StackFit.expand, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(cos(a * 0.5), sin(a * 0.5)),
                  end: Alignment(-cos(a * 0.5), -sin(a * 0.5)),
                  colors: const [
                    Color(0xFF8FE3FF),
                    Color(0xFFEAF9FF),
                    Color(0xFFFFE6F3),
                    Color(0xFFFF9ACB)
                  ],
                  stops: const [
                    0.0,
                    0.42,
                    0.62,
                    1.0
                  ],
                ),
              ),
            ),
            Positioned.fill(child: CustomPaint(painter: _BeamPainter(a))),
            Positioned.fill(child: CustomPaint(painter: _SparklePainter(l))),
            SafeArea(
              child: Column(children: [
                const Spacer(flex: 5),
                SizedBox(
                  width: size.width,
                  height: boxH,
                  child: Stack(alignment: Alignment.center, children: [
                    if (iconOp > 0.01)
                      Opacity(
                        opacity: iconOp,
                        child: Transform.scale(
                          scale: iconScale,
                          child: Image.asset(
                            kAppIconAsset,
                            width: iconSize,
                            height: iconSize,
                            fit: BoxFit.contain,
                            errorBuilder: (c, e, s) => Icon(Icons.favorite_rounded, size: iconSize * 0.7, color: C.pink),
                          ),
                        ),
                      ),
                    if (logoOp > 0.01)
                      Opacity(
                        opacity: logoOp,
                        child: Transform.scale(scale: logoScale, child: AppLogo(height: logoH)),
                      ),
                  ]),
                ),
                const Spacer(flex: 3),
                _loader(progress, a, (l * 5) % 1.0),
                const SizedBox(height: 48),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// Wide, soft diagonal beams that drift slowly.
class _BeamPainter extends CustomPainter {
  final double a;
  _BeamPainter(this.a);
  @override
  void paint(Canvas canvas, Size s) {
    const cols = [
      Color(0xFF3FD0F0),
      Color(0xFFFF6BBA),
      Color(0xFFA58BFF)
    ];
    for (var i = 0; i < 3; i++) {
      final x = s.width * (0.10 + 0.40 * i) + sin(a + i * 2.1) * 60;
      canvas.save();
      canvas.translate(x, s.height / 2);
      canvas.rotate(-0.45);
      final rect = Rect.fromCenter(center: Offset.zero, width: 130.0 + i * 40, height: s.height * 1.7);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              cols[i].withAlpha(0),
              cols[i].withAlpha(70),
              cols[i].withAlpha(0)
            ],
          ).createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BeamPainter old) => old.a != a;
}

/// Four-point stars that fade in and out.
class _SparklePainter extends CustomPainter {
  final double t;
  _SparklePainter(this.t);
  static const _pts = [
    Offset(.12, .16),
    Offset(.86, .13),
    Offset(.20, .40),
    Offset(.92, .36),
    Offset(.07, .64),
    Offset(.80, .68),
    Offset(.30, .85),
    Offset(.64, .90),
    Offset(.50, .08),
    Offset(.95, .80),
  ];
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < _pts.length; i++) {
      final ph = (t * 3 + i * 0.37) % 1.0;
      final o = sin(ph * pi).clamp(0.0, 1.0);
      if (o < 0.02) continue;
      final r = 4.0 + 8.0 * o;
      final c = Offset(_pts[i].dx * s.width, _pts[i].dy * s.height);
      final p = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      final col = i.isEven ? const Color(0xFFFF3F9F) : const Color(0xFF1AAEF5);
      canvas.drawPath(p, Paint()..color = col.withAlpha((o * 210).round()));
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) => old.t != t;
}
