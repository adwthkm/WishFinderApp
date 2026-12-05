import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../clock.dart';
import '../error_reporter.dart';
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

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// My birthday date in [year] (29 February counts as 28 February in a normal year).
DateTime _bday(int year) {
  final me = store.me;
  var d = me.dob.day;
  if (me.dob.month == 2 && d == 29 && !_leap(year)) d = 28;
  return DateTime(year, me.dob.month, d);
}

class MemoryWish {
  final String from, message;
  final DateTime time;
  final bool auto;
  const MemoryWish(this.from, this.message, this.time, this.auto);
}

/// Everything received on one birthday.
class MemoryYear {
  final int year;
  final List<MemoryWish> wishes;
  final List<GiftRecord> gifts;
  const MemoryYear(this.year, this.wishes, this.gifts);
}

/// Wishes and gifts I received ON my birthday, year by year (newest year first). Built from what the app already holds.
List<MemoryYear> birthdayMemories() {
  if (store.user == null) return const [];
  final me = store.me.username;
  bool onBirthday(DateTime t) => t.month == _bday(t.year).month && t.day == _bday(t.year).day;
  bool okSender(String n) => n != me && !store.isHidden(n) && !store.haveBlocked(n);
  final ws = <int, List<MemoryWish>>{};
  final gs = <int, List<GiftRecord>>{};
  for (final w in store.wishes) {
    if (w.to != me || !okSender(w.from) || !onBirthday(w.time)) continue;
    ws.putIfAbsent(w.time.year, () => []).add(MemoryWish(w.from, w.message, w.time, w.auto));
  }
  for (final g in store.gifts) {
    if (g.to != me || !okSender(g.from) || !onBirthday(g.time)) continue;
    gs.putIfAbsent(g.time.year, () => []).add(g);
  }
  final years = {
    ...ws.keys,
    ...gs.keys
  }.toList()
    ..sort((a, b) => b.compareTo(a));
  return [
    for (final y in years) MemoryYear(y, (ws[y] ?? [])..sort((a, b) => a.time.compareTo(b.time)), gs[y] ?? []),
  ];
}

/// The memory of a birthday that was at most 7 days ago (for the Home banner), or null.
MemoryYear? recentMemory() {
  if (store.user == null) return null;
  final n = clock.now;
  final today = DateTime(n.year, n.month, n.day);
  var d = _bday(n.year);
  if (d.isAfter(today)) d = _bday(n.year - 1);
  if (today.difference(d).inDays > 7) return null;
  for (final m in birthdayMemories()) {
    if (m.year == d.year) return m;
  }
  return null;
}

String _nameOf(String username) => store.users[username]?.name ?? username;

/// Says "thank you" to everybody who wished: one notification each, once per year.
Future<String?> sendThanks(int year, List<String> names) async {
  final me = store.me;
  final db = FirebaseFirestore.instance;
  final ref = db.collection('thanks').doc('${me.username}_$year');
  try {
    if ((await ref.get()).exists) return 'You already said thank you for $year.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final list = names.take(50).toList();
    final b = db.batch();
    for (final n in list) {
      final nt = AppNotification(to: n, category: 'Wishes', title: 'Thank you 💖', body: '${me.name} says thank you for your birthday wish 🎂', time: clock.nowStamp, ref: me.username);
      b.set(db.collection('notifications').doc(), {
        ...nt.toJson(),
        'by': me.username
      });
    }
    b.set(ref, {
      'username': me.username,
      'year': year,
      'count': list.length,
      'at': clock.nowUtc.millisecondsSinceEpoch
    });
    await b.commit();
    return null;
  } catch (e, s) {
    reportError(e, s, where: 'send thanks');
    return 'Could not send the thank-you. Please try again.';
  }
}

// ---------------------------------------------------------------------------
// The card itself (this exact widget becomes the picture that is shared)
// ---------------------------------------------------------------------------
class MemoryCardView extends StatelessWidget {
  final MemoryYear m;
  final bool showNames;
  const MemoryCardView(this.m, {super.key, required this.showNames});

