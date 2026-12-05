import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'error_reporter.dart';

import 'shop_look.dart';
import 'store.dart';
import 'theme.dart';

/// kind: streak, boost, bubble, chatbg, emoji, card, frame, namefx, tag
class ShopItem {
  final String id, kind, value, emoji, name, desc;
  final int cost;
  final Map<String, int> gives; // what is added to the inventory when bought (empty = this item itself, once)
  final List<int>? colorInts;
  final bool consumable;
  const ShopItem(this.id, this.kind, this.value, this.emoji, this.name, this.desc, this.cost, {this.gives = const {}, this.colorInts, this.consumable = false});

  Map<String, int> get grant => gives.isEmpty
      ? {
          id: 1
        }
      : gives;

  /// The colours shown on the small preview.
  List<Color>? get colors {
    List<int>? c = colorInts;
    if (c == null && kind == 'frame') c = kFrameColors[value];
    if (c == null && kind == 'namefx') c = kNameFx[value];
    return c == null
        ? null
        : [
            for (final v in c) Color(v)
          ];
  }
}

const List<ShopItem> kShopItems = [
  // ---- Streak savers
  ShopItem('streak_freeze', 'streak', '', '❄️', 'Streak Freeze', 'Saves your streak when you miss one day. Used automatically, then gone.', 200, consumable: true),
  ShopItem('freeze_pack', 'streak', '', '🧊', 'Freeze Pack ×3', 'Three Streak Freezes at a lower price.', 500,
      gives: {
        'streak_freeze': 3
      },
      consumable: true),
  ShopItem('freeze_mega', 'streak', '', '🏔️', 'Freeze Mega Pack ×7', 'A whole week of safety. Seven Streak Freezes.', 1000,
      gives: {
        'streak_freeze': 7
      },
      consumable: true),
  // ---- Boosters
  ShopItem('task_pass', 'boost', '', '🎟️', 'Task Pass', 'Finish one daily task without doing it (not the login). Helps you unlock the Bonus Spin. Use it on the Daily Tasks page.', 150, consumable: true),
  ShopItem('pass_pack', 'boost', '', '🎫', 'Task Pass Pack ×3', 'Three Task Passes at a lower price.', 400,
      gives: {
        'task_pass': 3
      },
      consumable: true),
  ShopItem('story_boost', 'boost', '', '⏳', 'Story Boost 48h', 'Your next story stays for 48 hours instead of 24. Used automatically when you post.', 100, consumable: true),
  ShopItem('story_pack', 'boost', '', '⌛', 'Story Boost Pack ×3', 'Three Story Boosts at a lower price.', 250,
      gives: {
        'story_boost': 3
      },
      consumable: true),
  // ---- Chat bubbles
  ShopItem('bubble_ocean', 'bubble', 'ocean', '🌊', 'Ocean bubbles', 'Your sent chat messages in blue-turquoise.', 250, colorInts: [
    0xFF1AAEF5,
    0xFF3FE3E8
  ]),
  ShopItem('bubble_sunset', 'bubble', 'sunset', '🌅', 'Sunset bubbles', 'Orange-pink sent messages.', 250, colorInts: [
    0xFFFF8A00,
    0xFFFF3F9F
  ]),
  ShopItem('bubble_mint', 'bubble', 'mint', '🍃', 'Mint bubbles', 'Fresh green sent messages.', 250, colorInts: [
    0xFF2EC27E,
    0xFF7CE0B3
  ]),
  ShopItem('bubble_violet', 'bubble', 'violet', '🔮', 'Violet bubbles', 'Purple dream sent messages.', 250, colorInts: [
    0xFF8E5CFF,
    0xFFB58CFF
  ]),
  ShopItem('bubble_rose', 'bubble', 'rose', '🌹', 'Rose bubbles', 'Warm rose-pink sent messages.', 250, colorInts: [
    0xFFFF3F9F,
    0xFFFF9AD5
  ]),
  ShopItem('bubble_night', 'bubble', 'night', '🌙', 'Midnight bubbles', 'Deep blue sent messages.', 300, colorInts: [
    0xFF14286B,
    0xFF6A5BFF
  ]),
  ShopItem('bubble_gold', 'bubble', 'gold', '👑', 'Golden bubbles', 'Shiny gold sent messages.', 400, colorInts: [
    0xFFE0A100,
    0xFFFFD36B
  ]),
  ShopItem('bubble_rainbow', 'bubble', 'rainbow', '🌈', 'Rainbow bubbles', 'All the colours in your sent messages.', 450, colorInts: [
    0xFFFF3B5C,
    0xFFFFB300,
    0xFF2EC27E,
    0xFF1AAEF5,
    0xFF8E5CFF
  ]),
  // ---- Chat backgrounds
  ShopItem('chatbg_sky', 'chatbg', 'sky', '☁️', 'Sky background', 'A light blue sky behind your chats.', 300, colorInts: [
    0xFFE6F8FF,
    0xFFCDEBFF
  ]),
  ShopItem('chatbg_sunset', 'chatbg', 'sunset', '🌇', 'Sunset background', 'A warm peach-pink glow.', 300, colorInts: [
    0xFFFFE9D6,
    0xFFFFD0E6
  ]),
  ShopItem('chatbg_mint', 'chatbg', 'mint', '🌿', 'Mint background', 'Fresh mint and sky blue.', 300, colorInts: [
    0xFFE3FBEF,
    0xFFD3F4FF
  ]),
  ShopItem('chatbg_lavender', 'chatbg', 'lavender', '💜', 'Lavender background', 'Soft lavender and pink.', 300, colorInts: [
    0xFFEEE4FF,
    0xFFFFE4F4
  ]),
  ShopItem('chatbg_blossom', 'chatbg', 'blossom', '🌸', 'Blossom background', 'Cherry blossom pink and cream.', 300, colorInts: [
    0xFFFFE4F1,
    0xFFFFF4E0
  ]),
  // ---- Emoji packs
  ShopItem('emoji_party', 'emoji', '', '🥳', 'Party emoji pack', '14 extra party emojis in the chat.', 150),
  ShopItem('emoji_animals', 'emoji', '', '🦄', 'Animal emoji pack', '14 extra animal emojis in the chat.', 150),
  ShopItem('emoji_food', 'emoji', '', '🍕', 'Food emoji pack', '14 extra food emojis in the chat.', 150),
  ShopItem('emoji_love', 'emoji', '', '💖', 'Love emoji pack', '14 extra heart and love emojis in the chat.', 150),
  ShopItem('emoji_space', 'emoji', '', '🚀', 'Space emoji pack', '14 extra space emojis in the chat.', 150),
  ShopItem('emoji_sports', 'emoji', '', '⚽', 'Sports emoji pack', '14 extra sports emojis in the chat.', 150),
  // ---- Card themes
  ShopItem('card_gold', 'card', 'gold', '✨', 'Golden card', 'A golden look for your Memory and Friendversary cards.', 200, colorInts: [
    0xFFE0A100,
    0xFFFFD36B,
    0xFFFF9F1A
  ]),
  ShopItem('card_galaxy', 'card', 'galaxy', '🌌', 'Galaxy card', 'A deep-space look for your cards.', 200, colorInts: [
    0xFF14286B,
    0xFF6A5BFF,
    0xFFB58CFF
  ]),
  ShopItem('card_candy', 'card', 'candy', '🍬', 'Candy card', 'Soft pastel colours for your cards.', 200, colorInts: [
    0xFFFF9AD5,
    0xFFFFB8DE,
    0xFF9BE7FF
  ]),
  ShopItem('card_ocean', 'card', 'ocean', '🐬', 'Ocean card', 'Blue and green sea colours for your cards.', 200, colorInts: [
    0xFF1AAEF5,
    0xFF3FE3E8,
    0xFF2EC27E
  ]),
  ShopItem('card_rose', 'card', 'rose', '🌷', 'Rose card', 'Romantic rose tones for your cards.', 200, colorInts: [
    0xFFFF3F9F,
    0xFFFF9AD5,
    0xFFFFD1EA
  ]),
  ShopItem('card_forest', 'card', 'forest', '🌲', 'Forest card', 'Calm greens for your cards.', 200, colorInts: [
    0xFF2EC27E,
    0xFF1B8F5A,
    0xFF7CE0B3
  ]),
  ShopItem('card_sunset', 'card', 'sunset', '🌄', 'Sunset card', 'Orange, pink and violet for your cards.', 200, colorInts: [
    0xFFFF8A00,
    0xFFFF3F9F,
    0xFF8E5CFF
  ]),
  // ---- Avatar frames (everybody sees them)
  ShopItem('frame_hearts', 'frame', 'hearts', '💗', 'Hearts frame', 'A pink ring around your photo.', 350),
  ShopItem('frame_ice', 'frame', 'ice', '🧊', 'Ice frame', 'A frosty blue ring around your photo.', 400),
  ShopItem('frame_neon', 'frame', 'neon', '🟢', 'Neon frame', 'A glowing neon ring around your photo.', 400),
  ShopItem('frame_fire', 'frame', 'fire', '🔥', 'Fire frame', 'A blazing ring around your photo.', 450),
  ShopItem('frame_gold', 'frame', 'gold', '🥇', 'Gold frame', 'A shiny gold ring around your photo.', 500),
  ShopItem('frame_rainbow', 'frame', 'rainbow', '🌈', 'Rainbow frame', 'All the colours around your photo.', 600),
  // ---- Name styles (everybody sees them)
  ShopItem('namefx_pink', 'namefx', 'pink', '🎀', 'Pink name', 'Your name in sweet pink.', 250),
  ShopItem('namefx_ocean', 'namefx', 'ocean', '🌊', 'Ocean name', 'Your name in sea blue.', 250),
  ShopItem('namefx_violet', 'namefx', 'violet', '🔮', 'Violet name', 'Your name in violet-pink.', 250),
  ShopItem('namefx_gold', 'namefx', 'gold', '🏅', 'Gold name', 'Your name in shining gold.', 350),
  ShopItem('namefx_rainbow', 'namefx', 'rainbow', '🌈', 'Rainbow name', 'Your name in all the colours.', 450),
  // ---- Name tags (a small emoji after your name)
  ShopItem('tag_star', 'tag', 'star', '⭐', 'Star tag', 'A ⭐ after your name.', 100),
  ShopItem('tag_fire', 'tag', 'fire', '🔥', 'Fire tag', 'A 🔥 after your name.', 100),
  ShopItem('tag_cake', 'tag', 'cake', '🎂', 'Cake tag', 'A 🎂 after your name.', 150),
  ShopItem('tag_heart', 'tag', 'heart', '💖', 'Heart tag', 'A 💖 after your name.', 150),
  ShopItem('tag_rocket', 'tag', 'rocket', '🚀', 'Rocket tag', 'A 🚀 after your name.', 200),
  ShopItem('tag_rainbow', 'tag', 'rainbow', '🌈', 'Rainbow tag', 'A 🌈 after your name.', 250),
  ShopItem('tag_crown', 'tag', 'crown', '👑', 'Crown tag', 'A 👑 after your name.', 300),
  ShopItem('tag_gem', 'tag', 'gem', '💎', 'Gem tag', 'A 💎 after your name.', 500),
];

