import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'account_status.dart';
import 'device_service.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'minor.dart';
import 'notification_service.dart';
import 'features.dart';
import 'presence_service.dart';
import 'profile_lock.dart';
import 'security.dart';
import 'season.dart';
import 'clock.dart';
import 'live_alerts.dart';
import 'daily_service.dart';
import 'hidden_items.dart';
import 'mailbox_service.dart';
import 'word_filter.dart';
import 'friendship_service.dart';
import 'shop_service.dart';

// The store is one library made of four files (login & account · social · rewards · this core).
part 'store_account.dart';
part 'store_social.dart';
part 'store_rewards.dart';

/// Kept only so older UI code that checks it still compiles. Always false.
const bool kDemoMode = false;
const int kStartCoins = 100;
const int kStartWishes = 0;

/// Wishes the sender earns for each Birthday Wish (only possible on the recipient's birthday).
const int kBirthdayWishBonus = 100;
const int kCustomWishBonus = 10; // Wishes earned for a Custom Wish (it is free)
const int kCustomWishRewardCap = 10; // Custom Wishes per day that earn that bonus
const int kRankingSize = 50; // people shown in the ranking
const String kAutoWishMessage = 'Happy Birthday! 🎂 Wishing you a day full of joy and love! 💖';

/// How much history is loaded at login (the newest first).
const int kMaxMessagesLoaded = 400;
const int kMaxNotificationsLoaded = 150;
const int kMaxActivityLoaded = 100;

/// Shown ONLY when Firebase refuses to send an email because the daily email limit has been used up.
const String kServerBusyMessage = 'THE SERVER IS CURRENTLY BUSY. PLEASE TRY AGAIN TOMORROW.';

final AppStore store = AppStore();

/// One line of a chat: a normal message, or a highlighted Wish / Gift card.
class ChatEntry {
  final ChatMessage? msg;
  final WishRecord? wish;
  final GiftRecord? gift;
  final DateTime time;
  ChatEntry.message(ChatMessage m)
      : msg = m,
        wish = null,
        gift = null,
        time = m.time;
  ChatEntry.wish(WishRecord w)
      : msg = null,
        wish = w,
        gift = null,
        time = w.time;
  ChatEntry.gift(GiftRecord g)
      : msg = null,
        wish = null,
        gift = g,
        time = g.time;
}

/// Everything the Sign-Up form collected, held in memory while the person
/// confirms their email. The Firestore profile is only written AFTER that.
class _PendingSignup {
  final String username, gender, nationality, email;
  final DateTime dob;
  _PendingSignup(this.username, this.dob, this.gender, this.nationality, this.email);
}

class _DayTasks {
  final String day;
  final Map<String, int> status = {};
  final Set<String> challenges = {};
  final Map<String, int> giftsTo = {}; // recipient username -> gifts sent today
  final Map<String, int> customTo = {}; // recipient username -> custom wishes sent today
  _DayTasks(this.day);

  Map<String, dynamic> toJson() => {
        'day': day,
        'status': status,
        'challenges': challenges.toList(),
        'giftsTo': giftsTo,
        'customTo': customTo,
      };
  static _DayTasks fromJson(Map<String, dynamic> j) {
    final d = _DayTasks(j['day']);
    (j['status'] as Map<String, dynamic>? ?? {}).forEach((k, v) => d.status[k] = (v as num).toInt());
    d.challenges.addAll((j['challenges'] as List? ?? []).cast<String>());
    (j['giftsTo'] as Map<String, dynamic>? ?? {}).forEach((k, v) => d.giftsTo[k] = (v as num).toInt());
    (j['customTo'] as Map<String, dynamic>? ?? {}).forEach((k, v) => d.customTo[k] = (v as num).toInt());
    return d;
  }
}

