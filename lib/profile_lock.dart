import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'mailbox_service.dart';
import 'minor.dart';
import 'models.dart';
import 'store.dart';

/// open = anybody can open it, key = the 5-letter key is needed, hidden = not shown in this search at all.
enum Gate {
  open,
  key,
  hidden
}

final ProfileLockService profileLock = ProfileLockService();

/// The profile key.
///  - profileKeys (my own document): my key, only I can read it.
///  - keyIndex (one document per key): makes every key unique, nobody can read it.
///  - keyCheck (user name + key): a viewer can only ASK "does this exist?" with a typed key.
/// Admins (the main admin and the accounts listed in meta/admins) never need a key.
class ProfileLockService extends ChangeNotifier {
  ProfileLockService() {
    store.addListener(_onStore);
  }

  final _db = FirebaseFirestore.instance;
  final Set<String> _unlocked = {};
  String? _me, _key;
  int _wrong = 0, _blockedUntil = 0;
  bool _admin = false;

  /// Is the signed-in account an admin? (they open every profile without a key)
  bool get isAdminViewer => _admin;

  void _onStore() {
    final u = store.user?.username;
    if (u == _me) return;
    _me = u;
    _key = null;
    _unlocked.clear();
    _wrong = 0;
    _blockedUntil = 0;
    _admin = store.user?.authUid == kAdminUid;
    if (u != null && !_admin) _loadAdmin(u);
    notifyListeners();
  }

  /// Support admins are listed in meta/admins (uids).
  Future<void> _loadAdmin(String forUser) async {
    try {
      final uid = store.user?.authUid;
      if (uid == null) return;
      final d = await _db.collection('meta').doc('admins').get();
      final uids = ((d.data()?['uids'] as List?) ?? const []).cast<String>();
      if (_me != forUser) return; // the account changed meanwhile
      if (uids.contains(uid)) {
        _admin = true;
        notifyListeners();
      }
    } catch (e, s) {
      reportError(e, s, where: 'profile lock admin check');
    }
  }

  /// Opens a profile for this session (used after a QR scan).
  void unlock(String username) {
    _unlocked.add(username);
    notifyListeners();
  }

  /// What a search for [query] shows for [u]. Admins, friends, myself and unlocked profiles are always open.
  Gate gate(AppUser u, String query) {
    if (store.user == null || _admin) return Gate.open;
    if (u.username == store.me.username || store.isFriend(u.username) || _unlocked.contains(u.username)) return Gate.open;
    final s = query.trim().toLowerCase().replaceAll('@', '');
    final minor = isMinorUser(u);
    final lockName = u.lockName || minor; // accounts under 18 are always locked
    final lockId = u.lockId || minor;
    if (s.isNotEmpty && '${u.userId}' == s) return lockId ? Gate.key : Gate.open;
    if (!lockName) return Gate.open;
    return (s.isNotEmpty && u.username == s) ? Gate.key : Gate.hidden;
  }

  /// Is [u]'s profile picture (and banner) hidden from the signed-in person?
  /// Only when the owner (an adult) locked the profile AND chose to hide the picture,
  /// and the viewer is a stranger: not the owner, not a friend, not an admin, and has not entered the key.
  bool photoHidden(AppUser u) {
    if (store.user == null || !u.hidePhoto) return false;
    if (!(u.lockName || u.lockId)) return false;
    if (_admin || u.username == store.me.username || store.isFriend(u.username) || _unlocked.contains(u.username)) return false;
    return true;
  }

  /// null = the key is right (the profile is opened), otherwise the text to show.
  Future<String?> verify(String username, String input) async {
    final k = input.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{5}$').hasMatch(k)) return 'The key has 5 letters (A to Z).';
    final now = clock.nowUtc.millisecondsSinceEpoch;
    if (now < _blockedUntil) return 'Too many wrong keys. Try again in ${((_blockedUntil - now) / 1000).ceil()} seconds.';
    try {
      final d = await _db.collection('keyCheck').doc('${username}_$k').get();
      if (d.exists) {
        _wrong = 0;
        _unlocked.add(username);
        notifyListeners();
        return null;
      }
    } catch (e, s) {
      reportError(e, s, where: 'profile key check');
      return 'Could not check the key. Please try again.';
    }
    _wrong++;
    if (_wrong >= 5) {
      _wrong = 0;
      _blockedUntil = now + 120000;
      return 'Wrong key. Too many tries, please wait 2 minutes.';
    }
    final left = 5 - _wrong;
    return 'Wrong key. $left ${left == 1 ? 'try' : 'tries'} left.';
  }

  String _randomKey() {
    final l = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')..shuffle(Random.secure());
    return l.take(5).join(); // 5 different letters
  }

  /// MY key. It is created the first time it is needed (a taken key is simply replaced by another one).
  Future<String?> myKey() async {
    final me = store.user?.username;
    if (me == null) return null;
    if (_key != null) return _key;
    try {
      final ref = _db.collection('profileKeys').doc(me);
      final s = await ref.get();
      final k = s.data()?['key'];
      if (k is String && k.length == 5) return _key = k;
      for (var i = 0; i < 40; i++) {
        final key = _randomKey();
        try {
          final b = _db.batch();
          b.set(_db.collection('keyIndex').doc(key), {
            'owner': me
          }); // refused when the key already exists
          b.set(_db.collection('keyCheck').doc('${me}_$key'), {
            'owner': me
          });
          b.set(ref, {
            'username': me,
            'key': key
          });
          await b.commit();
          return _key = key;
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied') continue; // taken, so try another
          rethrow;
        }
      }
    } catch (e, s) {
      reportError(e, s, where: 'my profile key');
    }
    return null;
  }

  Future<void> ensureKey(String username) async {
    await myKey();
  }

  /// Account deletion.
  Future<void> deleteMine(String me) async {
    final ref = _db.collection('profileKeys').doc(me);
    final k = (await ref.get()).data()?['key'];
    if (k is String) {
      final b = _db.batch();
      b.delete(_db.collection('keyIndex').doc(k));
      b.delete(_db.collection('keyCheck').doc('${me}_$k'));
      b.delete(ref);
      await b.commit();
    }
  }
}
