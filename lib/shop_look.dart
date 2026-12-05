import 'package:material_ui/material_ui.dart';

/// The looks that OTHER people see: avatar frames, name styles and name tags.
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
};

/// Name styles: key -> colours of the name (one colour = plain, more = gradient).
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
};

/// The ring of an avatar with this frame, or null for the normal ring.
Gradient? frameGradient(String key) {
  final c = kFrameColors[key];
  if (c == null) return null;
  return SweepGradient(colors: [
    for (final v in c) Color(v)
  ]);
}

/// The soft glow around a framed avatar, or null.
List<BoxShadow>? frameGlow(String key, double size) {
  final c = kFrameColors[key];
  if (c == null) return null;
  return [
    BoxShadow(color: Color(c[1]).withAlpha(120), blurRadius: size * 0.18)
  ];
}

List<Color>? nameFxColors(String key) {
  final c = kNameFx[key];
  if (c == null) return null;
  return [
    for (final v in c) Color(v)
  ];
}

String? tagEmoji(String key) => kTags[key];
