import 'package:material_ui/material_ui.dart';
import '../badges.dart';
import '../clock.dart';
import '../models.dart';
import '../select_kit.dart';
import '../shop_look.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'showcase_edit.dart';

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------
String _short(int n) {
  String t(double d) {
    final r = (d * 10).round() / 10;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  if (n >= 1000000000) return '${t(n / 1000000000)}B';
  if (n >= 1000000) return '${t(n / 1000000)}M';
  if (n >= 1000) return '${t(n / 1000)}K';
  return '$n';
}

/// Small pill switch used for SENT / RECEIVED (gifts).
class _Seg extends StatelessWidget {
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChanged;
  const _Seg({required this.labels, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(235),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 10, offset: const Offset(0, 4))
          ],
        ),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(gradient: i == value ? C.pinkGrad : null, borderRadius: BorderRadius.circular(18)),
                  child: Center(child: Text(labels[i], style: ts(13, w: FontWeight.w800, c: i == value ? Colors.white : C.sub))),
                ),
              ),
            ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// WISH GALLERY — five clean tabs
// ---------------------------------------------------------------------------
class WishCollectionScreen extends StatelessWidget {
  const WishCollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Live((c) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(16)),
                  child: const Center(child: Text('🏆', style: TextStyle(fontSize: 24))),
                ),
                const SizedBox(width: 14),
                const Expanded(child: GradientTitle('Wish Gallery')),
                WishPill(store.me.wishes),
              ]),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 14),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(235),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 12, offset: const Offset(0, 4))
                ],
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(20)),
                labelColor: Colors.white,
                unselectedLabelColor: C.sub,
                labelPadding: EdgeInsets.zero,
                labelStyle: ts(11.5, w: FontWeight.w800),
                unselectedLabelStyle: ts(11.5, w: FontWeight.w700),
                tabs: const [
                  Tab(height: 38, text: 'Showcase'),
                  Tab(height: 38, text: 'Milestone'),
                  Tab(height: 38, text: 'Gifts'),
                  Tab(height: 38, text: 'Streak'),
                  Tab(height: 38, text: 'History'),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: TabBarView(children: [
                _ShowcaseBody(store.me),
                const _MilestonePage(sentGroup: 'ws'), // Wishes Sent only
                const _MilestonePage(sentGroup: 'gs', receivedGroup: 'gr'),
                const _StreakPage(),
                const _HistoryPage(),
              ]),
            ),
          ])),
    );
  }
}

// ---------------------------------------------------------------------------
// A. SHOWCASE (public — except what the owner chose to hide)
// ---------------------------------------------------------------------------
class _CategoryRow extends StatelessWidget {
  final AppUser u;
  final MilestoneGroup g;
  const _CategoryRow(this.u, this.g);
  @override
  Widget build(BuildContext context) {
    final v = milestoneValue(u, g.id);
    final shown = g.items.where((d) => !hiddenFromOthers(u, milestoneKey(d))).toList();
    final earned = shown.where((d) => v >= d.target).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(g.title, style: ts(14, w: FontWeight.w800))),
          Text('$earned/${g.items.length}', style: ts(12, w: FontWeight.w800, c: earned > 0 ? C.pinkDark : C.sub)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final d in shown)
            Tooltip(
              message: '${d.title}${v >= d.target ? '' : ' (locked)'}',
              child: GestureDetector(
                onTap: () => showDoneAlert(context, emoji: d.emoji, title: d.title, message: v >= d.target ? 'You earned this achievement ${d.emoji}' : 'Still locked 🔒 Keep going to earn it!'),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: v >= d.target ? C.pink.withAlpha(30) : C.sub.withAlpha(25),
                    border: Border.all(color: v >= d.target ? C.pink.withAlpha(140) : Colors.transparent, width: 1.5),
                  ),
                  child: Center(
                    child: v >= d.target ? Text(d.emoji, style: const TextStyle(fontSize: 24)) : const Icon(Icons.lock_outline, size: 18, color: C.sub),
                  ),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _ShowcaseBody extends StatelessWidget {
  final AppUser u;
  const _ShowcaseBody(this.u);
  @override
  Widget build(BuildContext context) {
    final gifts = store.giftsReceivedBy(u);
    final total = earnedMilestones(u).where((d) => !hiddenFromOthers(u, milestoneKey(d))).length;
    final all = kMilestoneGroups.fold<int>(0, (a, g) => a + g.items.length);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(26)),
        child: Column(children: [
          Row(children: [
            const Text('🏅', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("${u.name}'s Showcase", style: ts(18, w: FontWeight.w900, c: Colors.white)),
                Text('$total of $all achievements earned', style: ts(12, c: Colors.white, w: FontWeight.w600)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Expanded(child: StatBox(Icons.send_rounded, _short(u.wishesSentTotal), 'Wishes sent')),
              Expanded(child: StatBox(Icons.redeem_rounded, _short(u.giftsSentTotal), 'Gifts sent')),
              Expanded(child: StatBox(Icons.card_giftcard, _short(u.giftsReceivedTotal), 'Gifts got', color: C.cyanDark)),
            ]),
          ),
        ]),
      ),
      if (u.username == store.me.username) ...[
        const SizedBox(height: 12),
        GradBtn('CUSTOMIZE WHAT OTHERS SEE', icon: Icons.tune_rounded, height: 46, fontSize: 14, gradient: C.cyanGrad, onTap: () => push(context, const ShowcaseEditScreen())),
      ],
      const SizedBox(height: 12),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Achievements', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('Tap an icon to see what it is. Greyed icons are still locked.', style: ts(11, c: C.sub)),
          const SizedBox(height: 12),
          for (final g in kMilestoneGroups) _CategoryRow(u, g),
        ]),
      ),
      const SizedBox(height: 12),
      SeasonBadgesSection(u),
      const SizedBox(height: 12),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Gifts received', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 10),
          if (gifts.isEmpty)
            Text('No gifts yet.', style: ts(12, c: C.sub))
          else
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final e in gifts.entries)
                Container(
                  width: 82,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(25), borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    Text(e.key.emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 4),
                    Text(e.key.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w700)),
                    Text('×${e.value}', style: ts(12, w: FontWeight.w900, c: C.pinkDark)),
                  ]),
                ),
            ]),
        ]),
      ),
    ]);
  }
}

