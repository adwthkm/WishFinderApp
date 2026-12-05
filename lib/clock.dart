import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:timezone/timezone.dart' as tz;
import 'country_zones.dart';
import 'error_reporter.dart';

final AppClock clock = AppClock();

/// The app's trusted clock.
///
/// It asks Google's server for the time, then counts on with a monotonic
/// stopwatch — so changing the phone's date or time does nothing.
/// [now] is that moment shown in the time zone of the player's COUNTRY
/// (chosen at sign-up, daylight saving included). If the country is unknown
/// the phone's time zone is used. Every "today", birthday, reset or streak in
/// the app is based on [now].
///
/// The server is asked only at login and when the app comes back to the
/// foreground (at most every 10 minutes) — not on a timer.
class AppClock with WidgetsBindingObserver {
  DateTime? _serverUtc;
  final Stopwatch _sw = Stopwatch()..start();
  Duration _swAtSync = Duration.zero;
  Duration _lastSyncAt = Duration.zero;
  bool _observing = false;
  tz.Location? _loc;
  Future<bool>? _syncing; // one sync at a time — callers share it

  bool get synced => _serverUtc != null;

  /// Server time in UTC (the phone's clock until the first sync finishes).
  DateTime get nowUtc {
    final base = _serverUtc;
    if (base == null) return DateTime.now().toUtc();
    return base.add(_sw.elapsed - _swAtSync);
  }

  /// The exact moment, to store with a record. Show it with [local].
  DateTime get nowStamp => nowUtc;

  /// A stored time shown in the player's country time. Old records (saved
  /// as plain wall-clock time) are returned as they are.
  DateTime local(DateTime t) {
    if (!t.isUtc) return t;
    final l = _loc;
    if (l == null) {
      final d = t.toLocal();
      return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);
    }
    final z = tz.TZDateTime.from(t, l);
    return DateTime(z.year, z.month, z.day, z.hour, z.minute, z.second);
  }

  /// A wall clock in a place [offsetMinutes] away from UTC.
  DateTime wall(int offsetMinutes) {
    final u = nowUtc.add(Duration(minutes: offsetMinutes));
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
  }

  /// A wall clock in the time zone [l] (daylight saving included).
  DateTime wallIn(tz.Location l) {
    final t = tz.TZDateTime.from(nowUtc, l);
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  int get deviceOffsetMinutes => DateTime.now().timeZoneOffset.inMinutes;

  /// The four countries of the United Kingdom (and the old "United Kingdom") all use London time.
  static const Set<String> _ukNames = {
    'England',
    'Scotland',
    'Wales',
    'Northern Ireland',
    'United Kingdom'
  };

  /// The time zone of a country. If the table in country_zones.dart has no entry for a UK country,
  /// Europe/London is used (daylight saving included).
  tz.Location? _zoneFor(String? countryName) {
    final z = zoneForCountry(countryName);
    if (z != null) return z;
    if (countryName != null && _ukNames.contains(countryName)) {
      try {
        return tz.getLocation('Europe/London');
      } catch (e, s) {
        reportError(e, s, where: 'london zone');
      }
    }
    return null;
  }

  /// Set once the player's profile is known.
  void setCountry(String? countryName) => _loc = _zoneFor(countryName);

  /// Minutes from UTC in the player's country right now.
  int get offsetMinutes {
    final l = _loc;
    if (l == null) return deviceOffsetMinutes;
    return tz.TZDateTime.from(nowUtc, l).timeZoneOffset.inMinutes;
  }

  /// Server time in the player's country. Use instead of `DateTime.now()`.
  DateTime get now => _loc == null ? wall(deviceOffsetMinutes) : wallIn(_loc!);

  /// Asks the server for the time (1 tiny write + 1 read). Calls that arrive
  /// while a sync is running simply wait for that same sync.
  Future<bool> sync() => _syncing ??= _doSync().whenComplete(() => _syncing = null);

  Future<bool> _doSync() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return false;
    try {
      final ref = FirebaseFirestore.instance.collection('clock').doc(u.uid);
      final t0 = _sw.elapsed;
      await ref.set({
        't': FieldValue.serverTimestamp()
      });
      final snap = await ref.get(const GetOptions(source: Source.server));
      final t1 = _sw.elapsed;
      final ts = snap.data()?['t'];
      if (ts is Timestamp) {
        _serverUtc = ts.toDate().toUtc();
        // the server stamped the moment somewhere between t0 and t1 — take the middle
        _swAtSync = t0 + Duration(microseconds: (t1 - t0).inMicroseconds ~/ 2);
        _lastSyncAt = _sw.elapsed;
        return true;
      }
    } catch (e, s) {
      reportError(e, s, where: 'clock sync');
    }
    return false;
  }

  /// True once the server time is known (tries to fetch it if needed).
  Future<bool> ensure() async => synced ? true : await sync();

  /// Call at login: syncs now and again whenever the app comes back to the foreground.
  void start() {
    sync();
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
  }

  void stop() {
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _sw.elapsed - _lastSyncAt > const Duration(minutes: 10)) {
      sync();
    }
  }
}

/// Is a person born on [dob] at least [years] old today?
bool isAtLeastAge(DateTime dob, int years) {
  final n = clock.now;
  var age = n.year - dob.year;
  if (n.month < dob.month || (n.month == dob.month && n.day < dob.day)) age--;
  return age >= years;
}

/// The latest date of birth that is still [years] years old or more.
DateTime latestBirthDateFor(int years) {
  final n = clock.now;
  return DateTime(n.year - years, n.month, n.day);
}
