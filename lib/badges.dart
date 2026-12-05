import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// The first season of the app: 2026-10 = S1, 2026-11 = S2, 2026-12 = S3 …
const String kFirstSeason = '2026-10';

int _monthIndex(String key) {
  final p = key.split('-');
  final y = int.tryParse(p[0]) ?? 2026;
  final m = int.tryParse(p.length > 1 ? p[1] : '') ?? 1;
  return y * 12 + m;
}

int seasonNumber(String key) {
  final n = _monthIndex(key) - _monthIndex(kFirstSeason) + 1;
  return n < 1 ? 1 : n;
}

/// "S1", "S2" …
String seasonLabel(String key) => 'S${seasonNumber(key)}';

/// "October 2026"
String seasonMonthLabel(String key) {
  final p = key.split('-');
  final y = int.tryParse(p[0]) ?? 2026;
  final m = (int.tryParse(p.length > 1 ? p[1] : '') ?? 1).clamp(1, 12);
  return '${monthNames[m - 1]} $y';
}

/// Ids used by "customize my profile" (what other people can see).
String badgeKey(SeasonBadge b) => 'b:${b.season}';
String milestoneKey(MilestoneDef d) => 'm:${d.id}';
String collectibleKey(BadgeView b) => 'c:${b.title}';

bool _isMine(AppUser u) => store.user != null && u.username == store.me.username;

/// Is this item hidden from OTHER people's eyes? (The owner always sees it.)
bool hiddenFromOthers(AppUser u, String key) => !_isMine(u) && u.showcaseHidden.contains(key);

// ---------------------------------------------------------------------------
// The medal pictures (assets/badges/…). Ranks 1–5 shine; 6–100 are basic.
// ---------------------------------------------------------------------------
const Map<String, String> _badgeAssets = {
  'Diamond': 'assets/badges/badge_1.png',
  'Platinum': 'assets/badges/badge_2.png',
  'Gold': 'assets/badges/badge_3.png',
  'Silver': 'assets/badges/badge_4.png',
  'Bronze': 'assets/badges/badge_5.png',
};

const Map<String, Color> _glow = {
  'Diamond': Color(0xFF6FD3FF),
  'Platinum': Color(0xFFBFD0FF),
  'Gold': Color(0xFFFFC92A),
  'Silver': Color(0xFFD5DAE3),
  'Bronze': Color(0xFFE39A52),
};

/// A season badge. Diamond · Platinum · Gold · Silver · Bronze (ranks 1–5) are
/// shiny medals with a glow and a moving shine (the top three also sparkle);
/// ranks 6–100 are the basic grey badge with the position written on it.
/// Tap it to see which season it is from.
class PremiumBadge extends StatefulWidget {
  final SeasonBadge b;
  final double size;
  final bool tappable;
  const PremiumBadge(this.b, {super.key, this.size = 64, this.tappable = true});
  @override
  State<PremiumBadge> createState() => _PremiumBadgeState();
}

class _PremiumBadgeState extends State<PremiumBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  bool get _premium => _badgeAssets.containsKey(widget.b.tier);

  @override
  void initState() {
    super.initState();
    if (_premium) {
      _c.value = (widget.b.position * 0.19) % 1; // so a row of medals does not flash in sync
      _c.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PremiumBadge old) {
    super.didUpdateWidget(old);
    if (_premium && !_c.isAnimating) _c.repeat();
    if (!_premium && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _sparkle(double t, double phase, double size, Alignment at) {
    final v = (sin((t + phase) * 2 * pi) + 1) / 2;
    return Align(
      alignment: at,
      child: Opacity(opacity: 0.25 + 0.75 * v, child: Icon(Icons.auto_awesome, size: size * (0.6 + 0.6 * v), color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final tier = widget.b.tier;
    final Widget face;
    if (!_premium) {
      final digits = '${widget.b.position}'.length;
      face = Stack(alignment: Alignment.center, children: [
        Image.asset('assets/badges/badge_normal.png', width: s, height: s, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        Align(
          alignment: const Alignment(0, -0.05),
          child: Text(
            '${widget.b.position}',
            style: TextStyle(
              fontSize: s * (digits >= 3 ? 0.2 : 0.27),
              fontWeight: FontWeight.w900,
              color: const Color(0xFF4A5568),
              shadows: const [
                Shadow(color: Color(0xCCFFFFFF), offset: Offset(0, 1), blurRadius: 0)
              ],
            ),
          ),
        ),
      ]);
    } else {
      final glow = _glow[tier] ?? C.cyan;
      final top3 = widget.b.position <= 3;
      face = RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = _c.value;
            final p = (t / 0.5).clamp(0.0, 1.0); // the shine sweeps for half the cycle, then rests
            final pulse = (sin(t * 2 * pi) + 1) / 2;
            return Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: glow.withAlpha((55 + 70 * pulse).round()), blurRadius: s * 0.24, spreadRadius: s * 0.01)
                ],
              ),
              child: Stack(fit: StackFit.expand, children: [
                ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment(-2 + 4 * p, -1),
                    end: Alignment(-0.9 + 4 * p, 1),
                    colors: [
                      Colors.white.withAlpha(0),
                      Colors.white.withAlpha(215),
                      Colors.white.withAlpha(0)
                    ],
                    stops: const [
                      0.0,
                      0.5,
                      1.0
                    ],
                  ).createShader(r),
                  child: Image.asset(_badgeAssets[tier]!, width: s, height: s, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                ),
                if (top3 && s >= 34) ...[
                  _sparkle(t, 0.0, s * 0.2, const Alignment(-0.72, -0.62)),
                  _sparkle(t, 0.35, s * 0.16, const Alignment(0.78, -0.3)),
                  _sparkle(t, 0.7, s * 0.14, const Alignment(0.55, 0.72)),
                ],
              ]),
            );
          },
        ),
      );
    }
    if (!widget.tappable) return SizedBox(width: s, height: s, child: face);
    return GestureDetector(onTap: () => showBadgeInfo(context, widget.b), child: SizedBox(width: s, height: s, child: face));
  }
}

