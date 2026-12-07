import 'package:material_ui/material_ui.dart';

/// The looks that OTHER people see: frames, name styles, name fonts, tags, profile colours and chat looks.
/// Colours are whole numbers (0xAARRGGBB).

/// Avatar frames: key -> ring colours (the first colour is repeated at the end).
const Map<String, List<int>> kFrameColors = {
  'gold': [
    0xFFFFE680,
    0xFFFFC92A,
    0xFFB8820A,
    0xFFFFE680
  ],
  'neon': [
    0xFF39FF14,
    0xFF00E5FF,
    0xFFFF2BD6,
    0xFF39FF14
  ],
  'fire': [
    0xFFFFE259,
    0xFFFF8A00,
    0xFFE5173F,
    0xFFFFE259
  ],
  'ice': [
    0xFFE9FBFF,
    0xFF7FDCFF,
    0xFF4F8DFF,
    0xFFE9FBFF
  ],
  'rainbow': [
    0xFFFF3B5C,
    0xFFFFB300,
    0xFF2EC27E,
    0xFF1AAEF5,
    0xFF8E5CFF,
    0xFFFF3B5C
  ],
  'hearts': [
    0xFFFF9AD5,
    0xFFFF3F9F,
    0xFFFFD1EA,
    0xFFFF9AD5
  ],
  'galaxy': [
    0xFF6A5BFF,
    0xFFB58CFF,
    0xFF14286B,
    0xFF6A5BFF
  ],
  'leaf': [
    0xFF7CE0B3,
    0xFF2EC27E,
    0xFF1B8F5A,
    0xFF7CE0B3
  ],
  'candy': [
    0xFFFF9AD5,
    0xFF9BE7FF,
    0xFFFFE680,
    0xFFFF9AD5
  ],
  'royal': [
    0xFFB58CFF,
    0xFFFFC92A,
    0xFF8E5CFF,
    0xFFB58CFF
  ],
};

/// Name colours: key -> colours of the name (one colour = plain, more = gradient).
const Map<String, List<int>> kNameFx = {
  'pink': [
    0xFFFF3F9F,
    0xFFFF8AC4
  ],
  'ocean': [
    0xFF1AAEF5,
    0xFF3FE3E8
  ],
  'violet': [
    0xFF8E5CFF,
    0xFFFF6BBA
  ],
  'gold': [
    0xFFE0A100,
    0xFFFFD36B
  ],
  'rainbow': [
    0xFFFF3B5C,
    0xFFFFB300,
    0xFF2EC27E,
    0xFF1AAEF5,
    0xFF8E5CFF
  ],
  'sunset': [
    0xFFFF8A00,
    0xFFFF3F9F
  ],
  'mint': [
    0xFF2EC27E,
    0xFF3FE3E8
  ],
  'night': [
    0xFF14286B,
    0xFF6A5BFF
  ],
};

/// Name tags: key -> the small emoji after the name.
const Map<String, String> kTags = {
  'star': '⭐',
  'fire': '🔥',
  'cake': '🎂',
  'heart': '💖',
  'rocket': '🚀',
  'crown': '👑',
  'gem': '💎',
  'rainbow': '🌈',
  'moon': '🌙',
  'sun': '☀️',
  'bolt': '⚡',
  'clover': '🍀',
  'music': '🎵',
  'paw': '🐾',
  'ghost': '👻',
  'ice': '🧊',
};

/// A font for the NAME only (never the username). The fonts are the ones every phone already has
/// (serif, handwriting, typewriter ...) plus letter styles, so they work without downloading anything.
/// How a font looks can differ a little from phone to phone.
class NameFont {
  final String? family;
  final List<String> fallback;
  final FontWeight? weight;
  final FontStyle? style;
  final double spacing;
  final List<Shadow> shadows;
  const NameFont({this.family, this.fallback = const [], this.weight, this.style, this.spacing = 0, this.shadows = const []});
}