// ===========================================================================
// The base: all fields and the small helpers every part uses.
// ===========================================================================
abstract class _StoreBase extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  final Map<String, AppUser> users = {};
  AppUser? user;
  final List<WishRecord> wishes = [];
  final List<GiftRecord> gifts = [];
  final List<ActivityItem> activity = [];
  final List<ChatMessage> messages = [];
  final List<Room> rooms = [];
  final List<FriendRequest> requests = [];
  final List<AppNotification> notifications = [];
  final List<ReportRecord> reports = [];
  final Set<String> reminders = {};
  final ValueNotifier<int> tab = ValueNotifier<int>(0);
  final Map<String, _DayTasks> _daily = {};
  final List<RoomMessage> roomMessages = [];
  Timer? _midnight;
  Timer? _seasonTimer;

  StreamSubscription<User?>? _authSub;
  StreamSubscription? _usersSub;
  final List<StreamSubscription> _dataSubs = [];
  final List<void Function()> _smartCancels = [];

  // ---- on-demand user data ----
  StreamSubscription? _ownSub;
  final List<StreamSubscription> _friendSubs = [];
  String _friendSig = '';
  final Set<String> _fetching = {}, _missing = {};
  Timer? _ensureTimer;
  Timer? _autoTimer;
  final Map<String, List<String>> _searchCache = {};
  String? _searchTimerFor;
  Timer? _searchTimer;
  final Map<
      String,
      ({
        List<String> names,
        DateTime at
      })> _rankCache = {};
  final Set<String> _rankBusy = {};
  final Map<
      String,
      ({
        int pos,
        DateTime at
      })> _posCache = {};
  final Set<String> _posBusy = {};
  final List<Room> _myRooms = [];
  final Map<String, Room> _foundRooms = {};
  final Set<String> _roomQueried = {};
  DateTime? _publicRoomsAt;
  final Map<String, StreamSubscription> _roomWatch = {};
  bool _wishBusy = false, _customBusy = false, _giftBusy = false, _settling = false;

  // ---- disabled accounts (hidden from everybody except the admin) ----
  final Set<String> _hidden = {};
  StreamSubscription? _hiddenSub;

  // ---- Automated Birthday Wishes ----
  final Map<String, bool> _autoOut = {}; // recipient -> enabled (wishes I scheduled)
  final List<String> _autoIn = []; // senders who scheduled a wish for me
  bool _autoBusy = false;
  int? _autoPaid; // how many of my automated wishes were already paid (null = not known yet)

  // ---- email-confirmation state ----
  bool _authGate = false;
  _PendingSignup? _signup;
  String? _pendingNewEmail;

  /// The message shown on the login screen when an account is suspended or disabled.
  String? accountNotice;

  /// The username of that blocked account (the login screen offers an APPEAL for it).
  String? blockedUsername;

  String? takeAccountNotice() {
    final n = accountNotice;
    accountNotice = null;
    return n;
  }

  AppUser get me => user!;

  /// True while the signed-in player is under 18.
  bool get iAmMinor => user != null && isMinorUser(me);

  /// The real email address of the signed-in Firebase account.
  String get currentEmail => _auth.currentUser?.email ?? '';

  // These two live in [AppStore] (start-up); the parts call them.
  Future<void> _onAuthChanged(User? fbUser);
  void _teardownDataListeners();

  // ---------------- error handling & small write helpers ----------------
  void _log(String where, Object e, [StackTrace? s]) => reportError(e, s, where: where);

  /// Fire-and-forget: the result is not awaited, but a failure is reported.
  void _fire(Future<dynamic> f, String where) {
    f.then<void>((_) {}, onError: (Object e, StackTrace s) => _log(where, e, s));
  }

  /// Changes only these fields of MY profile.
  void _patchMe(Map<String, dynamic> fields) {
    if (user == null || fields.isEmpty) return;
    _fire(_db.collection('users').doc(me.username).update(fields), 'profile update');
  }

  /// The keys whose value changed between two profile snapshots.
  Map<String, dynamic> _diff(Map<String, dynamic> a, Map<String, dynamic> b) {
    final out = <String, dynamic>{};
    for (final k in b.keys) {
      if (jsonEncode(a[k]) != jsonEncode(b[k])) out[k] = b[k];
    }
    return out;
  }

  /// The ranking fields after Wishes were added with `_addWishes`.
  Map<String, dynamic> _seasonFields(int n) => {
        'wishes': FieldValue.increment(n),
        'seasonWishes': me.seasonWishes,
        'seasonMonth': me.seasonMonth,
        'wishesAt': me.wishesAt,
        'careerRank': me.careerRankKey,
        'seasonRank': me.seasonRankKey,
      };

  /// Accounts under 18: no phone photo, no social links / website, no place, no marital status.
  void _applyMinorLimits(AppUser u) {
    if (!isMinorUser(u)) return;
    u.avatarImage = null;
    u.socialLinks.clear();
    u.place = '';
    u.maritalStatus = 'Prefer Not to Say';
    u.lockName = true; // accounts under 18: the profile key is always ON
    u.lockId = true;
    u.showInSuggestions = false;
  }

  /// For profile / settings edits: applies [f] to the local profile, then
  /// saves ONLY the fields that changed.
  void update(VoidCallback f) {
    if (user == null) {
      f();
      notifyListeners();
      return;
    }
    final before = me.toJson();
    f();
    _applyMinorLimits(me);
    _patchMe(_diff(before, me.toJson()));
    notifyListeners();
  }

  /// A Firestore listener that reports its errors instead of leaving them uncaught.
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>> _watch(Query<Map<String, dynamic>> q, void Function(QuerySnapshot<Map<String, dynamic>> snap) onData) {
    return q.snapshots().listen(onData, onError: (Object e, StackTrace s) => _log('listener', e, s));
  }

  /// A listener with a LIMIT (newest first). If the needed index does not exist
  /// yet, it falls back to the plain query, so the app keeps working.
  void _watchSmart(Query<Map<String, dynamic>> limited, Query<Map<String, dynamic>> plain, void Function(QuerySnapshot<Map<String, dynamic>> snap) onData) {
    StreamSubscription? sub;
    void startPlain() {
      sub = plain.snapshots().listen(onData, onError: (Object e, StackTrace s) => _log('listener (plain)', e, s));
    }

    sub = limited.snapshots().listen(onData, onError: (Object e, StackTrace s) {
      if (e is FirebaseException && e.code == 'failed-precondition') {
        debugPrint('Create the index shown in this message to enable the history limit: ${e.message}');
        sub?.cancel();
        startPlain();
      } else {
        _log('listener (limited)', e, s);
      }
    });
    _smartCancels.add(() => sub?.cancel());
  }

  // ---------------- generic Firestore helpers (used by several parts) ----------------
  Future<void> _deleteQuery(Query<Map<String, dynamic>> q) async {
    final snap = await q.get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  Future<void> _arrayRemoveFrom(Query<Map<String, dynamic>> q, String field, String value) async {
    final snap = await q.get();
    for (final d in snap.docs) {
      await d.reference.update({
        field: FieldValue.arrayRemove([
          value
        ])
      });
    }
  }

  /// One step of the account deletion: a problem is reported, but the other steps still run.
  Future<void> _try(String label, Future<void> Function() f) async {
    try {
      await f();
    } catch (e, s) {
      _log('delete account · $label', e, s);
    }
  }

  // ---------------- Disabled accounts: hidden everywhere ----------------
  /// True when [username] is a disabled account (the admin still sees every account).
  bool isHidden(String username) => _hidden.contains(username) && user?.authUid != kAdminUid;

  /// The ONLY way another person's profile enters [users]: a hidden account never does.
  void _put(AppUser u) {
    if (user != null && u.username != user!.username && isHidden(u.username)) {
      _missing.add(u.username); // shown as "not available"
      return;
    }
    u.online = presence.cachedOnline(u.username);
    users[u.username] = u;
  }

  void _listenHidden() {
    _hiddenSub?.cancel();
    _hiddenSub = _db.collection('hiddenAccounts').snapshots().listen((snap) {
      final now = snap.docs.map((d) => d.id).toSet();
      final gone = _hidden.difference(now);
      _hidden
        ..clear()
        ..addAll(now);
      _missing.removeAll(gone); // restored accounts can be loaded again
      if (user != null && user!.authUid != kAdminUid) {
        for (final h in now) {
          if (h == user!.username) continue;
          users.remove(h);
          _missing.add(h);
        }
      }
      _searchCache.clear();
      notifyListeners();
    }, onError: (Object e, StackTrace s) => _log('hidden accounts listener', e, s));
  }

  /// Someone's account got suspended / disabled: back to the login screen with the message.
  /// The Firebase session stays, so the person can still send an appeal.
  void _block(String message, String username) {
    accountNotice = message;
    blockedUsername = username;
    _fire(presence.goOffline(), 'presence offline');
    accountStatus.stopWatching();
    _teardownDataListeners();
    user = null;
    setCrashUser(null);
    notifyListeners();
  }

  // ---------------- loading other people's profiles ----------------
  @override
  void notifyListeners() {
    super.notifyListeners();
    _ensureSoon();
  }

  /// Whenever our lists change, make sure everyone mentioned in them is loaded.
  void _ensureSoon() {
    if (user == null || _ensureTimer != null) return;
    _ensureTimer = Timer(const Duration(milliseconds: 400), () {
      _ensureTimer = null;
      _ensureFromLists();
    });
  }

  void _ensureFromLists() {
    if (user == null) return;
    final names = <String>{
      ...me.friends,
      ...me.notifyBirthdays,
      ..._autoOut.keys,
      ..._autoIn
    };
    for (final w in wishes) {
      names
        ..add(w.from)
        ..add(w.to);
    }
    for (final g in gifts) {
      names
        ..add(g.from)
        ..add(g.to);
    }
    for (final m in messages) {
      names
        ..add(m.from)
        ..add(m.to);
    }
    for (final r in requests) {
      names
        ..add(r.from)
        ..add(r.to);
    }
    for (final r in rooms) {
      names.add(r.admin);
    }
    names.remove(me.username);
    ensureUsers(names);
  }

  /// Loads profiles we do not have yet (30 per request) — only what is needed.
  Future<void> ensureUsers(Iterable<String> names) async {
    final need = names.where((n) => n.isNotEmpty && !users.containsKey(n) && !_missing.contains(n) && !_fetching.contains(n)).toSet();
    if (need.isEmpty) return;
    _fetching.addAll(need);
    try {
      final list = need.toList();
      final got = <String>{};
      for (var i = 0; i < list.length; i += 30) {
        final chunk = list.sublist(i, min(i + 30, list.length));
        final snap = await _db.collection('users').where(FieldPath.documentId, whereIn: chunk).get();
        for (final d in snap.docs) {
          _put(AppUser.fromJson(d.data()));
          got.add(d.id);
        }
      }
      for (final n in need) {
        if (!got.contains(n)) _missing.add(n); // deleted account
      }
      notifyListeners();
    } catch (e, s) {
      _log('user fetch', e, s);
    } finally {
      _fetching.removeAll(need);
    }
  }

  Future<AppUser?> fetchUser(String username) async {
    await ensureUsers([
      username
    ]);
    return users[username];
  }

  /// Reloads one profile (used when a profile opens, so a non-friend's changes are never stale).
  Future<void> refreshUser(String username) async {
    if (user == null || username == me.username) return;
    try {
      final d = await _db.collection('users').doc(username).get();
      final data = d.data();
      if (!d.exists || data == null) return;
      _put(AppUser.fromJson(data));
      notifyListeners();
    } catch (e, s) {
      reportError(e, s, where: 'refresh user');
    }
  }

  bool isMissingUser(String username) => _missing.contains(username);

  /// Called by the presence service: marks a loaded person online / offline and refreshes the screens.
  void applyPresence(String username, bool online) {
    final u = users[username];
    if (u == null || u.online == online) return;
    u.online = online;
    notifyListeners();
  }

  void _rebuildRooms() {
    rooms.clear();
    if (iAmMinor) return; // no Wish Rooms under 18
    final byId = <String, Room>{
      for (final r in _foundRooms.values) r.id: r
    };
    for (final r in _myRooms) {
      byId[r.id] = r;
    }
    rooms.addAll(byId.values);
  }

  // ---------------- daily counters (per day, per account) ----------------
  // The real daily tasks live in daily_service.dart (rewards arrive in the Mailbox).
  String get _dayKey {
    final n = clock.now;
    return '${n.year}-${n.month}-${n.day}';
  }

  String get _dailyDocId => '${me.username}_$_dayKey';

  _DayTasks get _dt {
    final u = me.username;
    var d = _daily[u];
    if (d == null || d.day != _dayKey) {
      d = _DayTasks(_dayKey);
      d.status['login'] = 1;
      _daily[u] = d;
      _syncDaily();
    }
    return d;
  }

  void _syncDaily() {
    _fire(_db.collection('dailyTasks').doc(_dailyDocId).set(_dt.toJson()), 'daily counters');
  }

  void _markTask(String id) {
    if ((_dt.status[id] ?? 0) == 0) {
      _dt.status[id] = 1;
      _syncDaily();
    }
  }
}

