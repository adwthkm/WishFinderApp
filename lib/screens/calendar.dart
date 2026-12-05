import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../clock.dart';
import '../events_service.dart';
import '../models.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../world_events.dart';
import 'branding.dart';
import 'profile.dart';

const Color _eventColor = Color(0xFF9B7BFF);
const Color _eventDark = Color(0xFF6B4FD8);
const Color _worldColor = Color(0xFFFFA726);
const Color _worldDark = Color(0xFFE65100);

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// Friends whose birthday is on this day. A 29 February birthday is shown on 28 February in non-leap years.
List<AppUser> _birthdaysOn(int year, int month, int day) => store.friends.where((u) {
      if (!store.birthdayVisible(u)) return false;
      if (u.dob.month == month && u.dob.day == day) return true;
      return u.dob.month == 2 && u.dob.day == 29 && !_leap(year) && month == 2 && day == 28;
    }).toList();

const List<String> _eventEmojis = [
  '🎓',
  '💍',
  '🎉',
  '🏆',
  '✈️',
  '🎂',
  '💼',
  '🏠',
  '📚',
  '🩺',
  '🎬',
  '⚽',
  '🙏',
  '📅'
];

/// Bottom sheet to add an event on [initial]. Returns the chosen date once saved.
Future<DateTime?> showAddEventSheet(BuildContext context, DateTime initial) {
  final title = TextEditingController(), note = TextEditingController();
  var date = DateTime(initial.year, initial.month, initial.day);
  var emoji = _eventEmojis.first;
  var yearly = false;
  var busy = false;
  String? error;
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 14),
            Row(children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFF9B7BFF),
                      Color(0xFFFF6BBA)
                    ]),
                    borderRadius: BorderRadius.circular(18)),
                child: Text(emoji, style: const TextStyle(fontSize: 28)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Add an event', style: ts(21, w: FontWeight.w900)),
                  Text('It will show in your calendar and UPCOMING list', style: ts(12, c: C.sub, w: FontWeight.w600)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in _eventEmojis)
                GestureDetector(
                  onTap: () => setSheet(() => emoji = e),
                  child: CircleAvatar(radius: 20, backgroundColor: emoji == e ? _eventColor.withAlpha(80) : Colors.grey.withAlpha(30), child: Text(e, style: const TextStyle(fontSize: 20))),
                ),
            ]),
            const SizedBox(height: 14),
            TextField(controller: title, maxLength: 60, decoration: const InputDecoration(hintText: 'Event name (e.g. Our anniversary)', prefixIcon: Icon(Icons.edit_rounded), counterText: '')),
            const SizedBox(height: 10),
            TextField(controller: note, maxLength: 200, maxLines: 2, decoration: const InputDecoration(hintText: 'Note (optional)', prefixIcon: Icon(Icons.notes_rounded), counterText: '')),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                final d = await showDatePicker(context: sheet, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (d != null) setSheet(() => date = d);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(color: C.cyan.withAlpha(20), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.cyan.withAlpha(110))),
                child: Row(children: [
                  const Icon(Icons.event_rounded, color: C.cyanDark),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${date.day} ${monthNames[date.month - 1]} ${date.year}', style: ts(15, w: FontWeight.w800))),
                  const Icon(Icons.edit_calendar_rounded, color: C.sub, size: 20),
                ]),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: C.pink,
              title: Text('Repeat every year', style: ts(14.5, w: FontWeight.w700)),
              subtitle: Text('For anniversaries and other yearly days', style: ts(12, c: C.sub)),
              value: yearly,
              onChanged: (v) => setSheet(() => yearly = v),
            ),
            if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
            GradBtn(busy ? 'SAVING…' : 'SAVE EVENT',
                icon: Icons.check_circle_outline_rounded,
                height: 52,
                fontSize: 16,
                onTap: busy
                    ? null
                    : () async {
                        setSheet(() {
                          busy = true;
                          error = null;
                        });
                        final e = await eventsService.add(title: title.text, date: date, note: note.text, emoji: emoji, yearly: yearly);
                        if (e != null) {
                          setSheet(() {
                            busy = false;
                            error = e;
                          });
                          return;
                        }
                        if (sheet.mounted) Navigator.pop(sheet, date);
                      }),
          ]),
        ),
      );
    }),
  ).whenComplete(() => disposeLater([
        title,
        note
      ]));
}