const Map<String, NameFont> kNameFonts = {
  'serif': NameFont(
      family: 'serif',
      fallback: [
        'Georgia',
        'Times New Roman'
      ],
      weight: FontWeight.w700),
  'script': NameFont(
      family: 'cursive',
      fallback: [
        'Brush Script MT',
        'Snell Roundhand'
      ],
      style: FontStyle.italic,
      weight: FontWeight.w600),
  'mono': NameFont(
      family: 'monospace',
      fallback: [
        'Courier New'
      ],
      weight: FontWeight.w700),
  'casual': NameFont(
      family: 'casual',
      fallback: [
        'Comic Sans MS',
        'Chalkboard SE',
        'cursive'
      ],
      weight: FontWeight.w700),
  'condensed': NameFont(
      family: 'sans-serif-condensed',
      fallback: [
        'Arial Narrow'
      ],
      weight: FontWeight.w900,
      spacing: 0.6),
  'black': NameFont(
      family: 'sans-serif-black',
      fallback: [
        'Arial Black',
        'Impact'
      ],
      weight: FontWeight.w900),
  'light': NameFont(
      family: 'sans-serif-light',
      fallback: [
        'Helvetica Neue'
      ],
      weight: FontWeight.w300,
      spacing: 1.2),
  'smallcaps': NameFont(
      family: 'sans-serif-smallcaps',
      fallback: [
        'Copperplate'
      ],
      weight: FontWeight.w700,
      spacing: 1.0),
  'wide': NameFont(weight: FontWeight.w800, spacing: 3.2),
  'slant': NameFont(style: FontStyle.italic, weight: FontWeight.w900, spacing: 0.4),
  'neon': NameFont(weight: FontWeight.w800, spacing: 0.8, shadows: [
    Shadow(color: Color(0xFFFF3F9F), blurRadius: 10),
    Shadow(color: Color(0xFF1AAEF5), blurRadius: 18)
  ]),
  'shadow3d': NameFont(weight: FontWeight.w900, shadows: [
    Shadow(color: Color(0x66000000), offset: Offset(2, 2)),
    Shadow(color: Color(0x33000000), offset: Offset(4, 4))
  ]),
  'outline': NameFont(weight: FontWeight.w900, shadows: [
    Shadow(color: Color(0xFF14286B), offset: Offset(-1, -1)),
    Shadow(color: Color(0xFF14286B), offset: Offset(1, -1)),
    Shadow(color: Color(0xFF14286B), offset: Offset(-1, 1)),
    Shadow(color: Color(0xFF14286B), offset: Offset(1, 1)),
  ]),
};

/// Strong colours for the profile header (the white text stays readable).
const Map<String, List<int>> kHeaderThemes = {
  'sunset': [
    0xFFFF8A00,
    0xFFFF3F9F,
    0xFF8E5CFF
  ],
  'ocean': [
    0xFF1AAEF5,
    0xFF3FE3E8,
    0xFF2EC27E
  ],
  'forest': [
    0xFF1B8F5A,
    0xFF2EC27E,
    0xFF7CE0B3
  ],
  'midnight': [
    0xFF14286B,
    0xFF6A5BFF,
    0xFFB58CFF
  ],
  'rose': [
    0xFFFF3F9F,
    0xFFFF6BBA,
    0xFFFFB3D9
  ],
  'aurora': [
    0xFF3FD0F0,
    0xFF8E5CFF,
    0xFFFF6BBA
  ],
  'gold': [
    0xFFB8820A,
    0xFFFFC92A,
    0xFFFFE680
  ],
  'candy': [
    0xFFFF9AD5,
    0xFF9BE7FF,
    0xFFFFE680
  ],
  'lava': [
    0xFFE5173F,
    0xFFFF8A00,
    0xFFFFE259
  ],
  'ice': [
    0xFF4F8DFF,
    0xFF7FDCFF,
    0xFFE9FBFF
  ],
};

