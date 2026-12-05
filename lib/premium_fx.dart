import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'mailbox_service.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

/// The look of one career position. The higher the position, the richer it is.
/// Colours are written as whole numbers (0xAARRGGBB) and turned into colours here.
class _Spec {
  final List<Color> c; // frame colours (the first one is repeated at the end for a smooth turn)
  final Color glow;
  final double frame; // frame thickness
  final double blur; // glow size
  final int glowBase, glowPulse; // glow strength (0-255)
  final int sparks; // twinkling stars
  final int shine; // strength of the passing light band
  final int ms; // one turn of the frame
  final int toneA; // colour wash over the whole card
  final int facets; // columns of the gem-facet texture (0 = none)
  final int facetA; // strength of the facets
  final String emoji;
  _Spec(List<int> colors, int glowColor, this.frame, this.blur, this.glowBase, this.glowPulse, this.sparks, this.shine, this.ms, this.toneA, this.facets, this.facetA, this.emoji)
      : c = [
          for (final v in colors) Color(v)
        ],
        glow = Color(glowColor);
}

final Map<int, _Spec> _specs = {
  // 1 - DIAMOND: ice, violet and pure white, with gem facets and the most sparkles
  1: _Spec([
    0xFFE9FBFF,
    0xFF7FDCFF,
    0xFFB69BFF,
    0xFFFFFFFF,
    0xFF63C6FF
  ], 0xFF7FDCFF, 5.4, 34, 95, 100, 11, 125, 3400, 46, 7, 34, '💎'),
  // 2 - PLATINUM: bright steel-blue
  2: _Spec([
    0xFFFFFFFF,
    0xFFC9D8F2,
    0xFF8FA6D6,
    0xFFF3F7FF
  ], 0xFF9FB8FF, 4.6, 28, 80, 80, 8, 105, 3900, 34, 5, 22, '✨'),
  // 3 - GOLD
  3: _Spec([
    0xFFFFF4B8,
    0xFFFFC92A,
    0xFFB8820A,
    0xFFFFE680
  ], 0xFFFFC92A, 4.2, 24, 70, 70, 6, 95, 4200, 30, 4, 18, '👑'),
  // 4 - SILVER
  4: _Spec([
    0xFFFFFFFF,
    0xFFCBD0D8,
    0xFF858C98,
    0xFFF1F3F6
  ], 0xFFD5DAE3, 3.6, 20, 60, 55, 4, 80, 4600, 24, 3, 12, '⭐'),
  // 5 - BRONZE
  5: _Spec([
    0xFFFFD6AE,
    0xFFDB8B40,
    0xFF8A4A16,
    0xFFF2B57C
  ], 0xFFE39A52, 3.2, 16, 55, 45, 3, 70, 5000, 20, 0, 0, '🔶'),
};

_Spec _specFor(int rank) => _specs[rank] ?? _specs[5]!;

/// The player's CAREER rank if (and only if) it is 1-5. Season badges never
/// count here, and nothing is shown the moment the player leaves the top five.
/// It uses ONE shared, cached top list, not a database query per person.
int? careerRank(AppUser u) {
  if (u.authUid == kAdminUid) return null; // the admin is never ranked
  final top = store.globalRanking(season: false, limit: 5);
  final i = top.indexWhere((x) => x.username == u.username);
  return i < 0 ? null : i + 1;
}

/// Wraps [child] in the premium effect, only for the current Career top five.
Widget careerFx(AppUser u, Widget child, {double radius = 26, bool border = true}) {
  final r = careerRank(u);
  if (r == null) return child;
  return PremiumFx(rank: r, radius: radius, border: border, child: child);
}

class _Spark {
  final double x, y, size, phase;
  final int speed;
  const _Spark(this.x, this.y, this.size, this.phase, this.speed);
}

List<_Spark> _makeSparks(int rank) {
  final s = _specFor(rank);
  final r = Random(rank * 7919 + 13); // the same places every time: no flicker, no jumping
  final big = rank == 1 ? 1.35 : (rank == 2 ? 1.15 : 1.0);
  return [
    for (var i = 0; i < s.sparks; i++) _Spark(0.04 + r.nextDouble() * 0.92, 0.05 + r.nextDouble() * 0.9, (4.5 + r.nextDouble() * 5.5) * big, r.nextDouble(), r.nextBool() ? 1 : 2),
  ];
}

/// A shining frame, a colour tone, gem facets, twinkling stars and a passing light over [child].
/// Everything is painted INSIDE the size of [child]: nothing is added around it, so the page never jumps
/// when the ranking finishes loading.
class PremiumFx extends StatefulWidget {
  final int rank;
  final Widget child;
  final double radius;
  final bool border;
  const PremiumFx({super.key, required this.rank, required this.child, this.radius = 26, this.border = true});
  @override
  State<PremiumFx> createState() => _PremiumFxState();
}

class _PremiumFxState extends State<PremiumFx> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late List<_Spark> _sparks;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: _specFor(widget.rank).ms))..repeat();
    _sparks = _makeSparks(widget.rank);
  }

  @override
  void didUpdateWidget(covariant PremiumFx old) {
    super.didUpdateWidget(old);
    if (old.rank != widget.rank) {
      _c.duration = Duration(milliseconds: _specFor(widget.rank).ms);
      _c.repeat();
      _sparks = _makeSparks(widget.rank);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = _specFor(widget.rank);
    final radius = widget.radius;
    // The content and its static texture are painted once; only the thin light layer repaints.
    final stat = RepaintBoundary(
      child: Stack(children: [
        ClipRRect(borderRadius: BorderRadius.circular(radius), child: widget.child),
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: CustomPaint(painter: _TonePainter(widget.rank, spec)),
            ),
          ),
        ),
      ]),
    );
    return AnimatedBuilder(
      animation: _c,
      child: stat,
      builder: (context, child) {
        final t = _c.value;
        final pulse = (sin(t * 2 * pi) + 1) / 2;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(color: spec.glow.withAlpha((spec.glowBase + spec.glowPulse * pulse).round().clamp(0, 255)), blurRadius: spec.blur, spreadRadius: widget.rank == 1 ? 2 : 0.5),
            ],
          ),
          child: CustomPaint(
            foregroundPainter: _LightPainter(t: t, rank: widget.rank, spec: spec, radius: radius, frame: widget.border, sparks: _sparks),
            child: child,
          ),
        );
      },
    );
  }
}

