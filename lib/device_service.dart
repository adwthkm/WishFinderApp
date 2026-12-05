import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'store.dart';

class DeviceInfo {
  final String id, deviceId, name;
  final DateTime lastActive;
  final bool current;
  const DeviceInfo(this.id, this.deviceId, this.name, this.lastActive, this.current);
}

final DeviceService devices = DeviceService();

/// Every phone / browser that is logged in to the account is listed in
/// `devices`. A device can be logged out from another one: it receives the
/// request while the app is running (or the next time it is opened).
/// The "last active" time is refreshed only every 45 minutes.
class DeviceService extends ChangeNotifier {
  DeviceService() {
    store.addListener(_onStore);
    _onStore();
  }

  final _db = FirebaseFirestore.instance;
  String? _uid, _deviceId;
  StreamSubscription? _all, _own;
  Timer? _beat;
  List<DeviceInfo> items = [];

  void ensureStarted() {}

  Future<String> _id() async {
    if (_deviceId != null) return _deviceId!;
    final p = await SharedPreferences.getInstance();
    var id = p.getString('device_id');
    if (id == null) {
      const a = 'abcdefghijklmnopqrstuvwxyz0123456789';
      final r = Random.secure();
      id = List.generate(20, (_) => a[r.nextInt(a.length)]).join();
      await p.setString('device_id', id);
    }
    return _deviceId = id;
  }

  String get _name {
    if (kIsWeb) return 'Web browser';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android phone';
      case TargetPlatform.iOS:
        return 'iPhone';
      case TargetPlatform.windows:
        return 'Windows PC';
      case TargetPlatform.macOS:
        return 'Mac';
      case TargetPlatform.linux:
        return 'Linux PC';
      default:
        return 'Device';
    }
  }

  Future<void> _onStore() async {
    final uid = store.user?.authUid;
    if (uid == _uid) return;
    _all?.cancel();
    _own?.cancel();
    _beat?.cancel();
    _uid = uid;
    items = [];
    if (uid == null) {
      notifyListeners();
      return;
    }
    try {
      final id = await _id();
      final ref = _db.collection('devices').doc('${uid}_$id');
      final snap = await ref.get();
      if (snap.data()?['logoutRequested'] == true) {
        // another device asked this one to log out while it was closed
        await ref.update({
          'active': false,
          'logoutRequested': false
        });
        await store.logout();
        return;
      }
      await ref.set({
        'uid': uid,
        'deviceId': id,
        'name': _name,
        'active': true,
        'logoutRequested': false,
        'createdAt': snap.data()?['createdAt'] ?? clock.nowStamp.toIso8601String(),
        'lastActive': clock.nowStamp.toIso8601String(),
      }, SetOptions(merge: true));
      _own = ref.snapshots().listen((s) async {
        if (s.data()?['logoutRequested'] == true) {
          await ref.update({
            'active': false,
            'logoutRequested': false
          });
          await store.logout();
        }
      }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'device listener'));
      _all = _db.collection('devices').where('uid', isEqualTo: uid).snapshots().listen((snap) {
        items = [
          for (final d in snap.docs)
            if (d.data()['active'] == true)
              DeviceInfo(
                d.id,
                (d.data()['deviceId'] ?? '') as String,
                (d.data()['name'] ?? 'Device') as String,
                DateTime.tryParse((d.data()['lastActive'] ?? '') as String) ?? clock.nowUtc,
                d.id == '${uid}_$id',
              ),
        ]..sort((a, b) => b.lastActive.compareTo(a.lastActive));
        notifyListeners();
      }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'devices list'));
      _beat = Timer.periodic(const Duration(minutes: 45), (_) {
        ref.update({
          'lastActive': clock.nowStamp.toIso8601String()
        }).catchError((Object e, StackTrace s) => reportError(e, s, where: 'device heartbeat'));
      });
    } catch (e, s) {
      reportError(e, s, where: 'device register');
    }
  }

  /// Called right before this device logs out.
  Future<void> markLoggedOut() async {
    final uid = _uid, id = _deviceId;
    if (uid == null || id == null) return;
    try {
      await _db.collection('devices').doc('${uid}_$id').update({
        'active': false
      });
    } catch (e, s) {
      reportError(e, s, where: 'device logout');
    }
  }

  /// Asks another device to log out.
  Future<void> logoutDevice(DeviceInfo d) async {
    if (d.current) {
      await store.logout();
      return;
    }
    await _db.collection('devices').doc(d.id).update({
      'logoutRequested': true
    });
  }

  /// Logs out every device except this one.
  Future<int> logoutOthers() async {
    final others = items.where((d) => !d.current).toList();
    if (others.isEmpty) return 0;
    final b = _db.batch();
    for (final d in others) {
      b.update(_db.collection('devices').doc(d.id), {
        'logoutRequested': true
      });
    }
    await b.commit();
    return others.length;
  }
}