  Widget _stat(String n, String label) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(18)),
        child: Column(children: [
          Text(n, style: ts(24, w: FontWeight.w900, c: Colors.white)),
          Text(label, style: ts(11.5, w: FontWeight.w700, c: Colors.white)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    final shown = m.wishes.take(5).toList();
    final more = m.wishes.length - shown.length;
    final date = _bday(m.year);
    return Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: shop.cardColors ??
                const [
                  Color(0xFFFF6BBA),
                  Color(0xFFB58CFF),
                  Color(0xFF3FD0F0)
                ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🎉 🎂 🎈', style: TextStyle(fontSize: 30)),
        const SizedBox(height: 6),
        Text("${me.name}'s Birthday", textAlign: TextAlign.center, style: ts(24, w: FontWeight.w900, c: Colors.white)),
        Text('${date.day} ${_months[date.month - 1]} ${m.year}', style: ts(13, w: FontWeight.w700, c: Colors.white)),
        if (me.showBirthYear && m.year - me.dob.year > 0) Text('Turning ${m.year - me.dob.year}', style: ts(13, w: FontWeight.w800, c: Colors.white)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _stat('${m.wishes.length}', m.wishes.length == 1 ? 'Wish' : 'Wishes'),
          _stat('${m.gifts.length}', m.gifts.length == 1 ? 'Gift' : 'Gifts'),
        ]),
        const SizedBox(height: 14),
        for (final w in shown)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(color: Colors.white.withAlpha(225), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('“${w.message.length > 110 ? '${w.message.substring(0, 110)}…' : w.message}”', maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w600)),
              const SizedBox(height: 3),
              Text('— ${showNames ? _nameOf(w.from) : 'a friend'}', style: ts(11.5, w: FontWeight.w800, c: C.pinkDark)),
            ]),
          ),
        if (more > 0) Text('+ $more more wishes 💌', style: ts(12.5, w: FontWeight.w800, c: Colors.white)),
        if (m.gifts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
            for (final g in m.gifts.take(12)) Text(g.gift.emoji, style: const TextStyle(fontSize: 24))
          ]),
        ],
        const SizedBox(height: 12),
        Text('Thank you for making my day 💖', textAlign: TextAlign.center, style: ts(14.5, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 6),
        Text('W I S H   F I N D E R', style: ts(11, w: FontWeight.w900, c: Colors.white.withAlpha(220))),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// The page: Settings → My Birthday Memories
// ---------------------------------------------------------------------------
class MemoryCardsScreen extends StatefulWidget {
  const MemoryCardsScreen({super.key});
  @override
  State<MemoryCardsScreen> createState() => _MemoryCardsScreenState();
}

class _MemoryCardsScreenState extends State<MemoryCardsScreen> {
  final GlobalKey _key = GlobalKey();
  int selected = 0;
  bool showNames = true, busy = false;

  Future<void> _share(MemoryYear m) async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = data!.buffer.asUint8List();
      final name = 'wish_finder_birthday_${m.year}.png';
      await Share.shareXFiles([
        XFile.fromData(bytes, mimeType: 'image/png', name: name)
      ], fileNameOverrides: [
        name
      ], text: 'My birthday on WISH FINDER 🎂💖');
    } catch (e, s) {
      reportError(e, s, where: 'share memory card');
      if (mounted) toast(context, 'Could not share the card. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _thank(MemoryYear m) async {
    final names = {
      for (final w in m.wishes) w.from
    }.toList();
    if (names.isEmpty) {
      toast(context, 'Nobody sent a wish this year.');
      return;
    }
    final ok = await confirmDialog(context, title: 'Say thank you?', message: 'Every person who wished you (${names.length}) gets a thank-you notification. You can do this once per year.', confirmLabel: 'Send');
    if (!ok || !mounted) return;
    final e = await sendThanks(m.year, names);
    if (!mounted) return;
    toast(context, e ?? 'Thank-you sent to ${names.length} friend${names.length == 1 ? '' : 's'} 💖');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Birthday Memories')),
        body: Live((c) {
          final all = birthdayMemories();
          if (all.isEmpty) {
            return const EmptyNote('No memories yet.\nAfter your birthday, the wishes and gifts you receive appear here as a card you can share. 🎂');
          }
          final i = selected.clamp(0, all.length - 1);
          final m = all[i];
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            if (all.length > 1)
              SizedBox(
                height: 46,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (var k = 0; k < all.length; k++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                      child: ChoiceChip(label: Text('${all[k].year}'), selected: k == i, selectedColor: C.pink.withAlpha(60), onSelected: (_) => setState(() => selected = k)),
                    ),
                ]),
              ),
            const SizedBox(height: 8),
            Center(child: RepaintBoundary(key: _key, child: MemoryCardView(m, showNames: showNames))),
            const SizedBox(height: 14),
            GlassCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: C.pink,
                title: Text('Show names on the card', style: ts(14.5, w: FontWeight.w800)),
                subtitle: Text(showNames ? 'Your friends\' names are on the picture you share.' : 'Names are hidden — safe to post publicly.', style: ts(12, c: C.sub)),
                value: showNames,
                onChanged: (v) => setState(() => showNames = v),
              ),
            ),
            const SizedBox(height: 10),
            GradBtn(busy ? 'PREPARING…' : 'SHARE CARD', icon: Icons.ios_share_rounded, height: 52, fontSize: 16, onTap: busy ? null : () => _share(m)),
            const SizedBox(height: 10),
            GradBtn('SAY THANK YOU 💖', icon: Icons.favorite_rounded, gradient: C.cyanGrad, height: 52, fontSize: 16, onTap: () => _thank(m)),
          ]);
        }),
      );
}

/// Home banner: shown for 7 days after a birthday that brought wishes or gifts.
class MemoryBanner extends StatelessWidget {
  const MemoryBanner({super.key});
  @override
  Widget build(BuildContext context) => Live((c) {
        final m = recentMemory();
        if (m == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemoryCardsScreen())),
            gradient: const LinearGradient(colors: [
              Color(0xFFFFE0F1),
              Color(0xFFE4F8FF)
            ]),
            child: Row(children: [
              const Text('🎂', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your birthday memory is ready', style: ts(15, w: FontWeight.w900)),
                  Text('${m.wishes.length} wishes · ${m.gifts.length} gifts — share it and say thank you', style: ts(12, c: C.sub, w: FontWeight.w600)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            ]),
          ),
        );
      });
}
