import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'mailbox_service.dart';
import 'models.dart';

final AccountStatusService accountStatus = AccountStatusService();

const List<String> _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// One account's restriction (document `accountStatus/<username>`).
class AccountStatus {
  final String username, uid, status, reason; // status: suspended | disabled | active
  final int until, at; // ms since 1970 (UTC); until = 0 for disabled
  const AccountStatus({required this.username, required this.uid, required this.status, required this.reason, required this.until, required this.at});

  bool get isDisabled => status == 'disabled';
  bool get isSuspended => status == 'suspended';

  /// True while the person must not use the app.
  bool get restricted => isDisabled || (isSuspended && until > clock.nowUtc.millisecondsSinceEpoch);

  static AccountStatus? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data();
    if (j == null) return null;
    int n(dynamic v) => v is num ? v.toInt() : 0;
    return AccountStatus(
      username: (j['username'] ?? d.id) as String,
      uid: (j['uid'] ?? '') as String,
      status: (j['status'] ?? 'active') as String,
      reason: (j['reason'] ?? '') as String,
      until: n(j['until']),
      at: n(j['at']),
    );
  }
}

/// A user's appeal against a suspension / disabling (document `appeals/<username>`).
class Appeal {
  final String username, uid, text, status, reply; // status: open | rejected | approved
  final int at;
  const Appeal({required this.username, required this.uid, required this.text, required this.status, required this.reply, required this.at});

  static Appeal? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data();
    if (j == null) return null;
    return Appeal(
      username: (j['username'] ?? d.id) as String,
      uid: (j['uid'] ?? '') as String,
      text: (j['text'] ?? '') as String,
      status: (j['status'] ?? 'open') as String,
      reply: (j['reply'] ?? '') as String,
      at: j['at'] is num ? (j['at'] as num).toInt() : 0,
    );
  }
}

