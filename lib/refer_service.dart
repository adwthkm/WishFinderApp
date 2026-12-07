import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'clock.dart';
import 'models.dart';
import 'store.dart';

/// Coins both people get.
const int kReferBonus = 200;

/// A person is rewarded for at most this many invited friends.
const int kReferMaxRewarded = 50;

/// Put the link people should open (your website or Play Store page) here.
const String kAppInviteLink = 'https://example.com/wishfinder';

final _db = FirebaseFirestore.instance;

// No look-alike characters (0/O, 1/I): 31 symbols, 8 characters → ~850 billion codes.
const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

String _randomCode(Random r) => List.generate(8, (_) => _alphabet[r.nextInt(_alphabet.length)]).join();

/// My invite code — random letters + numbers (for example K7QX2M9T). Created
/// once, the first time it is needed.
Future<String> myInviteCode() async {
  final me = store.me;
  final col = _db.collection('referralCodes');
  final q = await col.where('owner', isEqualTo: me.username).limit(1).get();
  if (q.docs.isNotEmpty) return q.docs.first.id;
  final r = Random.secure();
  for (var i = 0; i < 10; i++) {
    final code = _randomCode(r);
    final ok = await _db.runTransaction<bool>((tx) async {
      final ref = col.doc(code);
      if ((await tx.get(ref)).exists) return false;
      tx.set(ref, {
        'owner': me.username,
        'time': clock.now.toIso8601String()
      });
      return true;
    });
    if (ok) return code;
  }
  throw Exception('could not create a code');
}

String inviteLink(String code) => '$kAppInviteLink?ref=$code';

String inviteMessage(AppUser u, String code) => 'Join me on WISH FINDER 🎂 — never miss a birthday again! Use my invite code $code and we both get $kReferBonus Coins 🪙\n${inviteLink(code)}';

Future<bool> hasRedeemed() async {
  try {
    return (await _db.collection('referrals').doc(store.me.username).get()).exists;
  } catch (_) {
    return false;
  }
}

Future<int> invitedCount() async {
  try {
    final r = await _db.collection('referrals').where('referrer', isEqualTo: store.me.username).count().get();
    return r.count ?? 0;
  } catch (_) {
    return 0;
  }
}

/// The people who entered MY invite code (up to 100 usernames; accounts that were deleted are left out).
Future<List<String>> invitedList() async {
  try {
    final r = await _db.collection('referrals').where('referrer', isEqualTo: store.me.username).limit(100).get();
    return [
      for (final d in r.docs)
        if (d.data()['deleted'] != true) d.id,
    ];
  } catch (_) {
    return const [];
  }
}

/// Enter another person's code. Allowed ONCE per account.
Future<String?> redeemInvite(String raw) async {
  final me = store.me;
  final code = raw.trim().toUpperCase().replaceAll(' ', '');
  if (!RegExp(r'^[A-Z0-9]{8}$').hasMatch(code)) return 'That code is not valid. It has 8 letters and numbers.';
  final mine = _db.collection('referrals').doc(me.username);
  try {
    if ((await mine.get()).exists) return 'You have already used an invite code.';
    final d = await _db.collection('referralCodes').doc(code).get();
    final referrer = d.data()?['owner'] as String?;
    if (referrer == null) return 'No account has that code.';
    if (referrer == me.username) return 'You cannot use your own code.';
    final counted = (await _db.collection('referrals').where('referrer', isEqualTo: referrer).count().get()).count ?? 0;
    final rewardReferrer = counted < kReferMaxRewarded;
    final ok = await _db.runTransaction<bool>((tx) async {
      if ((await tx.get(mine)).exists) return false;
      tx.set(mine, {
        'referrer': referrer,
        'time': clock.now.toIso8601String(),
        'rewarded': rewardReferrer
      });
      return true;
    });
    if (!ok) return 'You have already used an invite code.';
    store.update(() => me.coins += kReferBonus);
    if (rewardReferrer) {
      await _db.collection('users').doc(referrer).update({
        'coins': FieldValue.increment(kReferBonus)
      });
      final n = AppNotification(
        to: referrer,
        category: 'Rewards',
        title: 'Invite bonus',
        body: '${me.name} joined with your code — you earned $kReferBonus Coins! 🎉',
        time: clock.now,
      );
      await _db.collection('notifications').add(n.toJson());
    }
    return null;
  } catch (_) {
    return 'Could not apply the code. Please try again.';
  }
}
