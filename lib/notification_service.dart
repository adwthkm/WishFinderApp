import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'clock.dart';
import 'country_zones.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'store.dart';

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// Schedules real, outside-the-app device notifications for a friend's
/// birthday. Wrapped so a missing platform setup never crashes the app — it
/// just does nothing.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Future<void>? _initing;

  Future<void> init() => _initing ??= _doInit();

  Future<void> _doInit() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
      _ready = true;
    } catch (e, s) {
      _initing = null; // try again next time
      reportError(e, s, where: 'notification init');
    }
  }

  int _idFor(String username) => username.hashCode & 0x7fffffff;

  /// 9:00 AM on the friend's next birthday, in the PLAYER'S country time zone.
  tz.TZDateTime _nineAm(DateTime dob) {
    final loc = zoneForCountry(store.user?.nationality);
    final nowUtc = clock.nowUtc;
    tz.TZDateTime at(int y) {
      final day = (dob.month == 2 && dob.day == 29 && !_leap(y)) ? 28 : dob.day;
      if (loc != null) return tz.TZDateTime(loc, y, dob.month, day, 9);
      return tz.TZDateTime.utc(y, dob.month, day, 9).subtract(Duration(minutes: clock.deviceOffsetMinutes));
    }

    final y = clock.now.year;
    var w = at(y);
    if (!w.isAfter(nowUtc)) w = at(y + 1);
    return w;
  }

  /// Safe to call repeatedly (e.g. every app start) — it replaces the
  /// previously scheduled reminder with the freshly computed date.
  Future<void> scheduleBirthday(AppUser friend) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.zonedSchedule(
        _idFor(friend.username),
        "🎂 It's ${friend.name}'s birthday today!",
        'Open Wish Finder to send them a Wish or a Gift 💖',
        _nineAm(friend.dob),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'birthdays',
            'Birthday reminders',
            channelDescription: 'Reminders for friends\' birthdays',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dateAndTime, // repeats every year
      );
    } catch (e, s) {
      reportError(e, s, where: 'schedule birthday');
    }
  }

  Future<void> cancelBirthday(String username) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancel(_idFor(username));
    } catch (e, s) {
      reportError(e, s, where: 'cancel birthday');
    }
  }
}
