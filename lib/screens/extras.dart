import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../extra_links.dart';
import '../models.dart';
import '../premium_fx.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'age_calculator.dart';
import 'memory_cards.dart';
import 'misc.dart';
import 'play_games.dart';
import 'qr_friends.dart';
import 'refer.dart';
import 'reminders.dart';
import 'shop.dart';
import 'social.dart';
import 'wishlist.dart';
import 'branding.dart';

/// Shown by the Verification screen until that feature exists.
const String kServiceMessage = 'THIS SERVICE IS CURRENTLY UNAVAILABLE';

// =====================================================================
// SIDE DRAWER (left side of the Home dashboard)
// =====================================================================
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  /// Close the drawer, then run [go] with the navigator.
  void _go(BuildContext context, void Function(NavigatorState nav) go) {
    final nav = Navigator.of(context);
    nav.pop();
    // wait for the drawer to finish closing, otherwise the page change stutters
    Future.delayed(const Duration(milliseconds: 260), () => go(nav));
  }

  Widget _item(BuildContext context, IconData icon, String title, void Function(NavigatorState nav) go, {Color color = C.cyanDark, int badge = 0, bool locked = false}) {
    return InkWell(
      onTap: () => _go(context, go),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withAlpha(32), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color, size: 23),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w600))),
          if (badge > 0) CircleAvatar(radius: 10, backgroundColor: C.pink, child: Text('$badge', style: ts(10.5, c: Colors.white, w: FontWeight.w800))) else if (locked) const Icon(Icons.lock_rounded, color: C.sub, size: 20) else const Icon(Icons.chevron_right_rounded, color: C.sub, size: 22),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFFF7FCFF),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(30))),
      child: Live((c) {
        if (store.user == null) return const SizedBox.shrink();
        final me = store.me;
        final rank = careerRank(me);
        return Column(children: [
          // ---- header: photo left, details right ----
          careerFx(
            me,
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 16, 16, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [
                  Color(0xFFFF4FA3),
                  Color(0xFF9B8CD9),
                  Color(0xFF3FD0F0)
                ], begin: Alignment.centerLeft, end: Alignment.centerRight),
                borderRadius: BorderRadius.only(bottomRight: Radius.circular(30)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withAlpha(200), width: 2.5)),
                    child: Avatar(me, size: 66),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      NameWithTick(me, ts(21, w: FontWeight.w900, c: Colors.white)),
                      Text('@${me.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, c: Colors.white.withAlpha(235), w: FontWeight.w600)),
                      Text('ID ${me.userId}', style: ts(13.5, c: Colors.white.withAlpha(235), w: FontWeight.w600)),
                      if (rank != null) Padding(padding: const EdgeInsets.only(top: 6), child: CareerTag(rank, kRankTiers[rank - 1].name)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                Divider(height: 1, color: Colors.white.withAlpha(90)),
                const SizedBox(height: 8),
                _BirthdayCountdown(dob: me.dob),
              ]),
            ),
            radius: 0,
            border: false,
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 10), children: [
              _item(context, Icons.groups_rounded, 'MY FRIENDS', (nav) => nav.push(MaterialPageRoute(builder: (_) => const FriendsScreen())), badge: store.incoming.length),
              _item(context, Icons.sports_esports_rounded, 'PLAY GAMES', (nav) => nav.push(MaterialPageRoute(builder: (_) => const PlayGamesScreen())), badge: pendingGameInvites()),
              _item(context, Icons.calculate_rounded, 'AGE CALCULATOR', (nav) => nav.push(MaterialPageRoute(builder: (_) => const AgeCalculatorScreen())), color: C.pink),
              _item(context, Icons.notifications_active_rounded, 'REMINDERS', (nav) => nav.push(MaterialPageRoute(builder: (_) => const RemindersScreen())), color: C.pink),
              _item(context, Icons.card_giftcard_rounded, 'MY WISHLIST', (nav) => nav.push(MaterialPageRoute(builder: (_) => const MyWishlistScreen())), color: C.pink),
              _item(context, Icons.cake_rounded, 'BIRTHDAY MEMORIES', (nav) => nav.push(MaterialPageRoute(builder: (_) => const MemoryCardsScreen())), color: C.pink),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4), child: Divider(height: 1)),
              _item(context, Icons.person_add_alt_1_rounded, 'INVITE & EARN', (nav) => nav.push(MaterialPageRoute(builder: (_) => const InviteScreen()))),
              _item(context, Icons.qr_code_2_rounded, 'QR CODE', (nav) => nav.push(MaterialPageRoute(builder: (_) => const QrFriendsScreen())), locked: store.iAmMinor),
              _item(context, Icons.shopping_cart_rounded, 'SHOP', (nav) => nav.push(MaterialPageRoute(builder: (_) => const ShopScreen())), color: C.pink),
              _item(context, Icons.settings_rounded, 'SETTINGS', (nav) => nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()))),
            ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).padding.bottom + 10),
            child: Text(kCopyrightLine, textAlign: TextAlign.center, style: ts(11, c: C.sub, w: FontWeight.w600)),
          ),
        ]);
      }),
    );
  }
}

/// Small live countdown to the next birthday (updates every second).
class _BirthdayCountdown extends StatefulWidget {
  final DateTime dob;
  const _BirthdayCountdown({required this.dob});
  @override
  State<_BirthdayCountdown> createState() => _BirthdayCountdownState();
}

class _BirthdayCountdownState extends State<_BirthdayCountdown> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    if (daysUntil(widget.dob) == 0) {
      return Text('🎂 Happy Birthday! Today is your day 🎉', style: ts(13.5, w: FontWeight.w800, c: Colors.white));
    }
    final d = nextBirthday(widget.dob);
    var rem = DateTime(d.year, d.month, d.day).difference(clock.now); // the app clock, not the phone clock
    if (rem.isNegative) rem = Duration.zero;
    final days = rem.inDays;
    return Row(children: [
      const Icon(Icons.cake_rounded, color: Colors.white, size: 17),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(days > 0 ? 'Your Birthday in $days Day${days == 1 ? '' : 's'}' : 'Your Birthday is almost here!', style: ts(13.5, c: Colors.white, w: FontWeight.w600)),
          Text('${days}d  ${two(rem.inHours % 24)}h  ${two(rem.inMinutes % 60)}m  ${two(rem.inSeconds % 60)}s',
              style: ts(10.5, c: Colors.white.withAlpha(225), w: FontWeight.w700).copyWith(fontFeatures: const [
                FontFeature.tabularFigures()
              ])),
        ]),
      ),
    ]);
  }
}

// =====================================================================
// VERIFICATION placeholder (opened from Settings -> Support -> Request For Verification)
// =====================================================================
class _ServiceScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  const _ServiceScreen(this.title, this.icon, this.color);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: AppTitle(title, icon)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 120, height: 120, decoration: BoxDecoration(color: color.withAlpha(30), shape: BoxShape.circle), child: Icon(icon, size: 62, color: color)),
              const SizedBox(height: 20),
              Text(title.toUpperCase(), textAlign: TextAlign.center, style: ts(24, w: FontWeight.w900)),
              const SizedBox(height: 10),
              Text(kServiceMessage, textAlign: TextAlign.center, style: ts(15, w: FontWeight.w800, c: C.cyanDark)),
            ]),
          ),
        ),
      );
}

class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});
  @override
  Widget build(BuildContext context) => const _ServiceScreen('Request For Verification', Icons.verified_user_rounded, Color(0xFF1D9BF0));
}
