import 'package:material_ui/material_ui.dart';
import 'shop_look.dart';

/// kind: streak, boost, font, namefx, tag, frame, header, about, showcase, bubble, chatfx, chatbg, emoji, card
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
    if (c == null) {
      switch (kind) {
        case 'frame':
          c = kFrameColors[value];
          break;
        case 'namefx':
          c = kNameFx[value];
          break;
        case 'header':
          c = kHeaderThemes[value];
          break;
        case 'about':
        case 'showcase':
          c = kSoftThemes[value];
          break;
        case 'bubble':
          c = kBubbleSkins[value];
          break;
      }
    }
    return c == null
        ? null
        : [
            for (final v in c) Color(v)
          ];
  }
}

ShopItem _boost(String id, String emoji, String name, String desc, int cost, {Map<String, int> gives = const {}, String kind = 'boost'}) => ShopItem(id, kind, '', emoji, name, desc, cost, gives: gives, consumable: true);
ShopItem _font(String key, String emoji, String name, String desc, int cost) => ShopItem('font_$key', 'font', key, emoji, name, desc, cost);
ShopItem _nameFx(String key, String emoji, String name, String desc, int cost) => ShopItem('namefx_$key', 'namefx', key, emoji, name, desc, cost);
ShopItem _tag(String key, String name, int cost) => ShopItem('tag_$key', 'tag', key, kTags[key] ?? '🏷️', name, 'A ${kTags[key]} after your name. Everybody sees it.', cost);
ShopItem _frame(String key, String emoji, String name, String desc, int cost) => ShopItem('frame_$key', 'frame', key, emoji, name, desc, cost);
ShopItem _header(String key, String emoji, String name, int cost) => ShopItem('header_$key', 'header', key, emoji, name, 'Colours the top of your profile (when you have no banner photo).', cost);
ShopItem _about(String key, String emoji, String name, int cost) => ShopItem('about_$key', 'about', key, emoji, name, 'A soft colour behind your About section.', cost);
ShopItem _showcase(String key, String emoji, String name, int cost) => ShopItem('showcase_$key', 'showcase', key, emoji, name, 'A soft colour behind your Showcase on your profile.', cost);
ShopItem _bubble(String key, String emoji, String name, String desc, int cost) => ShopItem('bubble_$key', 'bubble', key, emoji, name, desc, cost);
ShopItem _fx(String key, String emoji, String name, String desc, int cost) => ShopItem('chatfx_$key', 'chatfx', key, emoji, name, desc, cost);
ShopItem _chatbg(String key, String emoji, String name, String desc, int cost, List<int> colors) => ShopItem('chatbg_$key', 'chatbg', key, emoji, name, desc, cost, colorInts: colors);
ShopItem _card(String key, String emoji, String name, String desc, List<int> colors) => ShopItem('card_$key', 'card', key, emoji, name, desc, 200, colorInts: colors);
ShopItem _emojiPack(String key, String emoji, String name, int cost) => ShopItem('emoji_$key', 'emoji', '', emoji, name, '14 extra emojis in the chat.', cost);

