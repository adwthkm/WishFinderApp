import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../brand_switcher.dart';
import '../clock.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'calendar.dart';
import 'collection.dart';
import 'country_clock.dart';
import 'daily_tasks.dart';
import 'friend_suggestions.dart';
import 'mailbox.dart';
import 'memory_cards.dart';
import 'misc.dart';
import 'profile.dart';
import 'social.dart';

/// Rebuilds its child every [interval] (birthdays start and end at different
/// moments in different countries).
class _Every extends StatefulWidget {
  final Duration interval;
  final WidgetBuilder builder;
  const _Every({required this.interval, required this.builder});
  @override
  State<_Every> createState() => _EveryState();
}

class _EveryState extends State<_Every> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(widget.interval, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => _Every(
        interval: const Duration(seconds: 30),
        builder: (context) => Live((ctx) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    C.pink.withAlpha(26),
                    Colors.white.withAlpha(0),
                    C.cyan.withAlpha(34)
                  ]),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: C.pink.withAlpha(30)),
                ),
                child: _header(ctx),
              ),
              const SizedBox(height: 12),
              _greeting(ctx),
              const SizedBox(height: 12),
              // after a birthday: the shareable memory card · with few friends: find friends (each hides itself when it does not apply)
              const MemoryBanner(),
              const SuggestionsCard(),
              _today(ctx),
              const SizedBox(height: 12),
              _upcoming(ctx),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (c, box) {
                final cal = _calendarCard(ctx);
                final act = _activityCard(ctx);
                if (box.maxWidth >= 700) {
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: cal),
                    const SizedBox(width: 12),
                    Expanded(child: act),
                  ]);
                }
                return Column(children: [
                  cal,
                  const SizedBox(height: 12),
                  act
                ]);
              }),
              const SizedBox(height: 12),
              const DailyTasksCard(),
            ],
          );
        }),
      );

  // Menu (opens the side drawer) · logo/icon · coins · mailbox · notifications.
  Widget _header(BuildContext ctx) => Row(children: [
        IconButton(
          tooltip: 'Menu',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
          icon: const Icon(Icons.menu_rounded, size: 30, color: C.cyanDark),
        ),
        const SizedBox(width: 2),
        const BrandSwitcher(height: 44, alignment: Alignment.centerLeft),
        const Spacer(),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => push(ctx, const TasksScreen()),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: C.cyan.withAlpha(30), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.cyan.withAlpha(70))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const CoinDot(size: 18),
              const SizedBox(width: 5),
              Text(formatK(store.me.coins), style: ts(15, w: FontWeight.w800)),
            ]),
          ),
        ),
        const MailboxButton(),
        IconButton(
          tooltip: 'Notifications',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () => push(ctx, const NotificationsScreen()),
          icon: Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none_rounded, size: 30, color: C.cyanDark),
            if (store.unreadNotifications > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(width: 13, height: 13, decoration: BoxDecoration(color: C.pink, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2))),
              ),
          ]),
        ),
      ]);

  /// Cyan → pink greeting card: LEFT = greeting + stats, RIGHT = clock face with
  /// today's date and live time of the player's own country.
  Widget _greeting(BuildContext ctx) {
    final me = store.me;
    final n = store.todaysBirthdays.length;
    Widget chip(IconData i, String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(t, style: ts(12, w: FontWeight.w900, c: Colors.white)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [
          Color(0xFF1AAEF5),
          Color(0xFF3FE3E8),
          Color(0xFFFF8AC8)
        ], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: C.cyan.withAlpha(60), blurRadius: 16, offset: const Offset(0, 6))
        ],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Row(children: [
            Avatar(me, size: 50),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hi, ${me.name} 👋', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w900, c: Colors.white)),
                const SizedBox(height: 2),
                Text(n == 0 ? 'Spread some joy today ✨' : '$n birthday${n == 1 ? '' : 's'} today 🎂', style: ts(12, w: FontWeight.w700, c: Colors.white)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  chip(Icons.favorite, formatK(me.wishes)),
                  chip(Icons.local_fire_department, '${me.streak}-day streak'),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        const _DateTimeBox(),
      ]),
    );
  }

  Widget _today(BuildContext ctx) {
    final list = store.todaysBirthdays;
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          icon: Icons.cake_rounded,
          title: "Today's Birthdays",
          trailing: '${list.length} friend${list.length == 1 ? '' : 's'}',
          onTap: () => push(ctx, const CalendarScreen()),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty) const EmptyNote('No friend birthdays today. Check upcoming birthdays below 🎈'),
        for (final u in list) _todayCard(ctx, u),
      ]),
    );
  }

  Widget _todayCard(BuildContext ctx, AppUser u) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          Row(children: [
            InkWell(onTap: () => push(ctx, UserProfileScreen(u.username)), child: Avatar(u, size: 78)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NameWithTick(u, ts(24, w: FontWeight.w900, c: Colors.white)),
                Text('@${u.username}', style: ts(15, c: Colors.white)),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.calendar_month, color: Colors.white, size: 18),
                  const SizedBox(width: 5),
                  Text(shortDate(nextBirthday(u.dob)), style: ts(15, w: FontWeight.w700, c: Colors.white)),
                ]),
              ]),
            ),
            const Text('🎂', style: TextStyle(fontSize: 46)),
          ]),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Today is ${u.name}'s Birthday!", style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
              Text('Send ${u.name} a Wish or Gift ❤', style: ts(14)),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GradBtn('Wish', icon: Icons.favorite, height: 46, fontSize: 17, onTap: () => openWish(ctx, u))),
            const SizedBox(width: 10),
            Expanded(child: GradBtn('Gift', icon: Icons.card_giftcard, gradient: C.cyanGrad, height: 46, fontSize: 17, onTap: () => openGift(ctx, u))),
          ]),
        ]),
      );

  Widget _upcoming(BuildContext ctx) {
    final list = store.upcomingBirthdays(within: 60).take(8).toList();
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          icon: Icons.calendar_month_rounded,
          title: 'Upcoming Birthdays',
          color: C.cyanDark,
          trailing: 'View All',
          onTap: () => push(ctx, const CalendarScreen(initialUpcoming: true)),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          const EmptyNote('No upcoming friend birthdays in the next 60 days.')
        else
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (c, i) {
                final u = list[i];
                final on = store.reminders.contains(u.username);
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => push(ctx, UserProfileScreen(u.username)),
                  child: Container(
                    width: 158,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white.withAlpha(230), borderRadius: BorderRadius.circular(20), border: Border.all(color: C.cyan.withAlpha(70))),
                    child: Column(children: [
                      Row(children: [
                        Avatar(u, size: 46),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            NameWithTick(u, ts(16, w: FontWeight.w800)),
                            Text('@${u.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, c: C.sub)),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        const Icon(Icons.calendar_month_outlined, size: 17, color: C.cyanDark),
                        const SizedBox(width: 4),
                        Text(countdownText(daysUntil(u.dob)), style: ts(14, w: FontWeight.w700)),
                      ]),
                      const Spacer(),
                      SizedBox(
                        width: double.infinity,
                        child: GradBtn(
                          on ? 'Reminder on' : 'Gift reminder',
                          icon: on ? Icons.notifications_active : Icons.card_giftcard,
                          gradient: on ? C.pinkGrad : C.cyanGrad,
                          height: 34,
                          fontSize: 12,
                          onTap: () {
                            final s = store.toggleReminder(u.username);
                            toast(ctx, s ? 'Gift reminder set for ${u.name} 🎁' : 'Reminder removed');
                          },
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
      ]),
    );
  }

  Widget _calendarCard(BuildContext ctx) => GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader(
            icon: Icons.calendar_month_rounded,
            title: 'Birthday Calendar',
            trailing: 'View',
            onTap: () => push(ctx, const CalendarScreen()),
          ),
          const SizedBox(height: 6),
          MonthCalendar(
            onDayTap: (d) => push(ctx, CalendarScreen(initialDate: d)),
          ),
        ]),
      );

  IconData _actIcon(ActKind k) => switch (k) {
        ActKind.wishIn || ActKind.wishOut => Icons.favorite,
        ActKind.giftIn || ActKind.giftOut => Icons.card_giftcard,
        ActKind.friend => Icons.people_alt_rounded,
      };

  Widget _activityCard(BuildContext ctx) {
    final list = store.myActivity.take(5).toList();
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          icon: Icons.bolt_rounded,
          title: 'Recent Activity',
          color: C.cyanDark,
          trailing: 'View All',
          onTap: () => push(ctx, const ActivityScreen()),
        ),
        const SizedBox(height: 6),
        if (list.isEmpty) const EmptyNote('No activity yet. Send your first Wish! 💖'),
        for (final a in list)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: CircleAvatar(
              backgroundColor: (a.kind == ActKind.giftIn || a.kind == ActKind.giftOut ? C.cyan : C.pink).withAlpha(35),
              child: Icon(_actIcon(a.kind), color: a.kind == ActKind.giftIn || a.kind == ActKind.giftOut ? C.cyanDark : C.pink, size: 22),
            ),
            title: NameText(a.text, a.other),
            subtitle: Text(appTimeAgo(a.time), style: ts(12, c: C.sub)), // in-app (country) time
            trailing: const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            onTap: () => openActivity(ctx, a),
          ),
      ]),
    );
  }
}