// ===========================================================================
// The store itself: start-up and the Firestore listeners.
// ===========================================================================
/// Single data layer for the whole app. Reads come from in-memory caches kept
/// live by Firestore listeners, writes go to Firestore. The profile is NEVER
/// written as a whole: every change sends only the fields that changed.
///
/// TIME: everything shown or compared is the player's in-app COUNTRY time (`clock`).
/// ACCOUNTS UNDER 18: no free-text chat, no Wish Rooms, no phone photos or banners,
/// no social links / website / place / marital status; found in search only by full username / User ID.
/// DISABLED ACCOUNTS are hidden from everybody (except the admin).
class AppStore extends _StoreBase with _AccountPart, _SocialPart, _RewardsPart {
  @override
  void dispose() {
    _authSub?.cancel();
    _teardownDataListeners();
    super.dispose();
  }

  // ---------------- Bootstrap ----------------
  Future<void> init() async {
    await loginGuard.load();
    await resetGuard.load();
    final c = Completer<void>();
    var first = true;
    _authSub = _auth.authStateChanges().listen((fbUser) async {
      await _onAuthChanged(fbUser);
      if (first) {
        first = false;
        c.complete();
      }
    });
    await c.future;
  }

  @override
  Future<void> _onAuthChanged(User? fbUser) async {
    try {
      await _onAuthChangedInner(fbUser);
    } catch (e, s) {
      _log('auth change', e, s); // never crash the app here
    }
  }

