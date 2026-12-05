import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'mailbox_service.dart';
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
        'time': clock.nowStamp.toIso8601String()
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
  } catch (e, s) {
    reportError(e, s, where: 'invite: redeemed check');
    return false;
  }
}

Future<int> invitedCount() async {
  try {
    final r = await _db.collection('referrals').where('referrer', isEqualTo: store.me.username).count().get();
    return r.count ?? 0;
  } catch (e, s) {
    reportError(e, s, where: 'invite: count');
    return 0;
  }
}

/// Enter another person's code. Allowed ONCE per account. Both bonuses arrive
/// as Mailbox letters (claimed there), never as direct Coin changes.
Future<String?> redeemInvite(String raw) async {
  final me = store.me;
  final code = raw.trim().toUpperCase().replaceAll(' ', '');
  if (!RegExp(r'^[A-Z0-9]{8}$').hasMatch(code)) return 'That code is not valid. It has 8 letters and numbers.';
  final mine = _db.collection('referrals').doc(me.username);
  try {
    if (!await clock.ensure()) return 'Please check your internet connection.';
    if ((await mine.get()).exists) return 'You have already used an invite code.';
    final d = await _db.collection('referralCodes').doc(code).get();
    final referrer = d.data()?['owner'] as String?;
    if (referrer == null) return 'No account has that code.';
    if (referrer == me.username) return 'You cannot use your own code.';
    final owner = await store.fetchUser(referrer);
    if (owner == null) return 'No account has that code.';
    final counted = (await _db.collection('referrals').where('referrer', isEqualTo: referrer).count().get()).count ?? 0;
    final rewardReferrer = counted < kReferMaxRewarded;
    final ok = await _db.runTransaction<bool>((tx) async {
      if ((await tx.get(mine)).exists) return false;
      tx.set(mine, {
        'referrer': referrer,
        'time': clock.nowStamp.toIso8601String(),
        'rewarded': rewardReferrer
      });
      return true;
    });
    if (!ok) return 'You have already used an invite code.';

    // my bonus → my Mailbox (one retry, so a hiccup does not lose it)
    var mineOk = await mailbox.grant(id: 'ref_${me.authUid}', type: 'referral', title: 'Invite bonus 🎁', message: 'You joined with an invite code. Here are $kReferBonus Coins!', coins: kReferBonus, refKey: referrer);
    if (!mineOk) {
      mineOk = await mailbox.grant(id: 'ref_${me.authUid}', type: 'referral', title: 'Invite bonus 🎁', message: 'You joined with an invite code. Here are $kReferBonus Coins!', coins: kReferBonus, refKey: referrer);
    }

    // the code owner's bonus → THEIR Mailbox (a letter created with a fixed id)
    if (rewardReferrer && owner.authUid.isNotEmpty) {
      try {
        await _db.collection('mailbox').doc('refb_${me.authUid}').set({
          'toUid': owner.authUid,
          'to': referrer,
          'type': 'referral_bonus',
          'title': 'Invite bonus 🎉',
          'message': '${me.name} joined with your code — you earned $kReferBonus Coins!',
          'coins': kReferBonus,
          'from': 'system',
          'refKey': me.username,
          'claimed': false,
          'time': clock.nowStamp.toIso8601String(),
        });
        final n = AppNotification(
          to: referrer,
          category: 'Rewards',
          title: 'Invite bonus',
          body: '${me.name} joined with your code — $kReferBonus Coins are waiting in your Mailbox! 🎉',
          time: clock.nowStamp,
        );
        await _db.collection('notifications').add({
          ...n.toJson(),
          'by': me.username
        });
      } catch (e, s) {
        reportError(e, s, where: 'invite: owner bonus');
      }
    }
    return mineOk ? null : 'Your code was accepted, but the bonus could not be created. Please contact support.';
  } catch (e, s) {
    reportError(e, s, where: 'redeem invite');
    return 'Could not apply the code. Please try again.';
  }
}
