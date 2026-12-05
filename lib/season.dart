import 'package:cloud_firestore/cloud_firestore.dart';
import 'badges.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'mailbox_service.dart';
import 'models.dart';
import 'store.dart';

final SeasonRewards seasonRewards = SeasonRewards();

class _Score {
  final String username;
  final int wishes, reached; // reached = ms since 1970 when the final number was reached
  _Score(this.username, this.wishes, this.reached);
}

/// Pays the monthly Season rewards — from ONE place only: the main admin's
/// phone, with a lock (`meta/seasonLock`, a 10-minute lease).
///  • scores are read from the SERVER,
///  • on equal Wishes the player who reached the number FIRST ranks higher,
///  • every player has one receipt (`seasonRewards/<season>_<user>`),
///  • the main admin is never ranked.
class SeasonRewards {
  final _db = FirebaseFirestore.instance;
  bool _busy = false;

  /// (coins, badge tier) for a final position.
  static (
    int,
    String?
  ) rewardFor(int pos) {
    if (pos == 1) {
      return (
        10000,
        'Diamond'
      );
    }
    if (pos == 2) {
      return (
        5000,
        'Platinum'
      );
    }
    if (pos == 3) {
      return (
        3000,
        'Gold'
      );
    }
    if (pos == 4) {
      return (
        2000,
        'Silver'
      );
    }
    if (pos == 5) {
      return (
        1000,
        'Bronze'
      );
    }
    if (pos <= 100) {
      return (
        500,
        'Normal'
      );
    }
    return (
      100,
      null
    );
  }

  Future<bool> _lock() async {
    final ref = _db.collection('meta').doc('seasonLock');
    try {
      return await _db.runTransaction<bool>((tx) async {
        final s = await tx.get(ref);
        final until = ((s.data()?['until'] ?? 0) as num).toInt();
        final now = clock.nowUtc.millisecondsSinceEpoch;
        if (until > now) return false;
        tx.set(ref, {
          'owner': store.me.authUid,
          'until': now + const Duration(minutes: 10).inMilliseconds
        });
        return true;
      });
    } catch (e, s) {
      reportError(e, s, where: 'season lock');
      return false;
    }
  }

  Future<void> _unlock() async {
    try {
      await _db.collection('meta').doc('seasonLock').set({
        'owner': '',
        'until': 0
      });
    } catch (e, s) {
      reportError(e, s, where: 'season unlock');
    }
  }

  /// Safe to call from every phone: only the main admin's phone does anything.
  Future<void> run() async {
    if (_busy) return;
    final u = store.user;
    if (u == null || u.authUid != kAdminUid) return;
    _busy = true;
    var locked = false;
    try {
      if (!await clock.ensure()) return;
      locked = await _lock();
      if (!locked) return;
      final key = currentSeasonKey();
      final metaRef = _db.collection('meta').doc('seasonRewards');
      final meta = await metaRef.get(const GetOptions(source: Source.server));
      final last = meta.data()?['lastDistributedSeason'] as String?;
      final seasons = <String>[];
      if (last == null) {
        await metaRef.set({
          'lastDistributedSeason': key
        });
      } else if (last != key) {
        final p = last.split('-');
        var y = int.tryParse(p[0]) ?? clock.now.year;
        var m = int.tryParse(p.length > 1 ? p[1] : '') ?? clock.now.month;
        for (var i = 0; i < 12 && seasonOrder('$y-$m') < seasonOrder(key); i++) {
          seasons.add('$y-$m');
          m++;
          if (m > 12) {
            m = 1;
            y++;
          }
        }
      }
      final now = clock.now;
      if (now.day <= 10) {
        final prev = DateTime(now.year, now.month - 1);
        final prevKey = '${prev.year}-${prev.month}';
        if (!seasons.contains(prevKey) && seasonOrder(prevKey) < seasonOrder(key)) seasons.add(prevKey);
      }
      var allOk = true;
      for (final s in seasons) {
        if (!await _paySeason(s)) allOk = false;
      }
      if (last != null && last != key && allOk) {
        await metaRef.set({
          'lastDistributedSeason': key
        });
      }
    } catch (e, s) {
      reportError(e, s, where: 'season rewards');
    } finally {
      if (locked) await _unlock();
      _busy = false;
    }
  }

