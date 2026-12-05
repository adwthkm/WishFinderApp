import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

class _AgeResult {
  final int years, months, days, hours, minutes, seconds; // detailed age
  final int totalYears, totalMonths, totalDays, totalHours, totalMinutes, totalSeconds;
  const _AgeResult({
    required this.years,
    required this.months,
    required this.days,
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.totalYears,
    required this.totalMonths,
    required this.totalDays,
    required this.totalHours,
    required this.totalMinutes,
    required this.totalSeconds,
  });
}

/// Calendar-accurate age between [birth] and [now] (borrowing real month
/// lengths), plus each unit's total for the whole lifetime.
_AgeResult _compute(DateTime birth, DateTime now) {
  var years = now.year - birth.year;
  var months = now.month - birth.month;
  var days = now.day - birth.day;
  var hours = now.hour - birth.hour;
  var minutes = now.minute - birth.minute;
  var seconds = now.second - birth.second;
  if (seconds < 0) {
    seconds += 60;
    minutes--;
  }
  if (minutes < 0) {
    minutes += 60;
    hours--;
  }
  if (hours < 0) {
    hours += 24;
    days--;
  }
  if (days < 0) {
    days += DateTime(now.year, now.month, 0).day; // length of the previous month
    months--;
  }
  if (months < 0) {
    months += 12;
    years--;
  }
  final diff = now.difference(birth);
  return _AgeResult(
    years: years,
    months: months,
    days: days,
    hours: hours,
    minutes: minutes,
    seconds: seconds,
    totalYears: years,
    totalMonths: years * 12 + months,
    totalDays: diff.inDays,
    totalHours: diff.inHours,
    totalMinutes: diff.inMinutes,
    totalSeconds: diff.inSeconds,
  );
}

String _t12(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
}

String _d(DateTime d) => '${d.day} ${monthNames[d.month - 1]} ${d.year}';

class AgeCalculatorScreen extends StatefulWidget {
  const AgeCalculatorScreen({super.key});
  @override
  State<AgeCalculatorScreen> createState() => _AgeCalculatorScreenState();
}

class _AgeCalculatorScreenState extends State<AgeCalculatorScreen> {
  // "Today" starts as the player's in-app (country) date and time — not the device's.
  late DateTime todayDate = clock.now;
  late TimeOfDay todayTime = TimeOfDay.fromDateTime(clock.now);
  bool todayEdited = false; // untouched = use the exact current moment (with seconds)
  DateTime? birthDate;
  TimeOfDay birthTime = const TimeOfDay(hour: 0, minute: 0);
  _AgeResult? result;
  String? error;

  // The result keeps counting: the minutes and seconds move every second.
  Timer? _tick;
  DateTime? _birthAt, _baseNow;
  Stopwatch? _since;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _stopCounting() {
    _tick?.cancel();
    _tick = null;
    _birthAt = null;
  }

  Future<DateTime?> _pickDate(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(1800),
        lastDate: DateTime(2200),
      );

