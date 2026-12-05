import 'package:cloud_firestore/cloud_firestore.dart';
import 'clock.dart';
import 'error_reporter.dart';

final FriendshipService friendships = FriendshipService();

/// The same id for both people: the two usernames, in alphabetical order.
String friendshipId(String a, String b) => a.compareTo(b) < 0 ? '${a}__$b' : '${b}__$a';

/// WHEN two people became friends (for Friendversary cards). Written when a request is accepted.
class FriendshipService {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('friendships');

  Future<void> record({required String a, required String aUid, required String b, required String bUid}) async {
    try {
      await _col.doc(friendshipId(a, b)).set({
        'users': [
          a,
          b
        ],
        'participantUids': [
          aUid,
          bUid
        ],
        'since': clock.nowUtc.millisecondsSinceEpoch,
      });
    } catch (e, s) {
      reportError(e, s, where: 'record friendship');
    }
  }

  Future<void> forget(String a, String b) async {
    try {
      await _col.doc(friendshipId(a, b)).delete();
    } catch (e, s) {
      reportError(e, s, where: 'forget friendship');
    }
  }

  /// friend username -> the moment (ms since 1970, UTC) we became friends.
  Future<Map<String, int>> mine(String uid, String me) async {
    final out = <String, int>{};
    try {
      final snap = await _col.where('participantUids', arrayContains: uid).get();
      for (final d in snap.docs) {
        final j = d.data();
        final users = ((j['users'] as List?) ?? const []).cast<String>();
        final since = j['since'] is num ? (j['since'] as num).toInt() : 0;
        if (since <= 0) continue;
        for (final u in users) {
          if (u != me) out[u] = since;
        }
      }
    } catch (e, s) {
      reportError(e, s, where: 'load friendships');
    }
    return out;
  }
}