// ---------------------------------------------------------------------------
// Month grid: swipe or tap the arrows to change month (slide animation),
// tap the title to jump to any month / year.
// ---------------------------------------------------------------------------
class MonthCalendar extends StatefulWidget {
  final void Function(DateTime)? onDayTap;
  final DateTime? selected;
  const MonthCalendar({super.key, this.onDayTap, this.selected});
  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late DateTime month;
  int _dir = 1;

  @override
  void initState() {
    super.initState();
    final n = clock.now;
    month = DateTime(widget.selected?.year ?? n.year, widget.selected?.month ?? n.month);
  }

  @override
  void didUpdateWidget(covariant MonthCalendar old) {
    super.didUpdateWidget(old);
    final s = widget.selected;
    if (s != null && (old.selected == null || !sameDay(old.selected!, s)) && (s.year != month.year || s.month != month.month)) {
      _dir = DateTime(s.year, s.month).isAfter(month) ? 1 : -1;
      month = DateTime(s.year, s.month);
    }
  }

  void shift(int d) => setState(() {
        _dir = d;
        month = DateTime(month.year, month.month + d);
      });

  void jump(DateTime to) => setState(() {
        _dir = to.isAfter(month) ? 1 : -1;
        month = DateTime(to.year, to.month);
      });

  void _pick() {
    var year = month.year;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: () => setSheet(() => year--), icon: const Icon(Icons.chevron_left_rounded)),
              Text('$year', style: ts(22, w: FontWeight.w900)),
              IconButton(onPressed: () => setSheet(() => year++), icon: const Icon(Icons.chevron_right_rounded)),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (var m = 1; m <= 12; m++)
                GestureDetector(
                  onTap: () {
                    jump(DateTime(year, m));
                    Navigator.pop(sheet);
                  },
                  child: Container(
                    width: 78,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: (year == month.year && m == month.month) ? C.pinkGrad : null,
                      color: (year == month.year && m == month.month) ? null : C.cyan.withAlpha(25),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(child: Text(monthNames[m - 1].substring(0, 3), style: ts(14, w: FontWeight.w800, c: (year == month.year && m == month.month) ? Colors.white : C.ink))),
                  ),
                ),
            ]),
          ]),
        );
      }),
    );
  }

  Widget _circleBtn(IconData i, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(50), blurRadius: 8)
          ]),
          child: Icon(i, color: C.cyanDark),
        ),
      );

  Widget _grid(DateTime today) {
    final first = DateTime(month.year, month.month, 1);
    final lead = first.weekday % 7; // Sunday = 0
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = <int?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= days; d++) d
    ];
    while (cells.length < 42) {
      cells.add(null);
    }

    Widget cell(int? day) {
      if (day == null) return const Expanded(child: SizedBox(height: 50));
      final d = DateTime(month.year, month.month, day);
      final isToday = sameDay(d, today);
      final list = _birthdaysOn(month.year, month.month, day);
      final evs = eventsService.on(d);
      final wev = worldEventsOn(month.month, day);
      final b = list.isNotEmpty;
      final hasEv = evs.isNotEmpty;
      final hasW = wev.isNotEmpty;
      final bToday = isToday && b;
      final sel = widget.selected != null && sameDay(widget.selected!, d);
      final dots = <Color>[
        for (var k = 0; k < list.length; k++) k.isEven ? C.pink : C.cyanDark,
        for (var k = 0; k < evs.length; k++) _eventColor,
        for (var k = 0; k < wev.length; k++) _worldColor,
      ].take(3).toList();
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => widget.onDayTap?.call(d),
          child: SizedBox(
            height: 50,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: bToday ? C.pinkGrad : null,
                    color: bToday ? null : (b ? C.pink.withAlpha(32) : (isToday ? C.cyan : (hasEv ? _eventColor.withAlpha(32) : (hasW ? _worldColor.withAlpha(30) : null)))),
                    border: sel ? Border.all(color: C.cyanDark, width: 2.2) : (b && !bToday ? Border.all(color: C.pink.withAlpha(120)) : (hasEv && !isToday ? Border.all(color: _eventColor.withAlpha(120)) : (hasW && !isToday ? Border.all(color: _worldColor.withAlpha(140)) : null))),
                    boxShadow: bToday
                        ? [
                            BoxShadow(color: C.pink.withAlpha(110), blurRadius: 10)
                          ]
                        : null,
                  ),
                  child: Text('$day', style: ts(14, w: (isToday || b || hasEv || hasW) ? FontWeight.w900 : FontWeight.w500, c: bToday || (isToday && !b) ? Colors.white : (b ? C.pinkDark : (hasEv ? _eventDark : (hasW ? _worldDark : C.ink))))),
                ),
                if (list.length + evs.length > 1)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: C.cyanDark, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white, width: 1.2)),
                      child: Text('${list.length + evs.length}', style: ts(9, w: FontWeight.w900, c: Colors.white)),
                    ),
                  ),
              ]),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final c in dots) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(key: ValueKey('${month.year}-${month.month}'), children: [
      for (var r = 0; r < 6; r++)
        Row(children: [
          for (var k = 0; k < 7; k++) cell(cells[r * 7 + k])
        ]),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(t, style: ts(11, c: C.sub, w: FontWeight.w700)),
      ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: eventsService,
        builder: (context, _) => Live((c) {
          final today = clock.now;
          final isCurrent = month.year == today.year && month.month == today.month;
          final curKey = ValueKey('${month.year}-${month.month}');
          return GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v > 250) shift(-1);
              if (v < -250) shift(1);
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [
                  Color(0xFFE6F8FF),
                  Color(0xFFFFFFFF),
                  Color(0xFFFFEAF5)
                ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 14, offset: const Offset(0, 5))
                ],
              ),
              child: Column(children: [
                Row(children: [
                  _circleBtn(Icons.chevron_left_rounded, () => shift(-1)),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _pick,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('${monthNames[month.month - 1]} ${month.year}', style: ts(18, w: FontWeight.w900)),
                          const Icon(Icons.arrow_drop_down_rounded, color: C.pink),
                        ]),
                      ),
                    ),
                  ),
                  if (!isCurrent)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => jump(DateTime(today.year, today.month)),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(gradient: C.cyanGrad, borderRadius: BorderRadius.circular(12)),
                          child: Text('Today', style: ts(11, w: FontWeight.w900, c: Colors.white)),
                        ),
                      ),
                    ),
                  _circleBtn(Icons.chevron_right_rounded, () => shift(1)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  for (final w in const [
                    'Sun',
                    'Mon',
                    'Tue',
                    'Wed',
                    'Thu',
                    'Fri',
                    'Sat'
                  ])
                    Expanded(child: Center(child: Text(w, style: ts(11.5, w: FontWeight.w800, c: (w == 'Sun' || w == 'Sat') ? C.pink : C.sub)))),
                ]),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == curKey;
                    final tween = Tween<Offset>(begin: Offset(incoming ? _dir.toDouble() : -_dir.toDouble(), 0), end: Offset.zero);
                    return ClipRect(child: SlideTransition(position: tween.animate(anim), child: FadeTransition(opacity: anim, child: child)));
                  },
                  child: _grid(today),
                ),
                const SizedBox(height: 6),
                Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 4, children: [
                  _legend(C.pink, 'Birthday'),
                  _legend(_eventColor, 'Event'),
                  _legend(_worldColor, 'World day'),
                  _legend(C.cyan, 'Today'),
                ]),
              ]),
            ),
          );
        }),
      );
}

