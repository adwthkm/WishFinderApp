import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../friendship_service.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../shop_service.dart'; // Added import

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];

class Friendship {
  final AppUser friend;
  final DateTime since; // in-app (country) time
  const Friendship(this.friend, this.since);

  int get totalDays {
    final n = clock.now;
    return DateTime(n.year, n.month, n.day).difference(DateTime(since.year, since.month, since.day)).inDays;
  }

  /// Is today the anniversary (a full year or more)?
  bool get anniversaryToday {
    final n = clock.now;
    return n.year > since.year && n.month == since.month && n.day == since.day;
  }

  /// "1 year 2 months", "3 months 5 days", "12 days", "today".
  String get durationText {
    final n = clock.now;
    final s = DateTime(since.year, since.month, since.day);
    var y = n.year - s.year, m = n.month - s.month, d = n.day - s.day;
    if (d < 0) {
      m--;
      d += DateTime(n.year, n.month, 0).day;
    }
    if (m < 0) {
      y--;
      m += 12;
    }
    final parts = <String>[
      if (y > 0) '$y year${y == 1 ? '' : 's'}',
      if (m > 0) '$m month${m == 1 ? '' : 's'}',
      if (d > 0 && y == 0) '$d day${d == 1 ? '' : 's'}',
    ];
    return parts.isEmpty ? 'today' : parts.take(2).join(' ');
  }

  String get sinceText => '${since.day} ${_months[since.month - 1]} ${since.year}';
}

Future<List<Friendship>> loadFriendships() async {
  if (store.user == null) return const [];
  final map = await friendships.mine(store.me.authUid, store.me.username);
  final out = <Friendship>[];
  for (final f in store.friends) {
    final ms = map[f.username];
    if (ms == null || store.isHidden(f.username)) continue;
    out.add(Friendship(f, msToLocal(ms)));
  }
  out.sort((a, b) => a.since.compareTo(b.since)); // longest friends first
  return out;
}

/// The card (this widget becomes the shared picture).
class FriendversaryCardView extends StatelessWidget {
  final Friendship f;
  const FriendversaryCardView(this.f, {super.key});

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    final today = f.anniversaryToday;
    return Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: shop.cardColors ??
                const [
                  Color(0xFF1AAEF5),
                  Color(0xFFB58CFF),
                  Color(0xFFFF6BBA)
                ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(today ? '🎉 Happy Friendversary! 🎉' : '🤝 Friendversary', style: ts(16, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Avatar(me, size: 76)),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('💖', style: TextStyle(fontSize: 30))),
          Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Avatar(f.friend, size: 76)),
        ]),
        const SizedBox(height: 14),
        Text('You and ${f.friend.name}', textAlign: TextAlign.center, style: ts(21, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 4),
        Text('have been friends for', style: ts(13, w: FontWeight.w700, c: Colors.white)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(20)),
          child: Text(f.durationText, style: ts(26, w: FontWeight.w900, c: C.pinkDark)),
        ),
        const SizedBox(height: 10),
        Text('${f.totalDays} days · since ${f.sinceText}', style: ts(12.5, w: FontWeight.w700, c: Colors.white)),
        const SizedBox(height: 14),
        Text('W I S H   F I N D E R', style: ts(11, w: FontWeight.w900, c: Colors.white.withAlpha(220))),
      ]),
    );
  }
}

/// The list of friends with the date of the friendship.
class FriendversaryScreen extends StatefulWidget {
  const FriendversaryScreen({super.key});
  @override
  State<FriendversaryScreen> createState() => _FriendversaryScreenState();
}

class _FriendversaryScreenState extends State<FriendversaryScreen> {
  List<Friendship> list = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await loadFriendships();
    if (!mounted) return;
    setState(() {
      list = l;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Friendversary cards')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
                  child: Row(children: [
                    const Text('🤝', style: TextStyle(fontSize: 32)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Pick a friend to make a card: "You and Rahul have been friends for 1 year". Share it and surprise them!', style: ts(13, c: Colors.white, w: FontWeight.w700))),
                  ]),
                ),
                const SizedBox(height: 12),
                if (list.isEmpty) const EmptyNote('No cards yet.\nCards appear for friends you add from now on — the day you become friends is saved.'),
                for (final f in list)
                  GlassCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    gradient: f.anniversaryToday
                        ? const LinearGradient(colors: [
                            Color(0xFFFFE0F1),
                            Color(0xFFD9F6FF)
                          ])
                        : null,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendversaryCardScreen(f))),
                    child: Row(children: [
                      Avatar(f.friend, size: 50),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          NameWithTick(f.friend, ts(15.5, w: FontWeight.w800)),
                          Text('Friends for ${f.durationText} · since ${f.sinceText}', style: ts(12, c: C.sub, w: FontWeight.w600)),
                          if (f.anniversaryToday) Text('🎉 Friendversary today!', style: ts(12, w: FontWeight.w900, c: C.pinkDark)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
                    ]),
                  ),
                if (list.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Friends you made before this update are not listed, because the date was not saved then.', textAlign: TextAlign.center, style: ts(11.5, c: C.sub))),
              ]),
      );
}

class FriendversaryCardScreen extends StatefulWidget {
  final Friendship f;
  const FriendversaryCardScreen(this.f, {super.key});
  @override
  State<FriendversaryCardScreen> createState() => _FriendversaryCardScreenState();
}

class _FriendversaryCardScreenState extends State<FriendversaryCardScreen> {
  final GlobalKey _key = GlobalKey();
  bool busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = data!.buffer.asUint8List();
      final name = 'wish_finder_friendversary_${widget.f.friend.username}.png';
      await Share.shareXFiles([
        XFile.fromData(bytes, mimeType: 'image/png', name: name)
      ], fileNameOverrides: [
        name
      ], text: 'Friends for ${widget.f.durationText} on WISH FINDER 🤝💖');
    } catch (e, s) {
      reportError(e, s, where: 'share friendversary');
      if (mounted) toast(context, 'Could not share the card. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('You & ${widget.f.friend.name}')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 28), children: [
          Center(child: RepaintBoundary(key: _key, child: FriendversaryCardView(widget.f))),
          const SizedBox(height: 16),
          GradBtn(busy ? 'PREPARING…' : 'SHARE CARD', icon: Icons.ios_share_rounded, height: 52, fontSize: 16, onTap: busy ? null : _share),
        ]),
      );
}

/// The banner on top of the My Friends list.
class FriendversaryBanner extends StatelessWidget {
  const FriendversaryBanner({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendversaryScreen())),
          gradient: const LinearGradient(colors: [
            Color(0xFFE4F8FF),
            Color(0xFFFFEAF5)
          ]),
          child: Row(children: [
            const Text('🤝', style: TextStyle(fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Friendversary cards', style: ts(15, w: FontWeight.w900)),
                Text('See how long you have been friends and share a card', style: ts(12, c: C.sub, w: FontWeight.w600)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
          ]),
        ),
      );
}