/// Another person's Showcase (opened from their profile).
class UserShowcaseScreen extends StatelessWidget {
  final String username;
  const UserShowcaseScreen(this.username, {super.key});
  @override
  Widget build(BuildContext context) => Live((c) {
        final u = store.users[username];
        if (u == null) return Scaffold(appBar: AppBar(title: const Text('Showcase')), body: const EmptyNote('User not found.'));
        return Scaffold(appBar: AppBar(title: Text("${u.name}'s Showcase")), body: _ShowcaseBody(u));
      });
}

/// The public Showcase on a profile — LARGE badges and achievement icons, so everybody can see the collection.
class ShowcaseCard extends StatelessWidget {
  final AppUser u;
  const ShowcaseCard(this.u, {super.key});
  @override
  Widget build(BuildContext context) {
    final mine = u.username == store.me.username;
    // the owner sees everything (hidden items are dimmed); other people see only what is not hidden
    final earned = earnedMilestones(u).where((d) => mine || !hiddenFromOthers(u, milestoneKey(d))).toList();
    final badges = visibleBadgeWidgets(u, size: 66, max: 6);
    final anyHidden = mine && earned.any((d) => u.showcaseHidden.contains(milestoneKey(d)));
    return GlassCard(
      gradient: softGradient(u.showcaseTheme),
      onTap: () => push(context, UserShowcaseScreen(u.username)),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Showcase', style: ts(21, w: FontWeight.w900))),
          Text('${earned.length} earned', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
          const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ]),
        const SizedBox(height: 14),
        if (earned.isEmpty && badges.isEmpty)
          Text('Nothing earned yet.', style: ts(13, c: C.sub))
        else ...[
          if (badges.isNotEmpty) Wrap(spacing: 14, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: badges),
          if (badges.isNotEmpty && earned.isNotEmpty) const SizedBox(height: 14),
          if (earned.isNotEmpty)
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final d in earned.take(10))
                Opacity(
                  opacity: (mine && u.showcaseHidden.contains(milestoneKey(d))) ? 0.35 : 1,
                  child: Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.pink.withAlpha(30), border: Border.all(color: C.pink.withAlpha(120), width: 1.6)),
                    child: Text(d.emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
            ]),
        ],
        const SizedBox(height: 10),
        Text(anyHidden ? 'Dimmed items are hidden from other people' : 'Tap to see the whole collection', style: ts(11.5, c: C.sub, w: FontWeight.w700)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// milestone card (used by Milestone, Gifts and Streak tabs)
// ---------------------------------------------------------------------------
class _MilestoneCard extends StatelessWidget {
  final MilestoneDef d;
  final int value;
  const _MilestoneCard(this.d, this.value);
  @override
  Widget build(BuildContext context) {
    final reached = value >= d.target;
    final claimed = store.me.claimedRewards.contains(d.id);
    final frac = (value / d.target).clamp(0.0, 1.0);
    Widget action;
    if (claimed) {
      action = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: C.green.withAlpha(35), borderRadius: BorderRadius.circular(16)),
        child: Text('Claimed ✓', style: ts(12, w: FontWeight.w800, c: C.green)),
      );
    } else if (reached) {
      action = GradBtn('Claim', gradient: C.goldGrad, height: 34, fontSize: 13, onTap: () {
        final r = store.claimMilestone(d, value);
        if (r != null) showDoneAlert(context, emoji: '🪙', title: 'Reward claimed!', message: '+$r Coins were added to your balance.');
      });
    } else {
      action = const Icon(Icons.lock_outline, color: C.sub, size: 20);
    }
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      gradient: reached && !claimed
          ? const LinearGradient(colors: [
              Color(0xFFFFF3D6),
              Color(0xFFFFE8F4)
            ])
          : null,
      child: Row(children: [
        Opacity(
          opacity: reached ? 1 : 0.4,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(shape: BoxShape.circle, color: C.pink.withAlpha(25)),
            child: Center(child: Text(d.emoji, style: const TextStyle(fontSize: 26))),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.title, style: ts(14, w: FontWeight.w800)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: frac, minHeight: 7, color: reached ? C.green : C.pink, backgroundColor: C.pink.withAlpha(30)),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Text('${_short(value > d.target ? d.target : value)} / ${_short(d.target)}', style: ts(11, c: C.sub, w: FontWeight.w600)),
              const Spacer(),
              const CoinDot(size: 14),
              const SizedBox(width: 3),
              Text('+${_short(d.coins)}', style: ts(12, w: FontWeight.w800)),
            ]),
          ]),
        ),
        const SizedBox(width: 10),
        action,
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// B + C. MILESTONE (Wishes Sent) and GIFTS (SENT / RECEIVED sub-tabs)
// ---------------------------------------------------------------------------
class _MilestonePage extends StatefulWidget {
  final String sentGroup;
  final String? receivedGroup; // null = no SENT / RECEIVED switch
  const _MilestonePage({required this.sentGroup, this.receivedGroup});
  @override
  State<_MilestonePage> createState() => _MilestonePageState();
}