// ---------------------------------------------------------------------------
// One birthday in a list
// ---------------------------------------------------------------------------
class BirthdayTile extends StatelessWidget {
  final AppUser u;
  const BirthdayTile(this.u, {super.key});
  @override
  Widget build(BuildContext context) {
    // "today" is judged by THEIR country's date
    final isToday = store.isBirthdayToday(u);
    final d = isToday ? 0 : daysUntil(u.dob);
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
            NameWithTick(u, ts(17, w: FontWeight.w800), suffix: isToday ? ' 🎂' : ''),
            Text('@${u.username}', style: ts(12, c: C.sub)),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(gradient: isToday ? C.pinkGrad : C.cyanGrad, borderRadius: BorderRadius.circular(10)),
                child: Text(countdownText(d), style: ts(11, w: FontWeight.w900, c: Colors.white)),
              ),
              const SizedBox(width: 8),
              Text(shortDate(nextBirthday(u.dob)), style: ts(12, w: FontWeight.w700, c: C.sub)),
            ]),
          ]),
        ),
        if (isToday) IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.pink), tooltip: 'Wish', onPressed: () => openWish(context, u), icon: const Icon(Icons.favorite, color: Colors.white)),
        const SizedBox(width: 4),
        IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.cyanDark), tooltip: 'Gift', onPressed: () => openGift(context, u), icon: const Icon(Icons.card_giftcard, color: Colors.white)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// One of the user's own events in a list
