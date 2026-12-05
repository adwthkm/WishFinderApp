import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'clock.dart';
import 'daily_service.dart';
import 'features.dart';
import 'models.dart';
import 'store.dart';

const int kGameWinCoins = 100;
const int kMaxRewardedWinsPerFriend = 3;

final GameRewards gameRewards = GameRewards();

/// 100 Coins (in the Mailbox) for every WIN — at most 3 rewarded wins against
/// the same friend per day. Forfeits, time-outs and draws pay nobody.
/// The slot ids (…_1, _2, _3) and a one-per-game marker are enforced by the
/// database rules and transactions, so a win can never pay twice.
/// If a payment fails (offline, error) it is tried again after 30 seconds.
class GameRewards {
  GameRewards() {
    features.addListener(_check);
  }

  final _db = FirebaseFirestore.instance;
  final Set<String> _handled = {}; // games that are finished with
  final Map<String, int> _retryAt = {}; // game id -> earliest retry (epoch ms)
  bool _busy = false;

  void ensureStarted() {}

  void _check() {
    if (store.user == null || _busy) return;
    final me = store.me.username;
    final nowMs = clock.nowUtc.millisecondsSinceEpoch;
    for (final g in features.games) {
      if (g.status != 'finished' || g.draw || g.winner != me) continue; // only real wins
      if (nowMs - g.updated > 20 * 60 * 1000) continue; // only wins that just happened
      if (_handled.contains(g.id)) continue;
      if ((_retryAt[g.id] ?? 0) > nowMs) continue; // cooling down after a failure
      _run(g, me, nowMs);
      return;
    }
  }

  Future<void> _run(GameDoc g, String me, int nowMs) async {
    _busy = true;
    var done = false;
    try {
      done = await _reward(g, me);
    } catch (e) {
      debugPrint('game reward failed: $e');
    } finally {
      _busy = false;
    }
    if (done) {
      _handled.add(g.id);
      _retryAt.remove(g.id);
    } else {
      _retryAt[g.id] = nowMs + 30000; // try again in 30 seconds
    }
    scheduleMicrotask(_check); // another win may be waiting
  }

  /// true = this win is dealt with (paid, already paid, or over the limit).
  /// false = it could not be done now — try again later.
  Future<bool> _reward(GameDoc g, String me) async {
    if (!await clock.ensure()) return false;
    final other = g.host == me ? g.guest : g.host;
    final i = g.players.indexOf(other);
    if (i < 0 || i >= g.playerUids.length) return true; // nothing to pay
    final friendUid = g.playerUids[i];
    final uid = store.me.authUid;
    final day = daily.dayKey;
    final marker = _db.collection('gameRewards').doc(g.id);
    final name = store.users[other]?.name ?? other;

    var result = 'limit';
    for (var n = 1; n <= kMaxRewardedWinsPerFriend; n++) {
      final slot = _db.collection('mailbox').doc('game_${uid}_${day}_${friendUid}_$n');
      final r = await _db.runTransaction<String>((tx) async {
        if ((await tx.get(marker)).exists) return 'dup';
        if ((await tx.get(slot)).exists) return 'next';
        tx.set(marker, {
          'uid': uid,
          'game': g.id,
          'time': clock.nowStamp.toIso8601String()
        });
        tx.set(slot, {
          'toUid': uid,
          'to': me,
          'type': 'game',
          'title': 'Victory reward 🏆',
          'message': 'You beat $name in ${g.title}. Enjoy $kGameWinCoins Coins!',
          'coins': kGameWinCoins,
          'from': 'system',
          'refKey': g.id,
          'claimed': false,
          'time': clock.nowStamp.toIso8601String(),
        });
        return 'ok';
      });
      if (r == 'next') continue;
      result = r;
      break;
    }
    if (result == 'limit') {
      // remember this game so it is not looked at again, then explain
      await marker.set({
        'uid': uid,
        'game': g.id,
        'limit': true,
        'time': clock.nowStamp.toIso8601String()
      });
      await _db.collection('notifications').add(AppNotification(
            to: me,
            category: 'Games',
            title: 'Daily reward limit reached',
            body: 'You already earned rewards for $kMaxRewardedWinsPerFriend wins against $name today. Play with someone else to keep earning Coins! 🎮',
            time: clock.nowStamp,
          ).toJson());
    } else if (result == 'ok') {
      await _db.collection('notifications').add(AppNotification(
            to: me,
            category: 'Games',
            title: 'You won! 🏆',
            body: '$kGameWinCoins Coins are waiting in your Mailbox.',
            time: clock.nowStamp,
            ref: g.id,
          ).toJson());
    }
    return true;
  }
}