  /// uids/{authUid} -> username: lets the database rules know which username this account owns.
  Future<void> _ensureUidDoc(AppUser u) async {
    try {
      final ref = _db.collection('uids').doc(u.authUid);
      final s = await ref.get();
      if (!s.exists) {
        await ref.set({
          'username': u.username
        });
      }
    } catch (e, st) {
      _log('uid link', e, st);
    }
  }

  /// Accounts under 18 cannot have a banner: an older one is removed.
  Future<void> _clearMinorBanner(String username) async {
    final d = await _db.collection('banners').doc(username).get();
    if (d.exists) await d.reference.delete();
  }

  Future<void> _onAuthChangedInner(User? fbUser) async {
    if (_authGate) return; // a login/sign-up is waiting for its confirmation email
    _teardownDataListeners();
    if (fbUser == null) {
      user = null;
      setCrashUser(null);
      notifyListeners();
      return;
    }
    // Only accounts whose email was confirmed may use the app.
    if (!fbUser.emailVerified) {
      await _auth.signOut();
      return;
    }
    final res = await _loadMine(fbUser.uid);
    final mine = res.user;
    if (mine == null) {
      if (res.failed) {
        // network problem: keep the session and try again soon
        Future<void>.delayed(const Duration(seconds: 6), () {
          if (_auth.currentUser != null && user == null && !_authGate) _onAuthChanged(_auth.currentUser);
        });
        return;
      }
      // Orphan auth account (sign-up never finished) — drop the session.
      await _auth.signOut();
      return;
    }
    users[mine.username] = mine;
    setCrashUser(mine.authUid);
    try {
      clock.setCountry(mine.nationality);
      await clock.ensure();
      clock.start();
    } catch (e, s) {
      _log('clock start', e, s);
    }
    // suspended or disabled by the admin → back to the login screen with the message
    final blockedMsg = await accountStatus.check(mine.username);
    if (blockedMsg != null) {
      _block(blockedMsg, mine.username);
      return;
    }
    blockedUsername = null;
    user = mine;
    await _ensureUidDoc(mine);
    try {
      await _maybeDistributeSeasonRewards(); // only the main admin's phone does anything here
    } catch (e, s) {
      _log('season rewards', e, s);
    }
    try {
      final before = mine.toJson();
      mine.online = true;
      mine.tzMin = clock.offsetMinutes;
      // accounts under 18: emoji avatar only, no links, no place, no marital status (older ones are cleaned here)
      final minor = isMinorUser(mine);
      _applyMinorLimits(mine);
      await shop.preload(mine.username); // the inventory must be known before the streak is worked out
      _updateLoginStreak(mine);
      _ensureSeason(mine);
      final patch = _diff(before, mine.toJson());
      // older accounts: write the new ranking texts (more Wishes first, earlier first on a tie)
      if (mine.storedCareerRank != mine.careerRankKey) patch['careerRank'] = mine.careerRankKey;
      if (mine.storedSeasonRank != mine.seasonRankKey) patch['seasonRank'] = mine.seasonRankKey;
      // older accounts: the lower-case name that makes search by name possible
      if (mine.storedNameLower != mine.name.toLowerCase()) patch['nameLower'] = mine.name.toLowerCase();
      _patchMe(patch);
      if (minor) _fire(_clearMinorBanner(mine.username), 'minor banner');
      _attachUserListeners(mine.username);
      accountStatus.watch(mine.username, (msg) => _block(msg, mine.username));
      presence.start(mine.username);
      _fire(profileLock.ensureKey(mine.username), 'profile key');
      await _migrateMessageUids(mine);
      _attachScopedListeners(mine.username);
      features.attach(mine.username, mine.authUid);
      liveAlerts.attach();
      try {
        await _hydrateDaily();
      } catch (e, s) {
        _log('daily tasks load', e, s); // the app must still open
      }
      _scheduleMidnight();
      _scheduleSeasonEnd();
      _reconcileBirthdayNotifications();
    } catch (e, s) {
      _log('login setup', e, s);
    }
    notifyListeners(); // always — the app must open
  }