// ---------------------------------------------------------------------------
class EventTile extends StatelessWidget {
  final UserEvent ev;
  final DateTime when;
  const EventTile(this.ev, this.when, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = clock.now;
    final d = DateTime(when.year, when.month, when.day).difference(DateTime(n.year, n.month, n.day)).inDays;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      gradient: d == 0
          ? const LinearGradient(colors: [
              Color(0xFFEADFFF),
              Color(0xFFFFE0F1)
            ])
          : null,
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFF9B7BFF),
                Color(0xFFFF6BBA)
              ]),
              borderRadius: BorderRadius.circular(18)),
          child: Text(ev.emoji, style: const TextStyle(fontSize: 26)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ev.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(16.5, w: FontWeight.w800)),
            if (ev.note.isNotEmpty) Text(ev.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, c: C.sub)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFF9B7BFF),
                      Color(0xFFB690FF)
                    ]),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(countdownText(d), style: ts(11, w: FontWeight.w900, c: Colors.white)),
              ),
              Text(shortDate(when), style: ts(12, w: FontWeight.w700, c: C.sub)),
              if (ev.yearly) Text('🔁 every year', style: ts(11, w: FontWeight.w700, c: _eventDark)),
            ]),
          ]),
        ),
        IconButton(
          tooltip: 'Delete event',
          icon: const Icon(Icons.delete_outline_rounded, color: C.sub),
          onPressed: () async {
            final ok = await confirmDialog(context, title: 'Delete "${ev.title}"?', message: 'It will be removed from your calendar.', confirmLabel: 'Delete', danger: true);
            if (ok) eventsService.remove(ev.id);
          },
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// A world celebration in a list (same date every year, all over the world)
// ---------------------------------------------------------------------------
class WorldEventTile extends StatelessWidget {
  final WorldEvent ev;
  final DateTime when;
  const WorldEventTile(this.ev, this.when, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = clock.now;
    final d = DateTime(when.year, when.month, when.day).difference(DateTime(n.year, n.month, n.day)).inDays;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      gradient: d == 0
          ? const LinearGradient(colors: [
              Color(0xFFFFF0D6),
              Color(0xFFFFE0F1)
            ])
          : null,
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFFFFA726),
                Color(0xFFFFD36B)
              ]),
              borderRadius: BorderRadius.circular(16)),
          child: Text(ev.emoji, style: const TextStyle(fontSize: 24)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ev.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: _worldColor, borderRadius: BorderRadius.circular(10)),
                child: Text(countdownText(d), style: ts(11, w: FontWeight.w900, c: Colors.white)),
              ),
              Text(shortDate(when), style: ts(12, w: FontWeight.w700, c: C.sub)),
              Text('🌍 world day', style: ts(11, w: FontWeight.w700, c: _worldDark)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Calendar screen
// ---------------------------------------------------------------------------
typedef _Entry = ({
  DateTime when,
  int days,
  AppUser? u,
  UserEvent? e,
  WorldEvent? w
});

class CalendarScreen extends StatefulWidget {
  final bool initialUpcoming;
  final DateTime? initialDate;
  const CalendarScreen({super.key, this.initialUpcoming = false, this.initialDate});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late bool upcoming = widget.initialUpcoming;
  late DateTime selected = widget.initialDate ?? clock.now;

  Future<void> _add() async {
    final d = await showAddEventSheet(context, selected);
    if (d != null && mounted) {
      setState(() => selected = d);
      showDoneAlert(context, emoji: '📅', title: 'Event added!', message: 'It is now in your calendar and in the UPCOMING list.');
    }
  }

  Widget _banner() {
    final n = clock.now;
    final friends = store.friends.where(store.birthdayVisible).toList();
    final thisMonth = friends.where((u) => u.dob.month == n.month).length;
    final today = store.todaysBirthdays;
    final evToday = eventsService.on(n);
    final wToday = worldEventsOn(n.month, n.day);
    final up = store.upcomingBirthdays();
    final next = up.isEmpty ? null : up.first;
    String line;
    if (today.isNotEmpty) {
      line = '🎉 Today: ${today.map((u) => u.name).join(', ')}';
    } else if (evToday.isNotEmpty) {
      line = '📅 Today: ${evToday.map((e) => e.title).join(', ')}';
    } else if (wToday.isNotEmpty) {
      line = '${wToday.first.emoji} Today: ${wToday.first.name}';
    } else if (next != null) {
      line = 'Next: ${next.name} · ${countdownText(daysUntil(next.dob))}';
    } else {
      line = 'Add friends or events to see them here';
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24), boxShadow: [
        BoxShadow(color: C.pink.withAlpha(50), blurRadius: 16, offset: const Offset(0, 6))
      ]),
      child: Row(children: [
        const Text('🗓️', style: TextStyle(fontSize: 38)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$thisMonth birthday${thisMonth == 1 ? '' : 's'} in ${monthNames[n.month - 1]}', style: ts(18, w: FontWeight.w900, c: Colors.white)),
            const SizedBox(height: 2),
            Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w700, c: Colors.white)),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(t, style: ts(12, w: FontWeight.w800, c: fg)),
      );

  Widget _monthly() {
    final onDay = _birthdaysOn(selected.year, selected.month, selected.day);
    final evs = eventsService.on(selected);
    final wev = worldEventsOn(selected.month, selected.day);
    final nothing = onDay.isEmpty && evs.isEmpty && wev.isEmpty;
    final day = DateTime(selected.year, selected.month, selected.day);
    return Column(key: const ValueKey('monthly'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MonthCalendar(selected: selected, onDayTap: (d) => setState(() => selected = d)),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(shortDate(selected), style: ts(18, w: FontWeight.w900)),
        _chip('${onDay.length} birthday${onDay.length == 1 ? '' : 's'}', C.pink.withAlpha(30), C.pinkDark),
        _chip('${evs.length} event${evs.length == 1 ? '' : 's'}', _eventColor.withAlpha(35), _eventDark),
        _chip('${wev.length} world day${wev.length == 1 ? '' : 's'}', _worldColor.withAlpha(40), _worldDark),
      ]),
      const SizedBox(height: 8),
      if (nothing) const EmptyNote('Nothing on this day.'),
      for (final u in onDay) BirthdayTile(u),
      for (final e in evs) EventTile(e, day),
      for (final w in wev) WorldEventTile(w, day),
      const SizedBox(height: 6),
      GradBtn('ADD EVENT ON ${shortDate(selected).toUpperCase()}',
          icon: Icons.add_circle_outline_rounded,
          height: 46,
          fontSize: 14,
          gradient: const LinearGradient(colors: [
            Color(0xFF9B7BFF),
            Color(0xFFFF6BBA)
          ]),
          onTap: _add),
    ]);
  }

  Widget _section(String title, List<_Entry> list) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 0, 8),
        child: Row(children: [
          Text(title, style: ts(17, w: FontWeight.w900)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: C.cyan.withAlpha(35), borderRadius: BorderRadius.circular(10)),
            child: Text('${list.length}', style: ts(12, w: FontWeight.w900, c: C.cyanDark)),
          ),
        ]),
      ),
      for (final x in list)
        if (x.u != null) BirthdayTile(x.u!) else if (x.e != null) EventTile(x.e!, x.when) else WorldEventTile(x.w!, x.when),
    ]);
  }

  Widget _upcomingView() {
    final now = clock.now;
    final today0 = DateTime(now.year, now.month, now.day);
    final entries = <_Entry>[];
    for (final u in store.friends.where(store.birthdayVisible)) {
      entries.add((
        when: nextBirthday(u.dob),
        days: daysUntil(u.dob),
        u: u,
        e: null,
        w: null
      ));
    }
    for (final x in eventsService.upcoming(now)) {
      entries.add((
        when: x.when,
        days: x.when.difference(today0).inDays,
        u: null,
        e: x.e,
        w: null
      ));
    }
    // world celebrations of the next 31 days
    for (final w in kWorldEvents) {
      DateTime? when;
      for (var y = now.year; y <= now.year + 4 && when == null; y++) {
        final d = DateTime(y, w.month, w.day);
        if (d.month == w.month && !d.isBefore(today0)) when = d; // 29 February only exists in leap years
      }
      if (when == null) continue;
      final days = when.difference(today0).inDays;
      if (days <= 31) {
        entries.add((
          when: when,
          days: days,
          u: null,
          e: null,
          w: w
        ));
      }
    }
    entries.sort((a, b) => a.days != b.days ? a.days.compareTo(b.days) : a.when.compareTo(b.when));
    return Column(key: const ValueKey('upcoming'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (entries.isEmpty) const EmptyNote('Nothing coming up yet. Add friends, or tap ADD EVENT.'),
      _section('Today 🎉', entries.where((x) => x.days == 0).toList()),
      _section('This week', entries.where((x) => x.days > 0 && x.days <= 7).toList()),
      _section('This month', entries.where((x) => x.days > 7 && x.days <= 31).toList()),
      _section('Later', entries.where((x) => x.days > 31).toList()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: C.pink,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text('ADD EVENT', style: ts(14, w: FontWeight.w900, c: Colors.white)),
      ),
      body: ListenableBuilder(
        listenable: eventsService,
        builder: (context, _) => Live((c) => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 96), children: [
              _banner(),
              const SizedBox(height: 14),
              PillTabs<bool>(
                items: const [
                  (
                    false,
                    'MONTHLY',
                    Icons.calendar_month_rounded
                  ),
                  (
                    true,
                    'UPCOMING',
                    Icons.view_agenda_rounded
                  )
                ],
                value: upcoming,
                onChanged: (v) => setState(() => upcoming = v),
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim), child: child)),
                child: upcoming ? _upcomingView() : _monthly(),
              ),
            ])),
      ),
    );
  }
}
