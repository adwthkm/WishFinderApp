import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'store.dart';

/// The main admin (also the support representative).
const String kMainAdmin = 'wishfinder';

/// The main admin's account id (the admin is never ranked).
const String kAdminUid = '2ZZ6KiRf89VmBT2GB9aeFL7OA4b2';

/// The longest message the admin can send in a gift or mail.
const int kMaxAdminMessage = 1000;

class MailItem {
  final String id, type, title, message, from;
  final int coins;
  final bool claimed, hidden;
  final DateTime time; // in the reader's in-app (country) time
  const MailItem({required this.id, required this.type, required this.title, required this.message, required this.from, required this.coins, required this.claimed, required this.hidden, required this.time});

  static MailItem fromDoc(String id, Map<String, dynamic> j) => MailItem(
        id: id,
        type: (j['type'] ?? 'other') as String,
        title: (j['title'] ?? '') as String,
        message: (j['message'] ?? '') as String,
        from: (j['from'] ?? 'system') as String,
        coins: ((j['coins'] ?? 0) as num).toInt(),
        claimed: j['claimed'] == true,
        hidden: j['hidden'] == true,
        time: parseStamp(j['time']),
      );
}

final MailboxService mailbox = MailboxService();

/// The player's Mailbox: every reward (daily tasks, Bonus Spin, game wins, season coins,
/// gifts and compensation from the support team) arrives here and is claimed
/// here. A letter has a fixed id, so it can never be created or claimed twice.
class MailboxService extends ChangeNotifier {
  MailboxService() {
    store.addListener(_onStore);
    _onStore();
  }

  final _db = FirebaseFirestore.instance;
  StreamSubscription? _sub;
  String? _uid;
  List<MailItem> items = [];
  final Set<String> _claiming = {};

  void ensureStarted() {}

  int get unclaimed => items.where((m) => !m.claimed).length;
  int get unclaimedCoins => items.where((m) => !m.claimed).fold(0, (a, m) => a + m.coins);
  bool isClaiming(String id) => _claiming.contains(id);

  /// Only the real main-admin account may send gifts and messages.
  bool get _isAdmin => store.user?.username == kMainAdmin && store.user?.authUid == kAdminUid;