/// Soft colours for the About card and the Showcase card (dark text stays readable).
const Map<String, List<int>> kSoftThemes = {
  'peach': [
    0xFFFFEBDD,
    0xFFFFD9E8
  ],
  'sky': [
    0xFFE0F4FF,
    0xFFD6E6FF
  ],
  'mint': [
    0xFFE0FBEC,
    0xFFD3F4FF
  ],
  'lavender': [
    0xFFEEE4FF,
    0xFFFFE4F4
  ],
  'blush': [
    0xFFFFE4F1,
    0xFFFFF4E0
  ],
  'lemon': [
    0xFFFFF8D6,
    0xFFFFE9C9
  ],
  'ice': [
    0xFFE9FBFF,
    0xFFF0E8FF
  ],
  'sand': [
    0xFFFFF3E0,
    0xFFEFE6D8
  ],
  'aqua': [
    0xFFD9FBF4,
    0xFFD6F0FF
  ],
  'rose': [
    0xFFFFE0EC,
    0xFFFFC9DD
  ],
};

/// Colours of the chat bubbles that a person sends (everybody sees them).
const Map<String, List<int>> kBubbleSkins = {
  'ocean': [
    0xFF1AAEF5,
    0xFF3FE3E8
  ],
  'sunset': [
    0xFFFF8A00,
    0xFFFF3F9F
  ],
  'mint': [
    0xFF2EC27E,
    0xFF7CE0B3
  ],
  'violet': [
    0xFF8E5CFF,
    0xFFB58CFF
  ],
  'rose': [
    0xFFFF3F9F,
    0xFFFF9AD5
  ],
  'night': [
    0xFF14286B,
    0xFF6A5BFF
  ],
  'gold': [
    0xFFE0A100,
    0xFFFFD36B
  ],
  'rainbow': [
    0xFFFF3B5C,
    0xFFFFB300,
    0xFF2EC27E,
    0xFF1AAEF5,
    0xFF8E5CFF
  ],
  'aqua': [
    0xFF00C6FF,
    0xFF0072FF
  ],
  'lime': [
    0xFF7ED957,
    0xFF2EC27E
  ],
  'cherry': [
    0xFFE5173F,
    0xFFFF6B8A
  ],
  'galaxy': [
    0xFF14286B,
    0xFF8E5CFF,
    0xFFFF6BBA
  ],
};

/// Message animations (everybody sees them on the messages of that person).
const List<String> kChatFxKeys = [
  'pop',
  'slide',
  'bounce',
  'glow',
  'sparkle'
];

List<Color> _cols(List<int> c) => [
      for (final v in c) Color(v)
    ];

Gradient? frameGradient(String key) {
  final c = kFrameColors[key];
  return c == null ? null : SweepGradient(colors: _cols(c));
}

List<BoxShadow>? frameGlow(String key, double size) {
  final c = kFrameColors[key];
  if (c == null) return null;
  return [
    BoxShadow(color: Color(c[1]).withAlpha(120), blurRadius: size * 0.18)
  ];
}

List<Color>? nameFxColors(String key) {
  final c = kNameFx[key];
  return c == null ? null : _cols(c);
}

String? tagEmoji(String key) => kTags[key];

/// The name font applied to [base] (only the NAME uses this, never the username).
TextStyle applyNameFont(TextStyle base, String key) {
  final f = kNameFonts[key];
  if (f == null) return base;
  return base.copyWith(
    fontFamily: f.family,
    fontFamilyFallback: f.fallback.isEmpty ? null : f.fallback,
    fontWeight: f.weight ?? base.fontWeight,
    fontStyle: f.style ?? base.fontStyle,
    letterSpacing: f.spacing == 0 ? base.letterSpacing : f.spacing,
    shadows: f.shadows.isEmpty ? base.shadows : f.shadows,
  );
}

Gradient? headerGradient(String key) {
  final c = kHeaderThemes[key];
  return c == null ? null : LinearGradient(colors: _cols(c), begin: Alignment.topLeft, end: Alignment.bottomRight);
}

Gradient? softGradient(String key) {
  final c = kSoftThemes[key];
  return c == null ? null : LinearGradient(colors: _cols(c), begin: Alignment.topLeft, end: Alignment.bottomRight);
}

Gradient? bubbleSkinGradient(String key) {
  final c = kBubbleSkins[key];
  return c == null ? null : LinearGradient(colors: _cols(c));
}