const Map<String, List<String>> kEmojiPacks = {
  'emoji_party': [
    '🥳',
    '🎉',
    '🎊',
    '🎈',
    '🎁',
    '🪅',
    '🎂',
    '🍰',
    '🥂',
    '🍾',
    '🎆',
    '🎇',
    '✨',
    '🪩'
  ],
  'emoji_animals': [
    '🐶',
    '🐱',
    '🐼',
    '🦊',
    '🦁',
    '🐯',
    '🐸',
    '🐵',
    '🦄',
    '🐨',
    '🐰',
    '🐻',
    '🦋',
    '🐢'
  ],
  'emoji_food': [
    '🍕',
    '🍔',
    '🍟',
    '🍣',
    '🍩',
    '🍦',
    '🍫',
    '🍓',
    '🍉',
    '🥑',
    '🌮',
    '🍿',
    '☕',
    '🧁'
  ],
  'emoji_love': [
    '❤️',
    '💖',
    '💕',
    '💘',
    '💝',
    '😍',
    '🥰',
    '😘',
    '💌',
    '💋',
    '🌹',
    '💐',
    '🫶',
    '💞'
  ],
  'emoji_space': [
    '🚀',
    '🌙',
    '⭐',
    '🌟',
    '🪐',
    '🌍',
    '☄️',
    '👽',
    '🛸',
    '🌌',
    '🔭',
    '🌠',
    '☀️',
    '🛰️'
  ],
  'emoji_sports': [
    '⚽',
    '🏀',
    '🏏',
    '🎾',
    '🏐',
    '🏈',
    '🥇',
    '🏆',
    '🏸',
    '🏓',
    '🥊',
    '⛳',
    '🎯',
    '🚴'
  ],
};

