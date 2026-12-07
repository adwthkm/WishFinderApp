import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'store.dart';

/// How often an open app says "I am here" (seconds): every 5 minutes (keeps the free database quota safe).
const int kHeartbeatSeconds = 300;

/// A person counts as online while their last sign of life is younger than this (seconds).
/// A killed app never says "offline", so this is how long it takes to show offline then.
const int kOnlineWindowSeconds = 420;

final PresenceService presence = PresenceService();

class _Seen {
  final bool flagOnline;
  final int lastSeen; // ms since 1970 (UTC)
  const _Seen(this.flagOnline, this.lastSeen);
}

/// Online / offline of every person, kept in a small document of its own: `presence/<username>`.
///  • MY document: written while the app is on screen (every [kHeartbeatSeconds]), "offline" as soon as the app
///    goes to the background, and at logout. If I switched "Online Status" off, I always write "offline".
///  • OTHER people: screens ask for the people they show ([use] / [release]); only those documents are listened to.
class PresenceService with WidgetsBindingObserver {
  final _db = FirebaseFirestore.instance;
  String? _me;
  Timer? _beat, _expire;
  bool _foreground = true, _lastShow = true;
  String _lastState = '';
  int _lastWrite = 0;

  final Map<Object, Set<String>> _owners = {};
  final Map<String, StreamSubscription> _subs = {};
  final Map<String, _Seen> _seen = {};

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('presence');
  int get _now => clock.nowUtc.millisecondsSinceEpoch;

  bool _effective(_Seen? s) => s != null && s.flagOnline && _now - s.lastSeen <= kOnlineWindowSeconds * 1000;

  /// What is known right now about [name] (false when unknown).
  bool cachedOnline(String name) => _effective(_seen[name]);

  // ---------------- my own presence ----------------
  void start(String username) {
    stop();
    _me = username;
    _foreground = true;
    _lastShow = store.user?.showOnline ?? true;
    _lastState = '';
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onStore);
    _beat = Timer.periodic(const Duration(seconds: kHeartbeatSeconds), (_) => _write());
    _write(force: true);
  }

  /// Stops everything (login screen / account change). Does not write.
  void stop() {
    _beat?.cancel();
    _beat = null;
    _expire?.cancel();
    _expire = null;
    if (_me != null) {
      WidgetsBinding.instance.removeObserver(this);
      store.removeListener(_onStore);
    }
    _me = null;
    for (final s in _subs.values) {
      s.cancel();
    }
    _subs.clear();
    _seen.clear();
  }

  /// Called before logout: writes "offline" while the person is still signed in.
  Future<void> goOffline() async {
    _foreground = false;
    await _write(force: true);
  }

  /// "Online Status" was switched in Settings.
  void _onStore() {
    final u = store.user;
    if (u == null || _me == null) return;
    if (u.showOnline != _lastShow) {
      _lastShow = u.showOnline;
      _write(force: true);
    }
  }

  Future<void> _write({bool force = false}) async {
    final me = _me;
    final u = store.user;
    if (me == null || u == null) return;
    final on = _foreground && u.showOnline;
    final state = on ? 'online' : 'offline';
    // an unchanged "offline" is not written again and again
    if (!on && !force && _lastState == 'offline' && _now - _lastWrite < 300000) return;
    try {
      await _col.doc(me).set({
        'username': me,
        'state': state,
        'lastSeen': _now
      });
      _lastState = state;
      _lastWrite = _now;
    } catch (e, s) {
      reportError(e, s, where: 'presence write');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_me == null) return;
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      _write(force: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      _foreground = false;
      _write(force: true); // best effort: the phone may freeze the app first; the time limit covers that
    }
    // "inactive" (the notification shade, a permission box…) does NOT make anybody offline
  }

  // ---------------- other people ----------------
  /// A screen says which people it shows. Calling it again with a new list is fine (it only listens to what changed).
  void use(Object owner, Iterable<String> names) {
    _owners[owner] = {
      for (final n in names)
        if (n.isNotEmpty && n != _me) n
    };
    _sync();
  }

  /// The screen is gone (or hidden): its people are no longer listened to.
  void release(Object owner) {
    if (_owners.remove(owner) != null) _sync();
  }

  void _sync() {
    final want = <String>{
      for (final s in _owners.values) ...s
    };
    for (final n in _subs.keys.toList()) {
      if (!want.contains(n)) _subs.remove(n)?.cancel();
    }
    for (final n in want) {
      if (_subs.containsKey(n) || _me == null) continue;
      _subs[n] = _col.doc(n).snapshots().listen((d) => _got(n, d), onError: (Object e, StackTrace s) => reportError(e, s, where: 'presence listener'));
    }
    if (want.isEmpty || _me == null) {
      _expire?.cancel();
      _expire = null;
    } else {
      // an app that was killed sends nothing, so "too old" has to be noticed locally
      _expire ??= Timer.periodic(const Duration(seconds: 30), (_) {
        for (final n in _subs.keys) {
          _publish(n);
        }
      });
    }
  }

  void _got(String n, DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data();
    _seen[n] = j == null ? const _Seen(false, 0) : _Seen(j['state'] == 'online', (j['lastSeen'] as num?)?.toInt() ?? 0);
    _publish(n);
  }

  void _publish(String n) => store.applyPresence(n, _effective(_seen[n]));
}