/// The static colour wash and gem facets (painted once).
class _TonePainter extends CustomPainter {
  final int rank;
  final _Spec spec;
  _TonePainter(this.rank, this.spec);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            spec.c[1].withAlpha(spec.toneA),
            spec.c[2].withAlpha((spec.toneA * 0.6).round()),
            Colors.white.withAlpha((spec.toneA * 0.8).round())
          ],
        ).createShader(rect),
    );
    if (spec.facets <= 0) return;
    final cell = size.width / spec.facets;
    final cols = spec.facets;
    final rows = (size.height / cell).ceil();
    final rnd = Random(rank * 104729 + 5);
    // a jittered grid of points -> triangles (like the cut of a gem)
    final pts = List.generate(
        rows + 1,
        (j) => List.generate(cols + 1, (i) {
              final edgeX = (i == 0 || i == cols) ? 0.0 : (rnd.nextDouble() - 0.5) * cell * 0.7;
              final edgeY = (j == 0 || j == rows) ? 0.0 : (rnd.nextDouble() - 0.5) * cell * 0.7;
              return Offset(i * cell + edgeX, j * cell + edgeY);
            }));
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withAlpha((spec.facetA * 0.9).round());
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < cols; i++) {
        final a = pts[j][i], b = pts[j][i + 1], c = pts[j + 1][i], d = pts[j + 1][i + 1];
        for (final tri in [
          [
            a,
            b,
            c
          ],
          [
            b,
            d,
            c
          ]
        ]) {
          final v = rnd.nextDouble();
          fill.color = (rnd.nextBool() ? Colors.white : spec.c[1]).withAlpha((spec.facetA * (0.15 + 0.85 * v)).round());
          final p = Path()
            ..moveTo(tri[0].dx, tri[0].dy)
            ..lineTo(tri[1].dx, tri[1].dy)
            ..lineTo(tri[2].dx, tri[2].dy)
            ..close();
          canvas.drawPath(p, fill);
          canvas.drawPath(p, line);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TonePainter old) => old.rank != rank;
}

/// The moving part: the turning frame, the passing light and the twinkling stars.
class _LightPainter extends CustomPainter {
  final double t;
  final int rank;
  final _Spec spec;
  final double radius;
  final bool frame;
  final List<_Spark> sparks;
  _LightPainter({required this.t, required this.rank, required this.spec, required this.radius, required this.frame, required this.sparks});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    // 1) the passing light band (clipped to the card)
    final p = (t / 0.55).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-2 + 4 * p, -1),
          end: Alignment(-0.9 + 4 * p, 1),
          colors: [
            Colors.white.withAlpha(0),
            Colors.white.withAlpha(spec.shine),
            Colors.white.withAlpha(0)
          ],
        ).createShader(rect),
    );
    // 2) the twinkling stars
    final star = Paint()..style = PaintingStyle.fill;
    for (final s in sparks) {
      final v = sin(2 * pi * (t * s.speed + s.phase));
      if (v <= 0) continue;
      final a = v * v * v;
      final x = s.x * size.width, y = s.y * size.height, r = s.size * (0.55 + 0.45 * a);
      star.color = Colors.white.withAlpha((235 * a).round());
      final path = Path()
        ..moveTo(x, y - r)
        ..lineTo(x + r * 0.2, y - r * 0.2)
        ..lineTo(x + r, y)
        ..lineTo(x + r * 0.2, y + r * 0.2)
        ..lineTo(x, y + r)
        ..lineTo(x - r * 0.2, y + r * 0.2)
        ..lineTo(x - r, y)
        ..lineTo(x - r * 0.2, y - r * 0.2)
        ..close();
      canvas.drawPath(path, star);
    }
    canvas.restore();
    // 3) the turning frame (drawn INSIDE the card)
    if (frame) {
      final w = spec.frame;
      canvas.drawRRect(
        rr.deflate(w / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..shader = SweepGradient(colors: [
            ...spec.c,
            spec.c.first
          ], transform: GradientRotation(t * 2 * pi))
              .createShader(rect),
      );
      // a thin bright edge inside the frame
      canvas.drawRRect(
        rr.deflate(w + 0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withAlpha(rank <= 2 ? 150 : 100),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LightPainter old) => old.t != t || old.rank != rank || old.frame != frame;
}

/// "💎 #1 Diamond": shown only for the current Career top five.
class CareerTag extends StatelessWidget {
  final int rank;
  final String name;
  const CareerTag(this.rank, this.name, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = _specFor(rank);
    final ink = Color.lerp(s.c[2], Colors.black, 0.55) ?? Colors.black87;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: rank == 1 ? 13 : 11, vertical: rank == 1 ? 5 : 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          s.c[0],
          s.c[1],
          s.c.length > 3 ? s.c[3] : s.c[0]
        ]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.6),
        boxShadow: [
          BoxShadow(color: s.glow.withAlpha(160), blurRadius: rank == 1 ? 14 : 10)
        ],
      ),
      child: Text('${s.emoji} #$rank $name', style: ts(rank == 1 ? 13 : 12, w: FontWeight.w900, c: ink)),
    );
  }
}