class _ShopErr implements Exception {
  final String msg;
  _ShopErr(this.msg);
}

final ShopService shop = ShopService();

/// What the player owns (document `inventory/<username>`) and which look is switched on.
/// Frames, name styles and name tags are also saved in the public profile (avFrame, nameFx, nameTag),
/// because other people have to see them.
class ShopService extends ChangeNotifier {
  ShopService() {
    store.addListener(_onStore);
    _onStore();
  }

  static const Set<String> _publicKinds = {
    'frame',
    'namefx',
    'tag'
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

  /// Uses [n] of a consumable item (a Task Pass, a Story Boost ...). Returns false when there are not enough.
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
    if (_publicKinds.contains(kind)) {
      store.update(() {
        final me = store.me;
        if (kind == 'frame') {
          me.avFrame = value;
        } else if (kind == 'namefx') {
          me.nameFx = value;
        } else {
          me.nameTag = value;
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
      default:
        return style[it.kind] == it.value;
    }
  }

  /// The gradient of MY sent chat bubbles.
  LinearGradient get bubbleGradient {
    final it = _itemOf('bubble', style['bubble'] ?? '');
    final c = it?.colors;
    if (it != null && c != null && owns(it.id)) return LinearGradient(colors: c);
    return C.pinkGrad;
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
}
