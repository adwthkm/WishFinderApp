import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../mailbox_service.dart';
import '../minor.dart';
import '../models.dart';
import '../refer_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';
import 'refer.dart';

/// People you may know: your country first, then the most active people. Never accounts under 18,
/// blocked people, disabled accounts or the admin. Nothing is suggested to accounts under 18.
Future<List<AppUser>> loadSuggestions() async {
  if (store.user == null || store.iAmMinor) return const [];
  final me = store.me;
  final col = FirebaseFirestore.instance.collection('users');
  final out = <String, AppUser>{};

  bool ok(AppUser u) => u.username != me.username && u.authUid != kAdminUid && !store.isFriend(u.username) && !store.isHidden(u.username) && store.canContact(u) && !isMinorUser(u) && !u.lockName && !u.lockId; // protected profiles are not suggested

  void take(QuerySnapshot<Map<String, dynamic>> q) {
    for (final d in q.docs) {
      try {
        final u = AppUser.fromJson(d.data());
        if (ok(u) && u.showInSuggestions) out.putIfAbsent(u.username, () => u);
      } catch (_) {}
    }
  }

  try {
    if (me.nationality.isNotEmpty) take(await col.where('nationality', isEqualTo: me.nationality).limit(40).get());
    if (out.length < 12) take(await col.orderBy('wishes', descending: true).limit(30).get());
  } catch (e, s) {
    reportError(e, s, where: 'friend suggestions');
  }
  final list = out.values.toList()
    ..sort((a, b) {
      final ca = a.nationality == me.nationality ? 0 : 1, cb = b.nationality == me.nationality ? 0 : 1;
      if (ca != cb) return ca.compareTo(cb);
      return b.wishes.compareTo(a.wishes);
    });
  for (final u in list) {
    store.users.putIfAbsent(u.username, () => u); // so a friend request can be sent
  }
  return list.take(20).toList();
}

/// Shares the invite message WITH your invite code (the same one as Invite & Earn).
/// If the code cannot be created (no connection), a simple message with your username and User ID is shared.
Future<void> shareInvite() async {
  var text = 'Join me on WISH FINDER 🎂 — never forget a birthday again! Find me: @${store.me.username} (User ID ${store.me.userId}).';
  try {
    final String code = await myInviteCode();
    if (code.isNotEmpty) text = inviteMessage(store.me, code);
  } catch (e, s) {
    reportError(e, s, where: 'share invite');
  }
  await Share.share(text);
}

class FriendSuggestionsScreen extends StatefulWidget {
  const FriendSuggestionsScreen({super.key});
  @override
  State<FriendSuggestionsScreen> createState() => _FriendSuggestionsScreenState();
}

class _FriendSuggestionsScreenState extends State<FriendSuggestionsScreen> {
  static ({
    String owner,
    List<AppUser> list,
    DateTime at
  })? _cache;
  List<AppUser> list = [];
  bool loading = true;
  final Set<String> sent = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    final owner = store.me.authUid;
    final c = _cache;
    if (!force && c != null && c.owner == owner && clock.nowUtc.difference(c.at) < const Duration(minutes: 10)) {
      setState(() {
        list = c.list;
        loading = false;
      });
      return;
    }
    setState(() => loading = true);
    final l = await loadSuggestions();
    _cache = (
      owner: owner,
      list: l,
      at: clock.nowUtc
    );
    if (!mounted) return;
    setState(() {
      list = l;
      loading = false;
    });
  }

  Future<void> _add(AppUser u) async {
    final e = await store.sendRequest(u.username);
    if (!mounted) return;
    if (e == null) setState(() => sent.add(u.username));
    toast(context, e ?? 'Friend request sent to ${u.name} 🤝');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Find Friends'), actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: loading ? null : () => _load(force: true))
        ]),
        body: Live((c) {
          final friendsNow = store.me.friends.length;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Text('👋', style: TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(child: Text(friendsNow == 0 ? 'Add your first friends — birthdays are more fun together!' : 'You have $friendsNow friend${friendsNow == 1 ? '' : 's'}. Add more!', style: ts(13.5, c: Colors.white, w: FontWeight.w800))),
              ]),
            ),
            const SizedBox(height: 12),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.link_rounded, color: C.cyanDark),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Friends who are not on WISH FINDER yet? Invite them — when they enter your code, you both get $kReferBonus Coins.', style: ts(12.5, c: C.sub, w: FontWeight.w600))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: GradBtn('INVITE FRIENDS', icon: Icons.ios_share_rounded, height: 40, fontSize: 13, onTap: shareInvite)),
                  const SizedBox(width: 8),
                  Expanded(child: GradBtn('MY CODE', icon: Icons.card_giftcard_rounded, gradient: C.cyanGrad, height: 40, fontSize: 13, onTap: () => push(context, const InviteScreen()))),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            if (store.iAmMinor)
              const EmptyNote('Friend suggestions are not shown to accounts under 18. You can still add a friend by typing their full username or User ID in Search.')
            else if (loading)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (list.isEmpty)
              const EmptyNote('Nobody to suggest yet. Invite your friends with the button above!')
            else ...[
              Text('People you may know', style: ts(15, w: FontWeight.w900, c: C.sub)),
              const SizedBox(height: 8),
              for (final u in list) _row(u),
            ],
          ]);
        }),
      );

  Widget _row(AppUser u) {
    final requested = sent.contains(u.username) || store.hasOutgoing(u.username);
    final friend = store.isFriend(u.username);
    final same = u.nationality == store.me.nationality && u.nationality.isNotEmpty;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => push(context, UserProfileScreen(u.username)),
      child: Row(children: [
        Avatar(u, size: 50),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NameWithTick(u, ts(15.5, w: FontWeight.w800)),
            Text('@${u.username}${u.nationality.isEmpty ? '' : ' · ${flagFor(u.nationality)} ${u.nationality}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.sub)),
            if (same) Text('From your country', style: ts(11, w: FontWeight.w800, c: C.cyanDark)),
          ]),
        ),
        const SizedBox(width: 8),
        if (friend) Text('Friends ✓', style: ts(12, w: FontWeight.w800, c: C.green)) else if (requested) Text('Sent ✓', style: ts(12, w: FontWeight.w800, c: C.sub)) else SizedBox(width: 76, child: GradBtn('ADD', icon: Icons.person_add_alt_1, height: 38, fontSize: 12.5, onTap: () => _add(u))),
      ]),
    );
  }
}

/// A Home card for people who have fewer than 3 friends.
class SuggestionsCard extends StatelessWidget {
  const SuggestionsCard({super.key});
  @override
  Widget build(BuildContext context) => Live((c) {
        if (store.user == null || store.iAmMinor || store.me.friends.length >= 3) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendSuggestionsScreen())),
            gradient: const LinearGradient(colors: [
              Color(0xFFE4F8FF),
              Color(0xFFFFEAF5)
            ]),
            child: Row(children: [
              const Text('👥', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Find your friends', style: ts(15, w: FontWeight.w900)),
                  Text('See people from your country, or invite friends and earn Coins.', style: ts(12, c: C.sub, w: FontWeight.w600)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            ]),
          ),
        );
      });
}