void openActivity(BuildContext ctx, ActivityItem a) {
  switch (a.kind) {
    case ActKind.wishIn:
    case ActKind.wishOut:
      goTab(ctx, 3);
      break;
    case ActKind.giftIn:
    case ActKind.giftOut:
      push(ctx, const GiftCollectionScreen());
      break;
    case ActKind.friend:
      push(ctx, const FriendsScreen());
      break;
  }
}

/// Clock face + the time (large) + the player's own country (the in-app clock, never the device clock).
class _DateTimeBox extends StatefulWidget {
  const _DateTimeBox();
  @override
  State<_DateTimeBox> createState() => _DateTimeBoxState();
}

class _DateTimeBoxState extends State<_DateTimeBox> {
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

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final n = clock.now;
    final me = store.me;
    final h12 = n.hour % 12 == 0 ? 12 : n.hour % 12;
    final country = me.nationality;
    return Container(
      width: 112,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          Colors.white.withAlpha(95),
          Colors.white.withAlpha(45)
        ], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withAlpha(170), width: 1.3),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(18), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnalogClock(time: n, size: 68),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${_two(h12)}:${_two(n.minute)}',
              style: ts(25, w: FontWeight.w900, c: Colors.white).copyWith(fontFeatures: const [
                FontFeature.tabularFigures()
              ], height: 1.0)),
          const SizedBox(width: 3),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(_two(n.second),
                  style: ts(11.5, w: FontWeight.w800, c: Colors.white.withAlpha(230)).copyWith(fontFeatures: const [
                    FontFeature.tabularFigures()
                  ], height: 1.0)),
              Text(n.hour < 12 ? 'AM' : 'PM', style: ts(10, w: FontWeight.w900, c: Colors.white).copyWith(height: 1.1)),
            ]),
          ),
        ]),
        if (country.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text('${flagFor(country)} $country', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w800, c: Colors.white)),
        ],
      ]),
    );
  }
}