  /// Finds my profile. A failed lookup is retried and is NEVER treated as "no profile".
  Future<
      ({
        AppUser? user,
        bool failed
      })> _loadMine(String uid) async {
    for (var i = 0; i < 3; i++) {
      try {
        final q = await _db.collection('users').where('authUid', isEqualTo: uid).limit(1).get();
        if (q.docs.isNotEmpty) {
          return (
            user: AppUser.fromJson(q.docs.first.data()),
            failed: false
          );
        }
        return (
          user: null,
          failed: false
        ); // the server answered: there really is no profile
      } catch (e, s) {
        _log('profile load ($i)', e, s);
        await Future<void>.delayed(Duration(milliseconds: 700 * (i + 1)));
      }
    }
    return (
      user: null,
      failed: true
    );
  }

  /// Per-person data is fetched with scoped queries.
  void _attachScopedListeners(String username) {
    final uid = user!.authUid;
    _dataSubs.add(_watch(_db.collection('wishes').where('participants', arrayContains: username), (snap) {
      wishes
        ..clear()
        ..addAll(snap.docs.map((d) => WishRecord.fromJson(d.data())));
      _backfillTotals();
      _settleAutoRewards();
      notifyListeners();
    }));
    _dataSubs.add(_watch(_db.collection('gifts').where('participants', arrayContains: username), (snap) {
      gifts
        ..clear()
        ..addAll(snap.docs.map((d) => GiftRecord.fromJson(d.data())));
      _backfillTotals();
      notifyListeners();
    }));
    _watchSmart(
      _db.collection('messages').where('participantUids', arrayContains: uid).orderBy('ms', descending: true).limit(kMaxMessagesLoaded),
      _db.collection('messages').where('participantUids', arrayContains: uid),
      (snap) {
        messages
          ..clear()
          ..addAll(snap.docs.map((d) => ChatMessage.fromJson(d.data(), d.id)));
        notifyListeners();
      },
    );
    _dataSubs.add(_watch(_db.collection('requests').where('participantUids', arrayContains: uid), (snap) {
      requests
        ..clear()
        ..addAll(snap.docs.map((d) => FriendRequest.fromJson(d.data())));
      notifyListeners();
    }));
    _watchSmart(
      _db.collection('activity').where('owner', isEqualTo: username).orderBy('time', descending: true).limit(kMaxActivityLoaded),
      _db.collection('activity').where('owner', isEqualTo: username),
      (snap) {
        activity
          ..clear()
          ..addAll(snap.docs.map((d) => ActivityItem.fromJson(d.data())));
        notifyListeners();
      },
    );
    _watchSmart(
      _db.collection('notifications').where('to', isEqualTo: username).orderBy('time', descending: true).limit(kMaxNotificationsLoaded),
      _db.collection('notifications').where('to', isEqualTo: username),
      (snap) {
        notifications
          ..clear()
          ..addAll(snap.docs.map((d) => AppNotification.fromJson(d.data())));
        notifyListeners();
      },
    );
    // Automated Birthday Wishes: the ones I scheduled, and the ones scheduled for me.
    _dataSubs.add(_watch(_db.collection('autoWishes').where('sender', isEqualTo: username), (snap) {
      _autoOut
        ..clear()
        ..addEntries(snap.docs.map((d) => MapEntry(d.data()['recipient'] as String, d.data()['enabled'] == true)));
      notifyListeners();
      _processAutoWishes();
    }));
    _dataSubs.add(_watch(_db.collection('autoWishes').where('recipient', isEqualTo: username), (snap) {
      _autoIn
        ..clear()
        ..addAll(snap.docs.where((d) => d.data()['enabled'] == true).map((d) => d.data()['sender'] as String));
      _processAutoWishes();
    }));
    // It may just have turned midnight in a friend's country: check once a minute.
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(minutes: 1), (_) => _processAutoWishes());
  }

  @override
  void _teardownDataListeners() {
    presence.stop();
    accountStatus.stopWatching();
    _hiddenSub?.cancel();
    _hiddenSub = null;
    _hidden.clear();
    _usersSub?.cancel();
    _usersSub = null;
    _ownSub?.cancel();
    _ownSub = null;
    for (final s in _friendSubs) {
      s.cancel();
    }
    _friendSubs.clear();
    _friendSig = '';
    for (final s in _roomWatch.values) {
      s.cancel();
    }
    _roomWatch.clear();
    _myRooms.clear();
    _foundRooms.clear();
    _roomQueried.clear();
    _publicRoomsAt = null;
    _searchCache.clear();
    _rankCache.clear();
    _posCache.clear();
    _missing.clear();
    clock.stop();
    for (final s in _dataSubs) {
      s.cancel();
    }
    _dataSubs.clear();
    for (final c in _smartCancels) {
      c();
    }
    _smartCancels.clear();
    users.clear();
    wishes.clear();
    gifts.clear();
    activity.clear();
    messages.clear();
    rooms.clear();
    roomMessages.clear();
    requests.clear();
    notifications.clear();
    _autoOut.clear();
    _autoIn.clear();
    _autoPaid = null;
    features.detach();
    liveAlerts.detach();
    _midnight?.cancel();
    _seasonTimer?.cancel();
    _autoTimer?.cancel();
  }

  // ===================== on-demand user data =====================
  /// Listens to MY profile and to my friends only (a handful of documents).
  void _attachUserListeners(String username) {
    _listenHidden();
    _ownSub = _db.collection('users').doc(username).snapshots().listen((d) {
      final j = d.data();
      if (j == null) return;
      final u = AppUser.fromJson(j);
      u.online = true;
      users[username] = u;
      user = u;
      _autoPaid = (j['autoWishesPaid'] as num?)?.toInt();
      _resubFriends();
      _settleAutoRewards();
      notifyListeners();
    }, onError: (Object e, StackTrace s) => _log('own profile listener', e, s));
    _dataSubs.add(_watch(_db.collection('rooms').where('members', arrayContains: username), (snap) {
      _myRooms
        ..clear()
        ..addAll(snap.docs.map((d) => Room.fromJson(d.data())));
      _rebuildRooms();
      notifyListeners();
    }));
    _resubFriends();
    ensureUsers(me.friends);
  }

  void _resubFriends() {
    final names = me.friends.toList()..sort();
    final sig = names.join(',');
    if (sig == _friendSig) return;
    _friendSig = sig;
    for (final s in _friendSubs) {
      s.cancel();
    }
    _friendSubs.clear();
    for (var i = 0; i < names.length; i += 30) {
      final chunk = names.sublist(i, min(i + 30, names.length));
      _friendSubs.add(_watch(_db.collection('users').where(FieldPath.documentId, whereIn: chunk), (snap) {
        for (final d in snap.docs) {
          _put(AppUser.fromJson(d.data()));
        }
        notifyListeners();
      }));
    }
  }
}
