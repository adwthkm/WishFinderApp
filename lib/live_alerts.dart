import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'store.dart';

final LiveAlerts liveAlerts = LiveAlerts();

/// Real phone alerts for new messages, wishes, gifts, game invitations,
/// stories and friend requests. They appear while the app is open or still
/// running in the background (on the free plan nothing can wake a fully
/// closed app).
class LiveAlerts {
  final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  bool _on = false;
  Future<bool>? _init;
  final Set<String> _seen = {};
  DateTime? _since;
  int _id = 5000;

  Future<bool> _ensureInit() => _init ??= _doInit();

  Future<bool> _doInit() async {
    try {
      await _p.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ));
      return true;
    } catch (e, s) {
      reportError(e, s, where: 'alerts init');
      return false;
    }
  }

  Future<void> attach() async {
    if (kIsWeb || _on) return;
    _on = true;
    _since = clock.now.subtract(const Duration(seconds: 5));
    _seen.clear();
    if (await _ensureInit()) {
      try {
        await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission(); // Android 13+
      } catch (e, s) {
        reportError(e, s, where: 'alerts permission');
      }
    }
    if (_on) store.addListener(_check);
  }

  void detach() {
    store.removeListener(_check);
    _on = false;
    _seen.clear();
  }

  void _check() {
    if (store.user == null) return;
    final me = store.me.username;
    for (final n in store.notifications) {
      if (n.read || n.to != me) continue;
      if (_since != null && n.time.isBefore(_since!)) continue;
      final key = '${n.rawTime.isNotEmpty ? n.rawTime : n.time.toIso8601String()}|${n.title}';
      if (!_seen.add(key)) continue;
      if (!store.me.notificationsOn) continue; // the player turned notifications off: no phone alert
      _show(n);
    }
  }

  Future<void> _show(AppNotification n) async {
    if (!await _ensureInit()) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'wishfinder_alerts',
        'WISH FINDER alerts',
        channelDescription: 'Messages, wishes, gifts, game invitations and stories',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
    );
    try {
      await _p.show(_id++, n.title, n.body, details);
    } catch (e, s) {
      reportError(e, s, where: 'show alert');
    }
  }
}