/// "12 Dec 2026, 10:00" in the player's own (in-app) time.
String statusDate(int ms) {
  final l = msToLocal(ms);
  return '${l.day} ${_mon[l.month - 1]} ${l.year}, ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// The text shown to the person on the login screen.
String statusMessage(AccountStatus s, {Appeal? appeal}) {
  final why = s.reason.trim().isEmpty ? 'No reason was given.' : s.reason.trim();
  final head = s.isDisabled
      ? 'We disabled your account, @${s.username}.\n\nReason: $why\n\nThis is permanent unless the Support Team restores it.'
      : 'We suspended your account, @${s.username}.\n\nReason: $why\n\nYour account is suspended until ${statusDate(s.until)} (your time). You can log in again after that.';
  var tail = '\n\nIf you think this is a mistake, press APPEAL below or write to $kOfficialEmail.';
  if (appeal != null && appeal.status == 'open') {
    tail = '\n\nYour appeal was received. The Support Team will look at it.';
  } else if (appeal != null && appeal.status == 'rejected') {
    tail = '\n\nYour appeal was rejected.${appeal.reply.trim().isEmpty ? '' : ' Answer: ${appeal.reply.trim()}'}\nYou can send a new appeal below or write to $kOfficialEmail.';
  }
  return head + tail;
}

class AccountStatusService {
  final _db = FirebaseFirestore.instance;
  StreamSubscription? _sub;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('accountStatus');
  CollectionReference<Map<String, dynamic>> get _appeals => _db.collection('appeals');
  CollectionReference<Map<String, dynamic>> get _hidden => _db.collection('hiddenAccounts');

  // ---------------- for every user ----------------
  /// Called at login. Returns the message to show when this account is restricted, otherwise null.
  /// If the check itself fails (no network) the person is let in — they could not have logged in without network anyway.
  Future<String?> check(String username) async {
    try {
      final d = await _col.doc(username).get(const GetOptions(source: Source.server));
      final s = AccountStatus.fromDoc(d);
      if (s != null && s.restricted) {
        final a = await myAppeal(username);
        return statusMessage(s, appeal: a);
      }
    } catch (e, st) {
      reportError(e, st, where: 'account status check');
    }
    return null;
  }

  /// While the app is open: if the admin restricts this account, [onBlocked] is called with the message.
  void watch(String username, void Function(String message) onBlocked) {
    stopWatching();
    _sub = _col.doc(username).snapshots().listen((d) {
      final s = AccountStatus.fromDoc(d);
      if (s != null && s.restricted) onBlocked(statusMessage(s));
    }, onError: (Object e, StackTrace st) => reportError(e, st, where: 'account status listener'));
  }

  void stopWatching() {
    _sub?.cancel();
    _sub = null;
  }

  // ---------------- appeals (the blocked user) ----------------
  Future<Appeal?> myAppeal(String username) async {
    try {
      return Appeal.fromDoc(await _appeals.doc(username).get(const GetOptions(source: Source.server)));
    } catch (e, st) {
      reportError(e, st, where: 'my appeal');
      return null;
    }
  }

  Future<String?> sendAppeal(String username, String uid, String text) async {
    final t = text.trim();
    if (t.length < 10) return 'Please explain in at least 10 characters.';
    if (t.length > 600) return 'Please keep it under 600 characters.';
    if (uid.isEmpty) return 'Please log in again.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    try {
      await _appeals.doc(username).set({
        'username': username,
        'uid': uid,
        'text': t,
        'status': 'open',
        'reply': '',
        'at': clock.nowUtc.millisecondsSinceEpoch,
      });
      return null;
    } catch (e, st) {
      reportError(e, st, where: 'send appeal');
      return 'Could not send the appeal. Please try again.';
    }
  }

  // ---------------- admin only ----------------
  /// Finds ANY user by username or by User ID (also accounts under 18).
  Future<AppUser?> findUser(String q) async {
    final s = q.trim().toLowerCase().replaceAll('@', '');
    if (s.isEmpty) return null;
    try {
      if (RegExp(r'^\d{1,9}$').hasMatch(s)) {
        final r = await _db.collection('users').where('userId', isEqualTo: int.parse(s)).limit(1).get();
        if (r.docs.isNotEmpty) return AppUser.fromJson(r.docs.first.data());
      }
      final d = await _db.collection('users').doc(s).get();
      if (d.exists) return AppUser.fromJson(d.data()!);
    } catch (e, st) {
      reportError(e, st, where: 'admin find user');
    }
    return null;
  }

  Future<AccountStatus?> statusOf(String username) async {
    try {
      return AccountStatus.fromDoc(await _col.doc(username).get(const GetOptions(source: Source.server)));
    } catch (e, st) {
      reportError(e, st, where: 'admin status of');
      return null;
    }
  }

  /// Every account that is suspended or disabled (newest first).
  Future<List<AccountStatus>> listRestricted() async {
    try {
      final r = await _col.where('status', whereIn: ['suspended', 'disabled']).limit(100).get(const GetOptions(source: Source.server));
      final l = r.docs.map(AccountStatus.fromDoc).whereType<AccountStatus>().toList();
      l.sort((a, b) => b.at.compareTo(a.at));
      return l;
    } catch (e, st) {
      reportError(e, st, where: 'admin list restricted');
      return const [];
    }
  }

  /// Appeals that wait for an answer.
  Future<List<Appeal>> listOpenAppeals() async {
    try {
      final r = await _appeals.where('status', isEqualTo: 'open').limit(50).get(const GetOptions(source: Source.server));
      final l = r.docs.map(Appeal.fromDoc).whereType<Appeal>().toList();
      l.sort((a, b) => b.at.compareTo(a.at));
      return l;
    } catch (e, st) {
      reportError(e, st, where: 'admin list appeals');
      return const [];
    }
  }

  Future<String?> rejectAppeal(String username, String reply) async {
    try {
      await _appeals.doc(username).update({'status': 'rejected', 'reply': reply.trim()});
      return null;
    } catch (e, st) {
      reportError(e, st, where: 'reject appeal');
      return 'Could not save. Please try again.';
    }
  }

  String? _guard(AppUser u, String reason) {
    if (u.authUid == kAdminUid || u.username == kMainAdmin) return 'The main admin account cannot be restricted.';
    if (reason.trim().length < 5) return 'Write the reason (at least 5 characters). The user will read it.';
    if (reason.trim().length > 300) return 'The reason is too long (300 characters at most).';
    return null;
  }

  Future<String?> suspend(AppUser u, int days, String reason) async {
    final bad = _guard(u, reason);
    if (bad != null) return bad;
    if (days < 1 || days > 365) return 'Choose between 1 and 365 days.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final now = clock.nowUtc.millisecondsSinceEpoch;
    return _write(u, 'suspended', reason, now + days * Duration.millisecondsPerDay, now);
  }

  Future<String?> disable(AppUser u, String reason) async {
    final bad = _guard(u, reason);
    if (bad != null) return bad;
    if (!await clock.ensure()) return 'Please check your internet connection.';
    return _write(u, 'disabled', reason, 0, clock.nowUtc.millisecondsSinceEpoch);
  }

  Future<String?> restore(AppUser u) async {
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final e = await _write(u, 'active', '', 0, clock.nowUtc.millisecondsSinceEpoch);
    if (e != null) return e;
    try {
      final a = await _appeals.doc(u.username).get();
      if (a.exists) await a.reference.update({'status': 'approved'});
    } catch (er, st) {
      reportError(er, st, where: 'close appeal');
    }
    return null;
  }

  /// Writes the status AND the public "hidden" marker (a disabled account is hidden from everybody).
  Future<String?> _write(AppUser u, String status, String reason, int until, int at) async {
    try {
      final b = _db.batch();
      b.set(_col.doc(u.username), {
        'username': u.username,
        'uid': u.authUid,
        'status': status,
        'reason': reason.trim(),
        'until': until,
        'at': at,
        'by': kMainAdmin,
      });
      if (status == 'disabled') {
        b.set(_hidden.doc(u.username), {'username': u.username, 'at': at});
      } else {
        b.delete(_hidden.doc(u.username));
      }
      await b.commit();
      return null;
    } catch (e, st) {
      reportError(e, st, where: 'admin write status');
      return 'Could not save. Please try again.';
    }
  }
}