  /// Returns true when every ranked player of [season] has been handled.
  Future<bool> _paySeason(String season) async {
    final scores = <String, _Score>{};
    final us = await _db.collection('users').where('seasonMonth', isEqualTo: season).get(const GetOptions(source: Source.server));
    for (final d in us.docs) {
      final j = d.data();
      final w = ((j['seasonWishes'] ?? 0) as num).toInt();
      if (w > 0) scores[d.id] = _Score(d.id, w, ((j['wishesAt'] ?? 0) as num).toInt());
    }
    final arch = await _db.collection('seasonScores').where('season', isEqualTo: season).get(const GetOptions(source: Source.server));
    for (final d in arch.docs) {
      final j = d.data();
      final u = (j['username'] ?? '') as String;
      final w = ((j['wishes'] ?? 0) as num).toInt();
      if (u.isEmpty || w <= 0) continue;
      final old = scores[u];
      if (old == null || w > old.wishes) scores[u] = _Score(u, w, ((j['reached'] ?? 0) as num).toInt());
    }
    scores.removeWhere((name, _) => name == kMainAdmin); // the admin is never ranked
    final ranked = scores.values.toList()
      ..sort((a, b) {
        final c = b.wishes.compareTo(a.wishes); // more Wishes first
        if (c != 0) return c;
        final r = a.reached.compareTo(b.reached); // tie → who reached it FIRST
        if (r != 0) return r;
        return a.username.compareTo(b.username);
      });
    var ok = true;
    for (var i = 0; i < ranked.length && i < 1000; i++) {
      try {
        await _payOne(season, ranked[i].username, i + 1);
      } catch (e, s) {
        ok = false; // the others must still be paid; this one is retried next time
        reportError(e, s, where: 'season reward for ${ranked[i].username}');
      }
    }
    return ok;
  }

  Future<void> _payOne(String season, String username, int pos) async {
    final (
      coins,
      tier
    ) = rewardFor(pos);
    final receipt = _db.collection('seasonRewards').doc('${season}_$username');
    final userRef = _db.collection('users').doc(username);
    final letter = _db.collection('mailbox').doc('season_${season}_$username');
    final paid = await _db.runTransaction<bool>((tx) async {
      if ((await tx.get(receipt)).exists) return false; // already handled
      final u = await tx.get(userRef);
      if (!u.exists) {
        tx.set(receipt, {
          'season': season,
          'username': username,
          'skipped': true,
          'time': clock.nowStamp.toIso8601String()
        });
        return false; // deleted account
      }
      tx.set(receipt, {
        'season': season,
        'username': username,
        'position': pos,
        'coins': coins,
        'tier': tier ?? '',
        'time': clock.nowStamp.toIso8601String(),
      });
      // the badge is awarded now; the Coins wait in the player's Mailbox
      if (tier != null) {
        tx.update(userRef, {
          'seasonBadges': FieldValue.arrayUnion([
            SeasonBadge(season: season, tier: tier, position: pos).toJson()
          ])
        });
      }
      tx.set(letter, {
        'toUid': u.data()?['authUid'] ?? '',
        'to': username,
        'type': 'season',
        'season': season,
        'title': 'Season ${seasonLabel(season)} reward 🏆',
        'message': 'You finished #$pos in Season ${seasonLabel(season)}. ${tier != null ? 'Your $tier badge is on your profile. ' : ''}Claim your Coins!',
        'coins': coins,
        'from': 'system',
        'refKey': season,
        'claimed': false,
        'time': clock.nowStamp.toIso8601String(),
      });
      return true;
    });
    if (paid) {
      final n = AppNotification(
        to: username,
        category: 'Rewards',
        title: 'Season ${seasonLabel(season)} ended',
        body: 'You finished #$pos — $coins Coins${tier != null ? ' and a $tier badge' : ''} are waiting in your Mailbox! 🏆',
        time: clock.nowStamp,
      );
      await _db.collection('notifications').add({
        ...n.toJson(),
        'by': kMainAdmin
      });
    }
  }
}