  Future<TimeOfDay?> _pickTime(TimeOfDay initial) => showTimePicker(
        context: context,
        initialTime: initial,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: false), // AM / PM
          child: w!,
        ),
      );

  void _confirm() {
    _stopCounting();
    if (birthDate == null) {
      setState(() {
        error = 'Please select the BIRTH DATE.';
        result = null;
      });
      return;
    }
    final now = todayEdited ? DateTime(todayDate.year, todayDate.month, todayDate.day, todayTime.hour, todayTime.minute) : clock.now;
    final birth = DateTime(birthDate!.year, birthDate!.month, birthDate!.day, birthTime.hour, birthTime.minute);
    if (birth.isAfter(now)) {
      setState(() {
        error = 'The birth date & time must be before today\'s date & time.';
        result = null;
      });
      return;
    }
    // From here on the "now" moves forward by itself.
    _birthAt = birth;
    _baseNow = now;
    _since = Stopwatch()..start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _birthAt == null) return;
      final moved = _baseNow!.add(_since!.elapsed);
      setState(() => result = _compute(_birthAt!, moved));
    });
    setState(() {
      error = null;
      result = _compute(birth, now);
    });
  }

  Widget _pickTile(IconData icon, String label, String value, VoidCallback onTap, {bool placeholder = false}) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.cyan.withAlpha(90))),
          child: Row(children: [
            Icon(icon, color: C.pink, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: ts(11, c: C.sub, w: FontWeight.w700)),
                Text(value, style: ts(15, w: FontWeight.w800, c: placeholder ? C.sub : C.ink)),
              ]),
            ),
            const Icon(Icons.edit_calendar_outlined, size: 18, color: C.cyanDark),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = result;
    return Scaffold(
      appBar: AppBar(title: const AppTitle('Age Calculator', Icons.calculate_rounded)),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Today's date & time", style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: _pickTile(Icons.today_rounded, "TODAY'S DATE", _d(todayDate), () async {
                  final p = await _pickDate(todayDate);
                  if (p != null) {
                    setState(() {
                      todayDate = p;
                      todayEdited = true;
                    });
                  }
                }),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _pickTile(Icons.access_time_rounded, "TODAY'S TIME", _t12(todayTime), () async {
                  final p = await _pickTime(todayTime);
                  if (p != null) {
                    setState(() {
                      todayTime = p;
                      todayEdited = true;
                    });
                  }
                }),
              ),
            ]),
            if (!todayEdited)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Using the current moment of your country — tap to change.', style: ts(11, c: C.sub)),
              ),
            const SizedBox(height: 16),
            Text('Birth date & time', style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: _pickTile(Icons.cake_rounded, 'BIRTH DATE', birthDate == null ? 'Select date' : _d(birthDate!), () async {
                  final p = await _pickDate(birthDate ?? DateTime(2000, 1, 1));
                  if (p != null) setState(() => birthDate = p);
                }, placeholder: birthDate == null),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _pickTile(Icons.access_time_filled_rounded, 'BIRTH TIME', _t12(birthTime), () async {
                  final p = await _pickTime(birthTime);
                  if (p != null) setState(() => birthTime = p);
                }),
              ),
            ]),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w700)),
              ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: GradBtn('CONFIRM', icon: Icons.check_circle_rounded, height: 50, fontSize: 17, onTap: _confirm)),
          ]),
        ),
        if (r != null) ...[
          const SizedBox(height: 14),
          // ---- i) Detailed age ----
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(26)),
            child: Column(children: [
              Text('DETAILED AGE', style: ts(12, w: FontWeight.w900, c: Colors.white)),
              const SizedBox(height: 6),
              Text('${r.years} Years  ${r.months} Months  ${r.days} Days', textAlign: TextAlign.center, style: ts(22, w: FontWeight.w900, c: Colors.white)),
              const SizedBox(height: 12),
              Row(children: [
                _mini('${r.hours}', 'Hours'),
                const SizedBox(width: 8),
                _mini('${r.minutes}', 'Minutes'),
                const SizedBox(width: 8),
                _mini('${r.seconds}', 'Seconds'),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          // ---- ii) Individual totals ----
          Text('Individual totals', style: ts(18, w: FontWeight.w900)),
          const SizedBox(height: 8),
          _total('A', 'Total Years', r.totalYears, Icons.event_rounded, C.pink),
          _total('B', 'Total Months', r.totalMonths, Icons.calendar_month_rounded, C.cyanDark),
          _total('C', 'Total Days', r.totalDays, Icons.wb_sunny_rounded, Colors.orange),
          _total('D', 'Total Hours', r.totalHours, Icons.schedule_rounded, C.green),
          _total('E', 'Total Minutes', r.totalMinutes, Icons.timer_rounded, C.pinkDark),
          _total('F', 'Total Seconds', r.totalSeconds, Icons.bolt_rounded, C.gold),
        ],
      ]),
    );
  }

  Widget _mini(String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text(value, style: ts(22, w: FontWeight.w900, c: C.pinkDark)),
            Text(label, style: ts(11, w: FontWeight.w700, c: C.sub)),
          ]),
        ),
      );

  Widget _total(String letter, String title, int n, IconData icon, Color color) {
    final short = formatBig(n);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        CircleAvatar(radius: 22, backgroundColor: color.withAlpha(35), child: Icon(icon, color: color)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$letter) $title', style: ts(13, w: FontWeight.w800, c: C.sub)),
            // exact number first …
            Text(withCommas(n), style: ts(22, w: FontWeight.w900)),
            // … then the short form (Thousand / Million / Billion / Trillion)
            if (short.isNotEmpty) Text('≈ $short', style: ts(14, w: FontWeight.w800, c: color)),
          ]),
        ),
      ]),
    );
  }
}