final List<ShopItem> kShopItems = [
  // ======================= BOOSTERS (used up) =======================
  _boost('streak_freeze', '❄️', 'Streak Freeze', 'Saves your streak when you miss one day. Used automatically, then gone.', 200, kind: 'streak'),
  _boost('freeze_pack', '🧊', 'Freeze Pack ×3', 'Three Streak Freezes at a lower price.', 500,
      gives: {
        'streak_freeze': 3
      },
      kind: 'streak'),
  _boost('freeze_mega', '🏔️', 'Freeze Mega Pack ×7', 'A whole week of safety. Seven Streak Freezes.', 1000,
      gives: {
        'streak_freeze': 7
      },
      kind: 'streak'),
  _boost('task_pass', '🎟️', 'Task Pass', 'Finish one daily task without doing it (not the login). Helps you unlock the Bonus Spin. Use it on the Daily Tasks page.', 150),
  _boost('pass_pack', '🎫', 'Task Pass Pack ×3', 'Three Task Passes at a lower price.', 400, gives: {
    'task_pass': 3
  }),
  _boost('story_boost', '⏳', 'Story Boost 48h', 'Your next story stays for 48 hours instead of 24. Used automatically when you post.', 100),
  _boost('story_pack', '⌛', 'Story Boost Pack ×3', 'Three Story Boosts at a lower price.', 250, gives: {
    'story_boost': 3
  }),
  _boost('gift_coupon', '🏷️', 'Gift Coupon', 'Your next gift costs 20% less. Used automatically when you send a gift.', 120),
  _boost('coupon_pack', '🎁', 'Gift Coupon Pack ×3', 'Three Gift Coupons at a lower price.', 300, gives: {
    'gift_coupon': 3
  }),

  // ======================= NAME FONTS =======================
  _font('serif', '🖋️', 'Elegant Serif', 'A classic book-style name.', 300),
  _font('script', '✍️', 'Handwriting', 'A flowing handwritten name.', 350),
  _font('mono', '⌨️', 'Typewriter', 'An old typewriter name.', 300),
  _font('casual', '🎈', 'Playful', 'A fun, relaxed name.', 300),
  _font('condensed', '📢', 'Poster', 'Tall and narrow like a poster.', 300),
  _font('black', '⬛', 'Heavy Black', 'Extra bold and strong.', 300),
  _font('light', '🪶', 'Airy Light', 'Thin, light and wide apart.', 300),
  _font('smallcaps', '🔠', 'Small Caps', 'A neat, formal name.', 350),
  _font('wide', '↔️', 'Wide Spaced', 'Letters spread far apart.', 300),
  _font('slant', '🏎️', 'Slanted', 'Fast, leaning letters.', 300),
  _font('neon', '💡', 'Neon Glow', 'A glowing pink and blue name.', 500),
  _font('shadow3d', '🧱', '3D Shadow', 'A name that seems to float.', 450),
  _font('outline', '✏️', 'Outline', 'A bold name with a dark edge.', 450),

  // ======================= NAME COLOURS =======================
  _nameFx('pink', '🎀', 'Pink name', 'Your name in sweet pink.', 250),
  _nameFx('ocean', '🌊', 'Ocean name', 'Your name in sea blue.', 250),
  _nameFx('violet', '🔮', 'Violet name', 'Your name in violet-pink.', 250),
  _nameFx('sunset', '🌅', 'Sunset name', 'Orange to pink.', 250),
  _nameFx('mint', '🍃', 'Mint name', 'Fresh green to aqua.', 250),
  _nameFx('night', '🌃', 'Night name', 'Deep blue to violet.', 300),
  _nameFx('gold', '🏅', 'Gold name', 'Your name in shining gold.', 350),
  _nameFx('rainbow', '🌈', 'Rainbow name', 'Your name in all the colours.', 450),

  // ======================= NAME TAGS =======================
  _tag('star', 'Star tag', 100),
  _tag('fire', 'Fire tag', 100),
  _tag('moon', 'Moon tag', 100),
  _tag('sun', 'Sun tag', 100),
  _tag('paw', 'Paw tag', 100),
  _tag('cake', 'Cake tag', 150),
  _tag('heart', 'Heart tag', 150),
  _tag('bolt', 'Lightning tag', 150),
  _tag('clover', 'Clover tag', 150),
  _tag('music', 'Music tag', 150),
  _tag('rocket', 'Rocket tag', 200),
  _tag('ghost', 'Ghost tag', 200),
  _tag('ice', 'Ice tag', 200),
  _tag('rainbow', 'Rainbow tag', 250),
  _tag('crown', 'Crown tag', 300),
  _tag('gem', 'Gem tag', 500),

  // ======================= AVATAR FRAMES =======================
  _frame('hearts', '💗', 'Hearts frame', 'A pink ring around your photo.', 350),
  _frame('ice', '🧊', 'Ice frame', 'A frosty blue ring.', 400),
  _frame('neon', '🟢', 'Neon frame', 'A glowing neon ring.', 400),
  _frame('leaf', '🍃', 'Leaf frame', 'A fresh green ring.', 400),
  _frame('fire', '🔥', 'Fire frame', 'A blazing ring.', 450),
  _frame('candy', '🍭', 'Candy frame', 'A sweet pastel ring.', 450),
  _frame('gold', '🥇', 'Gold frame', 'A shiny gold ring.', 500),
  _frame('galaxy', '🌌', 'Galaxy frame', 'A deep-space ring.', 500),
  _frame('rainbow', '🌈', 'Rainbow frame', 'All the colours around your photo.', 600),
  _frame('royal', '👑', 'Royal frame', 'Violet and gold, for royalty.', 700),

  // ======================= PROFILE HEADER COLOURS =======================
  _header('sunset', '🌅', 'Sunset header', 350),
  _header('ocean', '🌊', 'Ocean header', 350),
  _header('forest', '🌲', 'Forest header', 350),
  _header('rose', '🌹', 'Rose header', 350),
  _header('candy', '🍬', 'Candy header', 400),
  _header('ice', '🧊', 'Ice header', 400),
  _header('midnight', '🌌', 'Midnight header', 450),
  _header('aurora', '✨', 'Aurora header', 450),
  _header('lava', '🌋', 'Lava header', 450),
  _header('gold', '🥇', 'Gold header', 500),

  // ======================= ABOUT SECTION COLOURS =======================
  _about('peach', '🍑', 'Peach About', 250),
  _about('sky', '☁️', 'Sky About', 250),
  _about('mint', '🌿', 'Mint About', 250),
  _about('lavender', '💜', 'Lavender About', 250),
  _about('blush', '🌸', 'Blush About', 250),
  _about('lemon', '🍋', 'Lemon About', 250),
  _about('ice', '❄️', 'Ice About', 250),
  _about('sand', '🏖️', 'Sand About', 250),
  _about('aqua', '🐬', 'Aqua About', 250),
  _about('rose', '🌷', 'Rose About', 250),

  // ======================= SHOWCASE COLOURS =======================
  _showcase('peach', '🍑', 'Peach Showcase', 250),
  _showcase('sky', '☁️', 'Sky Showcase', 250),
  _showcase('mint', '🌿', 'Mint Showcase', 250),
  _showcase('lavender', '💜', 'Lavender Showcase', 250),
  _showcase('blush', '🌸', 'Blush Showcase', 250),
  _showcase('lemon', '🍋', 'Lemon Showcase', 250),
  _showcase('ice', '❄️', 'Ice Showcase', 250),
  _showcase('sand', '🏖️', 'Sand Showcase', 250),
  _showcase('aqua', '🐬', 'Aqua Showcase', 250),
  _showcase('rose', '🌷', 'Rose Showcase', 250),

  // ======================= CHAT BUBBLE COLOURS (everybody sees them) =======================
  _bubble('ocean', '🌊', 'Ocean bubbles', 'Blue-turquoise messages.', 250),
  _bubble('sunset', '🌅', 'Sunset bubbles', 'Orange-pink messages.', 250),
  _bubble('mint', '🍃', 'Mint bubbles', 'Fresh green messages.', 250),
  _bubble('violet', '🔮', 'Violet bubbles', 'Purple dream messages.', 250),
  _bubble('rose', '🌹', 'Rose bubbles', 'Warm rose-pink messages.', 250),
  _bubble('aqua', '💧', 'Aqua bubbles', 'Bright water-blue messages.', 250),
  _bubble('lime', '🍏', 'Lime bubbles', 'Fresh lime-green messages.', 250),
  _bubble('cherry', '🍒', 'Cherry bubbles', 'Juicy red messages.', 300),
  _bubble('night', '🌙', 'Midnight bubbles', 'Deep blue messages.', 300),
  _bubble('gold', '👑', 'Golden bubbles', 'Shiny gold messages.', 400),
  _bubble('galaxy', '🌌', 'Galaxy bubbles', 'Space colours in every message.', 450),
  _bubble('rainbow', '🌈', 'Rainbow bubbles', 'All the colours in your messages.', 450),

  // ======================= CHAT AND ROOM MESSAGE ANIMATIONS (everybody sees them) =======================
  _fx('pop', '🎈', 'Pop-in', 'Your new messages pop in with a bounce.', 400),
  _fx('slide', '➡️', 'Slide-in', 'Your new messages glide in from the side.', 400),
  _fx('bounce', '⛹️', 'Bounce-up', 'Your new messages bounce up from below.', 450),
  _fx('glow', '💫', 'Glow', 'Your messages shine with a soft glow.', 500),
  _fx('sparkle', '✨', 'Sparkle', 'A little sparkle on every message you send.', 600),

  // ======================= CHAT BACKGROUNDS (only you see them) =======================
  _chatbg('sky', '☁️', 'Sky background', 'A light blue sky behind your chats.', 300, [
    0xFFE6F8FF,
    0xFFCDEBFF
  ]),
  _chatbg('sunset', '🌇', 'Sunset background', 'A warm peach-pink glow.', 300, [
    0xFFFFE9D6,
    0xFFFFD0E6
  ]),
  _chatbg('mint', '🌿', 'Mint background', 'Fresh mint and sky blue.', 300, [
    0xFFE3FBEF,
    0xFFD3F4FF
  ]),
  _chatbg('lavender', '💜', 'Lavender background', 'Soft lavender and pink.', 300, [
    0xFFEEE4FF,
    0xFFFFE4F4
  ]),
  _chatbg('blossom', '🌸', 'Blossom background', 'Cherry blossom pink and cream.', 300, [
    0xFFFFE4F1,
    0xFFFFF4E0
  ]),
  _chatbg('peach', '🍑', 'Peach background', 'Gentle peach and cream.', 300, [
    0xFFFFEBDD,
    0xFFFFF6EC
  ]),
  _chatbg('lemon', '🍋', 'Lemon background', 'Sunny lemon yellow.', 300, [
    0xFFFFF8D6,
    0xFFFFE9C9
  ]),
  _chatbg('aqua', '🐬', 'Aqua background', 'Cool aqua and ice blue.', 300, [
    0xFFD9FBF4,
    0xFFD6F0FF
  ]),

  // ======================= EMOJI PACKS (only you use them) =======================
  _emojiPack('party', '🥳', 'Party emoji pack', 150),
  _emojiPack('animals', '🦄', 'Animal emoji pack', 150),
  _emojiPack('food', '🍕', 'Food emoji pack', 150),
  _emojiPack('love', '💖', 'Love emoji pack', 150),
  _emojiPack('space', '🚀', 'Space emoji pack', 150),
  _emojiPack('sports', '⚽', 'Sports emoji pack', 150),
  _emojiPack('faces', '😎', 'Faces emoji pack', 150),
  _emojiPack('nature', '🌻', 'Nature emoji pack', 150),

  // ======================= CARD THEMES (Memory and Friendversary cards) =======================
  _card('gold', '✨', 'Golden card', 'A golden look for your cards.', [
    0xFFE0A100,
    0xFFFFD36B,
    0xFFFF9F1A
  ]),
  _card('galaxy', '🌌', 'Galaxy card', 'A deep-space look for your cards.', [
    0xFF14286B,
    0xFF6A5BFF,
    0xFFB58CFF
  ]),
  _card('candy', '🍬', 'Candy card', 'Soft pastel colours for your cards.', [
    0xFFFF9AD5,
    0xFFFFB8DE,
    0xFF9BE7FF
  ]),
  _card('ocean', '🐬', 'Ocean card', 'Blue and green sea colours.', [
    0xFF1AAEF5,
    0xFF3FE3E8,
    0xFF2EC27E
  ]),
  _card('rose', '🌷', 'Rose card', 'Romantic rose tones.', [
    0xFFFF3F9F,
    0xFFFF9AD5,
    0xFFFFD1EA
  ]),
  _card('forest', '🌲', 'Forest card', 'Calm greens.', [
    0xFF2EC27E,
    0xFF1B8F5A,
    0xFF7CE0B3
  ]),
  _card('sunset', '🌄', 'Sunset card', 'Orange, pink and violet.', [
    0xFFFF8A00,
    0xFFFF3F9F,
    0xFF8E5CFF
  ]),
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
  'emoji_faces': [
    '😎',
    '🤩',
    '🥹',
    '😇',
    '🤗',
    '😴',
    '🤯',
    '🥳',
    '😜',
    '🤪',
    '😏',
    '🙃',
    '😬',
    '🤭'
  ],
  'emoji_nature': [
    '🌸',
    '🌻',
    '🌈',
    '🍀',
    '🌊',
    '🌴',
    '🌵',
    '🍁',
    '❄️',
    '🔥',
    '⛰️',
    '🌙',
    '☀️',
    '🌍'
  ],
};
