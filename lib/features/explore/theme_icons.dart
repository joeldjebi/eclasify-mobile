import 'package:flutter/cupertino.dart';

/// Icône (style SF Symbols) d'un thème selon sa clé d'icône fournie par l'API.
IconData themeIcon(String? key) => switch (key) {
      'faith' => CupertinoIcons.flame,
      'prayer' => CupertinoIcons.hand_raised,
      'family' => CupertinoIcons.person_2,
      'healing' => CupertinoIcons.bandage,
      'finance' => CupertinoIcons.briefcase,
      'youth' => CupertinoIcons.bolt,
      'worship' => CupertinoIcons.music_note_2,
      'evangelism' => CupertinoIcons.globe,
      'holy-spirit' => CupertinoIcons.wind,
      'hope' => CupertinoIcons.sunrise,
      'wisdom' => CupertinoIcons.lightbulb,
      'christian-life' => CupertinoIcons.book,
      _ => CupertinoIcons.square_stack_3d_up,
    };

/// Teinte d'une tuile de thème (stable par clé).
Color themeTint(String slug) {
  const tints = [
    Color(0xFF1E4A52),
    Color(0xFF8C3F24),
    Color(0xFF4C5A24),
    Color(0xFF4E2843),
    Color(0xFF1F2F55),
    Color(0xFF7A5410),
  ];
  return tints[slug.codeUnits.fold<int>(0, (a, b) => a + b) % tints.length];
}
