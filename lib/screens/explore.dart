import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../minor.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// EXPLORE (Search tab): everybody who celebrates a birthday today / tomorrow.
class ExploreBody extends StatefulWidget {
  const ExploreBody({super.key});
  @override
  State<ExploreBody> createState() => _ExploreBodyState();
}

class _ExploreBodyState extends State<ExploreBody> {
  // remembered per account, so another account never sees this one's list
  static ({
    String owner,
    List<AppUser> today,
    List<AppUser> tomorrow,
    DateTime at
  })? _cache;
  List<AppUser> today = [], tomorrow = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _md(int month, int day) => '${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  /// People whose birthday is on [day]. On 28 Feb of a non-leap year this includes 29 Feb births.
  Future<List<AppUser>> _query(DateTime day) async {
    final keys = <String>{
      _md(day.month, day.day)
    };
    if (day.month == 2 && day.day == 28 && !_leap(day.year)) keys.add('02-29');
    final out = <AppUser>[];
    for (final k in keys) {
      final q = await FirebaseFirestore.instance.collection('users').where('dobMd', isEqualTo: k).limit(50).get();
      for (final d in q.docs) {
        final u = AppUser.fromJson(d.data());
        if (u.username == store.me.username) continue;
        if (store.isHidden(u.username)) continue; // disabled accounts are hidden
        if (isMinorUser(u)) continue; // under 18: never listed in Explore
        store.users.putIfAbsent(u.username, () => u);
        if (!store.canContact(u) || !u.exploreVisible) continue;
        out.add(u);
      }
    }
    return out;
  }

  Future<void> _load({bool force = false}) async {
    final owner = store.me.authUid;
    final c = _cache;
    if (!force && c != null && c.owner == owner && clock.nowUtc.difference(c.at) < const Duration(minutes: 5)) {
      setState(() {
        today = c.today;
        tomorrow = c.tomorrow;
        loading = false;
      });
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (!await clock.ensure()) throw StateError('offline');
      final now = clock.now;
      final t = await _query(now);
      final tm = await _query(DateTime(now.year, now.month, now.day + 1));
      _cache = (
        owner: owner,
        today: t,
        tomorrow: tm,
        at: clock.nowUtc
      );
      if (!mounted) return;
      setState(() {
        today = t;
        tomorrow = tm;
        loading = false;
      });
    } catch (e, s) {
      reportError(e, s, where: 'explore');
      if (!mounted) return;
      setState(() {
        loading = false;
        error = 'Could not load. Please try again.';
      });
    }
  }

  Widget _card(AppUser u, bool isToday) {
    final age = clock.now.year - u.dob.year;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      gradient: isToday
          ? const LinearGradient(colors: [
              Color(0xFFFFE0F1),
              Color(0xFFD9F6FF)
            ])
          : null,
      onTap: () => push(context, UserProfileScreen(u.username)),
      child: Row(children: [
        Avatar(u, size: 54),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NameWithTick(u, ts(16, w: FontWeight.w800), suffix: isToday ? ' 🎂' : ''),
            Text('@${u.username}${u.nationality.isEmpty ? '' : ' · ${flagFor(u.nationality)} ${u.nationality}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.sub)),
            if (u.showBirthYear && age > 0) Text('Turning $age', style: ts(12, w: FontWeight.w800, c: C.pinkDark)),
          ]),
        ),
        if (isToday && store.canBirthdayWish(u)) IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.pink), tooltip: 'Birthday Wish', onPressed: () => openWish(context, u), icon: const Icon(Icons.favorite, color: Colors.white)),
        const SizedBox(width: 4),
        IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.cyanDark), tooltip: 'Gift', onPressed: () => openGift(context, u), icon: const Icon(Icons.card_giftcard, color: Colors.white)),
      ]),
    );
  }

  Widget _head(String t, int n) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 0, 8),
        child: Row(children: [
          Text(t, style: ts(17, w: FontWeight.w900)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: C.pink.withAlpha(30), borderRadius: BorderRadius.circular(10)),
            child: Text('$n', style: ts(12, w: FontWeight.w900, c: C.pinkDark)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            const Text('🎉', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(child: Text('People celebrating a birthday today — send them a Wish and make their day!', style: ts(13, c: Colors.white, w: FontWeight.w700))),
            IconButton(onPressed: loading ? null : () => _load(force: true), icon: const Icon(Icons.refresh_rounded, color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 8),
        if (loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
        if (error != null) EmptyNote(error!),
        if (!loading && error == null) ...[
          _head('Today 🎂', today.length),
          if (today.isEmpty) const EmptyNote('Nobody new is celebrating today.'),
          for (final u in today) _card(u, true),
          _head('Tomorrow', tomorrow.length),
          if (tomorrow.isEmpty) const EmptyNote('No birthdays tomorrow.'),
          for (final u in tomorrow) _card(u, false),
        ],
      ]);
}