/// Which season is this badge from?
void showBadgeInfo(BuildContext context, SeasonBadge b) {
  final premium = _badgeAssets.containsKey(b.tier);
  showDialog<void>(
    context: context,
    builder: (d) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PremiumBadge(b, size: 130, tappable: false),
          const SizedBox(height: 14),
          Text(premium ? '${b.tier} Badge' : 'Season Badge', style: ts(22, w: FontWeight.w900)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(16)),
            child: Text('Season ${seasonLabel(b.season)}', style: ts(15, w: FontWeight.w900, c: Colors.white)),
          ),
          const SizedBox(height: 8),
          Text(seasonMonthLabel(b.season), style: ts(14, c: C.sub, w: FontWeight.w700)),
          Text('Final position #${b.position}', style: ts(14, w: FontWeight.w800, c: C.pinkDark)),
          const SizedBox(height: 10),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close')),
        ]),
      ),
    ),
  );
}

List<SeasonBadge> _sortedSeasonBadges(AppUser u) {
  final l = [
    ...u.seasonBadges
  ];
  l.sort((a, b) {
    final c = a.position.compareTo(b.position);
    return c != 0 ? c : b.season.compareTo(a.season);
  });
  return l;
}

/// Badge widgets of [u] that the viewer may see (for the profile preview).
List<Widget> visibleBadgeWidgets(AppUser u, {double size = 38, int max = 4}) {
  final out = <Widget>[];
  for (final b in _sortedSeasonBadges(u)) {
    if (hiddenFromOthers(u, badgeKey(b))) continue;
    out.add(PremiumBadge(b, size: size));
    if (out.length >= max) break;
  }
  return out;
}

/// The "Season Badges" card of the Showcase.
class SeasonBadgesSection extends StatelessWidget {
  final AppUser u;
  const SeasonBadgesSection(this.u, {super.key});
  @override
  Widget build(BuildContext context) {
    final mine = _isMine(u);
    final seasons = _sortedSeasonBadges(u).where((b) => !hiddenFromOthers(u, badgeKey(b))).toList();
    final collect = badgesFor(u).where((b) => b.position == null && !hiddenFromOthers(u, collectibleKey(b))).toList();
    Widget hidden(bool h, Widget w) => h ? Opacity(opacity: 0.4, child: w) : w;
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Season Badges', style: ts(18, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Tap a badge to see which season it is from.', style: ts(11, c: C.sub)),
        const SizedBox(height: 12),
        if (seasons.isEmpty && collect.isEmpty)
          Text('No badges yet. Finish in the top 100 of a Season to earn one.', style: ts(12, c: C.sub))
        else
          Wrap(spacing: 14, runSpacing: 14, children: [
            for (final b in seasons)
              hidden(
                mine && u.showcaseHidden.contains(badgeKey(b)),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  PremiumBadge(b, size: 60),
                  const SizedBox(height: 4),
                  Text(seasonLabel(b.season), style: ts(11, w: FontWeight.w900, c: C.sub)),
                ]),
              ),
            for (final b in collect) hidden(mine && u.showcaseHidden.contains(collectibleKey(b)), BadgeShield(b, size: 52)),
          ]),
      ]),
    );
  }
}