class _MilestonePageState extends State<_MilestonePage> {
  int sub = 0;
  @override
  Widget build(BuildContext context) => Live((c) {
        final me = store.me;
        final hasSub = widget.receivedGroup != null;
        final id = (hasSub && sub == 1) ? widget.receivedGroup! : widget.sentGroup;
        final g = kMilestoneGroups.firstWhere((x) => x.id == id, orElse: () => kMilestoneGroups.first);
        final v = milestoneValue(me, g.id);
        return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
          if (hasSub) ...[
            _Seg(labels: const [
              'SENT',
              'RECEIVED'
            ], value: sub, onChanged: (i) => setState(() => sub = i)),
            const SizedBox(height: 12),
          ],
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text('${g.title} · ${withCommas(v)} so far', style: ts(13, w: FontWeight.w800, c: C.sub)),
          ),
          for (final d in g.items) _MilestoneCard(d, v),
        ]);
      });
}

// ---------------------------------------------------------------------------
// D. STREAK
// ---------------------------------------------------------------------------
class _StreakPage extends StatelessWidget {
  const _StreakPage();
  @override
  Widget build(BuildContext context) => Live((c) {
        final me = store.me;
        return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFFFF8A00),
                Color(0xFFFF3F9F)
              ]),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Row(children: [
              const Text('🔥', style: TextStyle(fontSize: 44)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${me.streak}-day streak', style: ts(24, w: FontWeight.w900, c: Colors.white)),
                  Text('Best: ${me.bestStreak} days · log in every day to keep it going', style: ts(12, c: Colors.white, w: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          for (final d in kStreakMilestones) _MilestoneCard(d, me.bestStreak),
        ]);
      });
}

// ---------------------------------------------------------------------------
// E. HISTORY — everything, newest first, grouped by day (press and hold to delete)
// ---------------------------------------------------------------------------
class _HistItem {
  final DateTime time;
  final IconData icon;
  final Color color;
  final String title, sub;
  final Object src; // ActivityItem or AppNotification
  _HistItem(this.time, this.icon, this.color, this.title, this.sub, this.src);
  String get key => '${time.toIso8601String()}|$title';
}