  void _onStore() {
    final uid = store.user?.authUid;
    if (uid == _uid) return;
    _sub?.cancel();
    _sub = null;
    _uid = uid;
    items = [];
    if (uid == null) {
      notifyListeners();
      return;
    }
    _sub = _db.collection('mailbox').where('toUid', isEqualTo: uid).snapshots().listen((snap) {
      items = snap.docs.map((d) => MailItem.fromDoc(d.id, d.data())).toList()..sort((a, b) => b.time.compareTo(a.time));
      notifyListeners();
    }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'mailbox listener'));
    notifyListeners();
  }

  /// Creates a reward letter for the signed-in player. The fixed [id] makes
  /// duplicates impossible: true = the letter exists now (new or earlier).
  Future<bool> grant({required String id, required String type, required String title, required String message, required int coins, String refKey = ''}) async {
    final me = store.user;
    if (me == null) return false;
    final ref = _db.collection('mailbox').doc(id);
    try {
      await _db.runTransaction<void>((tx) async {
        if ((await tx.get(ref)).exists) return;
        tx.set(ref, {
          'toUid': me.authUid,
          'to': me.username,
          'type': type,
          'title': title,
          'message': message,
          'coins': coins,
          'from': 'system',
          'refKey': refKey,
          'claimed': false,
          'time': clock.nowStamp.toIso8601String(),
        });
      });
      return true;
    } catch (e, s) {
      reportError(e, s, where: 'mailbox grant');
      return false;
    }
  }

  /// Claims one letter. The letter is marked claimed and the coins are added
  /// in ONE transaction, so it can only ever pay once. `lastClaim` names the
  /// letter, so the database can verify the Coins really belong to it.
  Future<int> claim(MailItem m) async {
    if (!_claiming.add(m.id)) return 0;
    notifyListeners();
    var got = 0;
    try {
      final ref = _db.collection('mailbox').doc(m.id);
      final userRef = _db.collection('users').doc(store.me.username);
      got = await _db.runTransaction<int>((tx) async {
        final s = await tx.get(ref);
        final d = s.data();
        if (d == null || d['claimed'] == true || d['toUid'] != store.me.authUid) return 0;
        final coins = ((d['coins'] ?? 0) as num).toInt();
        tx.update(ref, {
          'claimed': true,
          'claimedAt': clock.nowStamp.toIso8601String()
        });
        if (coins > 0) {
          tx.update(userRef, {
            'coins': FieldValue.increment(coins),
            'lastClaim': m.id
          });
        }
        return coins;
      });
    } catch (e, s) {
      reportError(e, s, where: 'mailbox claim');
    }
    _claiming.remove(m.id);
    notifyListeners();
    return got;
  }

  Future<int> claimAll() async {
    var total = 0;
    for (final m in items.where((m) => !m.claimed).toList()) {
      total += await claim(m);
    }
    return total;
  }

  /// Removes CLAIMED letters from the list. They stay in the database (hidden),
  /// so a daily or game reward can never be created twice.
  Future<void> hide(List<String> ids) async {
    final ok = items.where((m) => ids.contains(m.id) && m.claimed).map((m) => m.id).toList();
    for (var i = 0; i < ok.length; i += 400) {
      final b = _db.batch();
      for (final id in ok.skip(i).take(400)) {
        b.update(_db.collection('mailbox').doc(id), {
          'hidden': true
        });
      }
      await b.commit();
    }
  }

  Map<String, dynamic> _adminNotification(String to, bool onlyMsg, int coins) => {
        ...AppNotification(
          to: to,
          category: 'Rewards',
          title: onlyMsg ? 'New message from Support 📢' : 'You received a gift 🎁',
          body: onlyMsg ? 'The Wish Finder Support Team sent you a message. Open your Mailbox to read it.' : 'The Wish Finder Support Team sent you $coins Coins. Open your Mailbox to claim them.',
          time: clock.nowStamp,
        ).toJson(),
        'by': kMainAdmin,
      };

  /// Main admin only: a personal gift (or message, with 0 Coins) for one user.
  /// Returns an error text or null.
  Future<String?> sendAdminGift({required AppUser to, required int coins, required String message, required String reason}) async {
    if (!_isAdmin) return 'Only the main admin can send gifts.';
    if (coins < 0 || coins > 100000) return 'Enter an amount between 0 and 100000.';
    final msg = message.trim();
    if (msg.length < 5) return 'Write a short message explaining the reason.';
    if (msg.length > kMaxAdminMessage) return 'The message can have at most $kMaxAdminMessage characters.';
    final onlyMsg = coins == 0;
    try {
      await _db.collection('mailbox').add({
        'toUid': to.authUid,
        'to': to.username,
        'type': 'admin',
        'title': onlyMsg ? 'A message from Wish Finder Support Team 📢' : 'A gift from Wish Finder Support Team 🎁',
        'message': msg,
        'reason': reason,
        'coins': coins,
        'from': kMainAdmin,
        'refKey': '',
        'claimed': false,
        'time': clock.nowStamp.toIso8601String(),
      });
      await _db.collection('notifications').add(_adminNotification(to.username, onlyMsg, coins));
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'admin gift');
      return 'Could not send. Please try again.';
    }
  }

  /// Every user of the app (username + account id). Admin tool.
  Future<
      List<
          ({
            String uid,
            String username
          })>> allUsers() async {
    final snap = await _db.collection('users').get();
    return [
      for (final d in snap.docs)
        if (((d.data()['authUid'] ?? '') as String).isNotEmpty)
          (
            uid: d.data()['authUid'] as String,
            username: d.id
          ),
    ];
  }

  /// Main admin only: one gift / message to one, several or all users.
  /// 0 Coins = a message only. Returns an error text or null.
  Future<String?> sendAdminGiftMany(
      {required List<
              ({
                String uid,
                String username
              })>
          to,
      required int coins,
      required String message,
      required String reason}) async {
    if (!_isAdmin) return 'Only the main admin can send gifts.';
    if (coins < 0 || coins > 100000) return 'Enter an amount between 0 and 100000.';
    final msg = message.trim();
    if (msg.length < 5) return 'Write a short message.';
    if (msg.length > kMaxAdminMessage) return 'The message can have at most $kMaxAdminMessage characters.';
    if (to.isEmpty) return 'There is nobody to send to.';
    final onlyMsg = coins == 0;
    try {
      final time = clock.nowStamp.toIso8601String();
      for (var i = 0; i < to.length; i += 100) {
        final chunk = to.skip(i).take(100).toList();
        final b = _db.batch();
        for (final r in chunk) {
          b.set(_db.collection('mailbox').doc(), {
            'toUid': r.uid,
            'to': r.username,
            'type': 'admin',
            'title': onlyMsg ? 'A message from Wish Finder Support Team 📢' : 'A gift from Wish Finder Support Team 🎁',
            'message': msg,
            'reason': reason,
            'coins': coins,
            'from': kMainAdmin,
            'refKey': '',
            'claimed': false,
            'time': time,
          });
        }
        await b.commit();
        final nb = _db.batch();
        for (final r in chunk) {
          nb.set(_db.collection('notifications').doc(), _adminNotification(r.username, onlyMsg, coins));
        }
        await nb.commit();
      }
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'admin gift to many');
      return 'Could not send. Please try again.';
    }
  }
}
