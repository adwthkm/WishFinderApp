import 'package:material_ui/material_ui.dart';
import '../badges.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Choose which badges and achievements other people see on your profile
/// and Showcase. You always see everything yourself.
class ShowcaseEditScreen extends StatelessWidget {
  const ShowcaseEditScreen({super.key});

  void _toggle(String key) {
    final me = store.me;
    store.update(() => me.showcaseHidden.contains(key) ? me.showcaseHidden.remove(key) : me.showcaseHidden.add(key));
  }

  Widget _row({required Widget leading, required String title, required String sub, required String key}) {
    final shown = !store.me.showcaseHidden.contains(key);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ts(14.5, w: FontWeight.w800)),
            Text(shown ? '$sub · visible' : '$sub · hidden', style: ts(11.5, c: shown ? C.green : C.sub, w: FontWeight.w600)),
          ]),
        ),
        Switch(value: shown, activeThumbColor: C.pink, onChanged: (_) => _toggle(key)),
      ]),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
        child: Text(t, style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Customize Showcase')),
        body: Live((c) {
          final me = store.me;
          final seasons = [
            ...me.seasonBadges
          ]..sort((a, b) => a.position.compareTo(b.position));
          final collect = badgesFor(me).where((b) => b.position == null).toList();
          final earned = earnedMilestones(me);
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Text('🎛️', style: TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Choose what other people see on your profile and Showcase. You always see everything yourself.', style: ts(13, c: Colors.white, w: FontWeight.w700)),
                ),
              ]),
            ),
            _head('Season badges'),
            if (seasons.isEmpty) Text('No season badges yet.', style: ts(12, c: C.sub)),
            for (final b in seasons)
              _row(
                leading: PremiumBadge(b, size: 46, tappable: false),
                title: '${b.tier == 'Normal' ? 'Season' : b.tier} badge · ${seasonLabel(b.season)}',
                sub: 'Position #${b.position}',
                key: badgeKey(b),
              ),
            _head('Collectibles'),
            if (collect.isEmpty) Text('No collectibles yet.', style: ts(12, c: C.sub)),
            for (final b in collect) _row(leading: BadgeShield(b, size: 44), title: b.title, sub: b.subtitle, key: collectibleKey(b)),
            _head('Achievements'),
            if (earned.isEmpty) Text('No achievements yet.', style: ts(12, c: C.sub)),
            for (final d in earned)
              _row(
                leading: CircleAvatar(radius: 22, backgroundColor: C.pink.withAlpha(30), child: Text(d.emoji, style: const TextStyle(fontSize: 22))),
                title: d.title,
                sub: 'Milestone',
                key: milestoneKey(d),
              ),
          ]);
        }),
      );
}
