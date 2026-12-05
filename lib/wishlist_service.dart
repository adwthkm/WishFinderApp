import 'package:cloud_firestore/cloud_firestore.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'store.dart';

class WishItem {
  final String id, title, note, emoji;
  const WishItem({required this.id, required this.title, this.note = '', this.emoji = '🎁'});
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'emoji': emoji
      };
  static WishItem fromJson(Map<String, dynamic> j) => WishItem(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        note: (j['note'] ?? '') as String,
        emoji: (j['emoji'] ?? '🎁') as String,
      );
}

final WishlistService wishlists = WishlistService();

/// A person's wishlist (gifts they would love). Only their friends can see it.
/// Friends can quietly mark "I'll get this" — those marks are stored in a
/// second document the owner cannot read, so the present stays a surprise.
class WishlistService {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> list(String owner) => _db.collection('wishlists').doc(owner);
  DocumentReference<Map<String, dynamic>> claims(String owner) => _db.collection('wishclaims').doc(owner);

  List<WishItem> parse(Map<String, dynamic>? d) => ((d?['items'] as List?) ?? const []).map((e) => WishItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  List<String> _friendUids() => [
        for (final f in store.friends)
          if (f.authUid.isNotEmpty) f.authUid,
      ];

  /// Keeps "who may see my wishlist" equal to me + my friends.
  Future<void> syncAudience() async {
    if (store.user == null) return;
    final me = store.me;
    final fr = _friendUids();
    try {
      final snap = await list(me.username).get();
      if (!snap.exists) return; // nothing shared yet
      final have = ((snap.data()?['viewerUids'] as List?) ?? const []).cast<String>().toSet();
      final want = <String>{
        me.authUid,
        ...fr
      };
      if (have.length == want.length && have.containsAll(want)) return;
      await list(me.username).update({
        'viewerUids': want.toList()
      });
      await claims(me.username).set({
        'owner': me.username,
        'viewerUids': fr
      }, SetOptions(merge: true));
    } catch (e, s) {
      reportError(e, s, where: 'wishlist audience');
    }
  }

  Future<String?> save(List<WishItem> items) async {
    final me = store.me;
    if (items.length > 30) return 'A wishlist can hold up to 30 items.';
    final fr = _friendUids();
    try {
      await list(me.username).set({
        'owner': me.username,
        'items': [
          for (final i in items) i.toJson()
        ],
        'viewerUids': {
          me.authUid,
          ...fr
        }.toList(),
        'updated': clock.nowStamp.toIso8601String(),
      });
      await claims(me.username).set({
        'owner': me.username,
        'viewerUids': fr
      }, SetOptions(merge: true));
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'wishlist save');
      return 'Could not save. Please try again.';
    }
  }

  /// "I'll get this" ([take] = true) or undo ([take] = false).
  Future<String?> claim(String owner, String itemId, bool take) async {
    final me = store.me.username;
    try {
      await _db.runTransaction((tx) async {
        final ref = claims(owner);
        final snap = await tx.get(ref);
        if (!snap.exists) throw StateError('missing');
        final map = Map<String, dynamic>.from((snap.data()?['claims'] as Map?) ?? const {});
        final cur = map[itemId] as String?;
        if (take) {
          if (cur != null && cur != me) throw StateError('taken');
          map[itemId] = me;
        } else if (cur == me) {
          map.remove(itemId);
        }
        tx.update(ref, {
          'claims': map
        });
      });
      return null;
    } on StateError catch (e) {
      if (e.message == 'taken') return 'Someone else is already getting this one 🎁';
      return 'This wishlist is not ready yet. Please try again later.';
    } catch (e, s) {
      reportError(e, s, where: 'wishlist claim');
      return 'Could not update. Please try again.';
    }
  }
}
