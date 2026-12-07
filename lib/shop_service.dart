import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'error_reporter.dart';
import 'shop_items.dart';
import 'shop_look.dart';
import 'store.dart';

export 'shop_items.dart';

class _ShopErr implements Exception {
  final String msg;
  _ShopErr(this.msg);
}

final ShopService shop = ShopService();

/// What the player owns (document `inventory/<username>`) and which look is switched on.
/// Looks that OTHER people see (frame, name colour, name font, tag, profile colours, bubble colour,
/// message animation) are also saved in the public profile, because other people have to see them.
/// Chat background, emoji packs and card themes are only for the owner and stay in the inventory.
class ShopService extends ChangeNotifier {
  ShopService() {
    store.addListener(_onStore);
    _onStore();
  }

  /// Kinds that are saved in the public profile.
  static const Set<String> publicKinds = {
    'frame',
    'namefx',
    'tag',
    'font',
    'header',
    'about',
    'showcase',
    'bubble',
    'chatfx'
  };

  final _db = FirebaseFirestore.instance;
  StreamSubscription? _sub;
  String? _me;
  Map<String, int> items = {};
  Map<String, String> style = {};

  DocumentReference<Map<String, dynamic>> _ref(String u) => _db.collection('inventory').doc(u);

  int count(String id) => items[id] ?? 0;
  bool owns(String id) => count(id) > 0;

  void _apply(Map<String, dynamic>? j) {
    final it = <String, int>{};
    ((j?['items'] as Map?) ?? const {}).forEach((k, v) {
      if (v is num && v > 0) it['$k'] = v.toInt();
    });
    items = it;
    style = {
      for (final e in ((j?['style'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'
    };
  }

  void _onStore() {
    final u = store.user?.username;
    if (u == _me) return;
    _sub?.cancel();
    _sub = null;
    _me = u;
    items = {};
    style = {};
    if (u == null) {
      notifyListeners();
      return;
    }
    _sub = _ref(u).snapshots().listen((d) {
      _apply(d.data());
      notifyListeners();
    }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'inventory listener'));
  }

  /// Loaded once at login, before the streak is worked out.
  Future<void> preload(String username) async {
    try {
      _apply((await _ref(username).get()).data());
    } catch (e, s) {
      reportError(e, s, where: 'inventory preload');
    }
  }

  /// Uses [n] of a consumable item (a Task Pass, a Story Boost, a Gift Coupon ...). Returns false when there are not enough.
  bool consume(String key, int n) {
    final u = store.user?.username;
    if (u == null || n <= 0) return false;
    if (count(key) < n) return false;
    items[key] = count(key) - n;
    _ref(u).set({
      'username': u,
      'items': {
        key: FieldValue.increment(-n)
      }
    }, SetOptions(merge: true)).catchError((Object e, StackTrace s) => reportError(e, s, where: 'use $key'));
    notifyListeners();
    return true;
  }

  /// Streak Freeze: covers [n] missed days. Returns false when there are not enough.
  bool useFreezes(String username, int n) {
    if (n <= 0) return true;
    return consume('streak_freeze', n);
  }

  /// null = bought, otherwise the reason.
  Future<String?> buy(ShopItem it) async {
    final u = store.user;
    if (u == null) return 'Please log in again.';
    if (!it.consumable && owns(it.id)) return 'You already own this.';
    if (store.me.coins < it.cost) return 'Not enough Coins. Finish daily tasks and spin the Bonus Wheel to earn more!';
    final userRef = _db.collection('users').doc(u.username);
    try {
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(userRef);
        final coins = ((snap.data()?['coins'] ?? 0) as num).toInt();
        if (coins < it.cost) throw _ShopErr('Not enough Coins.');
        tx.update(userRef, {
          'coins': coins - it.cost
        });
        tx.set(
            _ref(u.username),
            {
              'username': u.username,
              'items': {
                for (final e in it.grant.entries) e.key: FieldValue.increment(e.value)
              }
            },
            SetOptions(merge: true));
      });
      return null;
    } on _ShopErr catch (e) {
      return e.msg;
    } catch (e, s) {
      reportError(e, s, where: 'shop buy');
      return 'Could not buy. Your Coins were not charged. Please try again.';
    }
  }

  /// Switches a look on ([value] '' = back to the normal look).
  Future<void> equip(String kind, String value) async {
    final u = store.user?.username;
    if (u == null) return;
    if (publicKinds.contains(kind)) {
      store.update(() {
        final me = store.me;
        switch (kind) {
          case 'frame':
            me.avFrame = value;
            break;
          case 'namefx':
            me.nameFx = value;
            break;
          case 'tag':
            me.nameTag = value;
            break;
          case 'font':
            me.nameFont = value;
            break;
          case 'header':
            me.headerTheme = value;
            break;
          case 'about':
            me.aboutTheme = value;
            break;
          case 'showcase':
            me.showcaseTheme = value;
            break;
          case 'bubble':
            me.bubbleSkin = value;
            break;
          case 'chatfx':
            me.chatFx = value;
            break;
        }
      });
      notifyListeners();
      return;
    }
    style[kind] = value;
    notifyListeners();
    try {
      await _ref(u).set({
        'username': u,
        'style': {
          kind: value
        }
      }, SetOptions(merge: true));
    } catch (e, s) {
      reportError(e, s, where: 'equip');
    }
  }

  ShopItem? _itemOf(String kind, String value) {
    for (final i in kShopItems) {
      if (i.kind == kind && i.value == value) return i;
    }
    return null;
  }

  bool isEquipped(ShopItem it) {
    if (store.user == null) return false;
    final me = store.me;
    switch (it.kind) {
      case 'frame':
        return me.avFrame == it.value;
      case 'namefx':
        return me.nameFx == it.value;
      case 'tag':
        return me.nameTag == it.value;
      case 'font':
        return me.nameFont == it.value;
      case 'header':
        return me.headerTheme == it.value;
      case 'about':
        return me.aboutTheme == it.value;
      case 'showcase':
        return me.showcaseTheme == it.value;
      case 'bubble':
        return me.bubbleSkin == it.value;
      case 'chatfx':
        return me.chatFx == it.value;
      default:
        return style[it.kind] == it.value;
    }
  }

  /// The background of my chat screens, or null for the normal look.
  LinearGradient? get chatBgGradient {
    final it = _itemOf('chatbg', style['chatbg'] ?? '');
    final c = it?.colors;
    if (it != null && c != null && owns(it.id)) return LinearGradient(colors: c, begin: Alignment.topCenter, end: Alignment.bottomCenter);
    return null;
  }

  /// Colours of the Memory / Friendversary card, or null for the normal look.
  List<Color>? get cardColors {
    final it = _itemOf('card', style['card'] ?? '');
    return (it != null && owns(it.id)) ? it.colors : null;
  }

  List<String> get ownedEmojis => [
        for (final e in kEmojiPacks.entries)
          if (owns(e.key)) ...e.value
      ];

  /// The sent-bubble colour of the signed-in player (kept for older code).
  Gradient? get bubbleGradient => store.user == null ? null : bubbleSkinGradient(store.me.bubbleSkin);
}