String _dayLabel(DateTime t0) {
  final t = clock.local(t0);
  final n = clock.now;
  if (sameDay(t, n)) return 'Today';
  if (sameDay(t, n.subtract(const Duration(days: 1)))) return 'Yesterday';
  return '${t.day} ${monthNames[t.month - 1]} ${t.year}';
}

class _HistoryPage extends StatefulWidget {
  const _HistoryPage();
  @override
  State<_HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<_HistoryPage> {
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;

  Future<void> _delete(List<_HistItem> all) async {
    final chosen = all.where((e) => sel.contains(e.key)).toList();
    if (chosen.isEmpty) return;
    final ok = await confirmDialog(context, title: 'Delete ${chosen.length} item${chosen.length == 1 ? '' : 's'}?', message: 'They are removed from your history.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await store.deleteActivities([
      for (final e in chosen)
        if (e.src is ActivityItem) e.src as ActivityItem
    ]);
    await store.deleteNotifications([
      for (final e in chosen)
        if (e.src is AppNotification) e.src as AppNotification
    ]);
    if (!mounted) return;
    setState(sel.clear);
    showDoneAlert(context, emoji: '🗑️', title: 'Deleted', message: 'The items were removed from your history.');
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final items = <_HistItem>[];
        for (final a in store.myActivity) {
          final (
            IconData icon,
            Color color
          ) = switch (a.kind) {
            ActKind.wishIn => (
                Icons.cake_rounded,
                C.pink
              ),
            ActKind.wishOut => (
                Icons.send_rounded,
                C.pink
              ),
            ActKind.giftIn => (
                Icons.card_giftcard,
                C.cyanDark
              ),
            ActKind.giftOut => (
                Icons.redeem_rounded,
                C.cyanDark
              ),
            ActKind.friend => (
                Icons.people_alt_rounded,
                C.green
              ),
          };
          items.add(_HistItem(a.time, icon, color, a.text, '', a));
        }
        for (final n in store.myNotifications) {
          if (n.category == 'Rewards') items.add(_HistItem(n.time, Icons.stars_rounded, C.gold, n.title, n.body, n));
        }
        items.sort((a, b) => b.time.compareTo(a.time));
        if (items.isEmpty) return const EmptyNote('Your history is empty.\nWishes, gifts and rewards will appear here.');
        final children = <Widget>[];
        String? last;
        for (final it in items) {
          final label = _dayLabel(it.time);
          if (label != last) {
            children.add(Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 0, 8),
              child: Text(label, style: ts(13, w: FontWeight.w900, c: C.sub)),
            ));
            last = label;
          }
          children.add(Pickable(
            selecting: selecting,
            selected: sel.contains(it.key),
            onToggle: () => setState(() => sel.contains(it.key) ? sel.remove(it.key) : sel.add(it.key)),
            child: GlassCard(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                CircleAvatar(radius: 20, backgroundColor: it.color.withAlpha(30), child: Icon(it.icon, color: it.color, size: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.title, style: ts(14, w: FontWeight.w700)),
                    if (it.sub.isNotEmpty) Text(it.sub, style: ts(12, c: C.sub)),
                  ]),
                ),
                Text(hm(it.time), style: ts(11, c: C.sub, w: FontWeight.w600)),
              ]),
            ),
          ));
        }
        final allSelected = sel.length >= items.length;
        return Column(children: [
          if (selecting)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(18), border: Border.all(color: C.pink.withAlpha(90))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(sel.clear)),
                Expanded(child: Text('${sel.length} selected', style: ts(14, w: FontWeight.w800))),
                TextButton(
                  onPressed: () => setState(() => allSelected ? sel.clear() : sel.addAll(items.map((e) => e.key))),
                  child: Text(allSelected ? 'Unselect all' : 'Select all'),
                ),
                IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded, color: Colors.red), onPressed: () => _delete(items)),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 14, 0),
              child: Align(alignment: Alignment.centerLeft, child: Text('Press and hold an item to select and delete', style: ts(11, c: C.sub, w: FontWeight.w600))),
            ),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 24), children: children)),
        ]);
      });
}

/// Standalone push target for deep-links (a gift in Recent Activity etc.):
/// opens the Gifts milestones.
class GiftCollectionScreen extends StatelessWidget {
  const GiftCollectionScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gifts')),
        body: const _MilestonePage(sentGroup: 'gs', receivedGroup: 'gr'),
      );
}
